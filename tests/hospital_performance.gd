extends SceneTree
# Drive the actual pause-menu shortcut. Synthetic timestamps below verify
# aggregation and cancellation only. They are never hardware measurements.
var failures=0
var v
func _initialize(): call_deferred("run")
func check(condition,label):
	if condition: print("PASS ",label)
	else:
		failures+=1
		push_error(label)

func key(code):
	var event=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	v._input(event)

func run():
	v=load("res://hospital/visit.tscn").instantiate()
	root.add_child(v)
	while not v.ready_to_walk: await process_frame
	v.set_process(false)
	v.set_physics_process(false)
	var pos=v.player.position
	var camera=v.camera.transform
	var visible=v.player.visible
	var k=v.performance
	key(KEY_ESCAPE)
	key(KEY_B)
	check(v.mode=="measure" and not v.player.visible,"Test starts in pause menu")
	key(KEY_ESCAPE)
	check(v.mode=="walk" and v.camera.transform==camera and v.player.visible==visible,"Cancel restores camera and character")
	key(KEY_ESCAPE)
	key(KEY_B)
	for index in 4:
		for i in 250:
			k.advance(v,k.previous+20000)
			if k.shot!=index: break
		if k.shot==index: k.advance(v,k.previous+20000)
		check(k.results.size()==index+1,"Recorded view %d"%index)
	check(v.mode=="results" and v.life.process_mode==Node.PROCESS_MODE_DISABLED,"Results pause the scene")
	for r in k.results:
		check(is_equal_approx(r.fps,50.) and is_equal_approx(r.p95_ms,20.),"Correct timing for "+r.scene)
	var summary=k.report.summary
	check(summary.run==1 and not k.report.has("previous_summary"),"Cancellation does not count as a run")
	check(summary.fps==50. and summary.elapsed_ms-summary.sample_ms==3200,"Warmup time is excluded")
	check(k.report.metal_spatial==v.graphics.metal_spatial and k.report.metal_temporal==v.graphics.metal_temporal,"Reports device support")
	check(k.report.has("temporal_min")==v.graphics.metal_temporal and k.report.has("temporal_max")==v.graphics.metal_temporal,"Temporal limits only on supported devices")
	check(v.player.position==pos and v.camera.transform==camera,"No player relocation or progress reset")
	key(KEY_B)
	check(k.results.is_empty() and k.shot==0 and v.mode=="measure","New run clears previous samples")
	var saved=k.image_size
	k.image_size=Vector2i(3024,1890)
	check(k.estimated_size(.35)==[1058,661],"Internal image estimate truncates fractional pixels")
	k.image_size=saved
	var original=[v.graphics.scale_3d,v.graphics.scaler,root.scaling_3d_scale,root.scaling_3d_mode]
	var device=[v.graphics.metal_temporal,v.graphics.temporal_min,v.graphics.temporal_max]
	v.graphics.metal_temporal=true
	v.graphics.temporal_min=.5
	v.graphics.temporal_max=1.
	# Keep synthetic scaler labels separate from the real device's limits.
	root.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale=.5
	v.graphics.scale_3d=.48
	v.graphics.scaler="MetalFX Temporal"
	# One long warmup interval and three measured intervals straddling
	# the thresholds. Capture the second scaler mid-view.
	k.advance(v,k.previous+920000)
	k.advance(v,k.previous+50000)
	k.advance(v,k.previous+50001)
	k.mirror_requested=true
	k.advance(v,k.previous+175800)
	k.mirror_requested=false
	root.scaling_3d_scale=.375
	v.graphics.scale_3d=.375
	v.graphics.scaler="MetalFX Spatial"
	for index in 4:
		for i in 300:
			k.advance(v,k.previous+20000)
			if k.shot!=index: break
	var first=k.results[0]
	check(first.warmup_ms==920. and first.warmup_frames==1 and first.warmup_worst_ms==920.,"Keep startup spikes separate")
	check(first.worst_ms==175.8 and first.worst_at_ms==1020 and first.p95_ms==20. and first.median_ms==20.,"Isolated long frame timed from view start")
	check(first.mirror_requests==1 and first.worst_frame_context.mirror_requested,"Identify mirror request in longest interval")
	check(first.scale_changes==1 and not first.worst_frame_context.scale_changed,"Track independent resize events")
	check(first.over_50ms_frames==2 and first.over_100ms_frames==1 and is_equal_approx(first.over_50ms_total_ms,225.8),"Count and sum frames strictly over 50 ms")
	check(first.estimated_3d_min_px==k.estimated_size(.375) and first.estimated_3d_max_px==k.estimated_size(.5),"Viewport estimate tracks adaptive changes")
	check(first.max_percent==48 and first.viewport_max_percent==50.,"Separate requested and configured scales")
	check(first.scalers==["MetalFX Temporal","MetalFX Spatial"] and k.results[1].scalers==["MetalFX Spatial"],"Per-view scaler changes")
	check(k.report.previous_summary==summary and k.report.summary.run==2,"Repeat compares completed runs")
	check(k.report.temporal_min==.5 and k.report.temporal_max==1.,"Supported scaling range")
	check(k.report.summary.over_50ms_frames==2 and k.report.summary.warmup_worst_ms==920.,"Run totals distinguish sustained time from startup")
	v.graphics.scale_3d=original[0]
	v.graphics.scaler=original[1]
	root.scaling_3d_scale=original[2]
	root.scaling_3d_mode=original[3]
	v.graphics.metal_temporal=device[0]
	v.graphics.temporal_min=device[1]
	v.graphics.temporal_max=device[2]
	key(KEY_B)
	k.initial_size=Vector2i(-1,-1)
	k.advance(v,k.previous+20000)
	check(v.mode=="walk" and k.interrupted,"Resizing invalidates the run")
	v.queue_free()
	for i in 8:
		await process_frame
		OS.delay_msec(14)
	print("Performance path failures ",failures)
	quit(1 if failures else 0)
