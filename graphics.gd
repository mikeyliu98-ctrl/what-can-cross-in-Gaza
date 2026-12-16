extends RefCounted

# The UI renders at the full window resolution. Only the 3D image scales.
const NAMES=["Air","Balanced","Cinematic"]
const TEMPORAL=Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
var tier=1
var stats=false:
	set(value):
		if stats==value: return
		stats=value
		if not hospital: clear_stats()
var factor=1.
var seconds=0.
var frames=0
var slow_frames=0
var fast_windows=0
var recovery=0.
var scale_3d=1.
var delay=1.
var previous=[]
var pixel_height=0
var scaler="Native"
var temporal_min=1.
var temporal_max=1.
var metal_spatial=false
var metal_temporal=false
var hospital=false
var frame_ms=0.
var previous_usec=0

func horizon():
	return [192.,252.,286.][tier]

func detail_distance():
	return [62.,82.,96.][tier]

func setup(city,hospital_visit=false):
	hospital=hospital_visit
	var viewport=city.get_viewport()
	previous=[viewport.msaa_3d,viewport.screen_space_aa,viewport.scaling_3d_mode,viewport.scaling_3d_scale,viewport.fsr_sharpness,viewport.use_taa,viewport.mesh_lod_threshold]
	# Detect the actual device. Older systems, Intel Macs and software
	# renderers continue to use the standard renderer fallback.
	if RenderingServer.get_current_rendering_driver_name()=="metal":
		var device=RenderingServer.get_rendering_device()
		if device:
			metal_spatial=device.has_feature(RenderingDevice.SUPPORTS_METALFX_SPATIAL)
			metal_temporal=device.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL)
			if metal_temporal:
				# Godot 4.6 reports both scale limits in millionths.
				temporal_min=device.limit_get(RenderingDevice.LIMIT_METALFX_TEMPORAL_SCALER_MIN_SCALE)/1000000.
				temporal_max=device.limit_get(RenderingDevice.LIMIT_METALFX_TEMPORAL_SCALER_MAX_SCALE)/1000000.
	var choice=city.progress.get_value("exploration","graphics",1)
	if choice is int: tier=clampi(choice,0,2)
	apply(city)

# Godot validates both setters immediately. Leave temporal before moving
# outside its range and enter it only once the new scale is valid.
func set_scaling(viewport,mode,amount):
	if viewport.scaling_3d_mode==TEMPORAL and mode!=TEMPORAL:
		viewport.scaling_3d_mode=mode
	viewport.scaling_3d_scale=amount
	viewport.scaling_3d_mode=mode

func restore(viewport):
	if previous.is_empty(): return
	set_scaling(viewport,previous[2],previous[3])
	viewport.msaa_3d=previous[0]
	viewport.screen_space_aa=previous[1]
	viewport.fsr_sharpness=previous[4]
	viewport.use_taa=previous[5]
	viewport.mesh_lod_threshold=previous[6]
	viewport.disable_3d=false

func apply(city):
	var viewport=city.get_viewport()
	var forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	# Both scenes reconstruct the 3D image separately from the native HUD.
	# Compatibility lacks temporal and post-process edge smoothing.
	var msaa=tier==2 and not forward
	var sun=city.world.sky_sun
	var env=city.world.sky_environment
	viewport.fsr_sharpness=.49
	viewport.use_taa=false
	if not msaa: viewport.msaa_3d=Viewport.MSAA_DISABLED
	if not hospital: viewport.mesh_lod_threshold=[2.4,1.65,1.][tier]
	# Concentrate the first cascade on the pavement and the second on the
	# rest of the block. The hospital sets its own shorter distances.
	sun.directional_shadow_max_distance=[48.,72.,88.][tier]
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_blend_splits=tier!=0
	if hospital:
		sun.directional_shadow_split_1=.24
		sun.shadow_blur=[1.,1.24,1.6][tier]
	else:
		# Keep the cab and the next crossing in the near split. Smaller
		# normal offsets hold feet, wheel edges and thin rails to the ground.
		sun.directional_shadow_split_1=[.30,.27,.23][tier]
		sun.directional_shadow_fade_start=.76
		sun.shadow_bias=.023
		sun.shadow_normal_bias=.55
		sun.shadow_blur=[1.,1.1,1.3][tier]
		if forward:
			# Limit broad halos along facades while keeping the joints
			# between stones, door frames and the curb locally shaded.
			env.ssao_radius=.94
			env.ssao_intensity=2.1
			env.ssao_power=1.48
			env.ssao_detail=.72
	# Moving through streamed geometry invalidates the voxel lighting.
	# Use the coastal sky, local reflection volumes and shaded surfaces
	# outside. The hospital has its own baked field and planar mirror.
	env.sdfgi_enabled=false
	env.volumetric_fog_enabled=false
	env.ssao_enabled=forward and tier>0
	env.ssr_enabled=false
	env.glow_enabled=tier>0
	city.world.set_daylight(city.daylight)
	city.camera.far=horizon()
	city.stream_anchor=Vector2.INF
	factor=[.78,.9,.8][tier]
	pause_timer()
	delay=1.5
	recovery=0.
	reset_window()
	rescale(viewport)
	if msaa: viewport.msaa_3d=Viewport.MSAA_2X

func reset_window():
	fast_windows=0
	frames=0
	slow_frames=0
	seconds=0.

func requested_scale(height):
	var ceiling=[810.,1080.,1440.][tier]
	var base=minf(1.25 if tier==2 else 1.,ceiling/maxi(1,height))
	return clampf(base*factor,.3,1.)

func choose_scaling(height,forward):
	var amount=requested_scale(height)
	var mode=Viewport.SCALING_3D_MODE_BILINEAR
	if forward:
		if tier>0 and metal_temporal and temporal_min>0. and temporal_max>=temporal_min:
			# Allow for float conversion and integer pixel truncation. If a
			# request only just misses the minimum (e.g. 972 / 1970), nudge
			# it into range rather than oscillate between two upscalers.
			var floor_scale=temporal_min+1./maxi(1,height)
			var upper=1. if temporal_max>=1. else temporal_max-.00001
			if floor_scale<=upper and amount>=floor_scale-.025 and amount<=upper:
				return [maxf(amount,floor_scale),TEMPORAL,"MetalFX Temporal"]
		if amount<1.:
			if metal_spatial: return [amount,Viewport.SCALING_3D_MODE_METALFX_SPATIAL,"MetalFX Spatial"]
			return [amount,Viewport.SCALING_3D_MODE_FSR,"FSR"]
	return [amount,mode,"Native" if amount==1. else "Bilinear"]

func active_height(viewport):
	# A tall window can contain black bars above and below the picture.
	var size=viewport.get_visible_rect().size*viewport.get_stretch_transform().get_scale()
	return maxi(1,roundi(size.y))

func rescale(viewport):
	pixel_height=active_height(viewport)
	var forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	var plan=choose_scaling(pixel_height,forward)
	scale_3d=plan[0]
	scaler=plan[2]
	var fxaa=forward and plan[1]!=TEMPORAL
	viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA if fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	set_scaling(viewport,plan[1],scale_3d)

func cycle(city):
	tier=(tier+1)%NAMES.size()
	apply(city)
	city.progress.set_value("exploration","graphics",tier)
	city.save_place()
	city.caution("Graphics   /   "+NAMES[tier]+"       ·       I   Performance")
	city.ui.queue_redraw()

# Recent frame intervals in microseconds. The city overlay samples the same
# render clock as adaptive scaling, before its stall clamp or warm-up delay.
# Keep at most ten seconds or 2,400 intervals on high-refresh displays.
const HISTORY_US=10000000
const HISTORY_CAP=2400
var intervals=PackedInt64Array()
var ranked=PackedInt64Array()
var interval_count=0
var interval_start=0
var interval_us=0
var refresh_us=0
var stats_ready=false
var average_fps=0.
var p95_ms=0.
var worst_ms=0.
var timing_line="Measuring frames…"

func clear_stats():
	interval_count=0
	interval_start=0
	interval_us=0
	refresh_us=0
	stats_ready=false
	average_fps=0.
	p95_ms=0.
	worst_ms=0.
	timing_line="Measuring frames…"

func record_frame(usec):
	if not stats or hospital or usec<=0: return
	if intervals.is_empty(): intervals.resize(HISTORY_CAP)
	while interval_count>0 and (interval_count==HISTORY_CAP or interval_us+usec>HISTORY_US):
		interval_us-=intervals[interval_start]
		interval_start=(interval_start+1)%HISTORY_CAP
		interval_count-=1
	intervals[(interval_start+interval_count)%HISTORY_CAP]=usec
	interval_count+=1
	interval_us+=usec
	refresh_us+=usec
	# At most two percentile calculations and label changes per second.
	if refresh_us<500000: return
	refresh_us=0
	ranked.resize(interval_count)
	for i in interval_count:
		ranked[i]=intervals[(interval_start+i)%HISTORY_CAP]
	ranked.sort()
	average_fps=interval_count*1000000./interval_us
	p95_ms=ranked[ceili(.95*interval_count)-1]*.001
	worst_ms=ranked[-1]*.001
	timing_line="%.1f s   ·   %.1f avg FPS   ·   p95 %.1f ms   ·   worst %.1f ms"%[interval_us*.000001,average_fps,p95_ms,worst_ms]

func pause_timer():
	if stats_ready or interval_count: clear_stats()
	previous_usec=0
	frame_ms=0.

func tick(viewport):
	# Simulation steps can be clamped on a slow GPU. Only count real
	# intervals between rendered frames, excluding time on the map.
	var now=Time.get_ticks_usec()
	if previous_usec:
		if stats_ready: record_frame(now-previous_usec)
		var dt=(now-previous_usec)/1000000.
		frame_ms=lerpf(frame_ms,dt*1000.,1.-exp(-dt*3.)) if frame_ms>0. else dt*1000.
		sample(viewport,dt)
	stats_ready=stats and not hospital
	previous_usec=now

func sample(viewport,dt):
	if active_height(viewport)!=pixel_height:
		reset_window()
		delay=1.5
		rescale(viewport)
	if delay>0.:
		delay-=dt
		return
	if dt<=0.: return
	# The performance walk logs every stall. For adaptation only, limit
	# the influence of a single stall and require repeated slow frames.
	dt=minf(dt,.10)
	recovery=maxf(0.,recovery-dt)
	seconds+=dt
	frames+=1
	if dt>.026: slow_frames+=1
	if seconds<1.6: return
	var fps=frames/seconds
	var pressure=slow_frames>=maxi(3,ceili(frames*.18))
	seconds=0.
	frames=0
	slow_frames=0
	var old=factor
	fast_windows=fast_windows+1 if fps>54 and not pressure and recovery<=0. else 0
	if pressure or fps<37.:
		factor=maxf(.62,factor-.08)
		# Don't bounce back to a recently unsustainable size on a quiet
		# stretch of street. Every resize discards temporal history.
		recovery=10.
	elif fast_windows>=3:
		factor=minf(.84 if tier==0 else 1.,factor+.04)
		fast_windows=0
	if not is_equal_approx(old,factor):
		rescale(viewport)
		delay=1.
