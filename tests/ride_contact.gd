extends SceneTree

# Catch a detached work bag, a hand passing through the table or a change
# to the cab that survives a replay. Test the exported meshes as well.
var checks=0
var failures=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func contact(pickup):
	var actors=load("res://ride_actors.gd").new()
	root.add_child(actors)
	actors.build({},pickup)
	actors.resolve()
	var person=actors.speaker
	person.talking=true
	var gap=0.
	var clearance=INF
	for offset in 8:
		for rate in [10.,30.,60.]:
			person.idle_time=person.Figure.clip_length("idle")*offset/8.
			actors._clock=0.
			person.phase=0.
			for frame in int(rate*2.7):
				actors.tick(1./rate)
				if pickup:
					var handle=person.transform*person.figure.bone_point("hand_r",Vector3(-.02,.087,.001))
					gap=maxf(gap,handle.distance_to(actors.bag.position))
					# Back of the bag sweeps past the bench at x = -0.44.
					if actors.bag.position.z<1.13:
						clearance=minf(clearance,actors.bag.position.x-.116+.44)
					continue
				for side in [-1,1]:
					var hand="r" if side<0 else "l"
					if actors._clock>.74 and actors._clock<1.54:
						var palm=person.transform*person.figure.bone_point("hand_"+hand,Vector3(.02*side,.087,.001))
						var handle=actors.pot.position+Vector3(side*.306,.24,0.)
						gap=maxf(gap,palm.distance_to(handle))
					for joint in ["index_02","middle_03","pinky_02"]:
						var point=person.transform*person.figure.bone_point(joint+"_"+hand)
						if point.z>1.015: clearance=minf(clearance,point.y-.84)
	print("Hand to ", "bag" if pickup else "pot", " gap ", snappedf(gap*1000.,.01), " mm")
	check(gap<.012,"Grip centres remain within 12 mm of handles")
	check(is_finite(clearance) and clearance>=0.,"Hand or bag clears the furniture")
	actors.free()

func restore():
	var world=load("res://yard.gd").new()
	root.add_child(world)
	var truck=world.truck()
	var base=truck.get_child_count()
	var camera=Camera3D.new()
	world.add_child(camera)
	var city={"truck":truck,"camera":camera}
	var pane
	for child in truck.get_children():
		if child is MeshInstance3D and child.position.is_equal_approx(Vector3(0,2.38,-2.62)): pane=child
	check(pane!=null,"Cab window is identifiable")
	if pane:
		for original in [true,false]:
			pane.visible=original
			for explicit in [true,false]:
				for kind in ["return","batch","empty","pickup"]:
					var vehicle=load("res://ride_load.gd").new()
					truck.add_child(vehicle)
					vehicle.build(city,kind)
					vehicle.shot(city,2.)
					await process_frame
					check(pane.visible==(original and kind!="return"),"Only the passenger replaces the cab window")
					if explicit:
						vehicle.cleanup()
						vehicle.cleanup()
					vehicle.queue_free()
					await process_frame
					check(truck.get_child_count()==base and pane.visible==original,"Restore original truck after "+kind)
	world.queue_free()
	for i in 4: await process_frame

func run():
	for pickup in [false,true]: contact(pickup)
	await restore()
	print("Ride contact checks ",checks," failures ",failures)
	quit(1 if failures else 0)
