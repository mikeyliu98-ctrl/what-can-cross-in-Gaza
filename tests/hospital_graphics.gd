extends SceneTree
# Exercise scaler selection with simulated device limits and frame times.
# Never ask a non-Metal rendering device to create a MetalFX render target.
var failures=0
var checks=0
func _initialize(): call_deferred("run")

func check(condition,label):
	checks+=1
	if not condition:
		failures+=1
		push_error(label)
	else: print("PASS ",label)

func run():
	var visit=load("res://hospital/visit.tscn").instantiate()
	visit.journal_path="user://graphics-check-%s.cfg"%OS.get_process_id()
	var saved=[root.scaling_3d_mode,root.scaling_3d_scale,root.msaa_3d,root.screen_space_aa,root.use_taa]
	root.add_child(visit)
	while not visit.ready_to_walk: await process_frame
	visit.set_process(false)
	var g=visit.graphics
	var env=visit.world.sky_environment
	check(g.hospital and g.tier==1,"Hospital has its own rendering path")
	g.tier=2
	g.apply(visit)
	visit.tune_light()
	check(not env.sdfgi_enabled and not env.ssr_enabled and not env.volumetric_fog_enabled,"The baked scene skips redundant passes")
	check(visit.world.sky_sun.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,"Concentrate two shadow maps on the block")
	check(g.requested_scale(900)==1. and is_equal_approx(g.requested_scale(1970)*1970.,1152.),"Native small window and 1152p Retina starting budget")
	g.delay=0.
	var start=g.factor
	g.sample(root,.1758)
	for i in 100: g.sample(root,1./60.)
	check(is_equal_approx(g.factor,start),"An isolated garden spike does not cause a resize")
	for i in 35: g.sample(root,.0595)
	check(g.factor<start,"Sustained low Cinematic FPS reduces scale")
	for i in 250: g.sample(root,.055)
	check(is_equal_approx(g.factor,.62),"Sustained load stays above the Cinematic resolution floor")
	for i in 590: g.sample(root,1./60.)
	check(is_equal_approx(g.factor,.62),"Brief recovery avoids render buffer churn")
	for i in 470: g.sample(root,1./60.)
	check(g.factor>.62 and g.factor<start,"Quality recovers gradually after stable fast frames")
	for i in 4200: g.sample(root,1./60.)
	check(g.factor==1. and is_equal_approx(g.requested_scale(1970)*1970.,1440.),"Recovery stops at the high-DPI ceiling")

	var sim=preload("res://graphics.gd").new()
	sim.hospital=true
	sim.metal_temporal=true
	sim.metal_spatial=true
	sim.temporal_min=.5
	sim.temporal_max=1.
	for tier in 3:
		sim.tier=tier
		sim.factor=[.78,.9,.8][tier]
		var plan=sim.choose_scaling(1970,true)
		if tier==0:
			check(plan[1]==Viewport.SCALING_3D_MODE_METALFX_SPATIAL and roundi(plan[0]*100.)==32,"Preserve the Air starting point")
		else:
			check(plan[1]==sim.TEMPORAL and plan[0]>=.5,"Start %s inside the temporal range"%sim.NAMES[tier])
		check(sim.choose_scaling(1970,false)[1]==Viewport.SCALING_3D_MODE_BILINEAR,"Compatibility fallback for "+sim.NAMES[tier])
	sim.factor=.62
	check(sim.choose_scaling(1970,true)[1]==Viewport.SCALING_3D_MODE_METALFX_SPATIAL,"Allow a spatial fallback under pressure")
	sim.temporal_min=.33
	sim.temporal_max=.64
	sim.factor=1.
	check(sim.choose_scaling(1970,true)[1]==Viewport.SCALING_3D_MODE_METALFX_SPATIAL,"Observe the device upper bound")
	sim.metal_temporal=false
	sim.metal_spatial=false
	check(sim.choose_scaling(1970,true)[1]==Viewport.SCALING_3D_MODE_FSR,"Forward+ fallback")
	sim.hospital=false
	check(sim.choose_scaling(1970,true)[1]==Viewport.SCALING_3D_MODE_FSR,"Both scenes share the adaptive Cinematic budget")
	visit.queue_free()
	for i in 8:
		await process_frame
		OS.delay_msec(15)
	check(saved==[root.scaling_3d_mode,root.scaling_3d_scale,root.msaa_3d,root.screen_space_aa,root.use_taa],"Restore viewport settings when leaving")
	print("Hospital graphics checks ",checks," failures ",failures)
	quit(1 if failures else 0)
