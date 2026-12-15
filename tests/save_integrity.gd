extends SceneTree
var journal="user://ck-extra-%d.cfg"%OS.get_process_id()
var failures=0
var count=0
func _initialize():call_deferred("run")
func check(test,label):
	count+=1
	if not test:
		failures+=1
		push_error(label)
	else:print("PASS "+label)
func press(k):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.pressed=down
		e.physical_keycode=k
		root.push_input(e,true)
func wait():
	for i in 3: await process_frame
func launch():
	var city=load("res://city.tscn").instantiate()
	city.journal_path=journal
	root.add_child(city)
	current_scene=city
	await wait()
	return city
func leave(city):
	city.wind.stop()
	city.queue_free()
	for i in 7:
		await process_frame
		OS.delay_msec(15)
func pause_test(game):
	# A dropped, moving crate must wait for the player while a menu is open.
	game.action("play")
	await wait()
	var crate=game.bodies["D2"]
	crate.position.y+=2.
	crate.sleeping=false
	crate.linear_velocity=Vector3.RIGHT
	await wait()
	press(KEY_M)
	await wait()
	var parked=crate.transform
	for i in 12: await physics_frame
	check(parked.is_equal_approx(crate.transform),"Loose crate waits during dispatch")
	press(KEY_TAB)
	for i in 12: await physics_frame
	check(parked.is_equal_approx(crate.transform),"Loose crate waits on city map")
	press(KEY_ENTER)
	await wait()
	check(crate.position.y<parked.origin.y and crate.linear_velocity.x>.9,"Loose crate resumes physics and momentum")

func run():
	var file=FileAccess.open(journal+".shift",FileAccess.WRITE)
	file.store_buffer("Corrupt shift".to_utf8_buffer())
	file.close()
	var city=await launch()
	press(KEY_D)
	await wait()
	var game=city.shift_game
	check(game.page=="brief" and game.journal_path==journal,"D inherits city journal")
	check(game.checkpoint.unreadable,"Damaged save detected")
	press(KEY_ENTER)
	await wait()
	check(game.page=="board","D + Enter starts after bad save")
	press(KEY_S)
	await wait()
	check(game.page=="replace_shift","Damaged save does not silently disappear")
	press(KEY_DOWN)
	press(KEY_ENTER)
	await wait()
	check(game.page=="saved_shift","Explicitly replace damaged slot")
	var path=journal+".shift"
	var original=FileAccess.get_sha256(path)
	await leave(city)
	city=await launch()
	press(KEY_D)
	await wait()
	game=city.shift_game
	check(not game.checkpoint.unreadable and game.checkpoint.saved,"Newly created slot correctly read in city")
	press(KEY_ENTER)
	await wait()
	check(game.page=="board" and game.checkpoint.owned(),"D + Enter from atlas resumes shift")
	check(original==FileAccess.get_sha256(path),"Reopening does not overwrite file")
	var data=game.checkpoint.saved.duplicate(true)
	data.book.sites[0].line=3
	check(not game.checkpoint.valid(data),"Reject a damaged report before drawing it")
	data=game.checkpoint.saved.duplicate(true)
	data.truck.origin.x=NAN
	check(not game.checkpoint.valid(data),"Reject nonfinite vehicle position")
	data=game.checkpoint.saved.duplicate(true)
	data.held_angles.D1=0.
	check(not game.checkpoint.valid(data),"Reject inconsistent held cargo")
	await pause_test(game)
	game.finish()
	check(not FileAccess.file_exists(path),"Finish clears saved game")
	game.action("roam")
	await wait()
	check(city.mode=="" and city.shift_game==null,"Return to city")
	await leave(city)
	for ending in [".shift",""]:
		if FileAccess.file_exists(journal+ending): DirAccess.remove_absolute(ProjectSettings.globalize_path(journal+ending))
	print("Checks ",count," failures ",failures)
	quit(failures)
