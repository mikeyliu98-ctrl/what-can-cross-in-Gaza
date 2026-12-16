extends SceneTree

# Starting from an actual beta 3 file layout exercises the upgrade path even
# when the script is run outside the exported PCK. No other test is required.
var file="user://appointments-%d.cfg"%OS.get_process_id()
var game
var first={}
var checks=0
var failures=0
var red=false
var departure:Vector3

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error("%s / %s"%[first.choice,label])
	return ok

func press(code):
	for down in [true,false]:
		var event=InputEventKey.new()
		event.physical_keycode=code
		event.pressed=down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func settle():
	await process_frame
	await process_frame

func launch():
	game=load("res://mission.tscn").instantiate()
	game.journal_path=file
	root.add_child(game)
	current_scene=game
	await settle()
	press(KEY_ENTER)
	await settle()
	if not check(game.page=="story_book" and not game.ui.actions.is_empty() and game.ui.actions[0][0]=="tickets","Story offers the saved appointment first"): return
	press(KEY_ENTER)
	await settle()

func unload():
	game.queue_free()
	for n in 6:
		await process_frame
		OS.delay_msec(15)

func beta_three():
	var outcome="checked" if red else "runner"
	var notes=load("res://campaign_events.gd").NOTES
	return {"format":1,"run":("2" if red else "1").repeat(32),
		"promised":[2,3,3],"signed":[5,2 if red else 3,0],"held":{"R":0,"D":1 if red else 0},
		"verified":red,"north":"Closed","meals":true,"outcome":outcome,"callback":notes[outcome],
		"recent":["copy",outcome],"choice":"verify" if red else "visit","visited":true}

func seed_file(record):
	var bytes=var_to_bytes(record)
	var out=FileAccess.open(file+".campaign",FileAccess.WRITE)
	if not check(out!=null,"Write the test fixture"): return
	out.store_buffer(load("res://shift_save.gd").new().digest(bytes))
	out.store_buffer(bytes)
	out.close()

func from_disk():
	var j=load("res://campaign_journal.gd").new()
	j.setup(file)
	return j.record

func invalid_saves():
	for patch in [{"appointment":"lost"},{"appointment":true},
			{"visited":false,"appointment":"driving"},{"visited":false,"appointment":"done"},
			{"choice":"","visited":false,"appointment":"done"}]:
		var bad=first.duplicate(true)
		bad.merge(patch,true)
		seed_file(bad)
		check(from_disk().is_empty(),"Reject an impossible appointment "+str(patch))

func matches(record,state):
	if record.get("appointment","")!=state: return false
	for field in first:
		if record.get(field)!=first[field]: return false
	return true

func saved(state):
	return matches(game.journal.record,state) and matches(from_disk(),state)

func driving(follow_up):
	var j=game.journal
	if game.page!="tickets" or j.stage!="gate" or not j.trip or not game.city: return false
	return j.trip.follow_up==follow_up and j.trip.red==(red if follow_up else not red) and game.city.mounted

func fail_save(key,stage):
	# A regular file cannot also contain a directory. This exercises the
	# real write failure without changing the existing save or permissions.
	var j=game.journal
	var path=j.path
	var before=j.record.duplicate(true)
	var checksum=FileAccess.get_sha256(path)
	j.path=file+"/unwritable"
	press(key)
	j.path=path
	await settle()
	check(j.stage==stage and j.record==before and FileAccess.get_sha256(path)==checksum,
		"A failed write keeps the pending action available in "+stage)

func depart():
	var j=game.journal
	if not check(j.stage=="receipt" and saved(""),"Reopen the original first visit"): return
	if not check(not game.ui.actions.is_empty() and game.ui.actions[0][0]=="ticket_continue" and
			not game.ui.actions.any(func(a): return a[0] in ["ticket_drive","ticket_revisit"]),
			"Continue to the next visit without replay buttons"): return
	game.action("ticket_revisit")
	if not check(j.stage=="receipt" and saved(""),"Cannot replay a visit before it happens"): return
	await fail_save(KEY_ENTER,"receipt")
	press(KEY_ENTER)
	await settle()
	if not check(driving(true) and saved("driving"),"Enter saves the appointment before leaving"): return
	departure=game.city.truck.position
	check(game.city.daylight==(2 if red else 0),"Leave at six in the evening or the next morning")
	press(KEY_E)
	check(driving(true) and saved("driving"),"Cannot confirm the second visit at departure")
	press(KEY_ESCAPE)
	await settle()
	check(game.page=="title" and not game.city and saved("driving"),"Leaving the drive preserves it")

func complete(replay):
	var j=game.journal
	var state="done" if replay else "driving"
	if not check(driving(true) and saved(state),"Open the opposite gate route with its saved progress"): return
	var city=game.city
	check(city.truck.position.distance_to(departure)<1.,"Restore the appointment's starting point")
	check(city.daylight==(2 if red else 0),"Restore the appointment's time of day")
	press(KEY_TAB)
	await settle()
	if not check(j.stage=="gate" and city.mounted==red and saved(state),
			"Reach the parked cab or the front door without receiving credit"): return
	if not red:
		press(KEY_E)
		await settle()
		if not check(j.stage=="bells","The second home has two bells"): return
		press(KEY_1)
		await settle()
		check(j.stage=="bells" and saved(state),"The wrong bell leaves the choice open")
	var key=KEY_E if red else (KEY_H if replay else KEY_2)
	if not replay: await fail_save(key,"gate" if red else "bells")
	press(key)
	if not check(j.stage=="arrival" and saved("done"),"The right visit is saved before the shot ends"): return
	await settle()
	press(KEY_ENTER)
	await settle()
	check(j.stage=="receipt" and saved("done"),"Enter skips the remaining shot")

func finish_drive():
	await complete(false)
	press(KEY_ESCAPE)
	check(game.page=="title" and not game.city,"Escape from the second receipt returns to the title")

func replays():
	var j=game.journal
	if not check(j.stage=="receipt" and saved("done"),"Completed visits reopen at the receipt"): return
	var original=j.record.duplicate(true)
	game.action("ticket_continue")
	if not check(j.stage=="receipt" and saved("done"),"Cannot schedule a finished appointment twice"): return
	if not check(not game.ui.actions.is_empty() and game.ui.actions[0][0]=="ticket_kitchen" and
			not game.ui.actions.any(func(a): return a[0] in ["ticket_drive","ticket_revisit"]),
			"The completed ticket leads to the kitchen"): return
	# Exercise the legacy replay paths directly to prove old receipts stay idempotent.
	game.action("ticket_revisit")
	await settle()
	await complete(true)
	if failures: return
	game.action("ticket_drive")
	await settle()
	if not check(driving(false) and saved("done"),"Replay the original route without undoing the appointment"): return
	press(KEY_TAB)
	await settle()
	check(game.city.truck.position.distance_to(departure)<1.,"The second leg starts where the first one ended")
	press(KEY_E)
	check(j.stage=="arrival","The first visit keeps the original walk-up interaction")
	press(KEY_ESCAPE)
	await settle()
	check(game.page=="title" and j.record==original and from_disk()==original,"Neither replay changes the journal")

func run():
	var cfg=ConfigFile.new()
	cfg.set_value("exploration","position",Vector2(345,633))
	cfg.set_value("walks","found",{4:3})
	first=beta_three()
	check(cfg.save(file)==OK,"Set up exploration data")
	var digest=FileAccess.get_sha256(file)
	invalid_saves()
	for evening in [false,true]:
		red=evening
		first=beta_three()
		seed_file(first)
		for step in [depart,finish_drive,replays]:
			if failures: break
			await launch()
			await step.call()
			await unload()
			check(FileAccess.get_sha256(file)==digest,"Exploration data remains untouched")
	for suffix in ["",".campaign",".campaign.tmp"]:
		if FileAccess.file_exists(file+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(file+suffix))
	print("Appointment checks ",checks," failures ",failures)
	quit(1 if failures else 0)
