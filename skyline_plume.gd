extends MultiMeshInstance3D

# One animated, depth-tested draw. A short unshadowed light warms nearby surfaces.
const FIELDS=preload("res://textures/dust_fields.png")
const PLUME=preload("res://skyline_plume.gdshader")
var material=ShaderMaterial.new()
var glow:OmniLight3D

func setup(seed_value:int, close:bool, streak:bool):
	var size_factor=.195 if close else 1.
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=QuadMesh.new()
	batch.instance_count=108 if streak else 64
	for i in batch.instance_count: batch.set_instance_transform(i,Transform3D.IDENTITY)
	multimesh=batch
	custom_aabb=AABB(Vector3(-84.,-20.,-66.)*size_factor,Vector3(168.,108.,132.)*size_factor)
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.shader=PLUME
	material.set_shader_parameter("fields",FIELDS)
	material.set_shader_parameter("phase",float(seed_value%127)*.0495)
	material.set_shader_parameter("drift",1. if seed_value%2 else -1.)
	material.set_shader_parameter("trail",streak)
	material.set_shader_parameter("dark",streak)
	material.set_shader_parameter("size_scale",size_factor)
	material_override=material
	if not glow:
		glow=OmniLight3D.new()
		glow.shadow_enabled=false
		glow.light_color=Color("ffb26b")
		glow.light_volumetric_fog_energy=0.
		add_child(glow)
	glow.position=Vector3.UP*(2. if close else 5.)
	glow.omni_range=13. if close else 26.
	glow.omni_attenuation=1.15
	show_time(-1.,false)

func show_time(t:float,allow_flash:bool):
	material.set_shader_parameter("age",t)
	material.set_shader_parameter("flash",allow_flash)
	visible=t>=-.66 and t<40.
	glow.visible=allow_flash and t>=0. and t<.46
	if glow.visible:
		glow.light_energy=24.*smoothstep(0.,.042,t)*(1.-smoothstep(.049,.46,t))
