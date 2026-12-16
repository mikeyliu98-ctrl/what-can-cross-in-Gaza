extends SceneTree

var game
var failures = 0
var graphical
var opened = []

func _initialize():
	call_deferred("run")

func check(ok, label):
	if not ok:
		failures+=1
		push_error(label)
	else:
		print("PASS ",label)

func snap(label):
	await process_frame
	await process_frame
	if graphical:
		await RenderingServer.frame_post_draw
		var path=OS.get_environment("WCC_CAPTURES")
		if path!="":
			root.get_texture().get_image().save_png(path+"/"+label+".png")

func input(k, down):
	var e=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func press(k):
	input(k,true)
	input(k,false)

func move(k,until):
	input(k,true)
	var timeout=0
	while not until.call() and timeout<850:
		await physics_frame
		timeout+=1
	input(k,false)
	check(timeout<850,"motion "+OS.get_keycode_string(k))

func run():
	graphical=DisplayServer.get_name()!="headless"
	game=load("res://mission.tscn").instantiate()
	game.journal_path="user://route-test-%d.cfg"%OS.get_process_id()
	root.add_child(game)
	game.links=func(url): opened.append(url); return OK
	await snap("title")
	# Use the disrupted local shift fixture. No variant picker on the title.
	game.action("shift")
	game.action("start")
	await snap("dispatch")
	game.action("plan")
	game.action("add0")
	await snap("plan")
	game.action("board")
	await process_frame
	await process_frame
	press(KEY_ESCAPE) # Walk out to handle the crates by hand.
	await snap("yard")
	check(game.page=="","opening to yard")
	for j in 3:
		await move(KEY_A,func(): return game.nearby().begins_with("R"))
		press(KEY_E)
		await move(KEY_D,func(): return game.near_bed())
		press(KEY_E)
		if j==1:
			await move(KEY_W,func(): return game.truck.to_local(game.player.position).z<0.5)
	check(game.book.ids("truck").size()==3,"three positions filled")
	press(KEY_T)
	await snap("load")
	press(KEY_F)
	await move(KEY_W,func(): return game.route.offset(1,game.truck.position).z<.05)
	await snap("crossing")
	press(KEY_F)
	check(game.page=="border","parking at crossing")
	game.action("present")
	game.action("skip")
	check(game.book.ids("storage").size()==3,"storage transfer")
	await snap("storage")
	game.action("transfer")
	game.action("play")
	press(KEY_F)
	await move(KEY_W,func(): return game.route.offset(2,game.truck.position).z<4.)
	await move(KEY_SPACE,func(): return abs(game.speed)<0.1)
	press(KEY_F)
	await snap("arrival")
	check(game.page=="arrival","site access confirmation")
	game.action("play")
	press(KEY_T)
	await snap("shelter")
	press(KEY_E)
	await move(KEY_D,func(): return game.in_zone(0))
	press(KEY_E)
	await snap("handoff")
	press(KEY_H)
	check(game.book.ids("received").size()==1,"signed receipt")
	await snap("incoming")
	for id in game.book.ids("truck"):
		check(PhysicsServer3D.body_get_space(game.bodies[id].get_rid()).is_valid(),"Onboard cargo stays in the physics world during scripted events")
	await create_timer(1.7).timeout
	await snap("strike")
	check(game.page=="impact","interruption before loss")
	var timeout=create_timer(5.)
	while game.page!="loss" and timeout.time_left>0:
		await process_frame
	await snap("loss")
	check(game.page=="loss","loss screen within timeout")
	check(game.book.ids("destroyed").size()==2,"two loads lost")
	game.action("assist")
	await snap("debrief")
	game.action("closing")
	await snap("closing")
	check(opened.is_empty(),"no automatic URL")
	check(game.ui.actions[0][0]=="sources","default action stays inside the game")
	press(KEY_DOWN)
	press(KEY_ENTER)
	check(opened==["https://donate.wfp.org/1243/donation/regular?campaign=5392"],"campaign selected")
	game.action("sources")
	await snap("sources")
	for audio in [game.engine,game.audio,game.speech,game.city.wind,game.city.foot]:
		audio.stop()
	game.queue_free()
	# Let the dummy mixer and scene tree retire their last references.
	for i in 6:
		await process_frame
		OS.delay_msec(15)
	print("Failures: ",failures)
	quit(failures)
