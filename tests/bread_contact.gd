extends SceneTree

# Sample each side of the grip through different starting phases of the
# actor's idle animation. Coordinates are local to the same partner counter.
var failures=0
var checks=0

func check(ok,message):
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func _initialize(): call_deferred("go")

func go():
	var world=preload("res://yard.gd").new()
	root.add_child(world)
	var c={"world":world}
	for bus in [true,false]:
		var desk=preload("res://bread_delivery.gd").new()
		world.add_child(desk)
		desk.build(c,bus)
		var person=desk.speaker
		var gap=0.
		var clear=INF
		var grips=0
		person.talking=true
		for offset in 6:
			for rate in [10.,30.,60.]:
				person.idle_time=person.Figure.clip_length("idle")*offset/6.
				for f in int(rate*4.):
					desk.receive(f/(rate*4.))
					person.pose_actor(1./rate,false)
					for side in [-1,1]:
						var hand="r" if side<0 else "l"
						if person.beat>.74 and person.beat<1.54:
							grips+=1
							var palm=person.transform*person.figure.bone_point("hand_"+hand,Vector3(.02*side,.087,.001))
							var handle=desk.basket.position+Vector3(side*.306,.24,0.)
							gap=maxf(gap,handle.distance_to(palm))
						for joint in ["index_02","middle_03","pinky_02"]:
							var point=person.transform*person.figure.bone_point(joint+"_"+hand)
							if point.z>1.015: clear=minf(clear,point.y-desk.TABLE)
		print("Shelter" if bus else "Kitchen"," / ",grips," grip samples, max gap ",snappedf(gap*1000.,.01)," mm, finger clearance ",snappedf(clear*1000.,.01)," mm")
		check(grips>500 and gap<.005,"Palms meet both handles during the pull")
		check(is_finite(clear) and clear>.04,"Fingers stay above the table")
		desk.receive(1.)
		check(desk.basket.visible and absf(desk.basket.position.y-desk.TABLE)<.001,"The tray rests on the counter")
		desk.receive(0.)
		check(not desk.basket.visible,"Waiting team starts with no bread tray")
		desk.free()
	world.queue_free()
	for i in 4: await process_frame
	print("Bread contact checks ",checks," failures ",failures)
	quit(1 if failures else 0)
