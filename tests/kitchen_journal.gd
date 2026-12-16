extends SceneTree

# Independent of the road test and runnable against an exported PCK.
# Recreate the title scene at each save boundary, including a quit during
# dispatch, before the player sees tomorrow's courtyard.
const LIDS=[KEY_1,KEY_2,KEY_3]
var file="user://kitchen-test-%d.cfg"%OS.get_process_id()
var game
var prior={}
var checks=0
var failures=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error("%s / %s"%[prior.get("choice","setup"),label])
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

func resume_story():
	var ui=game.ui
	if not check(game.page=="title" and not ui.actions.is_empty() and ui.actions[0][0]=="story","Story is the first mode"): return false
	press(KEY_ENTER)
	await settle()
	if not check(game.page=="story_book" and not ui.actions.is_empty() and ui.actions[0][0]=="tickets","The journal is the active story"): return false
	press(KEY_ENTER)
	await settle()
	return check(game.page=="tickets","Resume through Story")

func unload():
	if not is_instance_valid(game): return
	game.queue_free()
	for i in 6:
		await process_frame
		OS.delay_msec(15)

func beta_four(visit_first):
	# One cook was given a lift. On the other morning, Hala received
	# four parcels and the dry stock came back with the truck.
	var outcome="cook" if visit_first else "four"
	return {"format":1,"run":("1" if visit_first else "2").repeat(32),
		"promised":[2,3,3] if visit_first else [1,3,4],"signed":[5,3,0] if visit_first else [1,0,4],
		"held":{"R":0,"D":0 if visit_first else 3},"verified":false,
		"north":"Closed" if visit_first else "Open","meals":visit_first,
		"outcome":outcome,"callback":load("res://campaign_events.gd").NOTES[outcome],
		"recent":["checked",outcome],"choice":"visit" if visit_first else "verify",
		"visited":true,"appointment":"done"}

func seed_file(patch):
	var value=prior.duplicate(true)
	value.merge(patch,true)
	var bytes=var_to_bytes(value)
	var out=FileAccess.open(file+".campaign",FileAccess.WRITE)
	if not check(out!=null,"Create a checksummed fixture"): return
	out.store_buffer(load("res://shift_save.gd").new().digest(bytes))
	out.store_buffer(bytes)
	out.close()

func from_disk():
	var j=load("res://campaign_journal.gd").new()
	j.setup(file)
	return j.record

func invalid_saves():
	for patch in [{"kitchen":true},{"kitchen":"dispatch"},{"kitchen":2},
			{"appointment":"","kitchen":"drive"},{"appointment":"driving","kitchen":"inside"},
			{"visited":false,"appointment":"","kitchen":"choose"},{"appointment":"","kitchen":"pots"},
			{"appointment":"driving","kitchen":"cooks"}]:
		seed_file(patch)
		check(from_disk().is_empty(),"Reject invalid progression "+str(patch))

func intact(state):
	for record in [game.journal.record,from_disk()]:
		if record.get("kitchen","")!=state: return false
		for field in prior:
			if record.get(field)!=prior[field]: return false
	return true

func at(stage,state):
	return check(game.page=="tickets" and game.journal.stage==stage and intact(state),
		"Expected %s with kitchen '%s', saw %s and %s"%[stage,state,game.journal.stage,game.journal.record.get("kitchen","")])

func title():
	await unload()
	game=load("res://mission.tscn").instantiate()
	game.journal_path=file
	root.add_child(game)
	current_scene=game
	await settle()

func restart(stage,state):
	await title()
	if not await resume_story(): return false
	return at(stage,state)

func escape(state):
	press(KEY_ESCAPE)
	await settle()
	check(game.page=="title" and not game.city and intact(state),"Escape restores the title without advancing "+state)

func fail_save(key):
	# A regular file cannot hold a subdirectory, even with full permissions.
	var j=game.journal
	var stage=j.stage
	var before=j.record.duplicate(true)
	var path=j.path
	var digest=FileAccess.get_sha256(path)
	j.path=file+"/unwritable"
	press(key)
	j.path=path
	await settle()
	check(j.stage==stage and j.record==before and FileAccess.get_sha256(path)==digest,
		"Failed writes leave "+stage+" ready to retry")

func depart():
	if not check(not game.ui.actions.is_empty() and game.ui.actions[0][0]=="ticket_kitchen",
			"The kitchen is first on the completed appointment receipt"): return
	await fail_save(KEY_ENTER)
	press(KEY_ENTER)
	await settle()
	if not at("kitchen_drive","drive"): return
	check(game.city.mounted,"Start the kitchen drive in the cab")
	press(KEY_E)
	check(game.journal.stage=="kitchen_drive" and intact("drive"),"Cannot enter the kitchen at departure")
	await escape("drive")

func enter_room(replay=""):
	var state="drive" if replay=="" else replay
	if not check(game.city.mounted,"Resume in the truck"): return
	press(KEY_TAB)
	await settle()
	if not at("kitchen_drive",state): return
	check(not game.city.mounted,"The driver gets out on the sidewalk")
	if not replay: await fail_save(KEY_E)
	press(KEY_E)
	await settle()
	at("kitchen_room","inside" if replay=="" else replay)

func find_lid(state):
	press(KEY_TAB)
	await settle()
	if not at("kitchen_room",state): return -1
	press(KEY_E)
	await settle()
	if not at("lids",state): return -1
	var lid=game.journal.trip.kitchen.lid
	if not check(lid in [0,1,2],"The counter has a matching lid"): return -1
	press(LIDS[(lid+1)%3])
	await settle()
	if not at("lids",state): return -1
	check(game.journal.trip.kitchen.lid==lid,"Wrong answer keeps the original clue")
	return lid

func solve():
	var kitchen=game.journal.trip.kitchen
	check(kitchen.stock==prior.signed[1] and kitchen.meals==prior.meals,
		"The room uses signed kitchen stock and remembers who cooked")
	var lid=await find_lid("inside")
	if lid<0: return
	if prior.meals:
		await escape("inside")
		if not await restart("kitchen_room","inside"): return
		var reopened=await find_lid("inside")
		if not check(reopened==lid,"Reopening the counter preserves the clue"): return
	var key=LIDS[lid] if prior.meals else KEY_H
	await fail_save(key)
	press(key)
	await settle()
	at("van_choice","choose")

func dispatch(outcome):
	var key=KEY_1 if outcome=="pots" else KEY_2
	await fail_save(key)
	press(key)
	if not at("dispatch",outcome): return
	press(KEY_2 if key==KEY_1 else KEY_1)
	check(intact(outcome),"A second key cannot send the van twice")

func replay(outcome):
	check(game.journal.trip.kitchen.final_choice==outcome,"The courtyard reflects the saved trip")
	var before=FileAccess.get_sha256(file+".campaign")
	# The live flow advances to the drive. Exercise legacy replay via the
	# cleanup helper so old receipts still keep the original van decision.
	game.journal.trip.kitchen._finish(game)
	await settle()
	if not at("receipt",outcome): return
	game.action("ticket_kitchen")
	await settle()
	if not at("kitchen_drive",outcome): return
	await enter_room(outcome)
	if failures: return
	var lid=await find_lid(outcome)
	if lid<0: return
	press(KEY_H if prior.meals else LIDS[lid])
	if not at("dispatch",outcome): return
	press(KEY_ENTER)
	await settle()
	if not at("courtyard",outcome): return
	await fail_save(KEY_ENTER)
	check(FileAccess.get_sha256(file+".campaign")==before,"Replaying keeps the original saved branch")
	var city=game.city
	var trip=game.journal.trip
	press(KEY_ENTER)
	await settle()
	if not at("ride_drive",outcome): return
	check(game.city==city and game.journal.trip==trip and trip.ride.pickup==(outcome=="pots"),
		"Enter leaves the courtyard for the saved Day 4 job without reloading")
	check(from_disk().ride=="drive","Enter saves the next job")
	await escape(outcome)

func kitchen(outcome):
	seed_file({})
	if not await restart("receipt",""): return
	await depart()
	if failures or not await restart("kitchen_drive","drive"): return
	await enter_room()
	if failures: return
	if not prior.meals: await escape("inside")
	if not await restart("kitchen_room","inside"): return
	await solve()
	if failures: return
	if prior.meals: await escape("choose")
	if not await restart("van_choice","choose"): return
	await dispatch(outcome)
	if failures: return
	if not prior.meals: await escape(outcome)
	if not await restart("courtyard",outcome): return
	await replay(outcome)
	if failures: return
	# Both choices are possible on both mornings. Exercise the other
	# branch directly from the last checkpoint before the van leaves.
	var other="cooks" if outcome=="pots" else "pots"
	seed_file({"kitchen":"choose"})
	if not await restart("van_choice","choose"): return
	await dispatch(other)
	if failures: return
	press(KEY_ENTER)
	await settle()
	if at("courtyard",other): await escape(other)

func practice():
	# The old kitchen fixture must keep an unfinished story intact.
	seed_file({"appointment":"driving"})
	await title()
	var before=game.journal.record.duplicate(true)
	var digest=FileAccess.get_sha256(file+".campaign")
	game.journal.sample_kitchen(game)
	await settle()
	if not check(game.journal.practice and game.journal.stage=="kitchen_drive","Take a practice drive"): return
	for key in [KEY_TAB,KEY_E,KEY_TAB,KEY_E,KEY_H,KEY_2,KEY_ENTER]:
		press(key)
		await settle()
	check(game.journal.stage=="courtyard","Practice reaches the second day")
	press(KEY_ENTER)
	await settle()
	check(game.page=="title" and not game.journal.practice and game.journal.record==before
		and FileAccess.get_sha256(file+".campaign")==digest,"Practice restores the unfinished story")

func run():
	var cfg=ConfigFile.new()
	cfg.set_value("exploration","position",Vector2(345,633))
	cfg.set_value("walks","found",{4:3})
	check(cfg.save(file)==OK,"Set up exploration data")
	var digest=FileAccess.get_sha256(file)
	prior=beta_four(true)
	invalid_saves()
	if not failures:
		await practice()
		await unload()
	for visit_first in [true,false]:
		if failures: break
		prior=beta_four(visit_first)
		await kitchen("pots" if visit_first else "cooks")
		await unload()
		check(FileAccess.get_sha256(file)==digest,"The exploration journal remains byte-for-byte unchanged")
	for suffix in ["",".campaign",".campaign.tmp"]:
		if FileAccess.file_exists(file+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(file+suffix))
	print("Kitchen journal checks ",checks," failures ",failures)
	quit(1 if failures else 0)
