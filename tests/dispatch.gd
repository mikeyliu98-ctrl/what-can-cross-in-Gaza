extends SceneTree

# The uninterrupted variant exercises the entire street route. tests/route
# separately walks through crate pickup and a disrupted shift using the keys.
var game
var failures=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	if ok: print("PASS ",label)
	else:
		failures+=1
		push_error(label)

func key(k,down):
	var e=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func press(k):
	key(k,true)
	key(k,false)

func drive_to(stop):
	var route=game.route
	var truck=game.truck
	var turn=0
	var on_time=false
	press(KEY_F)
	key(KEY_W,true)
	for tick in 1100:
		await physics_frame
		var distance=route.offset(stop,truck.position).z
		if distance<(.05 if stop in [1,4] else 4.):
			on_time=true
			break
		# Steer with the physical keys, sighting along the next stretch
		# of the painted itinerary. No position or velocity overrides.
		var ahead=route.frame(route.DISTANCES[stop]-distance+10.).origin
		var aim=truck.to_local(ahead)
		var steer=0 if absf(aim.x)<.11 else (KEY_A if aim.x<0 else KEY_D)
		if steer!=turn:
			if turn: key(turn,false)
			if steer: key(steer,true)
			turn=steer
	if turn: key(turn,false)
	key(KEY_W,false)
	key(KEY_SPACE,true)
	for tick in 100:
		if absf(game.speed)<.01: break
		await physics_frame
	key(KEY_SPACE,false)
	press(KEY_F)
	print("Stopped ",stop," at ",route.offset(stop,truck.position))
	check(on_time and route.parked(stop,truck.position) and not game.driving,"Drove and parked at "+route.STOPS[stop])
	check(game.city.live.has(game.city.cell) and not game.city.live[game.city.cell].distant,"Detailed street under truck")
	for id in game.book.ids("truck"):
		check(game.bodies[id].position.distance_to(game.slot(id))<.025,"Secured "+id+" stayed on the bed")
	return on_time

func visit_street(city):
	var door_found=false
	for tile in city.live.values():
		for group in tile.doors.values():
			for door in group:
				var here=door[0]+door[1]*1.3
				if city.clear_at(here,.34,.34,0.,true) and city.allowed(city.point(here)):
					game.player.position=here
					city.locate_interactions(city.point(here))
					if city.doorway and city.speaking_to<0:
						door_found=true
						break
			if door_found: break
		if door_found: break
	check(door_found,"Found a street entrance during a local delivery")
	if door_found:
		press(KEY_ENTER)
		check(city.room!=null and city.mode=="inside" and not game.ui.visible,"Enter opens an existing city interior")
		press(KEY_ESCAPE)
		check(city.mode=="shift" and game.ui.visible and game.page=="","Leaving an interior resumes the shift without also opening the board")
	var person_found=false
	for person in city.people:
		if not person.visible: continue
		game.player.position=person.position+Vector3.RIGHT*1.1
		city.locate_interactions(city.point(game.player.position))
		if city.speaking_to>=0:
			person_found=true
			break
	check(person_found,"Found a resident on the same streets")
	if person_found:
		press(KEY_ENTER)
		check(city.mode=="talk" and not game.ui.visible,"Enter opens a street conversation")
		press(KEY_ESCAPE)
		check(city.mode=="shift" and game.ui.visible and game.page=="","Leaving a conversation restores shift controls")

func run():
	game=load("res://mission.tscn").instantiate()
	game.journal_path="user://dispatch-test-%d.cfg"%OS.get_process_id()
	root.add_child(game)
	current_scene=game
	await process_frame
	await process_frame
	game.shift=6
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
	# Exercise the local shift directly. Its player entry point in Explore
	# is covered separately by dispatch_atlas.gd.
	game.action("start")
	var city=game.city
	var world=city.world
	check(game.cam==city.camera and game.world==world and game.player==city.player and game.truck==city.truck,"Local dispatch opens on the main city")
	for id in game.bodies:
		var physical=PhysicsServer3D.body_get_state(game.bodies[id].get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM)
		check(physical.origin.distance_to(game.yard_spot(id))<.02,"Physics spawn "+id)
	for tick in 6: await physics_frame
	game.action("play")
	var origin=game.player.position
	key(KEY_W,true)
	for tick in 365: await physics_frame
	key(KEY_W,false)
	check(game.player.position.distance_to(origin)>16.,"Can walk away from the truck outside the old scene limits")
	visit_street(city)
	game.player.position=origin
	game.player.velocity=Vector3.ZERO
	for id in ["R1","D1","R2"]:
		game.grab(id)
		game.interact()
	press(KEY_T)
	check(game.strapped and game.book.ids("truck").size()==3,"Mixed load secured")
	var start_cell=city.cell
	for stop in range(1,6):
		if not await drive_to(stop): break
		if stop==1:
			check(game.page=="border","Cargo entry opens on parking")
			game.action("present")
			game.action("skip")
			game.action("transfer")
			game.action("play")
			press(KEY_Z)
			game.grab("R3")
			check(not game.carried and not game.bodies.R3.visible and not game.book.load_crate("R3"),"Reserve stock stays outside the cleared manifest")
		elif stop==4:
			check(game.page=="checkpoint" and game.target_stop()==4,"Inland stop before northern request")
			game.action("inland")
			game.action("skip")
			check(game.target_stop()==5,"Inland clearance updates the map")
			game.action("play")
		else:
			var i=game.route.SITES.find(stop)
			var id=["R1","D1","R2"][i]
			check(game.page=="arrival" and game.arrived==i,"Correct receiving team")
			game.action("play")
			game.yaw=game.truck.rotation.y-1.10
			game.pitch=-.11
			game.camera_pose()
			check(game.truck.to_local(game.cam.position).x>1.32,"Shoulder camera stays outside the load")
			game.yaw=game.truck.rotation.y
			press(KEY_T)
			game.grab(id)
			var parked=game.player.position
			game.player.position=game.zone(i)
			press(KEY_E)
			press(KEY_H)
			check(game.book.sites[i].received==1,"Signed receipt from "+game.book.sites[i].lead)
			game.player.position=parked
			press(KEY_T)
			if i==1: game.select_stop(5)
	check(start_cell!=city.cell and game.book.ids("received").size()==3,"Completed all deliveries across streamed blocks")
	game.action("finish")
	game.action("roam")
	await process_frame
	await process_frame
	check(city.world==world and city.mode=="" and city.shift_game==null and not is_instance_valid(game.sites_root),"The same street is explorable with temporary fixtures removed")
	var here=game.route.frame(0.).origin
	game.player.position=here
	city.stream(city.point(here),true)
	press(KEY_ENTER)
	check(city.mode=="brief" and city.brief_from_street,"The dispatch noticeboard is usable on foot")
	press(KEY_ESCAPE)
	check(city.mode=="" and city.shift_game==null and game.player.position==here,"Cancelling returns to the street")
	var path=game.journal_path
	# Exit as a player would, giving the audio mixer time to finish.
	press(KEY_M)
	await process_frame
	check(city.mode=="map","Free-roam atlas opens after the briefing")
	if city.mode=="map":
		press(KEY_Q)
		await scene_changed
		check(current_scene.name=="Mission" and current_scene.page=="title" and not root.disable_3d,"Menu restores title and viewport")
	current_scene.queue_free()
	for i in 8:
		await process_frame
		OS.delay_msec(15)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Failures: ",failures)
	quit(failures)
