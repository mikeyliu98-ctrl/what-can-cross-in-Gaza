extends SceneTree

# Use a fresh title scene after each save. The checkpoint must reconstruct the
# playable shift from disk, even if the previous scene no longer exists.
var journal="user://checkpoint-test-%d.cfg"%OS.get_process_id()
var previous=Vector2(-1516,-1216)
var game
var checks=0
var failures=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
	return ok

func key(k,down):
	var e=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func press(k):
	key(k,true)
	key(k,false)

func frames(n):
	for i in n: await physics_frame

func title():
	game=load("res://mission.tscn").instantiate()
	game.journal_path=journal
	root.add_child(game)
	current_scene=game
	await frames(2)

func unload():
	if not is_instance_valid(game): return
	for audio in [game.engine,game.audio,game.speech]: audio.stop()
	if game.city: game.city.wind.stop()
	game.queue_free()
	for i in 6:
		await process_frame
		OS.delay_msec(15)

func check_journal():
	var cfg=ConfigFile.new()
	check(cfg.load(journal)==OK and cfg.get_value("exploration","position",Vector2.ZERO)==previous,"Exploration stays on its original street")
	check(cfg.get_value("walks","district",-1)==3 and cfg.get_value("walks","step",0)==1,"Current journal story survives")

func reopen(label,other_shift=false):
	if game.page=="": press(KEY_M)
	if not check(game.page=="board",label+" opens dispatch"): return false
	var position=game.truck.position
	var player=game.player.position
	var fuel=game.fuel
	var clock=game.book.minutes
	var fraction=game.next_clock
	var shift=game.shift
	var coordinator=game.book.coordinator
	var target=game.chosen_stop
	var style=game.player.identity.style
	press(KEY_S)
	if not check(game.page=="saved_shift" and FileAccess.file_exists(journal+".shift"),label+" saved to disk"): return false
	await unload()
	check_journal()
	await title()
	if other_shift:
		game.action("start")
		var hash_before=FileAccess.get_sha256(journal+".shift")
		press(KEY_S)
		check(game.page=="replace_shift","Replacing a different save requires confirmation")
		press(KEY_ESCAPE)
		check(game.page=="board" and hash_before==FileAccess.get_sha256(journal+".shift"),"Cancelling replacement keeps the earlier shift")
		game.finish()
		check(FileAccess.file_exists(journal+".shift"),"Finishing a different run preserves the saved shift")
		await unload()
		await title()
	game.action("continue_shift")
	if not check(game.page=="board" and game.city!=null,label+" resumed from title"): return false
	await frames(4)
	check(game.city.shift_game==game and game.city.mode=="shift" and game.world.wartime,label+" owns the wartime city")
	check(game.truck.position.distance_to(position)<.02,label+" truck position")
	check(game.player.position.distance_to(player)<.03,label+" player position")
	check(game.shift==shift and game.book.coordinator==coordinator and game.player.identity.first_name()==coordinator,label+" shift and coordinator")
	check(game.book.variant==game.book.data.variants[shift],label+" uses the correct shift events")
	check(game.player.identity.style==style,label+" clothing selected in the saved shift")
	check(game.chosen_stop==target and game.book.minutes==clock,label+" destination and time")
	check(absf(game.fuel-fuel)<.001 and absf(game.next_clock-fraction)<.001,label+" fuel and partial minute")
	check(game.speed==0.,label+" resumes stationary")
	game.action("play")
	return true

func drive_to(stop):
	if not game.driving: press(KEY_F)
	key(KEY_W,true)
	for i in 1150:
		await physics_frame
		if game.route.offset(stop,game.truck.position).z<(.05 if stop==1 else 4.): break
	key(KEY_W,false)
	key(KEY_SPACE,true)
	for i in 100:
		if absf(game.speed)<.01: break
		await physics_frame
	key(KEY_SPACE,false)
	press(KEY_F)
	return check(not game.driving and game.route.parked(stop,game.truck.position),"Drive to "+game.route.STOPS[stop])

func full_route():
	game.shift=6
	game.action("start")
	game.action("play")
	await frames(6)
	game.player.identity.style=(game.player.identity.style+1)%3
	game.player.rebuild()
	game.adjust(0,1)
	game.adjust(1,1)
	game.select_stop(5)
	press(KEY_G)
	game.grab("R1")
	game.grab("D1")
	press(KEY_R)
	await frames(2)
	if not await reopen("Dolly",true): return
	check(game.plan==[1,1,0] and game.dolly and game.carried==["R1","D1"],"Planned split, dolly and carried order")
	check(game.bodies.D1.freeze and game.bodies.D1.collision_layer==0 and is_equal_approx(game.held_angles.D1,PI/2),"Held crate physics and rotation")
	press(KEY_E)
	press(KEY_E)
	press(KEY_G)
	game.grab("R2")
	press(KEY_E)
	press(KEY_T)
	press(KEY_F)
	key(KEY_W,true)
	await frames(125)
	key(KEY_W,false)
	if not check(game.driving and game.speed>1. and game.fuel<30.,"Vehicle moving before save"): return
	if not await reopen("Driving"): return
	check(game.driving and game.city.mounted and not game.player.visible and game.player.collision_layer==0,"Resumed in cab")
	check(game.strapped and game.straps.visible and game.book.ids("truck").size()==3,"Three secured crates")
	for id in ["R1","R2","D1"]:
		var body=game.bodies[id]
		check(body.visible and body.freeze and body.position.distance_to(game.slot(id))<.025,"Cargo in correct slot "+id)
	if not await drive_to(1): return
	check(game.page=="border","Cargo entry reached")
	for action in ["present","skip","transfer","play"]: game.action(action)
	if not await drive_to(2): return
	check(game.page=="arrival" and game.site_here()==0,"First receiving site")
	game.action("play")
	press(KEY_T)
	game.grab("R1")
	press(KEY_Q)
	await frames(20)
	if not await reopen("Loose crate"): return
	check(game.book.crates.R1.state=="held" and game.carried.is_empty() and game.bodies.R1.collision_layer==2,"Dropped cargo stays loose")
	press(KEY_Z)
	check(game.bodies.R1.visible and game.bodies.R1.position.distance_to(game.truck.position)<6.,"Z recovers the loose crate")
	check(not game.bodies.R3.visible and game.bodies.R3.collision_layer==0,"Reserve stock remains outside the cleared manifest")
	game.grab("R1")
	game.player.position=game.zone(0)
	press(KEY_E)
	if not await reopen("Staged crate"): return
	check(game.book.crates.R1.state=="zone" and game.bodies.R1.freeze and game.bodies.R1.position.distance_to(game.zone(0))<3.35,"Staged delivery waits for signature")
	press(KEY_H)
	check(game.book.sites[0].received==1 and not game.bodies.R1.visible,"H confirms the restored delivery")
	if not await reopen("After receipt"): return
	press(KEY_H)
	check(game.book.sites[0].received==1 and not game.bodies.R1.visible and game.bodies.R1.collision_layer==0,"Same crate cannot be counted twice")
	game.finish()
	check(not FileAccess.file_exists(journal+".shift"),"Finishing this shift clears its checkpoint")
	game.action("roam")
	# Continuing off duty intentionally updates the exploration position.
	previous=game.city.point(game.player.position)
	check(game.city.destination==3 and game.city.guide.active==3 and game.city.guide.step==1,"Off duty restores the previous journal destination")

func evacuation():
	game.action("start")
	game.action("play")
	for id in ["R1","R2","R3","R4"]:
		game.grab(id)
		game.interact()
	for action in ["present","skip","transfer","play"]: game.action(action)
	game.truck.transform=game.route.frame(game.route.DISTANCES[2])
	game.player.position=game.zone(0)
	game.city.stream(game.city.point(game.player.position),true)
	for id in ["R1","R2","R3"]:
		game.grab(id)
		press(KEY_E)
		press(KEY_H)
	if not check(game.page=="evac","Third receipt triggers evacuation"): return
	game.action("check")
	game.action("skip")
	var reports=game.book.record.duplicate()
	if not await reopen("Verified reports"): return
	check(game.book.incident=="evacuation" and game.book.affected==0 and not game.book.incident_due(),"Evacuation remembered exactly once")
	check(game.book.sites[0].access=="Closed" and game.book.sites[0].received==3 and game.book.sites[2].need==5,"Verified site changes persist")
	check(game.book.record==reports,"Dispatch history retained")
	game.finish()

func run():
	var cfg=ConfigFile.new()
	cfg.set_value("exploration","position",previous)
	cfg.set_value("exploration","destination",3)
	cfg.set_value("walks","district",3)
	cfg.set_value("walks","step",1)
	cfg.set_value("walks","found",{3:1})
	cfg.save(journal)
	await title()
	await full_route()
	await unload()
	if not failures:
		await title()
		await evacuation()
		await unload()
	for path in [journal,journal+".shift"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Checkpoint checks ",checks," failures ",failures)
	quit(1 if failures else 0)
