extends SceneTree

# Exercise the two entry points with real keys. Each test owns its save files.
var base="user://story-flow-%d-"%OS.get_process_id()
var path=""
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

func press(k):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.pressed=down
		e.physical_keycode=k
		root.push_input(e,true)

func settle():
	for i in 3: await process_frame

func launch(name,city=false):
	path=base+name+".cfg"
	game=load("res://city.tscn" if city else "res://mission.tscn").instantiate()
	game.journal_path=path
	root.add_child(game)
	current_scene=game
	await settle()
	if not city:
		check(keys()==["story","explore","profile","settings"],"Two modes and two shared preferences")
		check(game.ui.focus==0,"Default to Story")

func keys():
	return game.ui.actions.map(func(item):return item[0])

func leave():
	game.queue_free()
	for i in 6:
		await process_frame
		OS.delay_msec(10)

func erase():
	for suffix in ["",".campaign",".shift",".depot.shift",".story.shift"]:
		var file=path+suffix
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))

func note(id):
	return {"format":1,"run":id,"signed":[5,3,0],"promised":[2,3,3],"north":"Closed",
		"meals":true,"verified":false,"held":{"R":0,"D":0},"choice":"verify","outcome":"runner",
		"callback":game.journal.Events.NOTES.runner,"recent":["runner"],"visited":true,"appointment":"done"}

func first_load():
	await settle()
	if not check(game.page=="plan" and game.campaign.active,"Begin at one manifest"): return
	press(KEY_ENTER)
	check(game.page=="loading_film","Load whole truck from manifest")
	press(KEY_SPACE)
	await settle()
	check(game.checkpoint.owned() and game.checkpoint.saved.chapter,"First automatic story checkpoint")

func local_work():
	await launch("two")
	press(KEY_ENTER)
	await first_load()
	var truck=FileAccess.get_sha256(path+".shift")
	await leave()
	await launch("two",true)
	press(KEY_D)
	await settle()
	var depot=game.shift_game
	if not check(depot and depot.page=="brief" and not depot.checkpoint.saved,"Depot only offers local jobs"): return
	press(KEY_ENTER)
	await settle()
	check(not depot.chapter and depot.page=="board","Local board opens")
	press(KEY_S)
	check(depot.page=="saved_shift" and depot.checkpoint.path==path+".depot.shift","Separate delivery slot")
	var id=depot.checkpoint.run_id
	await leave()
	await launch("two",true)
	press(KEY_D)
	await settle()
	press(KEY_ENTER)
	await settle()
	depot=game.shift_game
	check(depot.checkpoint.run_id==id and not depot.chapter,"Resume the same delivery")
	depot.finish()
	depot.action("roam")
	await settle()
	check(not game.shift_game and game.mode=="","Return to Explore after delivery")
	check(not FileAccess.file_exists(path+".depot.shift") and truck==FileAccess.get_sha256(path+".shift"),"Local job did not replace Story")
	await leave()
	await launch("two",true)
	press(KEY_D)
	await settle()
	check(game.shift_game.shift==1,"Depot rotates jobs between visits")
	game.shift_game.action("cancel_shift")
	await leave()
	await launch("two")
	press(KEY_ENTER)
	await settle()
	check(keys()==["continue_shift","chapter","return_to_start"],"Only the campaign is resumable under Story")
	press(KEY_ENTER)
	await settle()
	check(game.campaign.active and game.checkpoint.owned(),"Return to saved story truck")
	await leave()
	erase()

func legacy():
	await launch("legacy")
	game.action("start")
	game.action("save_shift")
	var old=FileAccess.get_sha256(path+".shift")
	await leave()
	await launch("legacy")
	press(KEY_ENTER)
	await first_load()
	check(game.checkpoint.path==path+".story.shift" and old==FileAccess.get_sha256(path+".shift"),"Preserve pre-update local job when starting story")
	var id=game.checkpoint.run_id
	await leave()
	await launch("legacy",true)
	press(KEY_D)
	await settle()
	press(KEY_ENTER)
	await settle()
	check(game.shift_game.checkpoint.owned() and game.shift_game.checkpoint.path==path+".shift","Open legacy delivery from depot")
	game.shift_game.finish()
	game.shift_game.action("roam")
	await leave()
	await launch("legacy")
	check(game.checkpoint.saved.get("id")==id,"Story still discoverable after old job finishes")
	check(game.journal._write(note(id)),"Simulate interrupted cleanup of truck after receipt")
	press(KEY_ENTER)
	await settle()
	check(keys()==["tickets","chapter","return_to_start"],"Prefer the notebook when both saves have the same ID")
	press(KEY_ENTER)
	await settle()
	check(game.page=="tickets" and game.journal.stage=="receipt","Continue at the last confirmed handoff")
	await leave()
	erase()

func conflict():
	await launch("conflict")
	game.action("classic_chapter")
	check(game.checkpoint.write(game),"Original short-route checkpoint")
	var id=game.checkpoint.run_id
	var other="7".repeat(32)
	check(game.journal._write(note(other)),"Earlier notebook")
	var hash1=FileAccess.get_sha256(path+".shift")
	var hash2=FileAccess.get_sha256(path+".campaign")
	await leave()
	await launch("conflict")
	press(KEY_ENTER)
	await settle()
	check(keys()==["continue_shift","tickets","chapter","return_to_start"],"Keep both unmatched pre-update saves reachable")
	press(KEY_ENTER)
	await settle()
	check(game.page=="continue_old" and keys()[0]=="story_cancel","Warn before merging an older morning")
	press(KEY_ESCAPE)
	await settle()
	press(KEY_DOWN)
	press(KEY_DOWN)
	press(KEY_ENTER)
	await settle()
	check(game.page=="replace_story" and keys()[0]=="story_cancel","Default to keeping the existing story")
	press(KEY_ENTER)
	await settle()
	check(game.page=="story_book" and hash1==FileAccess.get_sha256(path+".shift") and hash2==FileAccess.get_sha256(path+".campaign"),"Cancel leaves both files intact")
	press(KEY_ENTER)
	await settle()
	press(KEY_DOWN)
	press(KEY_ENTER)
	await settle()
	check(game.chapter and not game.campaign.active and game.checkpoint.run_id==id,"Resume original short-route truck")
	game.book.entry="Cleared"
	game.finish()
	check(game.journal_saved and game.journal.record.run==id and not FileAccess.file_exists(path+".shift"),"Original receipts join the campaign")
	await leave()
	await launch("conflict")
	press(KEY_ENTER)
	await settle()
	press(KEY_DOWN)
	press(KEY_ENTER)
	await settle()
	press(KEY_DOWN)
	press(KEY_ENTER)
	await first_load()
	check(game.checkpoint.saved.get("replaces")==id,"Record the explicit choice to start over")
	await leave()
	await launch("conflict")
	press(KEY_ENTER)
	await settle()
	check(keys()==["continue_shift","chapter","return_to_start"],"One Continue after a confirmed restart")
	press(KEY_ENTER)
	await settle()
	check(game.campaign.active and game.checkpoint.owned(),"No repeated overwrite prompt")
	await leave()
	erase()

func final_page():
	await launch("end")
	var data=note("a".repeat(32))
	data.merge({"kitchen":"cooks","ride":"done","bread":"bus_done","called":true,"finished":true})
	check(game.journal._write(data),"Seed the completed story")
	var file=path+".campaign"
	var digest=FileAccess.get_sha256(file)
	press(KEY_ENTER)
	await settle()
	press(KEY_ENTER)
	await settle()
	check(game.journal.stage=="finale" and not game.city and not game.journal.trip,"Reopen the final page without starting a drive")
	check(keys()==["ticket_explore","ticket_menu","ticket_sources"],"Only Explore, menu and field notes after the ending")
	press(KEY_UP)
	press(KEY_ENTER)
	await settle()
	check(game.page=="sources","Read field notes")
	press(KEY_ESCAPE)
	await settle()
	check(game.page=="tickets" and game.journal.stage=="finale","Field notes return to the last page")
	press(KEY_ESCAPE)
	await settle()
	check(game.page=="title" and FileAccess.get_sha256(file)==digest,"Exit the last page without erasing the ending")
	await leave()
	var bad=FileAccess.open(file,FileAccess.WRITE)
	bad.store_string("invalid")
	bad.close()
	digest=FileAccess.get_sha256(file)
	await launch("end")
	press(KEY_ENTER)
	await settle()
	check(keys()==["return_to_start","chapter"],"Damaged notebook does not trigger a new game")
	press(KEY_ENTER)
	await settle()
	check(game.page=="title" and FileAccess.get_sha256(file)==digest,"Preserve damaged notebook by default")
	await leave()
	erase()

func run():
	await local_work()
	await legacy()
	await conflict()
	await final_page()
	print("Story flow checks ",checks," failures ",failures)
	quit(1 if failures else 0)
