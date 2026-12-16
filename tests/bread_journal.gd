extends SceneTree

# Test every boundary using a new game instance and a real checksummed
# journal. The order prefix stays fixed even when the destination changes.
var file="user://bread-journal-%d.cfg"%OS.get_process_id()
var game
var prior={}
var lines={}
var checks=0
var failures=0
var mute=false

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
	if game.journal.trip: game.journal.trip.performance.file_path=file+".json"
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

func beta_six(pots):
	var outcome="cook" if pots else "four"
	return {"format":1,"run":("1" if pots else "2").repeat(32),
		"promised":[2,3,3] if pots else [1,3,4],"signed":[5,3,0] if pots else [1,0,4],
		"held":{"R":0,"D":0 if pots else 3},"verified":false,
		"north":"Closed" if pots else "Open","meals":pots,
		"outcome":outcome,"callback":load("res://campaign_events.gd").NOTES[outcome],
		"recent":["checked",outcome],"choice":"visit" if pots else "verify","visited":true,
		"appointment":"done","kitchen":"pots" if pots else "cooks","ride":"done"}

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
	for patch in [{"bread":true},{"bread":3},{"bread":"handoff"},{"bread":"kitchen_return"},
			{"called":true},{"bread":"bus_handoff","called":true},{"bread":"kitchen_second","called":"yes"},
			{"finished":true},{"bread":"bus_second","finished":true},{"bread":"kitchen_done","finished":"yes"},
			{"bread":"choose","ride":""},{"bread":"bus","ride":"drive"},
			{"bread":"kitchen_handoff","ride":"return"},{"bread":"bus_done","ride":"exchange"}]:
		var bad=beta_six(true)
		bad.merge(patch,true)
		seed_file(bad)
		check(from_disk().is_empty(),"Reject impossible bread state "+str(patch))

func at(stage,state,called=false):
	var j=game.journal
	var expected=prior.duplicate(true)
	if state!="": expected.bread=state
	if called: expected.called=true
	if stage=="finale": expected.finished=true
	return check(game.page=="tickets" and not j.practice and j.stage==stage
			and j.record==expected and from_disk()==expected,
		"Expected %s with bread '%s', saw %s and %s"%[stage,state,j.stage,j.record.get("bread","")])

func restart(stage,state,called=false):
	if state!="":
		if not at(stage,state,called): return false
		var digest=FileAccess.get_sha256(file+".campaign")
		press(KEY_ESCAPE)
		await settle()
		check(game.page=="title" and not game.city and not game.journal.trip
			and FileAccess.get_sha256(file+".campaign")==digest,"Escape preserves "+state)
	await title()
	if not await resume_story(): return false
	return at("bread_drive" if stage=="bread_call" else stage,state,called)

func fail_save(code):
	# A regular file cannot hold a subdirectory. Real failed writes must
	# leave the player able to retry at this exact point.
	var j=game.journal
	var stage=j.stage
	var before=j.record.duplicate(true)
	var path=j.path
	var digest=FileAccess.get_sha256(path)
	j.path=file+"/unwritable"
	press(code)
	j.path=path
	await settle()
	check(j.stage==stage and j.record==before and FileAccess.get_sha256(path)==digest,
		"Failed write at "+stage+" preserves the run")

func payload(count):
	var t=game.journal.trip
	var cargo=t.ride.cargo
	var loads=game.city.truck.get_children().filter(func(node): return node.get_script()==load("res://bread_load.gd"))
	if not check(loads.size()==1 and loads[0]==cargo,"One bread load on this truck"): return
	var visible=cargo.pallets.filter(func(p): return p.visible)
	check(visible.size()==count,"Expected %d remaining batches, saw %d"%[count,visible.size()])
	var received=t.ride.points.filter(func(point): return point.basket.visible)
	check(received.size()+visible.size()==2,"Each batch is either on the truck or at one partner")

func speech(stem):
	var ride=game.journal.trip.ride
	var reply=ride.reply
	check(reply.line.get("ar")==lines[stem].ar and reply.line.get("en")==lines[stem].en,
		"Both captions follow the order for "+stem)
	press(KEY_R)
	check(not reply.voice if mute else is_instance_valid(reply.voice) and reply.voice.playing
		and reply.voice.stream==load("res://voices/bread/"+stem+".ogg"),"Replay the correct voice for "+stem)
	if mute:
		var pose=game.city.camera.transform
		for i in 12: await process_frame
		check(game.city.camera.transform.is_equal_approx(pose),"Reduced motion holds the exchange camera still")

func voice_timing(stem):
	var clip=load("res://voices/bread/"+stem+".ogg")
	if not check(clip is AudioStreamOggVorbis and not clip.loop and lines[stem].ar and lines[stem].en,
			"Voice and captions for "+stem): return
	# Nonzero Vorbis start times can add up to two mouth frames to
	# get_length(). Check what the player actually decodes at 25 Hz.
	var frames=lines[stem].levels.length()
	var playback=clip.instantiate_playback()
	var rate=AudioServer.get_mix_rate()
	var samples=0
	playback.start()
	while playback.is_playing() and samples<(frames/25.+1.)*rate:
		var count=playback.mix_audio(1.,256).size()
		if count==0: break
		samples+=count
	var seconds=samples/rate
	check(samples>0 and absf(seconds*25.-frames)<1.1,
		"Timing for %s / %.3f s audio, %d mouth samples"%[stem,seconds,frames])

func grocer(state):
	# Replay the same departure as the no-call run with a different choice.
	await unload()
	var saved=prior.duplicate(true)
	saved.bread=state
	seed_file(saved)
	await title()
	if not await resume_story(): return false
	var t=game.journal.trip
	var road=t.cue.path
	var suffix=road.slice(road.find(t.PARK))
	press(KEY_C)
	if not at("bread_drive",state): return false
	press(KEY_H)
	await settle()
	if not at("bread_drive",state): return false
	check(game.city.point(game.city.truck.position).distance_to(t.PARK)<.1
		and t.cue.path==suffix and not t.ride.called,"Shop assistance parks without calling")
	await fail_save(KEY_C)
	check(not t.ride.called and not t.ride.grocer,"A failed write leaves the call available")
	payload(1)
	press(KEY_C)
	await settle()
	if not at("bread_call",state,true): return false
	payload(1)
	await speech("grocer")
	# Exit mid-conversation. Continuing must not replay the grocer's call.
	if not await restart("bread_call",state,true): return false
	t=game.journal.trip
	check(t.ride.called and not t.ride.grocer and not t.ride.reply.voice and t.cue.path==suffix,
		"Cold resume starts at the grocer with the call already complete")
	press(KEY_C)
	press(KEY_H)
	await settle()
	return at("bread_drive",state,true)

func assisted_leg(first,second,called=false):
	var bus=(first=="bus")!=second
	var stem=("bus" if bus else "kitchen")+("_called" if called else ("_later" if second else "_first"))
	var state=first+("_second" if second else "")
	var next=first+("_done" if second else "_handoff")
	if called:
		if not await grocer(state): return
	elif not await restart("bread_drive",state): return
	var j=game.journal
	var c=game.city
	var t=j.trip
	var road=t.cue.path
	if not second:
		press(KEY_H)
		press(KEY_C)
		if not check(t.cue.path==road and not t.ride.called,"The grocer belongs to the second leg only"): return
	check(t.ride.bus_first==(first=="bus") and t.ride.second==second,"Resume the correct leg")
	check(c.mounted and c.point(c.truck.position).distance_to(road[0])<.1,"Resume at the current departure")
	payload(1 if second else 2)
	var stats=t.performance
	check(stats.active and stats.route==(stats.BREAD_BUS if bus else stats.BREAD_KITCHEN),"Measure "+stem)
	var view=t.hood_view
	press(KEY_V)
	check(t.hood_view!=view,"Switch cab view")
	press(KEY_E)
	if not at("bread_drive",state,called): return
	press(KEY_TAB)
	await settle()
	check(c.mounted and c.point(c.truck.position).distance_to(road[-1])<.1,"Assist to the bay before credit")
	if not at("bread_drive",state,called): return
	press(KEY_R)
	await settle()
	check(c.point(c.truck.position).distance_to(road[0])<.1,"Restart only the current leg")
	press(KEY_TAB)
	await settle()
	await fail_save(KEY_E)
	payload(1 if second else 2)
	press(KEY_E)
	await settle()
	if not at("bread_exchange",next,called): return
	await speech(stem)
	# Rebuild the encounter from disk, including the opposite voice setting.
	mute=not mute
	if not await restart("bread_exchange",next,called): return
	await speech(stem)
	payload(0 if second else 1)
	var trip=game.journal.trip
	var cargo=trip.ride.cargo
	await fail_save(KEY_ENTER)
	press(KEY_ENTER)
	await settle()
	if second:
		if not at("finale",next,called): return
		check(not game.journal.trip and not game.city and not is_instance_valid(cargo),
			"Release the last encounter at the ending")
		if not await restart("finale",next,called): return
		check(not game.ui.actions.any(func(a): return a[0] in ["ticket_ride","ticket_kitchen","ticket_drive","ticket_revisit"]),
			"The ending never leads back to older jobs")
		var digest=FileAccess.get_sha256(file+".campaign")
		press(KEY_ESCAPE)
		await settle()
		check(game.page=="title" and not game.city and FileAccess.get_sha256(file+".campaign")==digest,
			"Leave the finished story without touching the result")
	else:
		check(game.journal.trip==trip,"No reload between deliveries")
		at("bread_drive",first+"_second")

func chapter(first):
	seed_file(prior)
	if not await restart("ride_home",""): return
	var city=game.city
	var trip=game.journal.trip
	var last=trip.ride.yard if trip.ride.pickup else trip.ride.stop
	await fail_save(KEY_J)
	if first=="bus": press(KEY_J)
	else: click(trip.ride.CONTINUE.get_center())
	await settle()
	check(game.city==city and game.journal.trip==trip,"Carry the city from day four into the bread run")
	check(not is_instance_valid(last) and city.truck.visible,"Clear the old stop and show the truck")
	if not await restart("bread_choose","choose"): return
	payload(2)
	var order=KEY_1 if first=="bus" else KEY_2
	await fail_save(order)
	press(order)
	await settle()
	for second in [false,true]:
		await assisted_leg(first,second)
		if failures: return
	await assisted_leg(first,true,true)

func practice():
	# Even an unfinished campaign in the middle of its second drive is
	# byte-for-byte unchanged after cancelling or completing practice.
	var saved=beta_six(false)
	saved.bread="kitchen_second"
	seed_file(saved)
	var digest=FileAccess.get_sha256(file+".campaign")
	await title()
	for option in [KEY_ESCAPE,KEY_1,KEY_2]:
		game.journal.sample_kitchen(game,"bread")
		await settle()
		if game.journal.trip: game.journal.trip.performance.file_path=file+".json"
		var j=game.journal
		if not check(j.practice and j.stage=="bread_choose","Start the isolated bread fixture"): return
		click(Vector2(50,300))
		if not check(j.stage=="bread_choose","A stray click cannot pick an order"): return
		if option==KEY_ESCAPE: press(option)
		else:
			var ride=j.trip.ride
			click((ride.LEFT if option==KEY_1 else ride.RIGHT).get_center())
		await settle()
		if option!=KEY_ESCAPE:
			for second in [false,true]:
				if not check(j.practice and j.stage=="bread_drive" and j.trip.ride.second==second
						and j.trip.ride.bus_first==(option==KEY_1),
						"Practice leaves with the correct load"): return
				press(KEY_TAB)
				press(KEY_ENTER)
				await settle()
				if not check(j.stage=="bread_exchange","Practice reaches the partner"): return
				check(FileAccess.get_sha256(file+".campaign")==digest,"Practice handoff leaves the save intact")
				click(j.trip.ride.CONTINUE.get_center())
				await settle()
		check(game.page=="title" and not game.city and not j.practice and j.record==saved
			and FileAccess.get_sha256(file+".campaign")==digest,"Practice restores the exact previous run")
	if not await resume_story(): return
	var j=game.journal
	if check(j.stage=="bread_drive" and not j.practice and j.trip.ride.second and not j.trip.ride.bus_first,
			"Continue the saved second drive after practice"): payload(1)
	press(KEY_ESCAPE)
	await settle()
	check(FileAccess.get_sha256(file+".campaign")==digest,"Continue without rewriting the existing save")

func run():
	var cfg=ConfigFile.new()
	cfg.set_value("exploration","position",Vector2(345,633))
	cfg.set_value("walks","found",{4:3})
	check(cfg.save(file)==OK,"Set up exploration data")
	var digest=FileAccess.get_sha256(file)
	lines=JSON.parse_string(FileAccess.get_file_as_string("res://data/bread_audio.json"))
	for stem in ["bus_first","bus_later","kitchen_first","kitchen_later","grocer","bus_called","kitchen_called"]:
		voice_timing(stem)
	invalid_saves()
	if not failures: await practice()
	await unload()
	for first in ["bus","kitchen"]:
		if failures: break
		mute=first=="bus"
		prior=beta_six(mute)
		await chapter(first)
		await unload()
		check(FileAccess.get_sha256(file)==digest,"Exploration data remains untouched")
	for suffix in ["",".campaign",".campaign.tmp",".json"]:
		if FileAccess.file_exists(file+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(file+suffix))
	print("Bread journal checks ",checks," failures ",failures)
	quit(1 if failures else 0)
