extends RefCounted

# A camera pass over exactly the same paths on each machine. The live
# renderer, NPCs and adaptive quality all keep running. Never move the
# player's capsule, travel the atlas or update postcard progress.
const SHOTS=[
	["Entrance",Vector3(-3.2,1.64,16.9),Vector3(-.72,1.58,5.8),Vector3(0,2.95,0),58.],
	["Main hall",Vector3(0,1.61,-2.8),Vector3(1.38,1.61,-13.),Vector3(-1,1.52,-21),67.],
	["Reception",Vector3(-3.84,1.58,-6.76),Vector3(-5.76,1.58,-7.12),Vector3(-5,1.49,-9.25),30.],
	["Garden",Vector3(-4.3,1.48,-30.8),Vector3(.34,1.62,-31.58),Vector3(0,1.04,-35),63.]
]
const SECONDS=5.
const WARMUP=.8
const LONG_MS=50.
var shot=0
var cursor=0.
var previous=0
var times=[]
var results=[]
var scale_min=1.
var scale_max=0.
var configured_min=1.
var configured_max=0.
var scalers=[]
var calls=0
var triangles=0
var warm_frames=0
var warm_ms=0.
var warm_peak=0.
var warm_peak_at=0.
var sampled_ms=0.
var long_frames=0
var long_ms=0.
var hitches=0
var peak_ms=0.
var peak_at=0.
var previous_scale=0.
var previous_compilations=0
var mirror_requested=false
var mirror_frames=0
var resize_frames=0
var peak_context={}
var visible_before=true
var report_saved=false
var initial_camera
var initial_fov
var initial_size
var image_size
var interrupted=false
var run_number=0
var report={}

func start(v):
	shot=0
	cursor=0.
	results.clear()
	reset()
	visible_before=v.player.visible
	v.player.visible=false
	initial_camera=v.camera.transform
	initial_fov=v.camera.fov
	var viewport=v.get_viewport()
	initial_size=viewport.size
	previous_scale=viewport.scaling_3d_scale
	previous_compilations=int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))
	# Keep black bars out of the estimate. The HUD uses virtual coordinates
	# and the game's project stretches its 2D canvas to the active area.
	image_size=Vector2i((viewport.get_visible_rect().size*viewport.get_stretch_transform().get_scale()).round())
	interrupted=false
	report_saved=false
	v.set_mode("measure")
	frame(v)
	previous=Time.get_ticks_usec()

func reset():
	times.clear()
	scale_min=INF
	scale_max=0.
	configured_min=INF
	configured_max=0.
	scalers.clear()
	calls=0
	triangles=0
	warm_frames=0
	warm_ms=0.
	warm_peak=0.
	warm_peak_at=0.
	sampled_ms=0.
	long_frames=0
	long_ms=0.
	hitches=0
	peak_ms=0.
	peak_at=0.
	mirror_requested=false
	mirror_frames=0
	resize_frames=0
	peak_context={}

func frame(v):
	var view=SHOTS[shot]
	v.camera.position=view[1].lerp(view[2],minf(1.,cursor/SECONDS))
	v.camera.look_at(view[3])
	v.camera.fov=view[4]
	v.ui.queue_redraw()

func advance(v,now):
	var seconds=(now-previous)/1000000.
	previous=now
	if seconds<=0: return
	var viewport=v.get_viewport()
	if viewport.size!=initial_size:
		interrupted=true
		finish(v,false)
		return
	var ms=seconds*1000.
	# These are observations during the same interval. A render thread
	# can be several frames ahead of presentation, so don't infer cause.
	var compilations=int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))
	var compiled=maxi(0,compilations-previous_compilations)
	previous_compilations=compilations
	var resized=not is_equal_approx(previous_scale,viewport.scaling_3d_scale)
	previous_scale=viewport.scaling_3d_scale
	# Classify intervals by their starting time, as in the original walk.
	# Report the actual duration of both phases, even if a single long
	# interval carried us beyond the nominal warmup or shot boundary.
	if cursor<WARMUP:
		warm_frames+=1
		warm_ms+=ms
		if ms>warm_peak:
			warm_peak=ms
			warm_peak_at=cursor
	else:
		times.append(ms)
		sampled_ms+=ms
		if resized: resize_frames+=1
		if mirror_requested: mirror_frames+=1
		if ms>peak_ms:
			peak_ms=ms
			peak_at=cursor
			peak_context={"mirror_requested":mirror_requested,"scale_changed":resized,
				"draw_pipeline_compilations":compiled,"scaler":v.graphics.scaler}
		if ms>LONG_MS:
			long_frames+=1
			long_ms+=ms
		if ms>100.: hitches+=1
		# Distinguish the requested profile value from the scale exposed
		# by the viewport. Neither is a GPU image readback.
		scale_min=minf(scale_min,v.graphics.scale_3d)
		scale_max=maxf(scale_max,v.graphics.scale_3d)
		configured_min=minf(configured_min,viewport.scaling_3d_scale)
		configured_max=maxf(configured_max,viewport.scaling_3d_scale)
		if not scalers.has(v.graphics.scaler): scalers.append(v.graphics.scaler)
		calls+=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		triangles+=int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	cursor+=seconds
	if cursor>=SECONDS and not times.is_empty():
		results.append(view_report())
		shot+=1
		cursor=0.
		reset()
		if shot>=SHOTS.size():
			finish(v,true)
			return
	frame(v)

func estimated_size(scale_factor):
	# Match renderer_viewport.cpp's positive truncation to whole pixels.
	var pixels=Vector2i(Vector2(image_size)*scale_factor)
	return [maxi(1,pixels.x),maxi(1,pixels.y)]

func view_report():
	times.sort()
	var count=times.size()
	return {
		"scene":SHOTS[shot][0], "frames":count, "fps":snappedf(1000.*count/sampled_ms,.1),
		"median_ms":snappedf(times[ceili(.5*count)-1],.1),
		"p95_ms":snappedf(times[ceili(.95*count)-1],.1),
		"worst_ms":snappedf(peak_ms,.1), "worst_at_ms":roundi(peak_at*1000.),
		"worst_frame_context":peak_context, "mirror_requests":mirror_frames, "scale_changes":resize_frames,
		"over_50ms_frames":long_frames, "over_50ms_total_ms":snappedf(long_ms,.1),
		"over_100ms_frames":hitches, "sample_ms":snappedf(sampled_ms,.1),
		"warmup_frames":warm_frames,"warmup_ms":snappedf(warm_ms,.1),
		"warmup_worst_ms":snappedf(warm_peak,.1),"warmup_worst_at_ms":roundi(warm_peak_at*1000.),
		"min_percent":roundi(scale_min*100.), "max_percent":roundi(scale_max*100.),
		"viewport_min_percent":snappedf(configured_min*100.,.1),
		"viewport_max_percent":snappedf(configured_max*100.,.1),
		"estimated_3d_min_px":estimated_size(configured_min), "estimated_3d_max_px":estimated_size(configured_max),
		"scalers":scalers.duplicate(),
		"mean_draws":roundi(float(calls)/count),"mean_primitives":roundi(float(triangles)/count)}

func summarize():
	var frames=0
	var elapsed=0.
	var sampled=0.
	var warm=results[0]
	var peak=results[0]
	var slow=0
	var over_100=0
	for row in results:
		frames+=row.frames
		sampled+=row.sample_ms
		elapsed+=row.warmup_ms+row.sample_ms
		slow+=row.over_50ms_frames
		over_100+=row.over_100ms_frames
		if row.warmup_worst_ms>warm.warmup_worst_ms: warm=row
		if row.worst_ms>peak.worst_ms: peak=row
	return {
		"run":run_number,"elapsed_ms":roundi(elapsed),"sample_ms":roundi(sampled),
		"frames":frames,"fps":snappedf(1000.*frames/sampled,.1),
		"over_50ms_frames":slow,"over_100ms_frames":over_100,
		"worst_ms":peak.worst_ms,"worst_view":peak.scene,
		"warmup_worst_ms":warm.warmup_worst_ms,"warmup_worst_view":warm.scene}

func finish(v,complete):
	v.player.visible=visible_before
	v.camera.transform=initial_camera
	v.camera.fov=initial_fov
	v.set_mode("results" if complete else "walk")
	if interrupted: v.caution("Window changed size. Pause and run the test again.")
	if not complete: return
	run_number+=1
	var prior=report
	report={"version":ProjectSettings.get_setting("application/config/version","dev"),
		"gpu":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),
		"metal_spatial":v.graphics.metal_spatial,"metal_temporal":v.graphics.metal_temporal,
		"viewport":[initial_size.x,initial_size.y],"graphics":v.graphics.NAMES[v.graphics.tier],
		"scaler":v.graphics.scaler,"light":v.LIGHTS[v.daylight],"views":results.duplicate(true),
		"output_px":[image_size.x,image_size.y],"summary":summarize(),
		"timing":"Frame intervals in ms. Offsets start at the view change. The first %.1f s per view are excluded from sample statistics."%WARMUP,
		"resolution":"3D sizes estimated from active output and viewport scale. min_percent and max_percent are requested scale. Scalers are selections, in order of first use."}
	if v.graphics.metal_temporal:
		report.temporal_min=v.graphics.temporal_min
		report.temporal_max=v.graphics.temporal_max
	# Keep just one comparable summary when B repeats the run. Never compare
	# different presets, window sizes or light settings, or nest old reports.
	if not prior.is_empty() and prior.graphics==report.graphics and prior.light==report.light and prior.viewport==report.viewport and prior.output_px==report.output_px:
		report.previous_summary=prior.summary
	print("Hospital performance ",JSON.stringify(report))
	if DisplayServer.get_name()=="headless": return
	var log_file=FileAccess.open("user://hospital-performance.json",FileAccess.WRITE)
	if log_file:
		log_file.store_string(JSON.stringify(report,"  ")+"\n")
		log_file.close()
		report_saved=true
