extends SceneTree

# Use actual driving and walking input all the way from either household
# to the counter. The separate journal test exercises the accessible ride.
const Kitchen=preload("res://kitchen_roads.gd")
const Tickets=preload("res://ticket_roads.gd")
var file="user://kitchen-drive-%d.cfg"%OS.get_process_id()
var checks=0
var failures=0
var held={}

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
	return ok

func key(code,pressed):
	if held.get(code,false)==pressed: return
	var e=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	held[code]=pressed

func press(code):
	key(code,true)
	key(code,false)

func look(delta:Vector2):
	var e=InputEventMouseMotion.new()
	e.relative=delta
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func drive(c,cue,red):
	var target=cue.path[-1]
	check(cue.path[0]==Tickets.route(red,false)[-1],"Leave the last household")
	check(c.point(c.truck.position).distance_to(cue.path[0])<.1,"Start in the gate bay")
	check(target==Kitchen.PARK and cue.meters[-1]>150.,"Reach the independent kitchen bay")
	if not red: check(not cue.bends.is_empty(),"Guide the turn from the green gate")
	var peak=0.
	var seconds=0.
	for frame in 3000:
		var here=c.point(c.truck.position)
		cue.locate(here)
		peak=maxf(peak,cue.away)
		if here.distance_to(target)<2.6: break
		var turning=false
		for i in cue.bends:
			var ahead=cue.meters[i]-cue.along
			if ahead>=-9. and ahead<14.: turning=true
		var aim=cue.at(cue.along+(2.6 if turning else 4.5))
		var angle=Vector2.UP.rotated(-c.drive_yaw).angle_to(aim-here)
		var limit=3.3 if turning else 10.
		key(KEY_W,c.velocity<limit)
		key(KEY_A,angle<-.023)
		key(KEY_D,angle>.023)
		key(KEY_SPACE,c.velocity>limit+.5)
		await physics_frame
		seconds+=c.get_physics_process_delta_time()
	for code in [KEY_W,KEY_A,KEY_D]: key(code,false)
	key(KEY_SPACE,true)
	for i in 40: await physics_frame
	key(KEY_SPACE,false)
	print("Kitchen from ","red" if red else "green"," / ",roundi(cue.meters[-1])," m in ",
		snappedf(seconds,.1)," s / peak drift ",snappedf(peak,.01)," m")
	return check(c.point(c.truck.position).distance_to(target)<3. and peak<2. and absf(c.velocity)<.45,
		"Steer to the kitchen and stop on the road")

func visit(game,red):
	var j=game.journal
	j.record={"format":1,"run":"4".repeat(32),"signed":[5,3,0],"promised":[2,3,3],
		"north":"Closed","meals":true,"verified":false,"held":{"R":0,"D":0},
		"choice":"verify" if red else "visit","outcome":"","callback":"","recent":[],
		"visited":true,"appointment":"done","kitchen":"drive"}
	game.action("tickets")
	await process_frame
	await process_frame
	if not check(j.stage=="kitchen_drive" and game.city and game.city.mounted,"Resume the next drive"): return
	var trip=j.trip
	var c=game.city
	var yard=trip.kitchen.yard
	check(yard.transform.is_equal_approx(Kitchen.pose()) and yard.van.transform.is_equal_approx(Kitchen.van_pose()),
		"Park the kitchen van beside the entrance")
	if not await drive(c,trip.cue,red): return
	check(yard.visible and not trip.previous_gate.visible,"Show the kitchen at the new stop")
	press(KEY_F)
	if not check(not c.mounted and yard.to_local(c.player.position).z<yard.to_local(c.truck.position).z,
			"Dismount on the kitchen side of the street"): return
	var before=Vector2(c.heading,c.look)
	look(Vector2(15,-9))
	check(absf(c.heading-before.x)>.01 and absf(c.look-before.y)>.005,"Mouse look works on the pavement")
	look(Vector2(-15,9))
	key(KEY_W,true)
	for i in 190:
		await physics_frame
		if trip.can_interact(c): break
	key(KEY_W,false)
	if not check(trip.can_interact(c),"Walk from the cab to the kitchen threshold"): return
	press(KEY_E)
	await physics_frame
	if not check(j.stage=="kitchen_room" and game.city==c and trip.kitchen.room,"Walk into the kitchen in the same city"): return
	var room=trip.kitchen.room
	var start=room.to_local(c.player.position)
	check(room.global_transform.is_equal_approx(yard.global_transform) and start.distance_to(room.ENTRY)<.1,
		"Enter at the street door")
	press(KEY_E)
	if not check(j.stage=="kitchen_room","The pot lids are out of reach from the door"): return
	var facing=c.camera.basis
	look(Vector2(-21,13))
	await physics_frame
	check(not c.camera.basis.is_equal_approx(facing),"Mouse look turns the camera inside the kitchen")
	look(Vector2(21,-13))
	key(KEY_W,true)
	for i in 120:
		await physics_frame
		if room.to_local(c.player.position).z<=start.z-1.8: break
	key(KEY_W,false)
	var at=room.to_local(c.player.position)
	if not check(start.z-at.z>1.3 and absf(at.x)<1.5,"Reach the counter on foot"): return
	press(KEY_E)
	check(j.stage=="lids" and j.record.kitchen=="inside","Inspect the pots after reaching the counter")
	press(KEY_ESCAPE)
	await process_frame
	check(game.page=="title" and not game.city,"Release the city on leaving the kitchen")

func run():
	var game=load("res://mission.tscn").instantiate()
	game.journal_path=file
	root.add_child(game)
	current_scene=game
	await process_frame
	for red in [true,false]:
		await visit(game,red)
		if failures: break
	game.queue_free()
	for i in 8: await process_frame
	for suffix in ["",".campaign",".campaign.tmp"]:
		if FileAccess.file_exists(file+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(file+suffix))
	print("Kitchen driving checks ",checks," failures ",failures)
	quit(1 if failures>0 else 0)
