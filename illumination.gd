extends Node3D

# Capture nearby geometry from within the street. Reuse the cubemap while
# walking in the same block, avoiding a six-face render every frame.
var probe
var air
var bulbs=[]
var check_in=0.
var previous=-1
var anchor=Vector3.INF
var previous_tier=-1
var last_lamp_check=Vector3.INF
var last_count=0

static func capture(parent,p,extent,env,indoors=false):
	var volume=ReflectionProbe.new()
	volume.position=p
	volume.size=extent
	volume.max_distance=maxf(extent.x,extent.z)*.84
	volume.box_projection=true
	volume.interior=indoors
	volume.intensity=.89 if indoors else .81
	# Explicit diffuse fill keeps shadowed facades and interiors legible.
	# AMBIENT_ENVIRONMENT loses this fill on Compatibility.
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
	var tier=city.graphics.tier
	var changed=state!=previous or tier!=previous_tier
	var flat=Vector3(p.x,0,p.z)
	var moved=flat.distance_squared_to(anchor)>30.*30.
	check_in-=dt
	if not changed and not moved and check_in>0.: return

	# A parked truck can wait longer between lamp searches. Recheck even
	# while standing still so newly detailed blocks can contribute lights.
	var stationary=flat.distance_squared_to(last_lamp_check)<1. and last_count==city.live.size()
	check_in=.65 if stationary else .18
	# Resuming a chapter can set the same daylight preset again, restoring
	# the yard defaults. Reapply the street grade without a new capture.
	if not changed and air and city.world.sky_environment.fog_light_color!=air.tint:
		air.grade()
	if city.daylight>=2 and not city.world.wartime:
		update_lamps(city,p,tier)
	elif changed:
		for lamp in bulbs: lamp.hide()
	last_count=city.live.size()
	last_lamp_check=flat

	# Repositioning an UPDATE_ONCE probe requests a fresh cubemap. Reuse
	# the same six faces across the whole trip until light or quality changes.
	if not changed and not moved: return
	anchor=flat
	if changed:
		previous=state
		previous_tier=tier
		if not air:
			air=preload("res://street_air.gd").new()
			air.setup(city)
			add_child(air)
		air.grade()
		if probe: probe.queue_free()
		var env=city.world.sky_environment
		var span=[72.,84.,96.][tier]
		# The projected box runs from just under the paving to above the
		# roofs. Keep the capture itself above the truck and shop canopies.
		probe=capture(self,anchor+Vector3.UP*17.7,Vector3(span,39,span),env)
		probe.origin_offset=Vector3.DOWN*13.7
		probe.cull_mask=1 # Architecture and traffic, excluding dust and the cab overlay.
		probe.intensity=[.88,.84,.91,.96][city.daylight]
		probe.max_distance=[39.,50.,63.][tier]
	else:
		probe.position=anchor+Vector3.UP*17.7

func update_lamps(city,p,tier):
	# A bounded nearest list avoids sorting every working light in the
	# loaded city. The first 18 m are full intensity, then fade to 29 m.
	var budget=2 if tier==0 else 3
	var sources=[]
	for tile in city.live.values():
		if tile.distant: continue
		for lamp in tile.lamps_near:
			var d=p.distance_squared_to(lamp[0])
			if d>=900.: continue
			var index=0
			while index<sources.size() and sources[index][0]<=d: index+=1
			if index>=budget: continue
			sources.insert(index,[d,lamp[0],lamp[1]])
			if sources.size()>budget: sources.pop_back()
	for i in maxi(bulbs.size(),sources.size()):
		if i>=sources.size():
			bulbs[i].hide()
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
		var at=sources[i][1]-Vector3.UP*.26
		var energy=2.15 if city.daylight==3 else .68
		if bulb.visible and bulb.position==at and is_equal_approx(bulb.light_energy,energy) and bulb.light_color==sources[i][2]: continue
		bulb.show()
		bulb.position=at
		bulb.light_color=sources[i][2]
		bulb.light_energy=energy
		bulb.omni_range=10.4 if at.y>5 else 7.6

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
