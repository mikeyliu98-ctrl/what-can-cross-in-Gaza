extends Node3D
# A single bounded block, independent of the atlas streaming queue.
const Sun=preload("res://illumination.gd")
const Door=preload("res://hospital/doors.gd")
const COMPONENTS=[
	preload("res://hospital/facade.gd"),preload("res://hospital/wards.gd"),
	preload("res://hospital/ambulance.gd"),preload("res://hospital/district.gd"),
	preload("res://hospital/garden.gd"),preload("res://hospital/flora.gd")]
const LIGHTS=["Morning","Noon","Golden hour"]
const UP=Vector3.UP
var graphics=preload("res://graphics.gd").new()
var world=preload("res://yard.gd").new()
var player=preload("res://walker.gd").new()
var life=preload("res://hospital/life.gd").new()
var story=preload("res://hospital/postcard.gd").new()
var sounds=preload("res://hospital/sound.gd").new()
var ui=preload("res://hospital/overlay.gd").new()
var camera=Camera3D.new()
var progress=ConfigFile.new()
var journal_path="user://journal.cfg"
var city
var stream_anchor=Vector2.INF
var daylight=0
var gates=[]
var mode="loading"
var load_step=0
var ready_to_walk=false
var heading=0.
var look=.085
var distance=2.68
var frame_fov=54.
var arm=2.68
var near_actor=""
var first_person=false
var show_hud=true
var shake=true
var captions=false
var notice=""
var duration=0.
var elapsed=0.
var last_location=""
var location_time=0.
var card_subject=""
var photo
var performance=preload("res://hospital/performance.gd").new()
var detail=preload("res://hospital/detail.gd").new()
var reflections=preload("res://hospital/reflections.gd").new()
var garden
var wards
var probes=[]
var optics=CameraAttributesPractical.new()
var bounce=OmniLight3D.new()
var eye_level=1.55
var portrait=0.
var inside=false
var photo_saved=false
var capture_busy=false
var last_occlusion=false
var last_frame_usec=0

func _ready():
	ui.visit=self
	add_child(ui)
	add_child(world)
	get_viewport().disable_3d=true
	# Keep the atlas date, pins and journal intact even if the player changes
	# graphics here. The hospital is always shown in its January interpretation.
	world.lighting(true)
	var sky=ShaderMaterial.new()
	sky.shader=preload("res://hospital/day.gdshader")
	sky.set_shader_parameter("gamma_output",RenderingServer.get_current_rendering_method()=="gl_compatibility")
	sky.set_shader_parameter("clouds",preload("res://textures/old_city_daylight.hdr"))
	world.sky_environment.sky.sky_material=sky
	add_child(reflections)
	world.set_process_unhandled_input(false)
	if city:
		# Share the live journal only after setting up the January lighting.
		# A visit never changes the map layer or the driver’s stored position.
		progress=city.progress
		story.restore(progress)
	else: progress.load(journal_path)
	var settings=ConfigFile.new()
	settings.load("user://settings.cfg")
	shake=settings.get_value("effects","Camera shake",true)
	captions=settings.get_value("effects","Sound captions",false)
	graphics.setup(self,true)
	last_occlusion=get_viewport().use_occlusion_culling
	get_viewport().use_occlusion_culling=true
	add_child(camera)
	camera.near=.045
	camera.attributes=optics
	optics.dof_blur_amount=.065
	var ground=StaticBody3D.new()
	world.add_child(ground)
	world.collider(ground,Vector3(0,-.26,-3),Vector3(82,.52,88))
	for s in [-1,1]:
		world.collider(ground,Vector3(s*40.3,1.5,-3),Vector3(.6,3,86))
		world.collider(ground,Vector3(0,1.5,-3+s*43.3),Vector3(80,3,.6))
	# Keep occluders inside opaque geometry. Leave both glass portals open
	# to the renderer from either end of the hall.
	for s in [-1,1]:
		for z in [0,-24]:
			occluder(Vector3(s*10.1,.42,z),Vector3(15.6,.81,.12))
		occluder(Vector3(s*8,2.1,-5.85),Vector3(.1,4.1,11.1))
		occluder(Vector3(s*8,2.1,-19.15),Vector3(.1,4.1,9.1))
	# Solid piers between the glazed bays, and lintels above them.
	for z in [0.,-24.]:
		occluder(Vector3(0,3.72,z),Vector3(35.9,.85,.18))
		for s in [-1,1]:
			for pier in [[3.06,2.01],[7.,2.15],[11.,2.15],[14.5,1.16],[17.4,.95]]:
				occluder(Vector3(pier[0]*s,1.67,z),Vector3(pier[1],3.24,.14))
	occluder(Vector3(0,5.75,-12),Vector3(34.8,2.75,22.7))
	for part in COMPONENTS:
		await get_tree().process_frame
		var node=part.new()
		world.add_child(node)
		if part==preload("res://hospital/ambulance.gd"): node.position=Vector3(7,0,8)
		if part==preload("res://hospital/garden.gd"): garden=node
		node.build()
		bind_transport(node)
		detail.prepare(node)
		if part==preload("res://hospital/wards.gd"): wards=node
		if node==wards: reflective_objects(node,16)
		if node==garden: reflective_objects(node,32)
		if part==preload("res://hospital/facade.gd"): reflective_objects(node,16|32)
		load_step+=1
		ui.queue_redraw()
	await get_tree().process_frame
	add_child(sounds)
	garden.add_child(preload("res://hospital/spray.gd").new())
	for z in [0,-24]:
		var door=Door.new()
		world.add_child(door)
		door.position.z=z
		door.build(sounds.door)
		reflective_objects(door,16|32)
		gates.append(door)
	load_step+=1
	ui.queue_redraw()
	await get_tree().process_frame
	add_child(player)
	player.collision_mask=5
	# Keep the arrival aligned with the clear width of BOTH sliding
	# doorways. The shoulder offset belongs to the camera alone.
	player.position=Vector3(0,.01,24.5)
	var light=Sun.new()
	world.add_child(light)
	light.contact(player,1.2,.92,.065)
	add_child(life)
	life.build(player,sounds)
	add_child(bounce)
	bounce.visible=false
	bounce.light_cull_mask=8
	bounce.light_color=Color("ffe5ca")
	bounce.light_specular=.29
	bounce.light_size=.47
	bounce.omni_range=3.
	for actor in life.actors.values():
		for mesh in actor.figure.parts.values(): mesh.layers|=8
	for person in life.actors.values()+life.visitors:
		person.collision_layer=4
		light.contact(person,1.15,.85,.063)
	reflective_objects(life,16|32)
	reflective_objects(player,16|32)
	tune_light()
	load_step+=1
	get_viewport().disable_3d=false
	follow(.016)
	ui.queue_redraw()
	await get_tree().process_frame
	set_mode("walk")
	ready_to_walk=true

func bind_transport(group):
	# A private copy keeps the atlas and other landmark materials untouched.
	var copies={}
	for mesh in group.find_children("*","MeshInstance3D",true,false):
		var mat=mesh.material_override
		if not (mat is ShaderMaterial and mat.shader): continue
		var shader=mat.shader.resource_path
		if shader in ["res://masonry.gdshader","res://stone.gdshader"]:
			if not copies.has(mat): copies[mat]=mat.duplicate()
			mat=copies[mat]
			mesh.material_override=mat
		elif shader not in ["res://hospital/medical.gdshader","res://hospital/medical_joinery.gdshader","res://hospital/block_paving.gdshader"]:
			continue
		mat.set_shader_parameter("diffuse_field",preload("res://hospital/bounce.png"))
		mat.set_shader_parameter("use_transport",true)

func reflective_objects(group,mask):
	for mesh in group.find_children("*","GeometryInstance3D",true,false):
		if mesh.layers & 1 and not mesh is Label3D: mesh.layers|=mask

func occluder(centre,size):
	var blocker=OccluderInstance3D.new()
	blocker.occluder=BoxOccluder3D.new()
	blocker.occluder.size=size
	blocker.position=centre
	world.add_child(blocker)

func tune_light():
	world.set_daylight(daylight)
	var sun=world.sky_sun
	# Warm grazing light across the portico, high light in the gardens and
	# one late view with sunlight falling into the hall from the rear.
	sun.rotation_degrees=[Vector3(-39,36,0),Vector3(-65,-22,0),Vector3(-19,-127,0)][daylight]
	RenderingServer.global_shader_parameter_set("sun_source",sun.global_basis.z)
	sun.shadow_normal_bias=.55
	sun.shadow_bias=.038
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		world.sky_environment.tonemap_exposure*=.86
		world.sky_environment.adjustment_saturation=.965
		world.sky_environment.fog_sky_affect=.20
		world.sky_environment.ambient_light_energy*=.90
		world.sky_environment.fog_density*=.84
	detail.apply(graphics.tier,life.actors.values()+life.visitors)
	detail.update(player.global_position,graphics.tier)
	sun.directional_shadow_max_distance=[32.,46.,56.][graphics.tier]
	camera.far=154.
	for probe in probes: probe.queue_free()
	probes.clear()
	if graphics.tier>0 and RenderingServer.get_current_rendering_method()=="forward_plus":
		probes.append(Sun.capture(world,Vector3(0,1.95,-12),Vector3(16,4.15,24.5),world.sky_environment,true))
		# Forecourt stone, gate and trees reflect in ambulance paint and glass.
		probes.append(Sun.capture(world,Vector3(1,2.4,6),Vector3(34,12,17),world.sky_environment))
		for p in probes:
			p.cull_mask=3
			p.intensity=.76
	reflections.setup(garden.pool_surface,wards.terrazzo,world.sky_environment,graphics.tier)

func _exit_tree():
	graphics.restore(get_viewport())
	get_viewport().use_occlusion_culling=last_occlusion
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func save_place():
	if progress.save(journal_path)!=OK: caution("Could not save your graphics preference.")

func caution(text):
	notice=text
	duration=3.5
	ui.queue_redraw()

func set_mode(next):
	last_frame_usec=0
	mode=next
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if mode in ["pause","results"] else Input.MOUSE_MODE_CAPTURED
	if ready_to_walk:
		life.process_mode=Node.PROCESS_MODE_DISABLED if mode in ["pause","results"] else Node.PROCESS_MODE_INHERIT
		sounds.process_mode=life.process_mode
	ui.queue_redraw()

func location():
	var p=player.position
	if p.z>=15.5: return "The market street"
	if p.z>=0.: return "Hospital forecourt"
	if p.z<=-24.: return "The courtyard garden"
	if absf(p.x)>18.: return "The garden path"
	if p.x< -8.: return "Examination room"
	if p.x>8.: return "Pharmacy"
	if p.z< -15.: return "Garden gallery"
	return "Reception"

func nearby():
	near_actor=""
	var best=3.35
	for id in life.actors:
		var actor=life.get_actor(id)
		var d=actor.position.distance_to(player.position)
		if d>=best: continue
		var ray=PhysicsRayQueryParameters3D.create(player.position+UP*1.52,actor.position+UP*1.52,1)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			near_actor=id
			best=d

func speak():
	if near_actor=="": return
	duration=0.
	story.begin(near_actor)
	var actor=life.get_actor(near_actor)
	eye_level=actor.figure.skeleton.get_bone_global_rest(actor.figure.bone.head).origin.y+.08
	bounce.visible=true
	life.set_speaker(near_actor,story.lines[0][1])
	var target=life.get_actor(near_actor).position-player.position
	heading=atan2(-target.x,-target.z)
	player.rotation.y=heading
	look=-.065
	set_mode("talk")

func end_talk():
	bounce.visible=false
	life.set_speaker("")
	story.speaker=""
	set_mode("walk")

func next_line():
	var finished=story.delivered
	if story.advance():
		end_talk()
		if city: store_postcard()
		if not finished and story.delivered: caution("Salma’s postcard   ·   Delivered")
	else: life.set_speaker(story.speaker,story.lines[story.turn][1])
	ui.queue_redraw()

func frame_photo():
	if inside:
		caution("Please keep the rooms private. Take a picture outside.")
		return
	duration=0.
	set_mode("photo")
	follow(.016)

func take_picture():
	if capture_busy or mode!="photo": return
	capture_busy=true
	card_subject=framed()
	ui.hide()
	# Wait for a complete frame without the viewfinder, even on a slow GPU.
	if DisplayServer.get_name()!="headless":
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image=get_viewport().get_texture().get_image()
		if image and not image.is_empty(): photo=ImageTexture.create_from_image(image)
	ui.show()
	sounds.shutter.play()
	photo_saved=false
	capture_busy=false
	set_mode("review")

func framed():
	if player.position.z> -24.3: return ""
	return story.framed(camera)

func keep_photo():
	if card_subject!="" and not story.delivered:
		story.keep(card_subject,photo)
		if city: store_postcard()
		caution("Picture for Salma   ·   Return to reception")
	else: caution("Photo kept   ·   P   View latest picture")
	set_mode("walk")

func store_postcard():
	progress.set_value("exploration","postcard",story.record())
	if progress.save(journal_path)!=OK: caution("Couldn’t save postcard progress.")

func save_photo():
	if not photo or photo_saved: return
	var dir=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("What Can Cross")
	var name="Al-Ahli-"+Time.get_datetime_string_from_system().replace(":","-")+".png"
	if DirAccess.make_dir_recursive_absolute(dir)==OK and photo.get_image().save_png(dir.path_join(name))==OK:
		photo_saved=true
	else: caution("Could not save to Pictures. Check folder access.")

func _input(e):
	if not ready_to_walk or capture_busy: return
	if e is InputEventMouseMotion and mode in ["walk","photo"]:
		var factor=frame_fov/74. if mode=="photo" else 1.
		heading-=e.relative.x*.003*factor
		look=clampf(look-e.relative.y*.0027*factor,-1.16,1.12)
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_LEFT:
			if mode=="talk": next_line()
			elif mode=="photo": take_picture()
			elif mode=="pause": ui.click(e.position)
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var step=-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1
			if mode=="walk": distance=clampf(distance+step*.4,1.22,4.)
			elif mode=="photo": frame_fov=clampf(frame_fov+step*4,24,80)
	if not e is InputEventKey or not e.pressed or e.echo: return
	var key=e.physical_keycode
	match mode:
		"measure":
			if key==KEY_ESCAPE: performance.finish(self,false)
			return
		"results":
			if key in [KEY_ESCAPE,KEY_ENTER,KEY_SPACE]: set_mode("walk")
			elif key==KEY_B: performance.start(self)
			return
		"pause":
			match key:
				KEY_B: performance.start(self)
				KEY_ESCAPE,KEY_ENTER,KEY_SPACE: set_mode("walk")
				KEY_Q: leave("res://mission.tscn")
				KEY_M: leave("res://city.tscn")
			return
		"talk":
			if key==KEY_ESCAPE: end_talk()
			elif key in [KEY_E,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]: next_line()
			return
		"review":
			match key:
				KEY_SPACE,KEY_ENTER,KEY_E: keep_photo()
				KEY_R: frame_photo()
				KEY_S: save_photo()
				KEY_ESCAPE: set_mode("walk")
			return
	if key==KEY_G:
		graphics.cycle(self)
		tune_light()
	if key==KEY_L:
		daylight=(daylight+1)%3
		tune_light()
		caution(LIGHTS[daylight])
	if key==KEY_I: graphics.stats=not graphics.stats
	if mode=="photo":
		match key:
			KEY_SPACE,KEY_E,KEY_ENTER: take_picture()
			KEY_C,KEY_ESCAPE: set_mode("walk")
			KEY_EQUAL,KEY_PLUS,KEY_KP_ADD: frame_fov=maxf(24,frame_fov-4)
			KEY_MINUS,KEY_KP_SUBTRACT: frame_fov=minf(80,frame_fov+4)
		return
	match key:
		KEY_ESCAPE: set_mode("pause")
		KEY_M: leave("res://city.tscn")
		KEY_H: show_hud=not show_hud
		KEY_E,KEY_ENTER: speak()
		KEY_V: first_person=not first_person
		KEY_C: frame_photo()
		KEY_P:
			if photo: set_mode("review")
			else: caution("C   Open the camera outdoors")

func leave(path):
	if city:
		# Restore after this input event so the same M cannot reopen the map.
		get_viewport().set_input_as_handled()
		ready_to_walk=false
		city.finish_hospital.call_deferred(path=="res://mission.tscn")
	else: get_tree().change_scene_to_file(path)

func exit_label():
	return "Return to the street" if city and city.hospital_return=="" else "City atlas"

func axis(a,b):
	return float(Input.is_physical_key_pressed(a))-float(Input.is_physical_key_pressed(b))

func _physics_process(dt):
	if not ready_to_walk or mode in ["pause","measure","results"] or capture_busy: return
	duration=maxf(0.,duration-dt)
	if mode=="review":
		ui.queue_redraw()
		return
	elapsed+=dt
	location_time=maxf(0.,location_time-dt)
	if mode in ["walk","photo"]:
		var speed=frame_fov/60. if mode=="photo" else 1.
		heading+=axis(KEY_LEFT,KEY_RIGHT)*dt*1.86*speed
		look=clampf(look+axis(KEY_UP,KEY_DOWN)*dt*1.28*speed,-1.16,1.12)
	var direction=Vector3.ZERO
	if mode=="walk":
		direction=Vector3(axis(KEY_D,KEY_A),0,axis(KEY_S,KEY_W)).normalized().rotated(UP,heading)
	var pace=5.1 if Input.is_physical_key_pressed(KEY_SHIFT) else 2.45
	move(direction*pace,dt)
	follow(dt)
	nearby()
	ui.queue_redraw()

func move(motion,dt):
	var old=player.position
	for gate in gates:
		var opening=gate.opening
		gate.advance(old,dt)
		if captions and opening!=gate.opening: caution("[Glass doors sliding]")
	if motion.length_squared()>.01:
		player.rotation.y=lerp_angle(player.rotation.y,atan2(-motion.x,-motion.z),minf(1.,dt*13.))
	player.velocity=motion-UP*2.7
	player.move_and_slide()
	var travelled=Vector2(player.position.x-old.x,player.position.z-old.z).length()
	player.animate(dt,travelled/dt)
	var p=player.position
	inside=absf(p.x)<18. and p.z<0. and p.z> -24.
	sounds.update(p,inside,travelled,dt)
	if location()!=last_location:
		last_location=location()
		location_time=3.

func follow(dt):
	var pivot=player.position+UP*1.53
	var aim=Basis(UP,heading)*Basis(Vector3.RIGHT,look)
	var eye_view=mode=="photo" or (first_person and mode!="talk")
	var shoulder=.57
	# Use signed clearance to all four sides. The framing settles over a
	# few steps instead of switching lenses on a single threshold frame.
	var p=player.position
	var clearance=minf(18.-absf(p.x),minf(-p.z,p.z+24.))
	var interior_blend=smoothstep(-1.25,1.25,clearance)
	var range_m=lerpf(distance,minf(distance,1.79),interior_blend)
	portrait=lerpf(portrait,float(mode=="talk"),1.-exp(-dt*9.)) if shake else float(mode=="talk")
	if mode=="talk": range_m=.38
	arm=lerpf(arm,range_m,1.-exp(-dt*7.)) if shake else range_m
	var eye=pivot+aim.z*arm+aim.x*shoulder+UP*.19
	if eye_view: eye=pivot+UP*.09
	else:
		eye.y=maxf(.42,eye.y)
		var ray=PhysicsRayQueryParameters3D.create(pivot,eye,1)
		var hit=get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty(): eye=hit.position.move_toward(pivot,.19)
	camera.position=eye
	player.visible=not eye_view and pivot.distance_to(eye)>.53
	if mode=="talk":
		var target=life.get_actor(story.speaker).position+UP*(eye_level-.148)
		aim=Basis.looking_at(target-eye,UP)
		bounce.position=target+aim.z*.91+aim.x*.68+UP*.61
		bounce.light_energy=portrait*(1.17 if inside else .87)
	camera.basis=aim
	optics.dof_blur_far_enabled=mode=="talk" and graphics.tier>0 and RenderingServer.get_current_rendering_method()=="forward_plus"
	if optics.dof_blur_far_enabled:
		optics.dof_blur_far_distance=eye.distance_to(life.get_actor(story.speaker).position+UP*1.5)+.2
		optics.dof_blur_far_transition=6.5
	var fov=67. if eye_view else lerpf(55.,64.,interior_blend)
	if mode=="photo": fov=frame_fov
	elif mode=="talk":
		var d=eye.distance_to(life.get_actor(story.speaker).position+UP*eye_level)
		fov=lerpf(fov,clampf(rad_to_deg(2.*atan(.413/d)),14.,45.),portrait)
	camera.fov=fov

func _process(dt):
	if not ready_to_walk or mode not in ["walk","talk","photo","measure"]: return
	var now=Time.get_ticks_usec()
	if mode=="measure":
		performance.advance(self,now)
		if mode!="measure": return
	detail.update(camera.global_position,graphics.tier)
	var hall_allowed=mode in ["walk","measure"] and (graphics.tier==2 or graphics.factor>.75)
	var refreshed=reflections.update(camera,graphics.tier,dt,hall_allowed,mode=="photo")
	if mode=="measure": performance.mirror_requested=refreshed
	# The engine can clamp the simulation delta under pressure. Use wall
	# time for adaptation, excluding the gap across a pause or the shutter.
	if last_frame_usec and mode!="photo":
		graphics.sample(get_viewport(),(now-last_frame_usec)/1000000.)
	last_frame_usec=now
