extends StaticBody3D

# Poly Haven's terracotta arum, reworked in tools/blender/flora.py.
# One instance group at each end of the hall keeps the two gardens
# independently cullable. Only the solid pots obstruct a passing visitor.
const PLANT=preload("res://models/flora/arum.glb")
const LEAF=preload("res://models/flora/leaves.webp")
const LEAF_NR=preload("res://models/flora/leaves_nr.webp")
const CLAY=preload("res://models/flora/pot.webp")
const CLAY_NR=preload("res://models/flora/pot_nr.webp")

func build():
	var source=PLANT.instantiate()
	var model=source if source is MeshInstance3D else source.find_children("*","MeshInstance3D",true,false)[0]
	var mesh=model.mesh.duplicate()
	source.free()
	for i in mesh.get_surface_count():
		var is_leaf=mesh.surface_get_material(i).resource_name=="leaves"
		var mat=StandardMaterial3D.new()
		mat.albedo_texture=LEAF if is_leaf else CLAY
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.normal_enabled=true
		mat.normal_texture=LEAF_NR if is_leaf else CLAY_NR
		mat.roughness_texture=mat.normal_texture
		mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		mat.normal_scale=.78 if is_leaf else 1.1
		if is_leaf:
			mat.cull_mode=BaseMaterial3D.CULL_DISABLED
			mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mat.alpha_scissor_threshold=.4
			mat.backlight_enabled=true
			mat.backlight=Color("657239")
		mesh.surface_set_material(i,mat)
	batch(mesh,[[2.57,1.31,1.57,.14],[-2.57,1.31,1.52,2.38]])
	batch(mesh,[[-2.4,-25.99,1.35,1.47],[-6.72,-31.32,1.49,-.69],[-7.33,-31.56,.91,1.06],[5.22,-30.99,1.32,-1.27]])

func batch(mesh,spots):
	var cluster=MultiMeshInstance3D.new()
	var instances=MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D
	instances.mesh=mesh
	instances.instance_count=spots.size()
	var shade=SurfaceTool.new()
	shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in spots.size():
		var entry=spots[i]
		var base=Vector3(entry[0],.012,entry[1])
		var factor=entry[2]
		instances.set_instance_transform(i,Transform3D(Basis(Vector3.UP,entry[3]).scaled(Vector3.ONE*factor),base))
		var pot=CollisionShape3D.new()
		pot.shape=CylinderShape3D.new()
		pot.shape.radius=.235*factor
		pot.shape.height=.34*factor
		pot.position=base+Vector3.UP*pot.shape.height*.5
		add_child(pot)
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			shade.set_uv(uv)
			shade.add_vertex(base+Vector3(uv.x-.5,.009,uv.y-.5)*factor)
	cluster.multimesh=instances
	cluster.visibility_range_end=44.
	add_child(cluster)
	var shadow=MeshInstance3D.new()
	shadow.mesh=shade.commit()
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.material_override=ShaderMaterial.new()
	shadow.material_override.shader=preload("res://contact.gdshader")
	shadow.material_override.set_shader_parameter("radial",true)
	add_child(shadow)
