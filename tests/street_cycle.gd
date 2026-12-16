extends SceneTree
const Cycle=preload("res://street_cycle.gd")
var checks=0
var failures=0

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func _initialize(): call_deferred("run")

func run():
	var c=preload("res://city.tscn").instantiate()
	c.journal_path="user://cycle-%d.cfg"%OS.get_process_id()
	root.add_child(c)
	current_scene=c
	c.set_process(false)
	c.set_physics_process(false)
	c.mode=""
	c.mounted=false
	var bike=c.cycle
	for war in [false,true]:
		c.world.set_wartime(war)
		c.stream(Cycle.CENTER,true)
		await physics_frame
		await physics_frame
		c.player.position=c.pos(Cycle.CENTER-Cycle.AXIS.orthogonal()*6.)
		check(c.clear_at(c.pos(Cycle.CENTER),1.43,8.48,PI/4.),"Clear full loop in both street periods")
		bike.tick(c,.05)
		var rider=bike.courier
		check(rider.collision_layer==0 and rider.collision_mask==0 and not rider.is_processing(),"Non-blocking local actor")
		var rim=bike.wheels[1].rotation.x
		var pedal=bike.pedals[0].position
		var link=bike.chain[0].position
		bike.tick(c,.05)
		if not war and DisplayServer.get_name()!="headless" and OS.get_environment("WCC_CAPTURES")!="":
			c.ui.hide()
			c.places.hide()
			c.camera.position=bike.rig.to_global(Vector3(-2.,1.22,-1.3))
			c.camera.look_at(bike.rig.to_global(Vector3(.22,.91,.01)))
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_environment("WCC_CAPTURES")+"/grocery-bike.png")
		check(rim!=bike.wheels[1].rotation.x and pedal!=bike.pedals[0].position and link!=bike.chain[0].position,"Wheels, pedals and chain all roll")
		var last=bike.rig.position
		var step=0.
		var gap=0.
		var closest=INF
		var body=0.
		var laps=0
		for i in 360:
			var before=bike.distance
			bike.tick(c,.1)
			if bike.distance<before: laps+=1
			var hand=rider.transform*rider.figure.transform*rider.figure.bone_point("hand_l")
			gap=maxf(gap,hand.distance_to(Cycle.GRIP))
			step=maxf(step,last.distance_to(bike.rig.position))
			last=bike.rig.position
			for corner in c.district_life.spots:
				var point=c.point(last)
				var axis=corner.axis*corner.half
				var target=corner.center
				if axis.length()>0.: target=Geometry2D.get_closest_point_to_segment(point,corner.center-axis,corner.center+axis)
				closest=minf(closest,point.distance_to(target))
			body=maxf(body,absf((c.point(last)-Cycle.CENTER).dot(Cycle.AXIS.orthogonal())))
		print("Maximum wrist gap ",gap," m, clear of neighbours by ",closest," m")
		check(gap<.086,"Wrist stays at the handlebar through the gait cycle")
		check(laps>=1 and step<.125 and body<.81,"Both ends turn continuously inside the clear strip")
		check(closest>2.25,"No overlap with neighbour routines")
		c.truck.position=bike.rig.position+Vector3.RIGHT*8.
		c.mounted=true
		bike.horn(c)
		for i in 9: bike.tick(c,.1)
		check(bike.speed==0. and rider.waving>.5 and rider.street_focus is Vector3,"Yield and acknowledge the horn")
		c.truck.show()
		c.truck.position=bike.rig.position
		bike.tick(c,.1)
		check(not bike.rig.visible,"Do not draw the rig through a parked truck")
		c.mounted=false
		c.truck.hide()
		c.player.position=Vector3.ZERO
		bike.tick(c,.1)
		check(not bike.rig and not bike.courier and bike.wheels.is_empty(),"Unload the entire rig away from market")
		await process_frame
	if FileAccess.file_exists(c.journal_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(c.journal_path))
	c.queue_free()
	for n in 4: await process_frame
	print("Street bicycle checks ",checks," failures ",failures)
	quit(1 if failures else 0)
