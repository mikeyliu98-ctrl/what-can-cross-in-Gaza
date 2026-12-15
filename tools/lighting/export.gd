extends SceneTree
# Export the actual opaque static geometry in world space. Keep the sliding
# doors, visitors and pond out of the transport bake.
func _initialize():
	call_deferred("collect")

func collect():
	var args=OS.get_cmdline_user_args()
	if args.size()!=1:
		push_error("Expected a path for the triangles")
		quit(1)
		return
	var f=FileAccess.open(args[0],FileAccess.WRITE)
	if not f:
		quit(1)
		return
	for part in preload("res://hospital/visit.gd").COMPONENTS:
		var node=part.new()
		root.add_child(node)
		if part==preload("res://hospital/ambulance.gd"): node.position=Vector3(7,0,8)
		node.build()
		for item in node.find_children("*","MeshInstance3D",true,false):
			if not item.mesh or not item.is_visible_in_tree() or item.layers & 4: continue
			if item.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
			var mat=item.material_override
			if mat is ShaderMaterial and mat.shader and "botany_bird" in mat.shader.resource_path: continue
			var vertices=item.mesh.get_faces()
			if vertices.is_empty(): continue
			var transformed=item.global_transform*vertices
			# Thin leaf cards cover just part of each rectangle.
			if mat is ShaderMaterial and mat.shader and "botany.gdshader" in mat.shader.resource_path:
				var subset=PackedVector3Array()
				for i in range(0,transformed.size()-2,15):
					subset.append_array(transformed.slice(i,i+3))
				transformed=subset
			f.store_buffer(transformed.to_byte_array())
		# Orchard, street trees and repeated props use local instance matrices.
		for item in node.find_children("*","MultiMeshInstance3D",true,false):
			var mm=item.multimesh
			if not mm or not mm.mesh or item.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
			for i in mm.mesh.get_surface_count():
				if mm.mesh.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES: continue
				var mat=mm.mesh.surface_get_material(i)
				var leaves=mat is ShaderMaterial and mat.shader and "botany.gdshader" in mat.shader.resource_path
				var a=mm.mesh.surface_get_arrays(i)
				var raw=a[Mesh.ARRAY_VERTEX]
				var indices=a[Mesh.ARRAY_INDEX]
				var points=PackedVector3Array()
				var length=indices.size() if indices!=null else raw.size()
				for j in range(0,length-2,15 if leaves else 3):
					for k in range(j,j+3):
						points.append(raw[indices[k] if indices!=null else k])
				for j in mm.instance_count:
					var transform=item.global_transform*mm.get_instance_transform(j)
					f.store_buffer((transform*points).to_byte_array())
		node.queue_free()
		await process_frame
	print(f.get_position()/36," static triangles")
	f.close()
	await process_frame
	quit()
