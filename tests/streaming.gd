extends SceneTree
# Also useful to compare headless travel time across exported PCKs.
func _initialize():
	call_deferred("run")

func run():
	var start=Time.get_ticks_usec()
	var city=load("res://city.tscn").instantiate()
	var journal="user://streaming-%d.cfg"%OS.get_process_id()
	city.journal_path=journal
	root.add_child(city)
	city.set_physics_process(false)
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
	print("Atlas setup (ms) ",(Time.get_ticks_usec()-start)*.001)
	city.select(5)
	var before=Time.get_ticks_usec()
	city.travel()
	print("Old City travel (ms) ",(Time.get_ticks_usec()-before)*.001)
	var tests_ok=true
	for i in 2000:
		if city.queue.is_empty(): break
		city.stream(city.pin)
	var near=city.live.values().filter(func(b):return not b.distant).size()
	print("Old City loaded (ms) ",(Time.get_ticks_usec()-before)*.001,", detailed ",near,", total ",city.live.size())
	tests_ok=city.queue.is_empty() and city.live.has(city.cell)
	if city.get("graphics")!=null:
		tests_ok=tests_ok and near<=4 and city.live.size()<25
		# Move away from the market past a series of streaming thresholds.
		# This test deliberately drives the loader without moving the avatar.
		for dx in range(0,177,4):
			var p=city.pin+Vector2(dx,0.)
			city.stream(p,false,true)
			if not city.live.has(city.cell) or city.live[city.cell].distant:
				push_error("Missing collision at "+str(p))
				tests_ok=false
			OS.delay_msec(3)
		if ResourceLoader.exists(city.StreetCache.path("3_3",false)):
			if DisplayServer.get_name()=="headless":
				print("Synchronously loaded blocks ",city.bake_hits)
				tests_ok=tests_ok and city.bake_hits>0 and city.streamed_bakes==0 and city.loading_block.is_empty()
			else:
				print("Worker-loaded blocks ",city.streamed_bakes)
				tests_ok=tests_ok and city.streamed_bakes>0
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
	city.wind.stop()
	city.queue_free()
	# Let deferred GPU frees finish before shutting down a displayed test.
	for frame in 6: await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	OS.delay_msec(300)
	quit(0 if tests_ok else 1)
