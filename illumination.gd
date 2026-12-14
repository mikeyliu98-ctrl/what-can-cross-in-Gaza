extends Node3D

# Capture nearby geometry from within the street. Reuse the cubemap while
# walking in the same block, avoiding a six-face render every frame.
var probe
var bulbs=[]
var check_in=0.
var previous=-1
var anchor=Vector3.INF

static func capture(parent,p,extent,env,indoors=false):
	var volume=ReflectionProbe.new()
	volume.position=p
	volume.size=extent
	volume.max_distance=maxf(extent.x,extent.z)*.84
	volume.box_projection=true
	volume.interior=indoors
	volume.intensity=.89 if indoors else .81
	# Keep the environment's diffuse fill while capturing local specular
	# detail. Enclosed volumes can otherwise lose all indirect light.
	volume.ambient_mode=ReflectionProbe.AMBIENT_COLOR
	volume.ambient_color=env.ambient_light_color
	volume.ambient_color_energy=env.ambient_light_energy
	volume.update_mode=ReflectionProbe.UPDATE_ONCE
	volume.enable_shadows=false
	volume.blend_distance=1.5
	parent.add_child(volume)
	return volume

func update(city,p,dt):
	var state=city.daylight+(4 if city.world.wartime else 0)
	check_in-=dt
	if check_in>0 and state==previous and p.distance_squared_to(anchor)<900.: return
	check_in=.25
	if state!=previous or p.distance_squared_to(anchor)>900.:
		anchor=Vector3(p.x,0,p.z)
		previous=state
		if probe: probe.queue_free()
		probe=capture(self,anchor+Vector3.UP*4.,Vector3(88,39,88),city.world.sky_environment)
	var sources=[]
	if city.daylight>=2 and not city.world.wartime:
		for tile in city.live.values():
			for lamp in tile.lamps_near:
				var d=p.distance_squared_to(lamp[0])
				if d<1024: sources.append([d,lamp[0],lamp[1]])
		sources.sort_custom(func(a,b): return a[0]<b[0])
	# Only the three nearest working lamps cast light on people and masonry.
	# Distant lamps still use the batched glow and road pool.
	for i in 3:
		if i>=sources.size():
			if i<bulbs.size(): bulbs[i].hide()
			continue
		if i>=bulbs.size():
			var lamp=OmniLight3D.new()
			lamp.omni_attenuation=1.56
			lamp.light_specular=.68
			lamp.distance_fade_enabled=true
			lamp.distance_fade_begin=18.
			lamp.distance_fade_length=11.
			add_child(lamp)
			bulbs.append(lamp)
		var bulb=bulbs[i]
		bulb.show()
		bulb.position=sources[i][1]-Vector3.UP*.26
		bulb.light_color=sources[i][2]
		bulb.light_energy=2.15 if city.daylight==3 else .68
		bulb.omni_range=10.4 if bulb.position.y>5 else 7.6

func contact(parent,w,d,y):
	var shade=MeshInstance3D.new()
	shade.mesh=PlaneMesh.new()
	shade.mesh.size=Vector2(w,d)
	shade.position.y=y
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.material_override=ShaderMaterial.new()
	shade.material_override.shader=preload("res://contact.gdshader")
	shade.material_override.set_shader_parameter("radial",true)
	parent.add_child(shade)
