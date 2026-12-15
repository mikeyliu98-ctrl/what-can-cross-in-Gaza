extends Node
# The water plane is 61.1 cm above the paving. Render the reflected view
# only when seen. Layers 2 (paving, basin shell) and 3 (water itself)
# are excluded so geometry below the plane cannot block the reflection.
const HEIGHT=.611
const CENTRE=Vector3(0,HEIGHT,-35)
const REFLECT=Basis(Vector3.RIGHT,Vector3.DOWN,Vector3.BACK)
var surface
var tiles
var reflecting_tiles=false
var reflected
var view
var delay=0.
var active=false

func setup(material,floor_mat,env,tier):
	surface=material
	tiles=floor_mat
	tiles.set_shader_parameter("polished_floor",false)
	surface.set_shader_parameter("planar",false)
	reflecting_tiles=false
	if not view:
		view=SubViewport.new()
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		view.process_mode=Node.PROCESS_MODE_DISABLED
		view.positional_shadow_atlas_size=0
		add_child(view)
		reflected=Camera3D.new()
		reflected.cull_mask=1
		reflected.near=.08
		reflected.far=44.
		view.add_child(reflected)
		surface.set_shader_parameter("reflection",view.get_texture())
		tiles.set_shader_parameter("reflected_hall",view.get_texture())
	view.size=[Vector2i(256,160),Vector2i(432,270),Vector2i(704,440)][tier]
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
	delay=0.

func update(camera,tier,dt,hall_allowed):
	if not reflected: return
	var offset=CENTRE-camera.global_position
	var in_range=offset.length_squared()<[100.,196.,324.][tier]
	var water=in_range and -camera.global_basis.z.dot(offset)>0. and (camera.is_position_in_frustum(CENTRE) or offset.length_squared()<30.)
	var p=camera.global_position
	var hall=hall_allowed and not water and tier>0 and absf(p.x)<17.9 and p.z<0. and p.z> -24. and camera.global_basis.z.y>-.36
	# Reuse one render target. Reflections can never depend on their own
	# output, and only the building and people are drawn for the tiles.
	if water!=active or hall!=reflecting_tiles:
		active=water
		reflecting_tiles=hall
		delay=0.
		tiles.set_shader_parameter("polished_floor",hall)
		surface.set_shader_parameter("planar",water)
	if not active and not reflecting_tiles: return
	delay-=dt
	if delay>0.: return
	delay=[.083,.042,.016][tier]
	if hall and tier==1: delay=.064
	reflected.cull_mask=16 if hall else 1
	reflected.fov=camera.fov
	var height=0. if hall else HEIGHT
	reflected.global_transform=Transform3D(REFLECT*camera.global_basis*REFLECT,REFLECT*p+Vector3.UP*(2.*height))
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
