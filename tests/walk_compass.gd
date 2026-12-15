extends SceneTree
# Hold W and Shift, steering from the compass rather than from the test's
# knowledge of the path. Read each page as soon as the prompt becomes active.
var city
var journal="user://compass-%d.cfg"%OS.get_process_id()

func _initialize():
	call_deferred("run")

func key(k,down):
	var e=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func press(k):
	key(k,true)
	key(k,false)

func follow_bearing():
	var guide=city.guide
	key(KEY_W,true)
	key(KEY_SHIFT,true)
	var stuck=0
	for frame in 1250:
		var here=city.point(city.player.position)
		guide.update(here,city.pin)
		if guide.at_stop(here): break
		var aim=guide.bearing(here,city.pin)
		city.heading=atan2(-aim.x,-aim.y)
		city._physics_process(1./60.)
		if here.distance_to(city.point(city.player.position))<.03: stuck+=1
		else: stuck=0
		if stuck>=8: break
		if frame%4==0: await physics_frame
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	if not guide.at_stop(city.point(city.player.position)): return false
	press(KEY_E)
	if city.mode!="memory": return false
	press(KEY_ENTER)
	return city.mode==""

func run():
	city=load("res://city.tscn").instantiate()
	city.journal_path=journal
	root.add_child(city)
	city.set_physics_process(false)
	city.guide.ready()
	var passed=0
	for war in [false,true]:
		city.world.set_wartime(war)
		for district in city.pins.size():
			city.select(district)
			press(KEY_R)
			await physics_frame
			await physics_frame
			for i in 3:
				if not await follow_bearing():
					push_error("Compass stopped in %s, wartime %s, page %d at %s"%[city.walks[district][0],war,i+1,city.player.position])
					city.guide.pause()
					break
				passed+=1
			press(KEY_M)
		print("Wartime ",war,", cumulative pages ",passed)
	print("Compass stops ",passed," of 60")
	for audio in [city.wind,city.engine,city.speech,city.foot,city.latch]: audio.stop()
	city.queue_free()
	for n in 6:
		await process_frame
		OS.delay_msec(15)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	quit(0 if passed==60 else 1)
