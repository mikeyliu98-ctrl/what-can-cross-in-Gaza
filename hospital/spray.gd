extends MeshInstance3D

func _ready():
	var rng=RandomNumberGenerator.new()
	rng.seed=189
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for jet in 8:
		var centre=Vector3.BACK.rotated(Vector3.UP,jet*TAU/8.)*1.6
		for i in 21:
			var dir=Vector3.BACK.rotated(Vector3.UP,rng.randf()*TAU)
			st.set_normal(dir)
			st.set_uv(Vector2(rng.randf(),rng.randf()))
			var d=rng.randf_range(.0025,.007)
			var a=Vector3.UP*d*1.8
			var b=dir*d
			var c=Vector3.UP.cross(dir)*d
			for corner in [-b,c,a,b,-c,a,-b,-c,-a,b,c,-a]:
				st.add_vertex(centre+corner)
	position=Vector3(0,.61,-35)
	mesh=st.commit()
	extra_cull_margin=.32
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers=4
	visibility_range_end=12.
	material_override=ShaderMaterial.new()
	material_override.shader=preload("res://hospital/spray.gdshader")
