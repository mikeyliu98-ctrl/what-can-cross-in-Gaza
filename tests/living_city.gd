extends SceneTree

var file="user://street-%s.cfg"%OS.get_process_id()
var failures=0
var checks=0
var g
var c
var shots=OS.get_environment("STREET_SHOTS")

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
	return ok

func key(code,down):
	var e=InputEventKey.new()
	e.pressed=down
	e.physical_keycode=code
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func press(k):
	key(k,true)
	key(k,false)

func wait(n=3):
	for i in n: await process_frame

func snap(label):
	if shots and DisplayServer.get_name()!="headless":
		await wait(2)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(shots.path_join(label+".jpg"),.96)
		print("View ",label)

func leave():
	current_scene.queue_free()
	for i in 7:
		await process_frame
		OS.delay_msec(10)

func seed_record(choice):
	var j=load("res://campaign_journal.gd").new()
	j.setup(file)
	var first={"format":1,"run":"4".repeat(32),"signed":[5,3,0],"promised":[2,3,3],"north":"Closed",
		"meals":true,"verified":false,"held":{"R":0,"D":0},"choice":choice,"outcome":"runner",
		"callback":j.Events.NOTES.runner,"recent":["runner"],"visited":true,"appointment":"driving"}
	for patch in [{"tea":"other"},{"tea":"kitchen"},{"tea":"shop","appointment":""}]:
		var broken=first.duplicate(true)
		broken.merge(patch,true)
		check(not j._valid(broken),"Reject impossible handoff")
	check(j._write(first),"Save the drive between both gates")

func story(mute=false):
	g=load("res://mission.tscn").instantiate()
	g.journal_path=file
	root.add_child(g)
	current_scene=g
	g.options["Arabic voices"]=not mute
	await wait()
	press(KEY_ENTER)
	await wait()
	press(KEY_ENTER)
	await wait()
	c=g.city
	check(c and g.journal.stage=="gate","Open at the saved appointment")

func drive(give):
	seed_record("visit" if give else "verify")
	await story(not give)
	var t=g.journal.trip
	var s=g.street_story
	c.truck.position=c.pos(t.PARK+t.PARK.direction_to(t.cue.path[t.cue.path.find(t.PARK)-1])*29.)
	c.drive_yaw=-2.34 if give else .78
	c.heading=c.drive_yaw
	c.truck.rotation.y=c.drive_yaw
	c.stream(c.point(c.truck.position),true)
	await wait()
	if not check(s.active and s.last=="tea","Grocer calls from the striped awning"): return
	check(s.reply.line.get("ar","")!="" and s.reply.line.get("en","")!="","Both captions are present")
	if give:
		await snap("approach")
		press(KEY_V)
		await wait()
		check(c.cab.visible,"In-cab dashboard")
		press(KEY_X)
		await snap("cab")
		press(KEY_V)
	else: check(not s.reply.voice,"Muted delivery keeps captions only")
	c.truck.position=c.pos(t.PARK)
	c.velocity=1.5
	press(KEY_C)
	check(not g.journal.record.has("tea"),"No handoff while moving")
	c.velocity=0.
	if give:
		var old=g.journal.path
		g.journal.path=old+"/missing"
		press(KEY_C)
		check(not g.journal.record.has("tea") and s.shot==0.,"Failed save leaves the choice open")
		g.journal.path=old
		press(KEY_C)
		await wait()
		check(c.mode=="note" and s.shot>0. and g.journal.stage=="gate","Short handoff in the same scene")
		check(s.table and s.table.is_visible_in_tree() and c.district_life.helped,"Hot tea reaches the packers")
		check(is_instance_valid(t.grocer.glass) and t.grocer.glass.visible,"A real toast to the crew")
		if shots:
			s.shot=1.95
			t.grocer.toast=1.95
		await snap("handoff")
		press(KEY_R)
		check(s.last=="served","Replay the grocer’s answer")
		press(KEY_ENTER)
		check(c.mode=="" and s.shot==0.,"Return to controls")
		await leave()
		await story()
		check(g.journal.record.get("tea")=="shop" and g.street_story.table,"Reopen with tea still on the stall")
		press(KEY_C)
		check(g.street_story.shot==0.,"Cannot give it twice")
	press(KEY_TAB)
	await wait()
	press(KEY_E)
	if give: press(KEY_2)
	await wait()
	check(g.journal.stage=="arrival","Still reach the original household")
	check(g.journal.record.get("tea")==("shop" if give else "kitchen"),"Keep the physical choice at the door")
	press(KEY_ENTER)
	await wait()
	press(KEY_ENTER)
	await wait()
	if not check(g.journal.stage=="kitchen_drive","Continue to Olive Kitchen"): return
	press(KEY_TAB)
	await wait()
	press(KEY_E)
	await wait()
	check(g.journal.stage=="kitchen_room" and g.street_story.last==("empty" if give else "kept"),"Kitchen line follows the handoff")
	if give: await snap("kitchen")
	await leave()
	if not shots:
		g=load("res://mission.tscn").instantiate()
		g.journal_path=file
		root.add_child(g)
		current_scene=g
		await wait()
		press(KEY_ENTER)
		await wait()
		press(KEY_ENTER)
		await wait()
		check(g.city and g.city.district_life.helped==give,"Kitchen checkpoint restores only the saved Story reaction")
		await leave()

func city():
	c=load("res://city.tscn").instantiate()
	c.journal_path=file
	root.add_child(c)
	current_scene=c
	await wait()

func walk_to(p,limit=1500):
	if shots:
		c.player.position=c.pos(p,.04)
		await wait()
		return true
	var v=c.point(c.player.position)-p
	c.heading=atan2(v.x,v.y)
	key(KEY_W,true)
	for i in limit:
		await physics_frame
		if c.point(c.player.position).distance_to(p)<.29: break
	key(KEY_W,false)
	return check(c.point(c.player.position).distance_to(p)<.58,"Walk to %s from the actual street, stopped at %s"%[p,c.point(c.player.position)])

func market():
	var digest=FileAccess.get_sha256(file+".campaign")
	await city()
	await snap("atlas")
	press(KEY_T)
	await wait()
	var a=c.street
	if not check(c.mode=="" and a.shop and a.status=="","Market shortcut on the atlas"): return
	await snap("market")
	if not await walk_to(a.Trip.PARK.lerp(a.Trip.SHOP,.58),180): return
	press(KEY_E)
	await wait()
	check(a.status=="carrying" and a.voice.last=="borrow","Pick up Sami’s flask")
	check(is_instance_valid(a.carried) and a.carried.visible,"Flask carried in the hand")
	await snap("borrow")
	await leave()
	await city()
	check(c.street.status=="carrying","Keep the errand across relaunch")
	check(c.street.targets_kitchen(c,c.pin),"The restored pin stays at the door, not out on the road")
	press(KEY_T)
	await wait()
	a=c.street
	if not shots:
		if not await walk_to(a.K.PARK,1900): return
	else:
		c.player.position=c.pos(a.K.PARK,.04)
		await wait()
	var door=c.point(a.K.pose().origin)
	check(a.prompt(c).contains("stove"),"Guide the player into the kitchen at the door")
	if not shots:
		var old=c.player.position
		for spec in c.district_life.spots:
			if spec.kind!="mend": continue
			c.player.position=c.pos(spec.center)
			for i in 12: c.district_life.tick(c,.1)
			check(c.district_life.prompt(c).contains("repair") and a.prompt(c)=="","Carrying tea leaves the repairer's prompt available")
		c.player.position=old
	c.look=-.10
	if not shots:
		if not await walk_to(door.lerp(a.K.PARK,.18),300): return
		if not await walk_to(c.point(a.K.pose()*Vector3(0,0,-1.7)),180): return
	else:
		c.player.position=c.pos(door.lerp(a.K.PARK,.38),.04)
		c.heading=a.K.pose().basis.get_euler().y
		await wait()
		await snap("entrance")
		c.player.position=a.K.pose()*Vector3(0,.04,-1.7)
	await wait()
	check(a.entered and c.first_person and a.room,"Walk through the kitchen doorway")
	press(KEY_E)
	await wait()
	check(a.status=="returned" and not a.carried.visible and a.voice.last=="return","Hand the flask back to the cook")
	await snap("given")
	if not shots:
		if not await walk_to(door.lerp(a.K.PARK,.24),160): return
		await wait()
		check(not a.entered and not c.first_person,"Recover shoulder view on exit")
	press(KEY_M)
	await wait()
	press(KEY_T)
	await wait()
	if not await walk_to(a.Trip.PARK.lerp(a.Trip.SHOP,.58),180): return
	press(KEY_E)
	await wait()
	check(a.status=="returned" and a.voice.last=="again","Grocer remembers the visit")
	check(FileAccess.get_sha256(file+".campaign")==digest and not FileAccess.file_exists(file+".shift"),"No cross-save between Explore and Story")
	await leave()

func run():
	var lines=JSON.parse_string(FileAccess.get_file_as_string("res://data/street_audio.json"))
	for id in ["departure","early","north","grocery","tea","served","kept","empty","tomorrow","borrow","return","again"]:
		var clip=load("res://voices/street/"+id+".ogg")
		check(clip and absf(clip.get_length()-lines[id].levels.length()*.04)<.12,"Playable synchronised speech "+id)
	await drive(true)
	if not shots: await drive(false)
	await market()
	if not shots:
		# Explore has delivered its flask. A new story must earn its
		# own neighbourhood response, even with both saves present.
		seed_record("visit")
		await story()
		check(c.street.status=="returned" and not c.district_life.helped,"No gratitude from another mode")
		await leave()
	if current_scene: await leave()
	for suffix in ["",".campaign"]:
		if FileAccess.file_exists(file+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(file+suffix))
	print("Living City checks ",checks," failures ",failures)
	quit(failures)
