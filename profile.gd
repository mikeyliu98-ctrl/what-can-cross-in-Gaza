extends RefCounted

const GENDERS=["Woman","Man","Nonbinary"]
const NAMES=["Mariam","Yousef","Nour"]
const STYLES=["Field cap","Headscarf","Uncovered"]
const TONES=["c58a60","a06446","754832"]
var gender=0
var style=0
var tone=1

func _init():
	var cfg=ConfigFile.new()
	cfg.load("user://character.cfg")
	gender=clampi(cfg.get_value("player","gender",0),0,2)
	style=clampi(cfg.get_value("player","style",0),0,2)
	tone=clampi(cfg.get_value("player","tone",1),0,2)

func save():
	var cfg=ConfigFile.new()
	cfg.set_value("player","gender",gender)
	cfg.set_value("player","style",style)
	cfg.set_value("player","tone",tone)
	cfg.save("user://character.cfg")

func first_name():
	return NAMES[gender]

static func badge(parent,position,width,yaw=0.0):
	var mesh=MeshInstance3D.new()
	parent.add_child(mesh)
	mesh.mesh=QuadMesh.new()
	mesh.mesh.size=Vector2(width,width*58.0/132)
	mesh.position=position
	mesh.rotation.y=yaw
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=preload("res://textures/wfp.svg")
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override=mat
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh
