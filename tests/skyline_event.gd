extends SceneTree

# The player witnesses a distant event. All simulation state except the
# one-shot presentation flag must survive pause, save, and restore intact.
const Nav=preload("res://campaign_navigation.gd")
var g
var failures=0
var checks=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func unload():
	g.queue_free()
	for i in 5: await process_frame

func setup(key):
	g=load("res://mission.tscn").instantiate()
	g.journal_path=key
	root.add_child(g)
	current_scene=g
	g.set_physics_process(false)
	for i in 2: await process_frame

func move_to(d):
	var cue=Nav.trace(g)
	var p=cue.at(d)
	var f=cue.at(d+2.)-cue.at(d-2.)
	g.truck.transform=Transform3D(Basis(Vector3.UP,atan2(-f.x,-f.y)),Vector3(p.x,0.,p.y))
	g.yaw=g.truck.rotation.y
	g.player.position=g.truck.position
	g.speed=10.
	g.city.stream(p,true)
	for id in g.book.ids("truck"): g.reset_crate(id)
	g.camera_pose()
	for i in 2: await physics_frame

func reset_event(seed_value):
	g.skyline.stop()
	g.campaign.witnessed=false
	g.events.setup(seed_value,false)
	g.skyline=preload("res://skyline_event.gd").new()
	g.skyline.prepare(g)

func run():
	var key="user://street-%s.cfg"%Time.get_ticks_usec()
	await setup(key)
	g.action("chapter")
	g.action("load_plan")
	g.action("skip_film")
	var sky=g.skyline
	g.speed=10.
	sky.tick(g,.1)
	check(not sky.running,"No event during the tutorial")
	g.speed=0.
	g.truck.transform=g.route.frame(g.route.DISTANCES[1])
	g.player.position=g.truck.position
	g.drive_toggle()
	g.action("present")
	g.action("leave_now")
	g.action("drive_on")
	reset_event(5)
	sky=g.skyline
	await move_to(163.)
	check(sky.plume.multimesh.instance_count==108 and not sky.plume.visible,"Dormant plume")
	for setting in ["Quiet drive","Distant airstrikes"]:
		g.options[setting]=setting=="Quiet drive"
		sky.tick(g,.1)
		check(not sky.running,"Respects "+setting)
		g.options[setting]=setting!="Quiet drive"
	g.campaign.assist_used=true
	sky.tick(g,.1)
	check(not sky.running,"No event on assisted drives")
	g.campaign.assist_used=false
	g.speed=0.
	sky.tick(g,.1)
	check(not sky.running,"No event while parked")
	g.speed=10.
	var deck=g.events.snapshot()
	var cargo=g.book.crates.duplicate(true)
	var pose=g.truck.transform
	var time=g.book.minutes
	var fuel=g.fuel
	g.options["Impact flash"]=false
	g.options["Camera shake"]=false
	g.options["Sound captions"]=true
	g.options["Sudden sounds"]=false
	sky.tick(g,.05)
	check(sky.running and g.campaign.witnessed,"Starts in the actual game world")
	if not sky.running:
		await unload()
		quit(1)
		return
	var anchor=sky.plume.global_position
	check(not sky.heard and not sky.caption,"Silent beginning")
	check(not sky.plume.material.get_shader_parameter("flash"),"No glint with flash disabled")
	var elapsed=sky.elapsed
	g.page="board"
	sky.tick(g,1.)
	check(sky.elapsed==elapsed,"Pause in dispatch")
	g.page=""
	g.city.mode="map"
	sky.tick(g,1.)
	check(sky.elapsed==elapsed,"Pause on map")
	g.city.mode="shift"
	sky.tick(g,.65)
	check(not sky.heard,"Light first, sound later")
	check(not sky.plume.glow.visible,"Reduced flash also disables local light")
	sky.tick(g,.5)
	check(sky.caption and sky.heard and not sky.sound.playing,"Caption without sudden sound")
	check(sky.plume.global_position==anchor and g.truck.transform==pose and g.speed==10.,"World anchor and controls")
	check(g.page=="" and g.book.minutes==time and g.fuel==fuel and g.book.crates==cargo and g.events.snapshot()==deck,"Preserve clock, inventory and decision deck")
	var camera=g.cam.transform
	sky.camera(g)
	check(g.cam.transform==camera,"No camera motion when disabled")
	g.options["Camera shake"]=true
	sky.camera(g)
	check(g.cam.transform!=camera and g.cam.position.distance_to(camera.origin)<.02,"Brief camera motion is bounded")
	g.options["Sound captions"]=false
	sky.tick(g,.1)
	check(not sky.caption,"Optional captions")
	g.options["Quiet drive"]=true
	sky.tick(g,.1)
	check(not sky.running and not sky.plume and not sky.sound,"Quiet drive cancels an active event")
	g.options["Quiet drive"]=false
	g.options["Sudden sounds"]=true
	g.options["Impact flash"]=true
	for seed_value in [6,5]:
		reset_event(seed_value)
		sky=g.skyline
		sky.tick(g,.05)
		check(sky.running and sky.plume.material.get_shader_parameter("trail")==(seed_value==5),"Seeded cinematic variant")
		sky.tick(g,1.15)
		check(sky.sound.playing and sky.heard,"Rumble on delayed cue")
		g.page="board"
		sky.tick(g,.1)
		check(sky.sound.stream_paused,"Menu pauses audio")
		g.page=""
		sky.tick(g,.1)
		check(not sky.sound.stream_paused,"Audio resumes with truck")
		if seed_value==6:
			sky.tick(g,60.)
			sky.tick(g,.5)
			check(not sky.running and not sky.sound and not sky.plume,"Finished cue cannot repeat")
	g.page="board"
	g.action("save_shift")
	check(g.page=="saved_shift" and g.checkpoint.saved.campaign.witnessed,"Save the seen marker")
	var data=g.checkpoint.saved.duplicate(true)
	data.campaign.erase("witnessed")
	check(g.checkpoint.valid(data),"Beta 1 remains readable")
	data.campaign.witnessed=1
	check(not g.checkpoint.valid(data),"Reject invalid marker")
	await unload()
	await setup(key)
	g.action("continue_shift")
	check(g.campaign.active and g.campaign.witnessed and not g.skyline.plume,"Reload cannot reroll an impact")
	g.checkpoint.clear_finished()
	await unload()
	print("Skyline checks ",checks," failures ",failures)
	quit(1 if failures else 0)
