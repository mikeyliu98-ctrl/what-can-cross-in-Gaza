extends SceneTree
# Traverse every branch through the live hospital. This also runs against
# an exported data pack, so missing audio and cue sheets fail the test.
var visit
var clips={}
var checks=0
var failures=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		push_error(label)
		failures+=1

func conversation(role):
	var story=visit.story
	var life=visit.life
	story.begin(role)
	while true:
		var ar=story.lines[story.turn][1]
		var take=life.clips.get(ar,[])
		check(take.size()==2,ar+" has a recording")
		if take.size()==2:
			life.set_speaker(role,ar)
			var clip=life.voice.stream
			clips[take[0]]=true
			check(life.voice.playing and clip and clip.resource_path.ends_with(take[0]+".ogg"),take[0]+" plays")
			check(clip and absf(clip.get_length()*25.-take[1].length())<2.,take[0]+" mouth envelope")
		if story.advance(): break
	life.set_speaker("")
	check(not life.voice.playing,"Voice stops on exit")

func passing_at_gate():
	var life=visit.life
	life.set_process(false)
	var route=life.routes[2]
	var body=route.body
	var original=visit.player.position
	route.wait=0.
	route.index=0
	body.position=route.path[0][0]
	visit.player.position=Vector3(-1.5,.015,15.25)
	await physics_frame
	await physics_frame
	var clearance=INF
	var detoured=false
	for i in 300:
		life._process(.05)
		body.update_gait(.05,body.walk_speed)
		clearance=minf(clearance,visit.player.position.distance_to(body.position))
		if route.aside!=null: detoured=true
		if route.index!=0: break
	check(detoured and route.index==1 and clearance>.65,"Visitor yields and goes around the player")
	visit.player.position=original
	await physics_frame

func visitor_routes():
	# Sample the capsule against walls and furniture along the full routes.
	# Simulate gait steps without waiting for the animation renderer.
	var life=visit.life
	var q=PhysicsShapeQueryParameters3D.new()
	q.shape=CapsuleShape3D.new()
	q.shape.height=1.69
	q.shape.radius=.29
	q.collision_mask=1
	var paths=[]
	for route in life.routes: paths.append({})
	for i in 2000:
		life._process(.05)
		for j in life.routes.size():
			var route=life.routes[j]
			var body=route.body
			body.update_gait(.05,body.walk_speed)
			q.transform.origin=body.position+Vector3.UP*.89
			if not visit.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
				check(false,"Visitor route %d intersects a fixture at %s"%[j,body.position])
				return
			paths[j][route.index]=true
	for i in paths.size():
		check(paths[i].size()==life.routes[i].path.size(),"Complete route "+str(i))

func run():
	visit=load("res://hospital/visit.tscn").instantiate()
	root.add_child(visit)
	while not visit.ready_to_walk: await process_frame
	visit.set_physics_process(false)
	var life=visit.life
	life.voices_enabled=true
	await physics_frame
	await physics_frame
	var bank=visit.sounds.BANK
	check(bank.clip_count==13,"Ambient sound bank")
	for i in bank.clip_count:
		var clip=bank.get_clip_stream(i)
		var kind=bank.get_clip_name(i)
		check(clip and clip.get_length()>.1 and clip.format==AudioStreamWAV.FORMAT_QOA,kind+" precomputed")
		check((clip.loop_mode!=0)==(kind in ["air","vent","water"]),kind+" loop")
	for role in life.actors:
		conversation(role)
		conversation(role)
	for item in visit.story.SUBJECTS:
		visit.story.subject=item
		visit.story.delivered=false
		conversation("receptionist")
	conversation("receptionist")
	check(clips.size()==22 and clips.size()==life.clips.size(),"Every hospital line has audio")
	visit.story.visited.erase("driver")
	visit.near_actor="driver"
	visit.speak()
	var start=Time.get_ticks_msec()
	var opening=0.
	while Time.get_ticks_msec()-start<1800 and opening<.1:
		await process_frame
		opening=maxf(opening,life.actors.driver.speech_level)
		OS.delay_msec(9)
	check(opening>.06,"Moving jaw")
	visit.set_mode("pause")
	await process_frame
	check(life.voice.stream_paused and visit.sounds.wind.stream_paused,"Pause freezes dialogue and ambience")
	visit.set_mode("talk")
	await process_frame
	var replay=InputEventKey.new()
	replay.physical_keycode=KEY_R
	replay.pressed=true
	life.actors.driver.reply_left=0.
	life._unhandled_input(replay)
	check(life.voice.playing and life.actors.driver.reply_left>1.,"Replay restarts the performance")
	visit.next_line()
	check(life.voice.playing and life.voice.stream.resource_path.contains("adnan_thermos"),"Skip to next line")
	visit.end_talk()
	life.voices_enabled=false
	visit.speak()
	check(not life.voice.playing and life.actors.driver.talking,"Muted subtitle pose")
	visit.end_talk()
	await passing_at_gate()
	visitor_routes()
	visit.queue_free()
	for i in 8:
		await process_frame
		OS.delay_msec(16)
	print("Hospital audio & visitor checks ",checks," failures ",failures)
	quit(1 if failures else 0)
