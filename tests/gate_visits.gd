extends SceneTree

# Independent of the physical driving test. Follow each door from the first
# morning's letters through two restarts, using the accessible walk-up.
var file="user://gate-visits-%d.cfg"%OS.get_process_id()
var game
var checks=0
var failures=0
var choice=""
var stops={}
var morning={}

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error("%s / %s"%[choice,label])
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

func unload():
	game.queue_free()
	for n in 6:
		await process_frame
		OS.delay_msec(15)

func first_morning():
	game.action("chapter")
	var event="seat" if choice=="visit" else "slips"
	var outcome="runner" if choice=="visit" else "checked"
	var data=game.events.snapshot()
	data.merge({"quiet":false,"cart":-1,"deck":[event],"visited":[1],"event":event,"outcome":outcome},true)
	if not check(game.events.restore(data),"Prepare the first-day encounter"): return false
	game.campaign.route_to(game,3,2)
	game.book.entry="Cleared"
	game.book.crates.D1.state="received"
	game.book.crates.D2.state="truck"
	game.book.crates.D3.state="truck"
	game.book.sites[1].received=1
	game.book.meals=true
	game.book.sites[2].access="Closed"
	game.finish()
	morning=game.journal.record.duplicate(true)
	return check(game.page=="letters" and game.journal_saved and morning.outcome==outcome
		and morning.signed==[0,1,0] and morning.held.D==2,"Begin with the actual first-day receipts")

func intact(record,visited):
	if record.get("choice")!=choice or record.get("visited",false)!=visited: return false
	for field in ["run","signed","promised","held","north","meals","verified","outcome","callback","recent"]:
		if record.get(field)!=morning[field]: return false
	return true

func write_legacy(record):
	# Original v1 saves ended at the choice, before either door was playable.
	var old=record.duplicate(true)
	old.format=1
	old.erase("visited")
	var bytes=var_to_bytes(old)
	var out=FileAccess.open(file+".campaign",FileAccess.WRITE)
	if not check(out!=null,"Create the v1 save"): return
	out.store_buffer(load("res://shift_save.gd").new().digest(bytes))
	out.store_buffer(bytes)
	out.close()

func in_cab():
	return game.page=="tickets" and game.journal.stage=="gate" and game.city and game.city.mounted

func failed_write(code):
	# The exploration path is a regular file. Opening a child below it must
	# fail even if the test account can bypass directory permissions.
	var j=game.journal
	var path=j.path
	var saved=FileAccess.get_sha256(path)
	var before=j.record.duplicate(true)
	j.path=file+"/unwritable"
	press(code)
	j.path=path
	await settle()
	check(j.record==before and FileAccess.get_sha256(path)==saved,
		"A failed write leaves both the in-memory and saved journal intact")

func choose_gate():
	if not first_morning(): return
	var j=game.journal
	var city=game.city
	var truck=city.truck.transform
	game.action("tickets")
	await settle()
	if not check(j.stage=="drive" and city.mounted,"Start at the wheel"): return
	press(KEY_TAB)
	press(KEY_H)
	await settle()
	if not check(j.stage=="align" and j.offset==0,"Ask for help matching the tickets"): return
	press(KEY_ENTER)
	await settle()
	if not check(j.stage=="choose","See both addresses"): return
	await failed_write(KEY_ENTER)
	if not check(j.stage=="choose" and not j.record.choice,"Retry a choice that could not be saved"): return
	if choice=="verify": press(KEY_DOWN)
	press(KEY_ENTER)
	await settle()
	if not check(in_cab() and intact(j.record,false),"The choice starts the correct pending visit"): return
	press(KEY_E)
	check(in_cab() and intact(j.record,false),"Cannot complete the visit from the truck")
	press(KEY_F)
	await settle()
	if not check(not city.mounted,"Step down at the start of the route"): return
	press(KEY_E)
	check(j.stage=="gate" and intact(j.record,false),"Cannot knock on foot from a different street")
	press(KEY_ESCAPE)
	await settle()
	check(game.page=="letters" and game.city==city and city.truck.transform.is_equal_approx(truck),
		"Escape restores the first-day city and truck")
	check(j.persist(game) and intact(j.record,false),"Closing the same day again retains the pending choice")
	if choice=="verify": write_legacy(j.record)

func visit_gate():
	var j=game.journal
	if not check(intact(j.record,false),"Pending choice survives a cold start"): return
	game.action("tickets")
	await settle()
	if not check(in_cab(),"Resume at the wheel without redoing the sketch"): return
	var start=game.city.truck.position
	press(KEY_TAB)
	await settle()
	if not check(j.stage=="gate" and not game.city.mounted and intact(j.record,false),
			"Walk-up assistance leaves the knock to the player"): return
	stops[choice]=game.city.player.position
	press(KEY_R)
	await settle()
	if not check(in_cab() and game.city.truck.position.distance_to(start)<1. and intact(j.record,false),
			"Restart returns to the cab without granting a visit"): return
	press(KEY_TAB)
	await settle()
	if not check(not game.city.mounted and game.city.player.position.distance_to(stops[choice])<1.,
			"Restart keeps the selected door"): return

	await failed_write(KEY_E)
	if not check(j.stage=="gate" and intact(j.record,false),"Retry stays at the selected door"): return
	press(KEY_E)
	if not check(j.stage=="arrival" and intact(j.record,true),"Retry at the same door plays the arrival"): return
	var disk=load("res://campaign_journal.gd").new()
	disk.setup(file)
	check(intact(disk.record,true),"Save the visit before leaving the arrival shot")
	await settle()
	press(KEY_ENTER)
	check(j.stage=="receipt","Enter skips the remaining shot")
	press(KEY_ESCAPE)
	check(game.page=="title","Escape returns to the original menu")

func replay_gate():
	var j=game.journal
	if not check(intact(j.record,true),"Completed visit survives a cold start"): return
	game.action("tickets")
	await settle()
	if not check(j.stage=="receipt","Completed visits reopen on the receipt"): return
	game.action("ticket_drive")
	await settle()
	if not check(in_cab() and intact(j.record,true),"Replay keeps the completed choice"): return
	press(KEY_TAB)
	await settle()
	check(game.city.player.position.distance_to(stops[choice])<1.,"Replay visits the same address")
	press(KEY_E)
	check(j.stage=="arrival" and intact(j.record,true),"Replay leaves the first morning intact")
	press(KEY_ESCAPE)
	await settle()
	check(game.page=="title" and not game.city,"Escape from the shot restores the depot")
	var disk=load("res://campaign_journal.gd").new()
	disk.setup(file)
	check(intact(disk.record,true),"Replay and exit preserve the saved result")

func run():
	var cfg=ConfigFile.new()
	cfg.set_value("exploration","position",Vector2(345,633))
	cfg.set_value("walks","found",{4:3})
	check(cfg.save(file)==OK,"Set up free exploration")
	var original=FileAccess.get_sha256(file)
	for door in ["visit","verify"]:
		choice=door
		for step in [choose_gate,visit_gate,replay_gate]:
			if failures: break
			await launch()
			await step.call()
			await unload()
			check(FileAccess.get_sha256(file)==original,"Free exploration remains byte-for-byte unchanged")
	if not failures: check(stops.visit.distance_to(stops.verify)>1.,"The choices lead to distinct doors")
	for suffix in ["",".shift",".campaign",".campaign.tmp"]:
		if FileAccess.file_exists(file+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(file+suffix))
	print("Gate visit checks ",checks," failures ",failures)
	quit(1 if failures else 0)
