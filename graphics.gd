extends RefCounted

# The UI renders at the full window resolution. Only the 3D image scales.
const NAMES=["Air","Balanced","Cinematic"]
var tier=1
var stats=false
var factor=1.
var seconds=0.
var frames=0
var fast_windows=0
var scale_3d=1.
var delay=1.
var previous=[]
var pixel_height=0

func horizon():
	return [192.,252.,335.][tier]

func detail_distance():
	return [62.,82.,114.][tier]

func setup(city):
	var viewport=city.get_viewport()
	previous=[viewport.msaa_3d,viewport.screen_space_aa,viewport.scaling_3d_mode,viewport.scaling_3d_scale]
	var choice=city.progress.get_value("exploration","graphics",1)
	if choice is int: tier=clampi(choice,0,2)
	apply(city)

func restore(viewport):
	if previous.is_empty(): return
	viewport.msaa_3d=previous[0]
	viewport.screen_space_aa=previous[1]
	viewport.scaling_3d_mode=previous[2]
	viewport.scaling_3d_scale=previous[3]
	viewport.disable_3d=false

func apply(city):
	var viewport=city.get_viewport()
	var forward=RenderingServer.get_current_rendering_method()=="forward_plus"
	var film=tier==2
	var sun=city.world.sky_sun
	var env=city.world.sky_environment
	viewport.msaa_3d=Viewport.MSAA_2X if film else Viewport.MSAA_DISABLED
	viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED if film or not forward else Viewport.SCREEN_SPACE_AA_FXAA
	viewport.scaling_3d_mode=Viewport.SCALING_3D_MODE_FSR if forward and not film else Viewport.SCALING_3D_MODE_BILINEAR
	sun.directional_shadow_max_distance=[48.,72.,118.][tier]
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if film else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1=.082 if film else .24
	sun.directional_shadow_blend_splits=tier!=0
	sun.shadow_blur=[1.,1.24,1.6][tier]
	env.sdfgi_enabled=forward and film
	env.volumetric_fog_enabled=forward and film
	env.ssao_enabled=forward and tier>0
	env.ssr_enabled=forward and film
	env.glow_enabled=tier>0
	city.world.set_daylight(city.daylight)
	city.camera.far=horizon()
	city.stream_anchor=Vector2.INF
	factor=[.78,.9,1.][tier]
	delay=1.5
	fast_windows=0
	frames=0
	seconds=0.
	rescale(viewport)

func rescale(viewport):
	pixel_height=maxi(1,viewport.size.y)
	var ceiling=[810.,1080.,2160.][tier]
	scale_3d=clampf(minf(1.,ceiling/pixel_height)*factor,.3,1.)
	viewport.scaling_3d_scale=scale_3d

func cycle(city):
	tier=(tier+1)%NAMES.size()
	apply(city)
	city.progress.set_value("exploration","graphics",tier)
	city.save_place()
	city.caution("Graphics   /   "+NAMES[tier]+"       ·       I   Performance")
	city.ui.queue_redraw()

func sample(viewport,dt):
	if viewport.size.y!=pixel_height: rescale(viewport)
	if delay>0.:
		delay-=dt
		return
	if tier==2 or dt>.25: return
	seconds+=dt
	frames+=1
	if seconds<1.6: return
	# Lower slowly on sustained pressure, recover even more slowly. Ignore
	# isolated travel stalls and avoid changing render targets every frame.
	var fps=frames/seconds
	seconds=0.
	frames=0
	var old=factor
	fast_windows=fast_windows+1 if fps>54 else 0
	if fps<37: factor=maxf(.62,factor-.08)
	elif fast_windows>=3:
		factor=minf(.84 if tier==0 else 1.,factor+.04)
		fast_windows=0
	if not is_equal_approx(old,factor):
		rescale(viewport)
		delay=1.0
