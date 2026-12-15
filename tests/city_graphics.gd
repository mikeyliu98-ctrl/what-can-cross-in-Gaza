extends SceneTree
# Skyline, light budget, frame pacing and viewport restoration. Run headless
# for regression checks. With a display and WCC_CAPTURES, also capture the
# same three Cinematic views at the harbour, Old City and Tel al-Hawa.
var failures=0
var checks=0
var city
var captures=OS.get_environment("WCC_CAPTURES")

func _initialize(): call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
	else: print("PASS ",label)

func viewport_state():
	return [root.scaling_3d_mode,root.scaling_3d_scale,root.msaa_3d,root.screen_space_aa,
		root.fsr_sharpness,root.use_taa,root.mesh_lod_threshold]

func check_lighting():
	var light=city.lighting
	var p=city.player.position
	city.daylight=3
	city.world.set_daylight(3)
	light.update(city,p,.016)
	var first=light.probe
	var at=first.position
	check(first.update_mode==ReflectionProbe.UPDATE_ONCE and not first.enable_shadows,"Street reflections use one capture without extra shadows")
	check(first.ambient_mode==ReflectionProbe.AMBIENT_COLOR and first.ambient_color==city.world.sky_environment.ambient_light_color,"Street shadows keep their diffuse fill on Compatibility")
	light.update(city,p+Vector3.RIGHT*27.,1.)
	check(light.probe==first and light.probe.position==at,"Short walks reuse the previous capture")
	light.update(city,p+Vector3.RIGHT*32.,1.)
	check(light.probe==first and light.probe.position!=at,"A long walk repositions the existing probe")
	# Synthetic lamp positions exercise nearest ordering and the budget
	# independently of local grid coverage and procedural street details.
	var fixture={"daylight":3,"live":{0:{"distant":false,"lamps_near":[]},1:{"distant":true,"lamps_near":[[Vector3.ZERO,Color.WHITE]]}}}
	for x in [9.,8.,12.,32.,6.,11.,3.]:
		fixture.live[0].lamps_near.append([Vector3(x,4,0),Color.WHITE])
	light.update_lamps(fixture,Vector3.ZERO,2)
	var lamps=light.bulbs.filter(func(b):return b.visible)
	check(lamps.size()==3 and lamps[0].position.x==3. and lamps[2].position.x==8.,"Only three closest nearby lamps are active")
	light.update_lamps(fixture,Vector3.ZERO,0)
	check(light.bulbs.filter(func(b):return b.visible).size()==2,"Air limits active street lamps")
	city.daylight=0
	city.world.set_daylight(0)
	light.update(city,p,.016)
	check(light.probe!=first and light.previous==0,"A daylight change refreshes the cubemap")
	check(light.bulbs.all(func(b):return not b.visible),"Daylight deactivates local lights")

func capture_views():
	city.show_hud=false
	city.ui.visible=false
	for stop in [0,5,8]:
		city.select(stop)
		city.travel()
		city.graphics.delay=1e6
		for i in 2000:
			if city.queue.is_empty(): break
			city.stream(city.pin)
		check(city.queue.is_empty(),"Street blocks ready for view %d"%stop)
		await physics_frame
		city._physics_process(.016)
		for i in 4: await process_frame
		var calls=0.
		var primitives=0.
		var shadows=0.
		for i in 3:
			await RenderingServer.frame_post_draw
			calls+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			primitives+=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			shadows+=root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			if i==1:
				var shot=root.get_texture().get_image()
				check(shot.save_png(captures.path_join("city-%d.png"%stop))==OK,"Save city view %d"%stop)
			await process_frame
		print("Street ",stop," blocks ",city.live.size()," draws ",roundi(calls/3.)," primitives ",roundi(primitives/3.)," shadow ",roundi(shadows/3.))

func check_history(g):
	g.record_frame(500000)
	check(g.interval_count==0 and g.intervals.is_empty(),"Stats off skip collection and allocation")
	g.stats=true
	g.previous_usec=Time.get_ticks_usec()-5000000
	g.tick(root)
	check(g.interval_count==0,"Enabling stats ignores earlier time")
	for i in 18: g.record_frame(20000)
	g.record_frame(40000)
	g.record_frame(200000)
	check(g.interval_us==600000 and is_equal_approx(g.average_fps,20./.6),"Average uses total raw elapsed time")
	check(g.p95_ms==40. and g.worst_ms==200.,"Nearest-rank p95 and full 200 ms hitch")
	for i in 500: g.record_frame(20000)
	check(g.interval_us==g.HISTORY_US and g.interval_count==500 and g.worst_ms==20.,"Old stalls expire after ten seconds")
	g.pause_timer()
	check(g.interval_count==0 and g.worst_ms==0. and not g.stats_ready,"Map or pause clears history")
	for i in 3000: g.record_frame(1000)
	check(g.interval_count==g.HISTORY_CAP and g.interval_us==2400000,"Rolling buffer has a hard capacity")
	g.apply(city)
	check(g.interval_count==0 and g.average_fps==0.,"Changing profile clears history")
	g.record_frame(550000)
	g.stats=false
	check(g.interval_count==0 and g.p95_ms==0.,"Hiding stats resets readings")
	var other=preload("res://graphics.gd").new()
	other.hospital=true
	other.stats=true
	other.record_frame(500000)
	check(other.intervals.is_empty(),"Hospital overlay leaves city statistics unused")

func run():
	var saved=viewport_state()
	city=load("res://city.tscn").instantiate()
	var journal="user://graphics-city-%s.cfg"%OS.get_process_id()
	city.journal_path=journal
	root.add_child(city)
	city.set_physics_process(false)
	var g=city.graphics
	var env=city.world.sky_environment
	check(not g.hospital and g.tier==1,"City starts on Balanced with a clean journal")
	if DisplayServer.get_name()=="headless":
		var before=root.size
		root.size=Vector2i(1152,1176)
		g.sample(root,.016)
		check(g.pixel_height==720,"Letterbox bars are excluded from the scaling budget")
		root.size=Vector2i(3420,1970)
		g.sample(root,.016)
		check(g.pixel_height==1970,"Resizing recalculates the playable Retina height")
		root.size=before
	g.tier=2
	g.apply(city)
	check(not env.sdfgi_enabled and not env.ssr_enabled and not env.volumetric_fog_enabled,"No redundant voxel, volume or screen reflection pass")
	check(city.world.sky_sun.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,"Concentrate two sun cascades on nearby streets")
	check(g.horizon()==286. and g.detail_distance()==96. and city.camera.far==g.horizon(),"Cinematic stream and camera distances agree")
	check(is_equal_approx(g.requested_scale(1970)*1970.,1152.),"Budget a 1152-pixel starting height at Retina resolution")
	g.delay=0.
	g.sample(root,.1758)
	for i in 100: g.sample(root,1./60.)
	check(is_equal_approx(g.factor,.8),"One stall does not lower quality")
	for i in 80: g.sample(root,.046)
	check(g.factor<.8,"Sustained slow city frames reduce resolution")
	g.pause_timer()
	g.tick(root)
	check(g.frame_ms==0. and g.previous_usec>0,"Resuming ignores time spent in the atlas")
	g.previous_usec-=18000
	g.tick(root)
	check(g.frame_ms>=18.,"Frame time uses wall-clock intervals")
	g.tier=0
	g.apply(city)
	check(not env.ssao_enabled and root.mesh_lod_threshold>1. and g.horizon()==192.,"Air simplifies meshes and lighting")
	g.tier=2
	g.apply(city)
	check_lighting()
	check_history(g)
	if captures!="" and DisplayServer.get_name()!="headless": await capture_views()
	city.wind.stop()
	city.queue_free()
	for i in 8:
		await process_frame
		OS.delay_msec(15)
	check(saved==viewport_state(),"Leaving the city restores viewport state")
	if FileAccess.file_exists(journal): DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	print("City graphics checks ",checks," failures ",failures)
	quit(1 if failures else 0)
