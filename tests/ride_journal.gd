extends SceneTree

# The road test steers the truck. Here we use the keyboard assistance path
# and recreate the game at every new save boundary, even partway through
# the conversation. The same script can run against an exported game pack.
var file="user://ride-journal-%d.cfg"%OS.get_process_id()
var game
var prior={}
var mute=false
var lines={}
var stops={}
var checks=0
var failures=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error("%s / %s"%[prior.get("kitchen","setup"),label])
	return ok

func press(code):
	for down in [true,false]:
		var event=InputEventKey.new()
		event.physical_keycode=code
		event.pressed=down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func click(point):
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	event.position=point
	game._input(event)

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
	for n in 6:
		await process_frame
		OS.delay_msec(15)

func title():
	await unload()
	game=load("res://mission.tscn").instantiate()
	game.journal_path=file
	root.add_child(game)
	current_scene=game
	await settle()
	for option in ["Sudden sounds","Sound captions","Camera shake","Arabic voices"]:
		game.options[option]=not mute

func beta_five(choice,kitchen):
	var first=choice=="visit"
	var outcome="cook" if first else "four"
	return {"format":1,"run":("1" if first else "2").repeat(32),
		"promised":[2,3,3] if first else [1,3,4],"signed":[5,3,0] if first else [1,0,4],
		"held":{"R":0,"D":0 if first else 3},"verified":false,
		"north":"Closed" if first else "Open","meals":first,
		"outcome":outcome,"callback":load("res://campaign_events.gd").NOTES[outcome],
		"recent":["checked",outcome],"choice":choice,"visited":true,
		"appointment":"done","kitchen":kitchen}

func seed_file(record):
	var bytes=var_to_bytes(record)
	var out=FileAccess.open(file+".campaign",FileAccess.WRITE)
	if not check(out!=null,"Create checksummed fixture"): return
	out.store_buffer(load("res://shift_save.gd").new().digest(bytes))
	out.store_buffer(bytes)
	out.close()

func from_disk():
	var j=load("res://campaign_journal.gd").new()
	j.setup(file)
	return j.record

func invalid_saves():
	for patch in [{"ride":true},{"ride":3},{"ride":"finish"},{"ride":"return","kitchen":"cooks"},
			{"ride":"drive","kitchen":"choose"},{"ride":"exchange","kitchen":"inside"},
			{"ride":"done","kitchen":""},{"ride":"return","appointment":"driving"}]:
		var bad=beta_five("verify","pots")
		bad.merge(patch,true)
		seed_file(bad)
		check(from_disk().is_empty(),"Reject impossible progression "+str(patch))
	var old=beta_five("visit","cooks")
	old.erase("kitchen")
	old.ride="drive"
	seed_file(old)
	check(from_disk().is_empty(),"Reject a departure without a van decision")

func intact(state):
	var expected=prior.duplicate(true)
	if state!="": expected.ride=state
	return game.journal.record==expected and from_disk()==expected

func at(stage,state):
	var j=game.journal
	return check(game.page=="tickets" and j.stage==stage and intact(state),
		"Expected %s with ride '%s', saw %s and %s"%[stage,state,j.stage,j.record.get("ride","")])

func restart(stage,state):
	await title()
	if not await resume_story(): return false
	return at(stage,state)

func escape(state):
	press(KEY_ESCAPE)
	await settle()
	check(game.page=="title" and not game.city and intact(state),"Exit without advancing "+state)

func fail_save(key):
	# A regular file cannot also contain a directory. Trigger a real I/O
	# failure without changing the existing save file or its permissions.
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
		"A failed write leaves "+stage+" ready to retry")

func speech():
	var reply=game.journal.trip.ride.reply
	var stem="pickup" if game.journal.record.kitchen=="pots" else "batch"
	check(reply.line.get("ar")==lines[stem].ar and reply.line.get("en")==lines[stem].en,
		"Use both captions for the correct encounter")
	press(KEY_R)
	check(not reply.voice if mute else is_instance_valid(reply.voice) and reply.voice.playing,
		"Replay respects the voice setting")

func payload(kind):
	# A resumed trip must never leave the old load on the same flatbed.
	var script=load("res://ride_load.gd")
	var loads=game.city.truck.get_children().filter(func(node): return node.get_script()==script)
	if kind=="":
		check(loads.is_empty(),"Return the borrowed truck without any cargo")
		return
	if not check(loads.size()==1 and loads[0].kind==kind,"A single matching load for "+kind): return
	var load_node=loads[0]
	if kind=="return":
		check(is_instance_valid(load_node.passenger) and is_instance_valid(load_node.bag),
			"The cook and work bag return together")
		check(not load_node.passenger.collision_layer and not load_node.passenger.collision_mask,
			"The passenger cannot collide with the moving truck")
	else: check(not load_node.passenger,"Only the return ride carries the cook")

func assisted_leg(returning):
	var stage="ride_return" if returning else "ride_drive"
	var state="return" if returning else "drive"
	var t=game.journal.trip
	var road=t.cue.path
	payload("return" if returning else ("pickup" if prior.kitchen=="pots" else "batch"))
	var c=game.city
	check(c.mounted and c.point(c.truck.position).distance_to(road[0])<.1,"Leave in the truck")
	var end=stops[prior.kitchen] if returning else load("res://kitchen_roads.gd").PARK
	check(road[0]==end and road[-1]!=end,"Use the saved departure point")
	if not returning: stops[prior.kitchen]=road[-1]
	else: check(road[-1]==load("res://kitchen_roads.gd").PARK,"Bring the cook to the kitchen")
	var expected=t.performance.PICKUP if prior.kitchen=="pots" else t.performance.BATCH
	if returning: expected=t.performance.RETURN
	check(t.performance.active and t.performance.route==expected,"Measure "+expected)
	var visible=t.performance.visible
	press(KEY_I)
	check(t.performance.visible!=visible,"Toggle the performance report")
	press(KEY_E)
	if not at(stage,state): return
	press(KEY_TAB)
	await settle()
	check(c.mounted and c.point(c.truck.position).distance_to(road[-1])<.1,
		"Assistance ends at the correct bay before credit")
	if not at(stage,state): return
	press(KEY_R)
	await settle()
	check(c.point(c.truck.position).distance_to(road[0])<.1,"Restart only the current leg")
	press(KEY_TAB)
	await settle()
	await fail_save(KEY_E)
	press(KEY_E)
	await settle()
	if returning: at("ride_home","done")
	elif at("ride_exchange","exchange"): speech()

func ending():
	var ride=game.journal.trip.ride
	check(game.city.camera.current and not root.disable_3d,"Leave the completed job visible")
	if prior.kitchen=="pots":
		payload("")
		check(ride.yard.is_visible_in_tree() and ride.room.is_visible_in_tree(),
			"The cook returns to the kitchen")
	else:
		payload("empty")
		check(ride.stop.is_visible_in_tree() and ride.actors.is_visible_in_tree(),
			"The breakfast host remains at the table")

func replay():
	var digest=FileAccess.get_sha256(file+".campaign")
	# Explicitly exercise the old receipt handler, now absent from the UI.
	game.journal.trip.ride._finish_job(game)
	await settle()
	if not at("receipt","done"): return
	if game.city: payload("")
	game.action("ticket_ride")
	await settle()
	if not at("ride_drive","done"): return
	press(KEY_TAB)
	press(KEY_E)
	await settle()
	if not at("ride_exchange","done"): return
	speech()
	if mute:
		var pose=game.city.camera.transform
		for i in 12: await process_frame
		check(game.city.camera.transform.is_equal_approx(pose),"Reduced motion holds the exchange camera still")
	press(KEY_ENTER)
	await settle()
	if prior.kitchen=="pots":
		if not at("ride_return","done"): return
		press(KEY_TAB)
		press(KEY_E)
		await settle()
	if not at("ride_home","done"): return
	check(FileAccess.get_sha256(file+".campaign")==digest,"Replay retains the exact completed save")
	var city=game.city
	var trip=game.journal.trip
	await fail_save(KEY_ENTER)
	press(KEY_ENTER)
	await settle()
	if not check(game.journal.stage=="bread_choose" and game.city==city and game.journal.trip==trip,
			"Enter carries the original truck from Day 4 into the bread episode"): return
	payload("")
	var saved=from_disk()
	check(saved.bread=="choose" and saved.kitchen==prior.kitchen and saved.ride=="done",
		"Starting the next delivery keeps the earlier jobs")
	press(KEY_ESCAPE)
	await settle()
	check(game.page=="title" and not game.city and from_disk()==saved,"Exit preserves the bakery checkpoint")

func chapter():
	seed_file(prior)
	if not await restart("courtyard",""): return
	await fail_save(KEY_J)
	press(KEY_J)
	await settle()
	if not at("ride_drive","drive"): return
	await escape("drive")
	if not await restart("ride_drive","drive"): return
	await assisted_leg(false)
	if failures or not await restart("ride_exchange","exchange"): return
	speech()
	await fail_save(KEY_ENTER)
	press(KEY_ENTER)
	await settle()
	if prior.kitchen=="pots":
		if not at("ride_return","return"): return
		await escape("return")
		if not await restart("ride_return","return"): return
		await assisted_leg(true)
	if failures or not at("ride_home","done"): return
	ending()
	# Replay each route with the opposite audio and camera settings.
	mute=not mute
	if not await restart("ride_home","done"): return
	ending()
	await replay()

func preview(saved,digest):
	var j=game.journal
	for option in ["cancel","pots","cooks"]:
		var choice="pots" if option=="cancel" else option
		j.sample_kitchen(game,choice)
		await settle()
		if not check(j.practice and j.stage=="courtyard" and j.record.kitchen==choice,
				"Start at the matching courtyard for "+choice): return
		if option!="cancel":
			if not check(FileAccess.get_sha256(file+".campaign")==digest,"Courtyard leaves the saved run intact"): return
			press(KEY_J)
			await settle()
			if not check(j.stage=="ride_drive","Drive from quick practice"): return
			payload("pickup" if choice=="pots" else "batch")
		press(KEY_ESCAPE)
		await settle()
		check(game.page=="title" and not game.city and not j.practice and j.record==saved
			and FileAccess.get_sha256(file+".campaign")==digest,"Cancel practice without changing the saved run")

func practice():
	# Preserve a real run in progress while testing both branches in practice.
	var saved=beta_five("visit","")
	saved.erase("kitchen")
	saved.appointment="driving"
	seed_file(saved)
	var digest=FileAccess.get_sha256(file+".campaign")
	await title()
	await preview(saved,digest)
	if failures: return
	for choice in [KEY_1,KEY_2]:
		game.journal.sample_kitchen(game)
		await settle()
		for key in [KEY_TAB,KEY_E,KEY_TAB,KEY_E,KEY_H,choice,KEY_ENTER]:
			press(key)
			await settle()
		var j=game.journal
		if not check(j.practice and j.stage=="courtyard","Visit the courtyard in practice"): return
		click(Vector2(50,300))
		if not check(j.stage=="courtyard","A stray click cannot commit or exit"): return
		if choice==KEY_1: click(j.trip.kitchen.DRIVE_BUTTON.get_center())
		else: press(KEY_J)
		await settle()
		if not check(j.stage=="ride_drive","Depart by button or key"): return
		press(KEY_TAB)
		press(KEY_E)
		await settle()
		if not check(j.practice and j.stage=="ride_exchange","Practice reaches the encounter"): return
		speech()
		click(Vector2(50,300))
		if not check(j.stage=="ride_exchange","Ignore stray clicks during dialogue"): return
		click(j.trip.ride.CONTINUE.get_center())
		await settle()
		if choice==KEY_1:
			if not check(j.stage=="ride_return","Practice brings the cook back"): return
			press(KEY_TAB)
			press(KEY_E)
			await settle()
		if not check(j.stage=="ride_home","Practice reaches the end of day four"): return
		click(j.trip.ride.CONTINUE.get_center())
		await settle()
		check(game.page=="title" and not game.city and not j.practice and j.record==saved
			and FileAccess.get_sha256(file+".campaign")==digest,"Practice restores the previous story")

func run():
	var cfg=ConfigFile.new()
	cfg.set_value("exploration","position",Vector2(345,633))
	cfg.set_value("walks","found",{4:3})
	check(cfg.save(file)==OK,"Set up exploration data")
	var digest=FileAccess.get_sha256(file)
	lines=JSON.parse_string(FileAccess.get_file_as_string("res://data/ride_audio.json"))
	for stem in ["pickup","batch"]:
		var clip=load("res://voices/ride/"+stem+".ogg")
		check(clip is AudioStreamOggVorbis and not clip.loop and lines[stem].ar and lines[stem].en
			and absf(clip.get_length()*25.-lines[stem].levels.length())<1.1,"Sound and mouth data for "+stem)
	invalid_saves()
	if not failures: await practice()
	await unload()
	for choice in ["visit","verify"]:
		if failures: break
		mute=choice=="visit"
		prior=beta_five(choice,"pots" if mute else "cooks")
		await chapter()
		await unload()
		check(FileAccess.get_sha256(file)==digest,"Exploration data remains untouched")
	if not failures: check(stops.size()==2 and stops.pots!=stops.cooks,"The two van decisions lead to different destinations")
	for suffix in ["",".campaign",".campaign.tmp"]:
		if FileAccess.file_exists(file+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(file+suffix))
	print("Ride journal checks ",checks," failures ",failures)
	quit(1 if failures else 0)
