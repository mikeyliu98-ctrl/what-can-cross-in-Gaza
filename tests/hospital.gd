extends SceneTree
# Exercise the continuous walk using the actual collision bodies. Set
# WCC_CAPTURES to an existing directory to save a graphical walkthrough.
var v
var failures=0
var checks=0
var captures=OS.get_environment("WCC_CAPTURES")
var journal="user://hospital-test-%s.cfg"%OS.get_process_id()

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		push_error(label)
		failures+=1
	else: print("PASS ",label)

func press(key):
	var event=InputEventKey.new()
	event.physical_keycode=key
	event.pressed=true
	v._input(event)

func snap(label):
	if captures=="" or DisplayServer.get_name()=="headless": return
	v.follow(.15)
	v.ui.queue_redraw()
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(captures+"/"+label+".png")
	print("Saved ",label)
	await process_frame

func stride(x,z):
	var target=Vector3(x,.045,z)
	var diff=target-v.player.position
	var steps=maxi(1,ceili(diff.length()/.055))
	for i in steps:
		for door in v.gates:
			var before=door.travel
			door.advance(v.player.position,.016)
			# Jolt applies an animatable body's requested position on
			# the next physics step, not at each sub-step of this test.
			if before<.66 and door.travel>=.66:
				await physics_frame
				await physics_frame
		var hit=v.player.move_and_collide(diff/steps)
		if hit:
			print("Blocked at ",v.player.position," by ",hit.get_collider().name)
			break
	check(v.player.position.distance_to(target)<.09,"Clear walk to "+str(Vector2(x,z)))
	v.nearby()
	var p=v.player.position
	v.inside=absf(p.x)<18. and p.z<0. and p.z> -24.
	v.last_location=v.location()

func greet(id):
	check(v.near_actor==id,"Can reach "+id)
	if v.near_actor!=id: return
	press(KEY_E)
	check(v.mode=="talk" and v.life.speaker==id,"Conversation "+id)
	for i in 12: v.follow(.05)
	await snap("talk-"+id+("-return" if v.story.handing_over else ""))
	while v.mode=="talk": press(KEY_E)

func check_mirrors():
	# Count redraw requests with a simulated 60 Hz clock, even headless.
	var mirror=v.reflections
	var camera=v.camera
	var tier=v.graphics.tier
	var dt=1./60.
	camera.position=Vector3(0,1.65,-30)
	camera.look_at(mirror.CENTRE)
	camera.fov=55.
	check(mirror.update(camera,tier,dt,true) and mirror.active,"First garden reflection")
	var idle=0
	var walking=0
	for i in 60:
		if mirror.update(camera,tier,dt,true): idle+=1
	for i in 60:
		camera.position.z-=.02
		if mirror.update(camera,tier,dt,true): walking+=1
	check(idle>0 and idle<=7,"Refresh background motion sparingly at rest")
	check(walking>idle and walking<=31,"Reuse water reflection between walking frames")
	check(mirror.update(camera,tier,dt,false,true),"Fresh reflection on entering photo mode")
	camera.fov=20.
	check(mirror.update(camera,tier,dt,false,true) and mirror.reflected.fov==camera.fov,"Mirror tracks photo zoom immediately")
	check(not mirror.update(camera,tier,dt,false,true),"Idle photo reuses reflection")
	camera.look_at(Vector3(0,5,-35))
	check(not mirror.update(camera,tier,dt,true) and not mirror.active,"Skip water below frame")
	camera.look_at(Vector3(0,.61,-33))
	check(not camera.is_position_in_frustum(mirror.CENTRE) and mirror.update(camera,tier,dt,true),"Reflect visible pool rim with centre off screen")
	camera.position=Vector3(0,1.65,-7)
	camera.rotation=Vector3.ZERO
	check(not mirror.update(camera,tier,dt,true) and not mirror.active,"Skip distant floor in narrow portrait")
	camera.fov=65.
	check(mirror.update(camera,tier,dt,true) and mirror.reflecting_tiles and is_equal_approx(mirror.reflected.position.y,-camera.position.y),"Switch mirror to floor height")
	check(not mirror.update(camera,tier,dt,false) and not mirror.reflecting_tiles,"Disable floor reflection under load")

func run():
	var elapsed=Time.get_ticks_msec()
	v=load("res://hospital/visit.tscn").instantiate()
	var cfg=ConfigFile.new()
	cfg.set_value("exploration","wartime",true)
	cfg.set_value("exploration","position",Vector2(12.,44.))
	cfg.save(journal)
	v.journal_path=journal
	root.add_child(v)
	while not v.ready_to_walk: await process_frame
	print("Hospital ready in ",Time.get_ticks_msec()-elapsed," ms")
	v.set_physics_process(false)
	await physics_frame
	await physics_frame
	check(v.mode=="walk" and not v.world.wartime,"Independent January scene")
	check(v.life.actors.size()==5 and v.life.visitors.size()==5,"Staff and visitors")
	await snap("arrival")
	press(KEY_ESCAPE)
	check(v.mode=="pause" and not v.life.can_process(),"Pause routines")
	await snap("pause")
	press(KEY_ESCAPE)
	press(KEY_V)
	press(KEY_H)
	check(v.first_person and not v.show_hud,"First-person HUD off")
	await stride(0,13)
	v.look=.18
	await snap("facade")
	await stride(0,8)
	await stride(2.5,8)
	await greet("driver")
	await stride(0,8)
	await stride(0,1.3)
	check(v.gates[0].travel>.69,"Front doors open on approach")
	v.look=-.05
	v.heading=0.
	await snap("doors")
	await stride(0,-2.5)
	v.heading=.36
	v.follow(.016)
	await snap("lobby")
	v.reflections.update(v.camera,v.graphics.tier,.1,true)
	check(v.reflections.reflecting_tiles,"Floor reflection in the public hall")
	await stride(-5,-2.5)
	await stride(-5,-6.8)
	press(KEY_C)
	check(v.mode=="walk","Rooms remain private")
	press(KEY_E)
	press(KEY_ESCAPE)
	check(not v.story.asked and v.mode=="walk","Leaving early does not advance the story")
	await greet("receptionist")
	check(v.story.asked,"Accepted request")
	await stride(0,-6.8)
	await stride(0,-13)
	await stride(-12.4,-13)
	await stride(-12.4,-15.4)
	await greet("nurse")
	await stride(-12.4,-13)
	await stride(13,-13)
	await stride(13,-13.7)
	await greet("pharmacist")
	await stride(13,-13)
	await stride(0,-13)
	await stride(0,-26)
	check(v.gates[0].travel==0 and v.gates[1].travel==1,"Front closes and rear opens")
	v.heading=0.
	v.look=.02
	await snap("courtyard")
	await stride(0,-29)
	await stride(4,-29)
	await greet("gardener")
	await stride(0,-29)
	v.heading=0.
	v.look=-.14
	press(KEY_C)
	v.reflections.update(v.camera,v.graphics.tier,.1,true)
	check(not v.reflections.reflecting_tiles and v.reflections.active,"Switch reflection camera to water")
	check(v.mode=="photo" and v.framed()=="fountain","Frame the fountain")
	press(KEY_EQUAL)
	v.follow(.016)
	check(v.camera.fov==50.,"Optical zoom")
	await snap("camera")
	press(KEY_SPACE)
	while v.capture_busy: await process_frame
	check(v.mode=="review","Clean capture and review")
	if DisplayServer.get_name()!="headless":
		check(v.photo and v.photo.get_width()>0,"Rendered photograph")
		check(v.reflections.active,"Reflected view active at fountain")
	await snap("picture")
	press(KEY_E)
	check(v.story.subject=="fountain" and not v.story.delivered,"Picture kept")
	v.heading=PI
	await stride(0,-6.8)
	await stride(-5,-6.8)
	await greet("receptionist")
	check(v.story.delivered,"Return the picture through the open hospital")
	await stride(0,-6.8)
	await stride(0,9)
	press(KEY_L)
	check(v.daylight==1 and v.world.daylight_index==1,"Time of day")
	press(KEY_G)
	check(v.graphics.tier==2,"Cinematic profile")
	check_mirrors()
	press(KEY_G)
	check(v.graphics.tier==0,"Air profile")
	cfg.load(journal)
	check(cfg.get_value("exploration","wartime")==true and cfg.get_value("exploration","position")==Vector2(12.,44.),"Atlas date and save still intact")
	v.queue_free()
	# Allow the dummy audio driver to retire playing streams before exit.
	for i in 8:
		await process_frame
		OS.delay_msec(14)
	await process_frame
	await process_frame
	check(not root.disable_3d,"Restored viewport")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	print("Hospital checks ",checks," failures ",failures)
	quit(1 if failures else 0)
