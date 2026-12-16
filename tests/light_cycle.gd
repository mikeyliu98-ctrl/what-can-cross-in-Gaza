extends SceneTree

# Test the street renderer separately from the hospital and title scene.
var checks=0
var failures=0
var city
var air
var journal="user://light-cycle-%d.cfg"%OS.get_process_id()

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func light(day):
	city.daylight=day
	city.world.set_daylight(day)
	city.lighting.update(city,city.player.position,.016)

func tier(value):
	city.graphics.tier=value
	city.graphics.apply(city)
	city.lighting.update(city,city.player.position,.016)

func expect_paused(reason):
	var phase=air.phase
	air._process(.016)
	check(not air.visible and air.phase==phase,"Pause the wind during "+reason)

func expect_wind(reason):
	var phase=air.phase
	air._process(.016)
	check(air.is_visible_in_tree() and air.phase>phase,"Move street air during "+reason)

func street_modes():
	for mode in ["map","note","talk","brief","inside","memory","hospital"]:
		city.mode=mode
		expect_paused(mode)
	city.mode=""
	city.world.hide()
	expect_paused("a hidden street")
	city.world.show()
	city.shake=false
	expect_paused("reduced motion")
	city.shake=true
	city.graphics.factor=.62
	expect_paused("sustained GPU pressure")
	city.graphics.factor=.9
	expect_wind("a walk")
	# Campaign uses shift mode. Ticket chapters drive with normal city
	# controls but set note mode for interiors and conversations.
	city.shift_game={"page":"","options":{"Camera shake":true}}
	city.mode="shift"
	expect_wind("a campaign drive")
	city.shift_game.page="board"
	expect_paused("the manifest")
	city.mode=""
	city.shift_game.page="tickets"
	expect_wind("a partner job")
	city.shift_game.options["Camera shake"]=false
	expect_paused("a quiet camera in Story")
	city.shift_game=null

func run():
	var cfg=ConfigFile.new()
	cfg.set_value("exploration","graphics",0)
	check(cfg.save(journal)==OK,"Set up an Air profile")
	city=load("res://city.tscn").instantiate()
	city.journal_path=journal
	root.add_child(city)
	city.set_physics_process(false)
	city.set_process(false)
	city.mode=""
	root.disable_3d=false
	city.shake=true
	light(0)
	air=city.lighting.air
	air.set_process(false)
	expect_paused("Air")
	check(not air.multimesh,"Air starts without allocating a particle batch")
	tier(1)
	expect_wind("Balanced")
	var env=city.world.sky_environment
	var sky=env.sky.sky_material
	var batch=air.multimesh
	var probe=city.lighting.probe
	var eye=probe.position+probe.origin_offset
	check(batch.instance_count<=160 and batch.visible_instance_count==96,"Bound the shared billboard batch")
	check((probe.cull_mask & air.layers)==0 and air.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"Motes do not cast shadows or enter reflection captures")
	check(absf(eye.y-4.)<.01 and absf(probe.position.y-probe.size.y*.5)<2.,
		"Reflect from above the truck down to the paving")
	check(sky==air.day_sky and sky.get_shader_parameter("clouds") is Texture2D,"Use measured daylight radiance")
	var base=air.haze
	for tick in 240:
		air._process(.05)
		city.lighting.update(city,city.player.position,.05)
	check(not is_equal_approx(base,env.fog_density) and absf(env.fog_density/base-1.)<.061,
		"Vary distant haze within six percent of the daylight preset")
	check(city.lighting.probe==probe and probe.update_mode==ReflectionProbe.UPDATE_ONCE
		and env.sky.sky_material==sky and air.multimesh==batch,"Wind leaves the sky, cube and geometry resident")
	city.world.set_daylight(0)
	city.lighting.update(city,city.player.position,1.)
	check(city.lighting.probe==probe and env.fog_light_color==air.tint
		and env.ambient_light_color==probe.ambient_color,"Regrade the same preset without recapturing")
	street_modes()
	tier(2)
	expect_wind("Cinematic")
	check(air.multimesh==batch and batch.visible_instance_count==160,"Cinematic reuses the same mesh")
	light(2)
	check(env.sky.sky_material==sky and sky.get_shader_parameter("evening")==1.,"Warm the sunset without a new sky")
	light(3)
	expect_paused("the night preset")
	check(env.sky.sky_material==air.night_sky and air.night_sky.get_shader_parameter("night")==1.,
		"Keep the existing moon and stars")
	light(1)
	expect_wind("midday")
	check(env.sky.sky_material==sky and sky.get_shader_parameter("night")==0.
		and sky.get_shader_parameter("evening")==0.,"Restore daylight after night")
	tier(0)
	expect_paused("an Air downgrade")
	city.wind.stop()
	city.queue_free()
	for i in 6: await process_frame
	if FileAccess.file_exists(journal): DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	print("Street light checks ",checks," failures ",failures)
	quit(1 if failures else 0)
