extends SceneTree
# Drive the actual pause-menu shortcut. Synthetic timestamps below verify
# aggregation and cancellation only. They are never hardware measurements.
var failures=0
var v
func _initialize(): call_deferred("run")
func check(condition,label):
	if condition: print("PASS ",label)
	else:
		failures+=1
		push_error(label)

func key(code):
	var event=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	v._input(event)

func run():
	v=load("res://hospital/visit.tscn").instantiate()
	root.add_child(v)
	while not v.ready_to_walk: await process_frame
	v.set_process(false)
	v.set_physics_process(false)
	var pos=v.player.position
	var camera=v.camera.transform
	var visible=v.player.visible
	var k=v.performance
	key(KEY_ESCAPE)
	key(KEY_B)
	check(v.mode=="measure" and not v.player.visible,"Test starts in pause menu")
	key(KEY_ESCAPE)
	check(v.mode=="walk" and v.camera.transform==camera and v.player.visible==visible,"Cancel restores camera and character")
	key(KEY_ESCAPE)
	key(KEY_B)
	for index in 4:
		for i in 250:
			k.advance(v,k.previous+20000)
			if k.shot!=index: break
		if k.shot==index: k.advance(v,k.previous+20000)
		check(k.results.size()==index+1,"Recorded view %d"%index)
	check(v.mode=="results" and v.life.process_mode==Node.PROCESS_MODE_DISABLED,"Results pause the scene")
	for r in k.results:
		check(is_equal_approx(r.fps,50.) and is_equal_approx(r.p95_ms,20.),"Correct timing for "+r.scene)
	check(v.player.position==pos and v.camera.transform==camera,"No player relocation or progress reset")
	key(KEY_B)
	check(k.results.is_empty() and k.shot==0 and v.mode=="measure","New run clears previous samples")
	k.initial_size=Vector2i(-1,-1)
	k.advance(v,k.previous+20000)
	check(v.mode=="walk" and k.interrupted,"Resizing invalidates the run")
	v.queue_free()
	for i in 8:
		await process_frame
		OS.delay_msec(14)
	print("Performance path failures ",failures)
	quit(1 if failures else 0)
