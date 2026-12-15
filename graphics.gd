extends RefCounted

# The UI renders at the full window resolution. Only the 3D image scales.
const NAMES=["Air","Balanced","Cinematic"]
const TEMPORAL=Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
var tier=1
var stats=false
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

func horizon():
	return [192.,252.,335.][tier]

func detail_distance():
	return [62.,82.,114.][tier]

func setup(city,hospital_visit=false):
	hospital=hospital_visit
	var viewport=city.get_viewport()
	previous=[viewport.msaa_3d,viewport.screen_space_aa,viewport.scaling_3d_mode,viewport.scaling_3d_scale,viewport.fsr_sharpness,viewport.use_taa]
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
	viewport.disable_3d=false

func apply(city):
	var viewport=city.get_viewport()
	var forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	# The hospital already has three baked sun positions, local probes and
	# a planar mirror. The streamed city still needs its dynamic GI path.
	var dynamic_city=tier==2 and not hospital
	# Compatibility lacks temporal and post-process edge smoothing.
	var msaa=dynamic_city or (tier==2 and not forward)
	var sun=city.world.sky_sun
	var env=city.world.sky_environment
	viewport.fsr_sharpness=.49
	viewport.use_taa=false
	if not msaa: viewport.msaa_3d=Viewport.MSAA_DISABLED
	sun.directional_shadow_max_distance=[48.,72.,118.][tier]
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if dynamic_city else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1=.082 if dynamic_city else .24
	sun.directional_shadow_blend_splits=tier!=0
	sun.shadow_blur=[1.,1.24,1.6][tier]
	env.sdfgi_enabled=forward and dynamic_city
	env.volumetric_fog_enabled=forward and dynamic_city
	env.ssao_enabled=forward and tier>0
	env.ssr_enabled=forward and dynamic_city
	env.glow_enabled=tier>0
	city.world.set_daylight(city.daylight)
	city.camera.far=horizon()
	city.stream_anchor=Vector2.INF
	factor=[.78,.9,.8 if hospital else 1.][tier]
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
	var ceiling=[810.,1080.,1440. if hospital else 2160.][tier]
	var base=minf(1.25 if hospital and tier==2 else 1.,ceiling/maxi(1,height))
	return clampf(base*factor,.3,1.)

func choose_scaling(height,forward):
	var amount=requested_scale(height)
	var mode=Viewport.SCALING_3D_MODE_BILINEAR
	if forward and (tier!=2 or hospital):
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

func rescale(viewport):
	pixel_height=maxi(1,viewport.size.y)
	var forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	var plan=choose_scaling(pixel_height,forward)
	scale_3d=plan[0]
	scaler=plan[2]
	var fxaa=forward and (tier!=2 or hospital) and plan[1]!=TEMPORAL
	viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA if fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	set_scaling(viewport,plan[1],scale_3d)

func cycle(city):
	tier=(tier+1)%NAMES.size()
	apply(city)
	city.progress.set_value("exploration","graphics",tier)
	city.save_place()
	city.caution("Graphics   /   "+NAMES[tier]+"       ·       I   Performance")
	city.ui.queue_redraw()

func sample(viewport,dt):
	if viewport.size.y!=pixel_height:
		reset_window()
		delay=1.5
		rescale(viewport)
	if delay>0.:
		delay-=dt
		return
	if (tier==2 and not hospital) or dt<=0.: return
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
