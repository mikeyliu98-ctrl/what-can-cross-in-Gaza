extends Node3D

const DISPLAY = preload("res://fonts/barlowcondensed-BarlowCondensed-Bold.ttf")
var mats = {}
var rng = RandomNumberGenerator.new()
var tires = []
var gate_arms = []
var pots = []
var smoke = []
var palm_mesh
var sky_sun
var sky_environment
var sand = "c1a17f"
var dark = "253a3c"
var teal = "237b79"
var white = "fff4db"
var gold = "ffa43b"

func group(parent, pos = Vector3.ZERO):
	var node = Node3D.new()
	parent.add_child(node)
	node.position = pos
	return node

func material(tint):
	if not mats.has(tint):
		var m = StandardMaterial3D.new()
		m.albedo_color = Color(tint)
		m.roughness = 0.87
		mats[tint] = m
	return mats[tint]

func mesh(parent, geo, pos, tint):
	var n = MeshInstance3D.new()
	n.mesh = geo
	n.material_override = material(tint)
	parent.add_child(n)
	n.position = pos
	return n

func collider(parent, pos, size):
	var c = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = size
	c.shape = shape
	parent.add_child(c)
	c.position = pos

func box(parent,x,y,z,w,h,d,tint,solid=false):
	var b = BoxMesh.new()
	b.size = Vector3(w,h,d)
	var p = Vector3(x,y,z)
	if solid:
		collider(parent,p,b.size)
	return mesh(parent,b,p,tint)

func cylinder(parent,x,y,z,r,h,tint,sides=12,top=1.0):
	var c = CylinderMesh.new()
	c.radial_segments = sides
	c.bottom_radius = r
	c.top_radius = r*top
	c.height = h
	return mesh(parent,c,Vector3(x,y,z),tint)

func sign_text(parent, txt, pos, pixels, tint=white, yaw=0.0):
	var l = Label3D.new()
	l.font = DISPLAY
	l.font_size = 84
	l.pixel_size = pixels/84.0
	l.modulate = Color(tint)
	l.outline_size = 0
	l.text = txt
	l.rotation.y = yaw
	l.position = pos
	parent.add_child(l)
	return l

func crate(parent, id, type):
	var b = RigidBody3D.new()
	parent.add_child(b)
	b.name = id
	b.mass = type.mass
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.74
	b.continuous_cd = true
	b.collision_layer = 2
	b.collision_mask = 3
	box(b,0,0,0,0.84,0.64,0.84,"d69b58",true)
	box(b,0,0.305,0,0.85,0.055,0.85,"ecc485")
	box(b,0,0,0,0.855,0.27,0.855,type.color)
	for x in [-0.31,0.31]:
		box(b,x,0,0,0.058,0.68,0.866,"ffe0ab")
	for i in 4:
		var g = group(b)
		g.rotation.y = i*PI/2
		sign_text(g,type.label,Vector3(0,0,0.43),0.17)
	box(b,0,0.34,0,0.48,0.02,0.48,type.color)
	sign_text(b,id,Vector3(0,0.36,0),0.28).rotation.x = -PI/2
	return b

func truck():
	var profile=preload("res://profile.gd")
	var blue="006da9"
	var b = AnimatableBody3D.new()
	b.sync_to_physics = false
	add_child(b)
	box(b,0,0.81,0.6,2.52,0.22,4.52,"54605c",true)
	box(b,0,0.6,-0.5,1.8,0.28,5.6,dark)
	box(b,0,1.24,-2.62,2.52,1.5,1.88,"f6f7f5",true)
	box(b,0,2.38,-2.62,2.47,0.98,1.84,"274554",true)
	box(b,0,2.93,-2.59,2.63,0.18,2,white)
	box(b,0,1.53,-2.62,2.54,0.24,1.9,blue)
	box(b,0,0.7,-3.62,2.67,0.28,0.26,dark)
	box(b,0,1.1,-3.59,1.32,0.54,0.1,dark)
	box(b,0,0.74,-3.76,0.62,0.17,0.03,gold)
	for i in 4:
		box(b,0,0.93+i*0.12,-3.65,1.21,0.044,0.02,"90a39b")
	box(b,0,2.76,-3.56,2.29,0.14,0.02,"456371")
	box(b,0,2.4,-3.56,0.055,1,0.04,dark)
	for side in [-1,1]:
		box(b,side*0.56,1.99,-3.58,0.75,0.035,0.025,dark).rotation.z=0.12
		box(b,side*1.27,1.38,-3.26,0.04,0.08,0.21,gold)
		for j in 6:
			var a=j*PI/3
			for z in [-2.57,1.75]:
				cylinder(b,side*1.41,0.55+0.22*sin(a),z+0.22*cos(a),0.033,0.04,dark,6).rotation.z=PI/2
	for side in [-1,1]:
		box(b,side*0.99,1.08,-3.587,0.4,0.27,0.08,"ffda8a")
		box(b,side*1.21,2.42,-3.49,0.12,1,0.12,white)
		box(b,side*1.21,2.42,-1.96,0.13,1,0.5,white)
		box(b,side*1.41,2.48,-3.22,0.38,0.055,0.06,dark)
		box(b,side*1.57,2.25,-3.22,0.17,0.44,0.18,dark)
		box(b,side*1.283,1.765,-2.32,0.055,0.06,0.27,dark)
		box(b,side*1.24,1.19,0.6,0.09,0.55,4.48,blue,true)
		box(b,side*1.24,1.48,0.6,0.1,0.06,4.48,"bdd6e0")
		for j in 5:
			box(b,side*1.301,1.17,-1.54+j*1.07,0.044,0.62,0.08,dark)
		for z in [-2.57,1.75]:
			var wheel = group(b,Vector3(side*1.13,0.55,z))
			tires.append(wheel)
			cylinder(wheel,0,0,0,0.56,0.46,"222c33",16).rotation.z = PI/2
			cylinder(wheel,0.24*side,0,0,0.32,0.06,"9aa39e").rotation.z = PI/2
			cylinder(wheel,0.29*side,0,0,0.15,0.09,dark,6).rotation.z = PI/2
		box(b,side,0.74,2.89,0.38,0.15,0.065,"bc4634")
	box(b,0,1.16,2.82,2.54,0.53,0.12,blue,true)
	profile.badge(b,Vector3(0,1.16,2.89),1.01)
	box(b,0,2.37,-1.65,2.31,.92,.07,blue)
	profile.badge(b,Vector3(0,2.37,-1.603),1.78)
	box(b,0,1.63,-3.6,1.31,.55,.084,blue)
	profile.badge(b,Vector3(0,1.63,-3.65),1.12,PI)
	for s in [-1,1]:
		box(b,1.283*s,1.55,-2.62,.06,.71,1.53,blue)
		profile.badge(b,Vector3(1.32*s,1.55,-2.62),1.39,s*PI/2)
		for j in 2:
			profile.badge(b,Vector3(1.304*s,1.19,-1.01+2.14*j),.94,s*PI/2)
	return b

func person(p,variant,gender,style,worker=false):
	var b=preload("res://walker.gd").new()
	b.npc=true
	b.crew=worker
	b.variant=variant
	b.identity.gender=gender
	b.identity.style=style
	b.identity.tone=variant%3
	add_child(b)
	b.position=p
	b.scale=Vector3.ONE*(.93+.024*(variant%5))
	return b

func cart(player):
	var g = group(player,Vector3(0,0,-1.02))
	g.visible=false
	box(g,0,0.22,0,1.04,0.12,1,gold)
	for s in [-1,1]:
		box(g,s*0.39,0.65,0.5,0.065,1.1,0.06,dark)
		for z in [-0.32,0.32]:
			cylinder(g,s*0.4,0.11,z,0.12,0.12,dark).rotation.z=PI/2
	box(g,0,1.17,0.5,0.89,0.09,0.08,gold)
	return g

func belts(b):
	var g=group(b)
	for i in 4:
		var z=-1.03+1.06*i
		box(g,0,1.67,z+0.29,2.7,0.05,0.13,gold)
		for s in [-1,1]:
			box(g,s*1.35,1.28,z+0.29,0.05,0.8,0.13,gold)
	g.visible=false
	return g

var wartime=false

func set_wartime(on):
	# Y in free roam swaps the January 2023 streets for wartime damage
	# reported in 2024 and 2025: craters, rubble, dust and no grid power.
	wartime=on
	preload("res://block.gd").wartime=on
	RenderingServer.global_shader_parameter_set("war",1.0 if on else 0.0)
	get_tree().call_group("war_detail","set","visible",on)
	get_tree().call_group("war_collider","set","disabled",not on)
	if sky_environment:
		sky_environment.adjustment_saturation=.78 if on else 1.01
		if RenderingServer.get_current_rendering_method()=="forward_plus": forward_grade()
	# The wartime layer is only built while it is shown, so rebuild the
	# streamed blocks around the player.
	var city=get_parent()
	if city.get("live") is Dictionary and not city.live.is_empty():
		city.discard_pending()
		for k in city.live:
			city.live[k].queue_free()
		city.live.clear()
		city.nearby_roads.clear()
		city.queue.clear()
		var here=city.truck.position if city.mounted else city.player.position
		city.social_cell=Vector2i.MAX
		city.doorway=[]
		city.cell=Vector2i.MAX
		city.stream(city.point(here),true)
		city.clear_landmark_spawn()

func _unhandled_input(e):
	if sky_environment==null or not e is InputEventKey or not e.pressed or e.echo: return
	var city=get_parent()
	if e.physical_keycode!=KEY_Y or not city.get("mode") in ["","map"]: return
	toggle_layer()

func toggle_layer():
	var city=get_parent()
	set_wartime(not wartime)
	city.progress.set_value("exploration","wartime",wartime)
	city.save_place()
	city.caution("Wartime damage, 2024 to 2025   /   Y  January 2023" if wartime else "January 2023   /   Y  Wartime damage")
	city.ui.queue_redraw()

var daylight_index=0

func set_daylight(index):
	# Morning, midday, sunset and night. Gaza had eight to twelve hours of grid
	# power a day in early 2023, so after dark only some windows are lit.
	sky_sun.rotation_degrees=[Vector3(-26,132,0),Vector3(-62,20,0),Vector3(-12,-63,0),Vector3(-48,-152,0)][index]
	sky_sun.light_color=[Color("ffdda7"),Color("fff1da"),Color("ffac68"),Color("aec9f9")][index]
	sky_sun.light_energy=[1.31,1.45,1.19,.25][index]
	sky_environment.ambient_light_color=[Color("b1c8e3"),Color("caddec"),Color("acb8db"),Color("53698e")][index]
	sky_environment.ambient_light_energy=[.385,.455,.36,.46][index]
	sky_environment.fog_light_color=[Color("c5cec8"),Color("d4dfe2"),Color("e5ad8b"),Color("1d2432")][index]
	sky_environment.fog_density=[.0045,.0042,.0058,.0075][index]
	sky_environment.fog_sun_scatter=[.21,.12,.33,.045][index]
	sky_environment.glow_intensity=[.34,.27,.54,.79][index]
	sky_environment.tonemap_exposure=[.97,.91,1.03,1.16][index]
	RenderingServer.global_shader_parameter_set("sun_source",sky_sun.global_basis.z)
	sky_environment.sky.sky_material.set_shader_parameter("evening",1.0 if index==2 else 0.0)
	sky_environment.sky.sky_material.set_shader_parameter("night",1.0 if index==3 else 0.0)
	RenderingServer.global_shader_parameter_set("night",1.0 if index==3 else 0.0)
	RenderingServer.global_shader_parameter_set("dusk",[0.0,0.0,.55,1.0][index])
	daylight_index=index
	if RenderingServer.get_current_rendering_method()=="forward_plus": forward_grade()

func forward_grade():
	# Forward+ only. The sun is brighter against the filmic curve, the air
	# carries less flat fog and more light-catching dust, and wartime turns
	# the dust to a thick ochre haze of pulverised concrete.
	var i=daylight_index
	var e=sky_environment
	sky_sun.light_energy=[2.1,2.35,1.9,.32][i]
	e.ambient_light_energy=[.5,.55,.46,.55][i]
	e.fog_density=[.0022,.0018,.0028,.0045][i]*(1.4 if wartime else 1.0)
	if not e.volumetric_fog_enabled: e.fog_density*=1.83
	e.volumetric_fog_density=[.003,.003,.006,.004][i]*(1.8 if wartime else 1.0)
	e.fog_sun_scatter=[.07,.05,.14,.02][i]
	e.volumetric_fog_albedo=Color("cdb89a") if wartime else Color("e2dccb")
	e.tonemap_exposure=[.92,.86,.98,1.2][i]
	e.adjustment_contrast=1.12 if wartime else 1.08
	e.adjustment_saturation=.8 if wartime else 1.05

func lighting(coastal=false):
	var sun=DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-26,132,0)
	sun.light_color=Color("ffdcad")
	sun.light_energy=0.93
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=96
	sun.shadow_bias=0.047
	var e=Environment.new()
	e.background_mode=Environment.BG_SKY
	e.sky=Sky.new()
	var sk=PanoramaSkyMaterial.new()
	sk.panorama=preload("res://textures/morning.hdr")
	sk.energy_multiplier=.59
	e.sky.sky_material=sk
	if coastal:
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_split_1=.082
		sun.directional_shadow_split_2=.224
		sun.directional_shadow_split_3=.49
		sun.directional_shadow_blend_splits=true
		sun.directional_shadow_max_distance=118
		sun.directional_shadow_fade_start=.82
		sun.shadow_bias=.027
		sun.shadow_normal_bias=.86
		sun.shadow_blur=1.28
		var sky_shader=ShaderMaterial.new()
		sky_shader.shader=preload("res://coastal.gdshader")
		e.sky.sky_material=sky_shader
		sky_sun=sun
		sky_environment=e
		var saved=get_parent().get("progress")
		if saved: set_wartime(saved.get_value("exploration","wartime",false)==true)
		# Low-roughness glass and the sea pick up the sky. The sky shader is
		# static, so its radiance map only refreshes when the lighting changes.
		e.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
		e.sky.radiance_size=Sky.RADIANCE_SIZE_256
		e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
		e.tonemap_white=5.1
		e.glow_enabled=true
		e.glow_intensity=.32
		e.glow_strength=.9
		e.glow_bloom=.02
		e.glow_hdr_threshold=1.1
		e.glow_blend_mode=Environment.GLOW_BLEND_MODE_SOFTLIGHT
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("ccdbdf")
	e.ambient_light_energy=.42 if coastal else .36
	if not coastal: e.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	e.fog_enabled=true
	e.fog_light_color=Color("c5cec8") if coastal else Color("bbbaaa")
	e.fog_density=.0065 if coastal else .008
	e.fog_sky_affect=.115 if coastal else .22
	e.adjustment_enabled=true
	e.adjustment_saturation=(.78 if wartime else 1.01) if coastal else .77
	e.adjustment_contrast=1.1
	if coastal and RenderingServer.get_current_rendering_method()=="forward_plus":
		# Forward+ only: bounced sunlight (SDFGI), contact occlusion, screen-space
		# reflections on glass and wet stone, and dusty air the sun shines through.
		e.sdfgi_enabled=false
		e.sdfgi_use_occlusion=true
		e.sdfgi_cascades=4
		e.sdfgi_min_cell_size=.25
		e.sdfgi_bounce_feedback=.6
		e.sdfgi_energy=1.1
		e.ssao_enabled=true
		e.ssao_radius=1.4
		e.ssao_intensity=2.4
		e.ssao_power=1.7
		e.ssao_detail=.6
		e.ssr_enabled=false
		e.ssr_max_steps=48
		e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
		e.ambient_light_sky_contribution=.75
		e.ambient_light_energy=.55
		e.tonemap_mode=Environment.TONE_MAPPER_ACES
		e.tonemap_white=6.0
		e.fog_density=.0035
		e.volumetric_fog_enabled=false
		e.volumetric_fog_density=.011
		e.volumetric_fog_albedo=Color("e2dccb")
		e.volumetric_fog_anisotropy=.3
		e.volumetric_fog_length=140
		e.volumetric_fog_sky_affect=.4
		e.adjustment_contrast=1.06
		sun.light_volumetric_fog_energy=1.6
		sun.shadow_blur=1.6
	var env=WorldEnvironment.new()
	env.environment=e
	add_child(env)
	var layer=CanvasLayer.new()
	layer.layer=-1
	# Draw the film layer behind the menus.
	add_child(layer)
	var screen=ColorRect.new()
	screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.material=ShaderMaterial.new()
	screen.material.shader=preload("res://weather.gdshader")
	layer.add_child(screen)

func terrain(obj,texture,tiling):
	# The ground never needs to cast a shadow, and a huge caster spoils the
	# shadow cascades fitting in the Forward+ renderer.
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat=obj.material_override.duplicate()
	mat.albedo_texture=texture
	mat.uv1_triplanar=true
	mat.uv1_scale=Vector3.ONE/tiling
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	obj.material_override=mat

func build(sites):
	rng.seed=1234
	lighting()
	var base=StaticBody3D.new()
	add_child(base)
	terrain(box(base,0,-0.23,-201,240,0.42,630,sand,true),preload("res://textures/sandy_gravel.jpg"),5)
	terrain(box(base,0,-0.01,-207,12,0.02,432,"c5c6bb"),preload("res://textures/worn_asphalt.jpg"),6)
	for i in 109:
		box(self,0,0.012,8-4*i,0.14,0.02,2,white)
	for s in [-1,1]:
		box(self,5.63*s,0.012,-207,0.13,0.02,430,white)
		for i in 37:
			var z=14-i*13
			var x=s*rng.randf_range(24,44)
			building(x,z,rng.randi_range(1,4))
			if i%2==0:
				palm(s*15,z,rng.randf_range(0.65,1.3))
		for i in 120:
			var x=s*rng.randf_range(7,22)
			var z=rng.randf_range(-448,14)
			box(self,x,0.04,z,0.45,0.11,0.27,"bd9d78").rotation.y=x
	for i in 13:
		building(i*9-55,32+rng.randf_range(-3,4),rng.randi_range(2,5))
		building(i*9-55,-464,rng.randi_range(1,5))
	for i in 3:
		station(sites[i],i)
	gate(90,"01    /    CARGO ENTRY")
	gate(335,"02    /    INLAND")
	yard()
	for i in [107,319]:
		board(-6.8,-i,"HOLDING   /   YARD",teal)
		for s in [-1,1]:
			box(self,8*s,0.008,-i,4,0.02,10,"b49a7b")

func board(x,z,label,color):
	var g=group(self,Vector3(x,0,z))
	box(g,0,2.7,0,5.7,1.15,0.16,color)
	for s in [-1,1]:
		box(g,s*2.35,1.1,0,0.12,2.2,0.14,dark)
	sign_text(g,label,Vector3(0,2.7,0.09),0.56)
	sign_text(g,label,Vector3(0,2.7,-0.09),0.56,white,PI)
	return g

func marking(x,z,w,d,tone):
	for s in [-1,1]:
		box(self,x+s*w/2,0.045,z,0.113,0.018,d,tone)
		box(self,x,0.045,z+s*d/2,w,0.018,0.113,tone)

func yard():
	person(Vector3(-7.3,0,-1.7),0,1,0,true).rotation.y=-2.2
	person(Vector3(5,0,3.8),3,0,1,true).rotation.y=.7
	terrain(box(self,0,0.015,0,25,0.026,18,"d3c7b5"),preload("res://textures/concrete_debris.jpg"),7)
	marking(0,-0.4,4.2,8.5,white)
	for side in [-1,1]:
		var color=teal if side<0 else "ba5228"
		marking(6*side,0,3.8,6,color)
		box(self,6*side,0.042,-2.36,3.8,0.014,1.22,color)
		sign_text(self,"READY   /   R" if side<0 else "DRY   /   D",Vector3(6*side,0.06,-2.36),0.72).rotation.x=-PI/2
		for i in 4:
			cone(side*3,-5-i*2.2)
		for i in 5:
			box(self,side*10,0.12,-6+i*3,0.17,0.22,2.7,white)
	warehouse(1,15,0)
	warehouse(-16,1,PI/2)
	palm(-10,9,1.32)
	palm(8,10,1.12)
	tower(13,13)
	for j in 3:
		container_box(13,1.33,4-j*6.5,[teal,"b65436","c9934e"][j])
	container_box(13,4.0,4,"ce724a")
	for i in 7:
		var g=group(self,Vector3(-8.8+i*2.7,0,8))
		box(g,0,0.11,0,2.3,0.19,1.3,"915e38")
		for row in (2 if i%2 else 1):
			for side in [-1,1]:
				box(g,side*0.55,0.73+row*1.04,0,1.05,1.01,1.17,"d39a61")
				box(g,side*0.55,0.73+row*1.04,0,0.15,1.03,1.2,"f1c896")

func warehouse(x,z,yaw):
	var g=group(self,Vector3(x,0,z))
	g.rotation.y=yaw
	terrain(box(g,0,3,0,20,6,8,"dbb077"),preload("res://textures/worn_mossy_plasterwall.jpg"),6)
	for s in [-1,1]:
		box(g,s*5.2,6.65,0,10.8,0.26,9,"526260").rotation.z=-s*0.12
		box(g,s*5.2,6.42,-4.47,10.8,0.32,0.16,"ac5030").rotation.z=-s*0.12
	box(g,0,5.83,0,12,1.29,8,"ca9a6a")
	for i in [-1,0,1]:
		box(g,i*6,2,-4.1,4.7,4.1,0.15,"40504a")
		for j in 7:
			box(g,i*6,3.98-j*0.38,-4.2,4.67,0.36,0.12,"7e887b")
		box(g,i*6,4.9,-4.1,4.7,1,0.2,teal)
		sign_text(g,["SUPPLIES","DISPATCH","STORAGE"][i+1],Vector3(i*6,4.9,-4.22),0.62,white,PI)
	for i in 4:
		box(g,-9+i*6,2.9,-4.12,0.35,5.8,0.32,"f6d69d")

func tower(x,z):
	for sx in [-1,1]:
		for sz in [-1,1]:
			box(self,x+sx*1.4,4,z+sz*1.4,0.31,8,0.31,"967a60")
		box(self,x,5,z+sx*1.4,0.16,4.9,0.19,"967a60").rotation.z=sx*0.6
	cylinder(self,x,8,z,2.6,0.46,"ab7759")
	cylinder(self,x,10,z,2.42,3.68,"e6d5aa")
	cylinder(self,x,9.43,z,2.44,0.75,teal)
	cylinder(self,x,12,z,2.55,0.75,"795c4c",12,0.2)

func container_box(x,y,z,c):
	box(self,x,y,z,2.55,2.65,6,c)
	for i in 14:
		box(self,x,y,z-2.85+i*0.43,2.65,2.55,0.13,c)
	for s in [-1,1]:
		box(self,x+s*0.67,y,z-3.05,0.066,2.5,0.09,"959282")

func building(x,z,n):
	var h=n*3.2
	var c=["e8bd92","b99076","cca68c","e4cdab"][rng.randi()%4]
	terrain(box(self,x,h/2,z,8,h,8,c),preload("res://textures/worn_cracked_plaster.jpg"),5)
	box(self,x,h,z,8.4,0.43,8.4,"dfc5a6")
	cylinder(self,x+1,h+1,z,0.89,1.7,"676968",8)
	for j in n:
		for i in [-1,0,1]:
			var y=j*3.2+1.76
			box(self,x+i*2.5,y,z,1.24,1.66,8.05,"666358")
			box(self,x,y,z+i*2.5,8.05,1.66,1.25,"72695b")

func palm(x,z,scale_factor):
	if not palm_mesh: palm_mesh=preload("res://grove.gd").new().build(true)
	var tree=MeshInstance3D.new()
	tree.mesh=palm_mesh
	tree.position=Vector3(x,0,z)
	tree.scale=Vector3.ONE*scale_factor
	add_child(tree)

func cone(x,z):
	box(self,x,0.08,z,0.53,0.15,0.53,dark)
	cylinder(self,x,0.46,z,0.23,0.8,"e86d2d",8,0.18)
	cylinder(self,x,0.52,z,0.14,0.14,white,8,0.73)

func gate(d,nameplate):
	var z=-d-5
	box(self,0,5.55,z,14,1.47,0.5,teal)
	sign_text(self,nameplate,Vector3(0,5.55,z+0.27),0.86)
	for s in [-1,1]:
		box(self,6.1*s,2.5,z,0.55,5,0.55,white)
		box(self,13*s,1.72,z,13,3.44,1,"b0a58e")
		for i in 8:
			cone(5*s,z+1+2*i)
	var arm=group(self,Vector3(-5.4,1.3,z))
	gate_arms.append(arm)
	box(arm,5.4,0,0,10.8,0.21,0.22,white)
	for i in 11:
		box(arm,i+0.4,0,0,0.49,0.23,0.23,"b6482b")
	marking(0,-d,9.5,9,gold)

func station(s,i):
	var z=-s.km
	var c=[teal,"bb5227","3f6777"][i]
	board(8,z-3.3,s.name.to_upper(),c)
	box(self,7,0.014,z,5,0.02,5,c)
	marking(7,z,5,5,white)
	marking(0,z,9,10,gold)
	sign_text(self,"RECEIVE",Vector3(7,0.056,z+1.6),0.77).rotation.x=-PI/2
	person(Vector3(9.4,0,z-1.6),[2,3,4][i],[0,1,0][i],[1,2,2][i]).rotation.y=PI/2
	for j in 3:
		var g=group(self,Vector3(14,0,z+8*j-8))
		for side in [-1,1]:
			box(g,side*1.6,3.4,0,3.9,0.15,7,white).rotation.z=-side*0.44
			box(g,0,1.35,side*3.25,6.2,2.7,0.13,"eacd98")
			box(g,side*3.08,1.3,0,0.08,2.6,6.5,white)
		box(g,-3.15,1.1,0,0.1,2.2,2.3,c)
	if i==1:
		for j in 2:
			var pot=group(self,Vector3(9.7,0,z+1.4*j))
			cylinder(pot,0,0.45,0,0.54,0.9,dark)
			cylinder(pot,0,1.12,0,0.64,0.6,"a9b5b0")
			cylinder(pot,0,1.43,0,0.53,0.03,"a26841")
			var steam=group(pot)
			pots.append(steam)
			for k in 4:
				cylinder(steam,sin(k*4)*0.27,1.73+k*0.25,0,0.18,0.33,white,7)

func tick(t,book):
	gate_arms[0].visible=book.entry!="Cleared"
	gate_arms[1].visible=book.sites[2].access!="Open"
	for pot in pots:
		pot.visible=book.meals and book.minutes<720 and book.sites[1].access=="Open"
		pot.position.y=sin(t*3)*0.12

func impact(pos):
	var g=group(self,pos)
	var shadow=group(g)
	cylinder(shadow,0,0,0,0.15,2.7,"282b32",7).rotation.z=-0.58
	var flash=box(g,0,1,0,7,6,6,"fff2aa")
	flash.visible=false
	for i in 27:
		var shape=SphereMesh.new()
		shape.radial_segments=7
		shape.rings=4
		shape.radius=rng.randf_range(1.25,2.4)
		shape.height=shape.radius*1.72
		var cloud=mesh(g,shape,Vector3.ZERO,["454548","686664","8a7e6c"][i%3])
		cloud.rotation=Vector3(i,2*i,3*i)
		cloud.visible=false
		smoke.append(cloud)
	return g

func animate_impact(g,t,flashes):
	g.get_child(0).position=Vector3(10,15,0)*(0.88-t)
	g.get_child(0).visible=t<0.88
	g.get_child(1).visible=flashes and t>=0.88 and t<1.03
	for i in smoke.size():
		var age=t-0.88-i*0.044
		var puff=smoke[i]
		puff.visible=age>=0
		puff.scale=Vector3.ONE*clampf(age*3,0.01,1.3)
		puff.position=Vector3(cos(i*7)*(1.2+i*0.08)+i*0.13,0.8+minf(age*4,0.5+i*0.52),sin(i*7)*1.8)

func wreck(p):
	var g=group(self,p)
	box(g,0,0.69,0,2.5,0.56,6.8,"433d36")
	for s in [-1,1]:
		for z in [-2.57,1.75]:
			cylinder(g,1.12*s,0.49,z,0.53,0.52,"211f1e").rotation.z=PI/2
			cylinder(g,1.41*s,0.49,z,0.25,0.04,"4e4b46").rotation.z=PI/2
		box(g,s*1.23,1.16,1.1,0.12,0.6,4.6,"393937").rotation.x=s*0.13
		box(g,s*1.26,1.98,-2.36,0.11,0.67,1.21,"242729")
	box(g,0,2.63,-2.2,2.7,0.14,2.25,"352e2a").rotation.z=-0.18
	box(g,0,1.91,-2.31,2.5,1.3,1.84,"574b3f").rotation.z=-0.18
	for j in 10:
		box(g,sin(j)*3,0.2,cos(j)*4,0.73,0.3,0.57,"423b36").rotation.y=j
