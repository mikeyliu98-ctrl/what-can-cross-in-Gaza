extends SceneTree
# Run after --import and before exporting. Bypass any old cache on disk.
const Cache=preload("res://streets_cache.gd")
func _initialize():
	call_deferred("run")

func run():
	if DisplayServer.get_name()=="headless":
		push_error("Bake on a graphical display. The dummy rendering driver drops MultiMesh transforms.")
		quit(1)
		return
	var city=load("res://city.tscn").instantiate()
	city.journal_path="user://baker-%d.cfg"%OS.get_process_id()
	city.use_bakes=false
	root.add_child(city)
	city.set_physics_process(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Cache.ROOT))
	var failed=false
	for war in [false,true]:
		city.Block.wartime=war
		for key in Cache.KEYS:
			var tile=city.Block.new()
			tile.tile_key=key
			tile.prepare(city.trees,false)
			tile.build_slice(city.read_tile(key),city.materials,city.scenery.get(key,city.EMPTY_SCENERY),0)
			var error=Cache.bake(tile,war)
			if error!=OK:
				push_error(error_string(error))
				failed=true
			print("Baked ",Cache.path(key,war)," ",tile.doors.size()," door bins")
			tile.free()
	city.wind.stop()
	# Let the renderer finish the pending sky update before freeing its
	# environment. On Godot 4.6 OpenGL, freeing it before the first draw
	# leaves the two radiance textures allocated at shutdown.
	await RenderingServer.frame_post_draw
	city.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://baker-%d.cfg"%OS.get_process_id()))
	quit(1 if failed else 0)
