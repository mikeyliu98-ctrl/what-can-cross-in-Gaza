extends SceneTree
# Fixed, repeatable camera placements for visual inspection and per-frame
# renderer workload. This does not measure native GPU speed. Run at an
# identical resolution and fixed tick rate for both versions.
const VIEWS=[
	["gate",Vector3(-1.85,0,13),-.22,.17,""],
	["street",Vector3(0,0,24),0.,.085,""],
	["hall",Vector3(0,0,-3.15),.17,-.135,""],
	["portrait",Vector3(-5,0,-6.8),0.,0.,"receptionist"],
	["water",Vector3(0,0,-29),0.,-.108,""],
	["sunset",Vector3(-4,0,-32.2),-.92,-.13,""]]
var visit
var path=OS.get_environment("WCC_CAPTURES")
var failed=false

func _initialize():
	call_deferred("run")

func capture(view):
	var code=view[0]
	visit.player.position=view[1]
	visit.heading=view[2]
	visit.look=view[3]
	visit.first_person=code!="street"
	visit.move(Vector3.ZERO,.016)
	visit.follow(.016)
	visit.nearby()
	if view[4]!="":
		if visit.near_actor!=view[4]:
			push_error("Missing actor at "+code)
			failed=true
			return
		visit.speak()
		for i in 12:
			visit.life._process(.05)
			visit.life.get_actor(view[4]).pose_actor(.05,false)
			visit.follow(.05)
	visit.ui.queue_redraw()
	for i in 3: await process_frame
	# Average six frames, including intermittent mirror updates.
	var draws=0.
	var primitives=0.
	var shadows=0.
	for i in 6:
		await RenderingServer.frame_post_draw
		draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives+=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		shadows+=root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		if i==2 and path!="":
			var frame=root.get_texture().get_image()
			if frame.is_empty() or frame.save_png(path.path_join(code+".png"))!=OK:
				push_error("Failed to capture "+code)
				failed=true
		await process_frame
	print("VIEW %s | draws %d | primitives %d | main shadow primitives %d"%[code,roundi(draws/6.),roundi(primitives/6.),roundi(shadows/6.)])
	if view[4]!="": visit.end_talk()

func run():
	if DisplayServer.get_name()=="headless":
		push_error("This test requires a display")
		quit(1)
		return
	visit=load("res://hospital/visit.tscn").instantiate()
	visit.journal_path="user://review-%s.cfg"%OS.get_process_id()
	root.add_child(visit)
	current_scene=visit
	while not visit.ready_to_walk: await process_frame
	visit.set_physics_process(false)
	visit.show_hud=false
	if OS.get_environment("WCC_CINEMATIC")=="1":
		visit.graphics.tier=2
		visit.graphics.apply(visit)
		visit.tune_light()
	visit.graphics.delay=1e5
	print("Review ",root.size," ",RenderingServer.get_current_rendering_method()," ",visit.graphics.NAMES[visit.graphics.tier])
	for view in VIEWS:
		if view[0]=="sunset":
			visit.daylight=2
			visit.tune_light()
		await capture(view)
	print("Complete. Switching to menu")
	visit.leave("res://mission.tscn")
	await scene_changed
	print("Back in ",current_scene.name)
	for i in 4: await process_frame
	quit(1 if failed else 0)
