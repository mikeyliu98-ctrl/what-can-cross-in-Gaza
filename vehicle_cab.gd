extends Node3D

# Attach to the forward camera. The exterior body stays on the road and
# still owns collision. None of these parts participate in physics or shadows.
const Trim=preload("res://vehicle_trim.gd")
const Parts=preload("res://vehicle_cockpit.gd")
const Profile=preload("res://profile.gd")
const LAYER=1<<18
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
var shell
var wheel
var arms=[]
var tach
var speedo
var display
var gear_label
var cue
var mirror
var view
var rear
var age=0.
var ping=0.
var last_frame=-1
var last_tier=-1
var last_reverse=false
var sampled=Transform3D.IDENTITY
var clearance=Vector3.ONE
var feeds=0
var last_kph=-1
var last_gear=-2
var last_turn=INF
var state
var material=ShaderMaterial.new()

func _ready():
	hide()
	process_physics_priority=100
	visibility_changed.connect(_visibility)
	set_physics_process(false)

func _visibility():
	set_physics_process(visible)
	if not visible:
		if view: view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		last_tier=-1

func _physics_process(_dt):
	# A cut to a passenger, a conversation, or a pause can bypass the
	# normal camera switch. Any of them must still stop the inset view.
	if last_frame!=Engine.get_physics_frames(): hide()

func _label(pos,text,size,tint):
	var label=Label3D.new()
	label.font=preload("res://fonts/barlowcondensed-BarlowCondensed-Bold.ttf")
	label.text=text
	label.font_size=size*2
	label.pixel_size=.5
	label.outline_size=0
	label.modulate=tint
	label.position=pos
	label.no_depth_test=false
	label.layers=LAYER
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.add_child(label)
	return label

func _needle(p):
	var m=Trim.new()
	m.line(-Y*15,Y*64,4,Parts.ORANGE)
	m.line(-Y*15,Y*58,1.5,Parts.LIGHT)
	var n=m.finish(shell,material)
	n.position=p+Z*5
	return n

func _build():
	var city=get_parent().get_parent()
	state=city.get("vehicle")
	var profile=city.player.identity if city.get("player") else Profile.new()
	var tone=Profile.TONES[profile.tone]
	material.shader=preload("res://vehicle_trim.gdshader")
	shell=Node3D.new()
	add_child(shell)
	# Compress near-field depth while keeping projection and occlusion
	# shared by the hands, instrument dials, glass and printed markings.
	shell.scale=Vector3.ONE*.00030
	var m=Trim.new()
	Parts.surround(m)
	Parts.cluster(m)
	m.finish(shell,material)
	var hub=Node3D.new()
	hub.position=Parts.CENTER
	hub.rotation.x=-.41
	shell.add_child(hub)
	m=Trim.new()
	Parts.wheel(m)
	for s in [-1,1]:
		Parts.hand(m,s,tone)
		var sleeve=Trim.new()
		Parts.sleeve(sleeve,s,tone)
		arms.append(sleeve.finish(shell,material))
	wheel=m.finish(hub,material)
	tach=_needle(Parts.TACH)
	speedo=_needle(Parts.SPEED)
	display=_label(Parts.DISPLAY+Z*7+Y*15,"0",43,Color("dff9e7"))
	gear_label=_label(Parts.DISPLAY+Z*7-Y*29-X*20,"N",23,Color("ffbb65"))
	_label(Parts.DISPLAY+Z*7-Y*29+X*14,"km/h",16,Color("9bcfc7"))
	_label(Parts.TACH+Z*7-Y*41,"×1000",13,Color("cde6e1"))
	_label(Parts.SPEED+Z*7-Y*41,"km/h",13,Color("cde6e1"))
	mirror=ShaderMaterial.new()
	mirror.shader=preload("res://vehicle_mirror.gdshader")
	var glass=MeshInstance3D.new()
	glass.mesh=QuadMesh.new()
	glass.mesh.size=Vector2(268,77)
	glass.material_override=mirror
	glass.position=Parts.MIRROR+Z*5
	glass.layers=LAYER
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.add_child(glass)
	cue=_label(Parts.MIRROR+Z*6+Y*9,"HOLD Q    /    REAR VIEW",18,Color("c0dad9"))

func _arms(angle):
	wheel.rotation.z=angle
	for i in 2:
		var s=-1. if i==0 else 1.
		var wrist=wheel.get_parent().transform*wheel.transform*(Parts.WRIST*Vector3(s,1.,1.))
		var elbow=Vector3(s*329.-63.,-592,29)
		var axis=(wrist-elbow).normalized()
		var right=axis.cross(Z).normalized()
		arms[i].transform=Transform3D(Basis(right,axis,right.cross(axis)),wrist)

func _start_view():
	view=SubViewport.new()
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	view.positional_shadow_atlas_size=0
	view.mesh_lod_threshold=6.
	view.process_mode=Node.PROCESS_MODE_DISABLED
	view.size=Vector2i(256,74)
	add_child(view)
	rear=Camera3D.new()
	rear.near=.12
	rear.far=39.
	rear.keep_aspect=Camera3D.KEEP_WIDTH
	rear.fov=102.
	# Exclude the mirror plane, hands and labels, including on OpenGL.
	rear.cull_mask=1
	view.add_child(rear)
	mirror.set_shader_parameter("camera_image",view.get_texture())

func _sense(truck):
	# Sample the width of the tailgate in three zones. A short ray works
	# even where a very close object has fallen below the mirror's lens.
	var query=PhysicsRayQueryParameters3D.new()
	query.collision_mask=5
	query.exclude=[truck.get_rid()]
	var space=truck.get_world_3d().direct_space_state
	for i in 3:
		query.from=truck.to_global(Vector3((i-1)*1.08,.87,2.85))
		query.to=query.from+truck.global_basis.z*6.
		var hit=space.intersect_ray(query)
		clearance[i]=1. if hit.is_empty() else query.from.distance_to(hit.position)/6.
	mirror.set_shader_parameter("clearance",clearance)

func _rear_view(truck,speed,turn,tier,dt):
	var backing=speed<-.04
	var changed=last_tier!=tier or last_reverse!=backing
	var live=tier>0
	if changed:
		if live and not view: _start_view()
		if view: view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		cue.visible=not live
		cue.text="R     /     HOLD Q" if backing else "HOLD Q    /    REAR VIEW"
		cue.position.y=Parts.MIRROR.y+(28. if backing else 9.)
		mirror.set_shader_parameter("feed",live)
		mirror.set_shader_parameter("backing",backing)
		last_tier=tier
		last_reverse=backing
	if backing: mirror.set_shader_parameter("steering",turn)
	ping-=dt
	if (backing or not live) and (changed or ping<=0.):
		_sense(truck)
		ping=.09 if backing else .25
	if not live: return
	age+=dt
	var pose=truck.global_transform
	var cut=pose.origin.distance_squared_to(sampled.origin)>9. or pose.basis.z.dot(sampled.basis.z)<.94
	var period=(.083 if backing else .125) if absf(speed)>.03 else .33
	if tier==2: period*=.7
	if not changed and not cut and age<period: return
	# Keep daylight and fog in step with the main view without paying
	# for a second set of screen-space passes or rebuilding on gear shifts.
	var env=truck.get_world_3d().environment
	var sky=rear.environment
	if env and (not sky or sky.ambient_light_color!=env.ambient_light_color or sky.fog_density!=env.fog_density):
		sky=env.duplicate()
		sky.ssr_enabled=false
		sky.ssao_enabled=false
		sky.ssil_enabled=false
		sky.volumetric_fog_enabled=false
		sky.sdfgi_enabled=false
		sky.glow_enabled=false
		rear.environment=sky
	age=0.
	feeds+=1
	sampled=pose
	rear.global_position=pose*Vector3(0,2.28,3.04)
	rear.look_at(pose*Vector3(0,.71,6.06 if backing else 10.71))
	view.render_target_update_mode=SubViewport.UPDATE_ONCE

func drive(truck,speed,steer,tier,dt=1./60.):
	if not shell: _build()
	last_frame=Engine.get_physics_frames()
	show()
	var kph=absf(speed)*3.6
	var revs=state.rpm if state else 765.+kph*44.
	var gear=state.gear if state else (-1 if speed<-.04 else 1 if speed>.04 else 0)
	speedo.rotation.z=2.14-4.28*minf(1.,kph/60.)
	tach.rotation.z=2.14-4.28*clampf(revs/4000.,0.,1.)
	if last_kph!=roundi(kph):
		last_kph=roundi(kph)
		display.text=str(last_kph)
	if last_gear!=gear:
		last_gear=gear
		gear_label.text="R" if gear<0 else ("N" if gear==0 else "D"+str(gear))
	var turn=clampf(steer,-1.,1.)
	if last_turn!=turn:
		last_turn=turn
		_arms(turn*.84)
	_rear_view(truck,speed,turn,tier,dt)
