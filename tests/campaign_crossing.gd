extends SceneTree

# The player can hold W all the way through a surprise crossing. Exercise
# live physics, the animated cart and the camera on all three approaches.
var failures=0
var checks=0

func _initialize():
	call_deferred("run")

func check(ok,message):
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func throttle(down):
	var e=InputEventKey.new()
	e.physical_keycode=KEY_W
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func approach(g,dest):
	g.events.setup(1,false)
	g.campaign.route_to(g,1,dest)
	var frame=g.route.frame(g.route.DISTANCES[dest])
	g.truck.transform=frame.translated_local(Vector3(0.,0.,92.))
	g.yaw=g.truck.rotation.y
	g.player.position=g.truck.position
	g.city.stream(g.city.point(g.truck.position),true)
	g.speed=0.
	for id in g.book.ids("truck"): g.reset_crate(id)
	for j in 3: await physics_frame
	var stock=g.book.ids("truck")
	check(stock.size()==8 and g.strapped,"Full truck secured")
	g.speed=14.5
	throttle(true)
	var stopped=0.
	var entrance=g.events.CROSSING[dest]
	var closest=INF
	var lift=0.
	var rate=Engine.physics_ticks_per_second
	for n in rate*18:
		await physics_frame
		var state=g.events.snapshot()
		if state.hold:
			closest=minf(closest,g.route.offset(dest,g.truck.position).z-entrance)
			lift=maxf(lift,g.events.chase_lift())
			if g.speed<=0.: stopped+=1./rate
		if g.route.parked(dest,g.truck.position): break
	throttle(false)
	check(closest>=12. and closest<=16.,"Assist stopped before crossing")
	check(stopped>1. and stopped<5.,"Yield briefly before setting off again")
	check(lift>3. and g.events.chase_lift()==0.,"Camera clears the roof and settles")
	check(not g.campaign.yielding and g.route.parked(dest,g.truck.position),"Continue into delivery bay")
	check(g.book.ids("truck")==stock,"Secured cargo retained")
	print("Bay %d / gap %.2f m / stopped %.2f s"%[dest,closest,stopped])

func run():
	# Loading a plan now autosaves. Keep the player's own slot untouched.
	var journal="user://crossing-%d.cfg"%OS.get_process_id()
	var g=load("res://mission.tscn").instantiate()
	g.journal_path=journal
	root.add_child(g)
	current_scene=g
	g.action("chapter")
	g.plan=[1,5,2]
	g.action("load_plan")
	g.action("skip_film")
	g.book.entry="Cleared"
	g.book.inland()
	for dest in [2,3,5]: await approach(g,dest)
	g.queue_free()
	for n in 6: await process_frame
	for path in [journal,journal+".shift"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Crossing checks ",checks," failures ",failures)
	quit(1 if failures else 0)
