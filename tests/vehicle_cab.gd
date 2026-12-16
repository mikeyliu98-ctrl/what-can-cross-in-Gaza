extends SceneTree

var checks=0
var failed=0
var city
var journal="user://cab-%d.cfg"%OS.get_process_id()
var output=OS.get_environment("WCC_CAPTURES")

func _initialize(): call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		push_error(label)
		failed+=1
	return ok

func key(code,down):
	var event=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func press(code):
	key(code,true)
	key(code,false)

func settle(label=""):
	for i in 4: await process_frame
	if label and output and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join(label+".png"))

func exercise():
	city=load("res://city.tscn").instantiate()
	city.journal_path=journal
	root.add_child(city)
	current_scene=city
	var cab=city.cab
	var truck=city.truck
	var camera=city.camera
	check(not cab.visible and not cab.shell and not cab.view,"Walking loads no cab meshes or rear viewport")
	city.graphics.tier=0
	city.graphics.apply(city)
	city.close_map()
	city.mounted=true
	truck.transform=preload("res://dispatch_route.gd").new().frame(5)
	truck.show()
	city.drive_yaw=truck.rotation.y
	city.player.hide()
	city.player.collision_layer=0
	city.stream(city.point(truck.position),true)
	await settle()
	press(KEY_V)
	await settle("cab-air")
	if not check(cab.visible and cab.wheel and camera.fov==71,"Enter the cab from Explore"): return
	check(cab.cue.visible and not cab.view,"Air has no second render target")
	check(cab.display.text=="0" and cab.gear_label.text=="N","Stopped truck reads neutral")
	var rest=cab.tach.rotation.z
	var before=cab.arms[0].position
	key(KEY_Q,true)
	await settle()
	check(not cab.visible and camera.fov==78.,"Q clears the cab for a full rear view")
	key(KEY_Q,false)
	city.graphics.tier=1
	city.graphics.apply(city)
	await settle("cab-mirror")
	if not check(cab.visible and cab.rear and not cab.cue.visible,"Release Q into the same view"): return
	check(cab.view.size.x<=320 and cab.view.size.y<=100 and not (cab.rear.cull_mask & cab.LAYER),"The inset cannot recursively sample the cab")
	check(cab.rear.global_basis.z.dot(truck.global_basis.z)<-.86,"Camera looks back past the tailgate")
	key(KEY_A,true)
	key(KEY_W,true)
	await settle("cab-steering")
	check(cab.wheel.rotation.z>0. and cab.arms[0].position.distance_to(before)>1.,"Driver’s hand and cuff follow the actual turn")
	check(cab.tach.rotation.z<rest and cab.gear_label.text.begins_with("D"),"Transmission drives the tachometer and gear")
	key(KEY_A,false)
	key(KEY_W,false)
	press(KEY_V)
	await settle()
	check(not cab.visible and cab.view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"Chase mode disables every mirror pass")
	# Isolate the sensor test above the terrain. Park a narrow obstacle just
	# behind the left corner of the tailgate.
	city.set_physics_process(false)
	truck.transform=Transform3D(Basis.IDENTITY,Vector3(0,200,0))
	var post=StaticBody3D.new()
	city.add_child(post)
	post.position=truck.to_global(Vector3(-1.08,.87,3.54))
	var collider=CollisionShape3D.new()
	collider.shape=BoxShape3D.new()
	collider.shape.size=Vector3(.34,1.,.34)
	post.add_child(collider)
	await settle()
	city.vehicle.gear=-1
	city.vehicle.rpm=1700
	var requests=cab.feeds
	for i in 60: cab.drive(truck,-3.6,-.6,0)
	check(cab.clearance.x<.18 and cab.clearance.y==1. and cab.clearance.z==1.,"Proximity warning matches the near corner")
	check(cab.feeds==requests and cab.gear_label.text=="R" and cab.display.text=="13","Air keeps the reversing aid and correct signed gear")
	for i in 60: cab.drive(truck,-3.6,-.6,1)
	var reverse=cab.feeds-requests
	check(reverse>=9 and reverse<=13 and cab.mirror.get_shader_parameter("backing"),"Reverse shows guidance with a bounded refresh rate")
	requests=cab.feeds
	for i in 60: cab.drive(truck,8.,0.,1)
	check(cab.feeds-requests<reverse and cab.feeds-requests<=9,"Forward view spends less time on the mirror")
	requests=cab.feeds
	for i in 60: cab.drive(truck,0.,0.,1)
	check(cab.feeds-requests<=4,"Stationary mirror refreshes only a few times per second")
	truck.position.x+=10.
	cab.drive(truck,0.,0.,1)
	check(cab.sampled.origin==truck.global_position,"A teleport never retains a stale rear view")
	await settle()
	check(not cab.visible and not cab.is_physics_processing(),"Stop the cab automatically if the director cuts away")

func run():
	await exercise()
	if city: city.queue_free()
	# Fixed-FPS simulation can outrun the audio mixer. Let the diesel
	# and fan loops release before the test exits.
	for i in 8:
		await process_frame
		OS.delay_msec(15)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	print("Cab checks ",checks," failures ",failed)
	quit(1 if failed else 0)
