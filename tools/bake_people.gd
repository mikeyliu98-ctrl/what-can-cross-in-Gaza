extends SceneTree

# Rebuild after changing bodies, garments, poses, or street outfits.
# godot --headless --path . --script tools/bake_people.gd
const Block=preload("res://block.gd")

func _initialize():
	var library=MeshLibrary.new()
	Block.bake_extras(true)
	for i in Block.extras_meshes.size():
		library.create_item(i)
		library.set_item_mesh(i,Block.extras_meshes[i])
	var error=ResourceSaver.save(library,Block.EXTRA_LIBRARY,ResourceSaver.FLAG_COMPRESS)
	if error!=OK: push_error(error_string(error))
	quit(error)
