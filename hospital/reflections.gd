extends Node
# The water plane is 61.1 cm above the paving. A single target serves
# the pool and terrazzo. Their layer masks exclude the sampling surfaces.
const HEIGHT=.611
const CENTRE=Vector3(0,HEIGHT,-35)
const RADIUS=2.1
const REFLECT=Basis(Vector3.RIGHT,Vector3.DOWN,Vector3.BACK)
var surface
var tiles
var reflecting_tiles=false
var reflected
var view
var active=false
var pixel_height=0
var age=0.
var frame_period=1./60.
var sampled_pose=Transform3D.IDENTITY
var sampled_fov=0.
var sampled_photo=false

func setup(material,floor_mat,env,tier):
	surface=material
	tiles=floor_mat
	tiles.set_shader_parameter("polished_floor",false)
	surface.set_shader_parameter("planar",false)
	reflecting_tiles=false
	if not view:
		view=SubViewport.new()
		view.process_mode=Node.PROCESS_MODE_DISABLED
		view.positional_shadow_atlas_size=0
		add_child(view)
		reflected=Camera3D.new()
		reflected.cull_mask=32
		reflected.near=.08
		reflected.far=44.
		view.add_child(reflected)
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	surface.set_shader_parameter("reflection",view.get_texture())
	tiles.set_shader_parameter("reflected_hall",view.get_texture())
	# The water ripples and the five taps of the worn floor glaze spread
	# highlights across several pixels. Keep one stable size for both so
	# walking through the door never reallocates the render target.
	pixel_height=[160,240,352][tier]
	view.mesh_lod_threshold=[4.,3.5,2.5][tier]
	resize_mirror()
	# The mirror camera shares the scenery, characters and current sky,
	# with no second set of screen-space or indirect lighting passes.
	var mirror=env.duplicate()
	mirror.ssao_enabled=false
	mirror.ssr_enabled=false
	mirror.sdfgi_enabled=false
	mirror.glow_enabled=false
	mirror.volumetric_fog_enabled=false
	reflected.environment=mirror
	active=false
	age=0.
	frame_period=1./60.
	sampled_photo=false

func resize_mirror():
	# Match the camera's aspect even when the game is letterboxed.
	var size=get_viewport().get_visible_rect().size
	var target=Vector2i(maxi(1,roundi(pixel_height*size.aspect())),pixel_height)
	if view.size==target: return false
	view.size=target
	return true

func sees_pool(camera,tier,photo):
	var p=camera.global_position
	if p.z> -23.8 or p.y<=HEIGHT: return false
	var reach=18. if photo else [10.,14.,18.][tier]
	if p.distance_squared_to(CENTRE)>reach*reach: return false
	# Test the whole horizontal disc. Its centre may be off screen while
	# the near rim fills a corner, or the camera may be looking over it.
	for plane in camera.get_frustum():
		var extent=RADIUS*Vector2(plane.normal.x,plane.normal.z).length()
		if plane.distance_to(CENTRE)>extent: return false
	return true

func sees_floor(camera):
	var p=camera.global_position
	if absf(p.x)>=17.9 or p.z>=0. or p.z<=-24.: return false
	# With the bottom edge looking past the first five metres of floor,
	# only a distant sliver can catch a reflection. The material already
	# projects soft ceiling highlights there, including in narrow portraits.
	var lower=-camera.global_basis.z-camera.global_basis.y*tan(deg_to_rad(camera.fov)*.5)
	return -lower.y*5.>p.y

func update(camera,tier,dt,hall_allowed,photo=false):
	if not reflected: return false
	var water=sees_pool(camera,tier,photo)
	var hall=hall_allowed and tier>0 and not water and sees_floor(camera)
	var changed=water!=active or hall!=reflecting_tiles
	if changed:
		active=water
		reflecting_tiles=hall
		tiles.set_shader_parameter("polished_floor",hall)
		surface.set_shader_parameter("planar",water)
		if not water and not hall:
			view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if not water and not hall: return false

	age+=dt
	frame_period=lerpf(frame_period,minf(dt,.083),.12)
	var pose=camera.global_transform
	var distance_sq=pose.origin.distance_squared_to(sampled_pose.origin)
	var facing=pose.basis.z.dot(sampled_pose.basis.z)
	var zoom=absf(camera.fov-sampled_fov)
	# Cuts, a lens change or the first frame in photo mode must never
	# inherit a different shot. Small movement accumulates against the
	# last rendered pose instead of disappearing frame by frame.
	var moved=distance_sq>.000025 or facing<.999998 or zoom>.05
	var cut=distance_sq>1. or facing<.978 or zoom>3.
	var resized=resize_mirror()
	var refresh=changed or resized or cut or (photo and (not sampled_photo or moved))
	sampled_photo=photo
	if not refresh:
		# Water motion lives in the main shader. At rest only the people,
		# doors and wind in the reflected scene need occasional updates.
		var period=.16 if hall else .22
		if moved:
			period=[.083,.066,.05][tier] if hall else [.083,.05,.033][tier]
			# Leave a frame free for the main camera under sustained load.
			period=maxf(period,frame_period*1.35)
		if age+.0001<period: return false

	age=0.
	sampled_pose=pose
	sampled_fov=camera.fov
	reflected.far=28. if hall else 36.
	reflected.cull_mask=16 if hall else 32
	reflected.fov=camera.fov
	var height=0. if hall else HEIGHT
	reflected.global_transform=Transform3D(REFLECT*pose.basis*REFLECT,REFLECT*pose.origin+Vector3.UP*(2.*height))
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	return true
