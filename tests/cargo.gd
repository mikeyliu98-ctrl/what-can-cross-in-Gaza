extends SceneTree
var game
var failures = 0

func _initialize():
	call_deferred("run")

func check(ok,label):
	if not ok:
		failures+=1
		push_error(label)
	else:
		print("PASS ",label)

func key(k,down):
	var e=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func frames(n):
	for i in n:
		await physics_frame

func run():
	game=load("res://mission.tscn").instantiate()
	game.journal_path="user://cargo-test-%d.cfg"%OS.get_process_id()
	root.add_child(game)
	game.action("start")
	game.action("play")
	await frames(24)
	game.dolly=true
	game.grab("D1")
	game.grab("D2")
	check(game.carried==["D1"],"dolly rejects 48 kg")
	game.grab("R1")
	check(game.carried.size()==2,"dolly takes 40 kg")
	await frames(5)
	game.drop()
	game.drop()
	await frames(35)
	check(abs(game.bodies.D1.position.y-game.bodies.R1.position.y)>0.58,"stack rests on lower crate")
	key(KEY_Z,true)
	key(KEY_Z,false)
	check(game.book.ids("yard").size()==12,"recovery preserves stock")
	game.grab("D1")
	game.interact()
	await frames(20)
	game.drive_toggle()
	key(KEY_W,true)
	await frames(90)
	key(KEY_W,false)
	var light=game.speed
	var before=game.truck.to_local(game.bodies.D1.position).z
	key(KEY_SPACE,true)
	await frames(36)
	key(KEY_SPACE,false)
	var after=game.truck.to_local(game.bodies.D1.position).z
	print("Loose crate longitudinal offset: ",before," -> ",after)
	check(after<before-0.1 and game.book.ids("truck").size()==1,"loose load shifts under braking")
	game.drive_toggle()
	for id in ["R1","R2","R3","D2","D3","D4","D5"]:
		game.grab(id)
		game.interact()
	check(game.book.ids("truck").size()==8 and not game.book.load_crate("R4"),"eight positions only")
	game.toggle_straps()
	game.drive_toggle()
	key(KEY_W,true)
	await frames(90)
	check(game.speed<light and game.speed>0,"heavier truck accelerates more slowly")
	key(KEY_W,false)
	key(KEY_SPACE,true)
	await frames(60)
	key(KEY_SPACE,false)
	var good=true
	for id in game.book.ids("truck"):
		if game.bodies[id].position.distance_to(game.slot(id))>0.02:
			good=false
	check(good,"straps hold all positions")
	for audio in [game.engine,game.audio,game.speech,game.city.wind,game.city.foot]:
		audio.stop()
	game.queue_free()
	# Let the dummy mixer and scene tree retire their last references.
	for i in 6:
		await process_frame
		OS.delay_msec(15)
	print("Failures: ",failures)
	quit(failures)
