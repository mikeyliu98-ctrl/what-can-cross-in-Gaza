extends MultiMeshInstance3D

# Daylight, reflected skylight and a thin layer of windblown particles share
# the city's existing sun. No simulation textures, secondary cameras or timers.
const MOTES=[0,96,160]
const LAYER=1<<19
var city
var day_sky
var night_sky
var phase=0.
var haze=0.
var last_haze=-1.
var tint=Color.BLACK

func setup(owner_city):
	city=owner_city
	night_sky=city.world.sky_environment.sky.sky_material
	day_sky=ShaderMaterial.new()
	day_sky.shader=preload("res://hospital/day.gdshader")
	day_sky.set_shader_parameter("gamma_output",RenderingServer.get_current_rendering_method()=="gl_compatibility")
	day_sky.set_shader_parameter("clouds",preload("res://textures/old_city_daylight.hdr"))
	layers=LAYER
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	hide()

func grade():
	var env=city.world.sky_environment
	var day=city.daylight
	# The HDR's bright spot follows LIGHT0_DIRECTION. Leave the sky static
	# between preset changes so moving air never rebuilds the radiance map.
	var sky=night_sky if day==3 else day_sky
	sky.set_shader_parameter("evening",1. if day==2 else 0.)
	sky.set_shader_parameter("night",1. if day==3 else 0.)
	if env.sky.sky_material!=sky: env.sky.sky_material=sky
	var forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	# Pale stone across the lane returns a little warm light into cool
	# door recesses. Keep the much colder night fill and the power cuts.
	env.ambient_light_color=[Color("c3d2e0"),Color("d5dfe8"),Color("c2c2d6"),Color("53698e")][day]
	if forward:
		env.ambient_light_sky_contribution=[.53,.61,.41,.42][day]
		env.ambient_light_energy=[.5,.54,.48,.56][day]
		env.tonemap_exposure=[.91,.86,.96,1.18][day]
	else: env.ambient_light_energy=[.45,.48,.415,.46][day]
	tint=[Color("d4d7d0"),Color("d2dfe5"),Color("e5b39a"),Color("253148")][day]
	if city.world.wartime: tint=tint.lerp(Color("d4baa0"),.18 if day!=3 else .015)
	env.fog_light_color=tint
	env.fog_sky_affect=.16
	haze=[.00345,.00285,.0046,.0072][day]*(1.38 if city.world.wartime else 1.)
	env.fog_density=haze
	last_haze=-1.

func _build():
	var mesh=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_custom_data=true
	mesh.mesh=QuadMesh.new()
	mesh.instance_count=MOTES[-1]
	# A private seed keeps dust independent of stories and pedestrian choices.
	var random=RandomNumberGenerator.new()
	random.seed=7221
	for i in mesh.instance_count:
		mesh.set_instance_transform(i,Transform3D.IDENTITY)
		mesh.set_instance_custom_data(i,Color(random.randf(),random.randf(),random.randf(),random.randf()))
	mesh.custom_aabb=AABB(Vector3(-28,-20,-28),Vector3(56,40,56))
	material_override=ShaderMaterial.new()
	material_override.shader=preload("res://street_dust.gdshader")
	multimesh=mesh

func active():
	if not city.shake or city.graphics.tier==0 or city.graphics.factor<.7 or city.daylight==3: return false
	if city.room or not city.world.is_visible_in_tree() or city.get_viewport().disable_3d: return false
	var game=city.shift_game
	if game:
		if not game.options.get("Camera shake",true): return false
		return (city.mode=="shift" and game.page=="") or (city.mode=="" and game.page=="tickets")
	return city.mode==""

func _process(dt):
	if not active():
		if visible:
			hide()
			city.world.sky_environment.fog_density=haze
		return
	if not multimesh: _build()
	if not visible: show()
	var count=MOTES[city.graphics.tier]
	if multimesh.visible_instance_count!=count: multimesh.visible_instance_count=count
	# The camera only moves the culling box. The shader wraps positions in
	# world space, hiding the seams outside the distance fade.
	if position.distance_squared_to(city.camera.position)>144.: position=city.camera.position
	phase+=minf(dt,.1)
	material_override.set_shader_parameter("phase",phase)
	# Slow changes in the air soften the far blocks. Keep the sun direction
	# and the local probe fixed, particularly when waiting at a corner.
	if phase-last_haze>=.2:
		last_haze=phase
		city.world.sky_environment.fog_density=haze*(1.+.037*sin(phase*.112)+.023*sin(phase*.183))
