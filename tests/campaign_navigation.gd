extends SceneTree

# Synthetic turns keep these checks independent of artist edits to the city.
const Nav=preload("res://campaign_navigation.gd")
const Atlas=preload("res://atlas.gd")
var failures=0
var checks=0

class Route:
	const STOPS=["Yard","Entry","Cedar","Olive","Inland","North"]
	func stop(_stop):
		return Vector2(30.,-150.)
	func parked(i,at):
		return stop(i).distance_to(Vector2(at.x,at.z))<5.

class Driver extends Node3D:
	var route=Route.new()
	var truck=Node3D.new()
	var speed=0.
	var chosen_stop=3
	var campaign={"active":true,"path":PackedVector2Array()}

	func target_stop():
		return chosen_stop

	func select_stop(i):
		chosen_stop=i

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		push_error(label)
		failures+=1

func check_roads(g):
	g.route=preload("res://dispatch_route.gd").new()
	g.route.enable_campaign()
	for pair in [[0,1],[1,3],[1,5],[1,2],[3,2],[5,2]]:
		g.chosen_stop=pair[1]
		g.campaign.path=g.route.leg(pair[0],pair[1])
		var cue=Nav.trace(g)
		var length=cue.meters[-1]
		# Include the final assisted approach and every bend, even on the
		# through road past Olive to Cedar.
		var samples=[0.,length-66.,length]
		for i in cue.bends: samples.append(cue.meters[i]-1.)
		for s in samples:
			var at=cue.at(s)
			var heading=at.direction_to(cue.at(s+3.))
			g.truck.position=Vector3(at.x,0.,at.y)
			g.truck.rotation.y=atan2(-heading.x,-heading.y)
			var label=str(pair)+" at "+str(s)
			check(absf(Nav.distance(g)-(length-s))<1.,"Remaining on "+label)
			check(not Nav.guidance(g).begins_with("Turn around"),"Facing forward on "+label)
			check(Nav.arrow_point(g).is_finite(),"Arrow on "+label)

func run():
	var g=Driver.new()
	root.add_child(g)
	g.add_child(g.truck)
	g.campaign.path=PackedVector2Array([Vector2.ZERO,Vector2(0,-50),Vector2(30,-50),g.route.stop(3)])
	check(Nav.pins(g)==[2,3,5],"Only partner pins after a call")
	check(Nav.guidance(g)=="Turn right in 50 m","East from north is right")
	check(Nav.arrow_point(g)==Vector2(0,-50),"Aim towards bend before the stop")
	check(is_equal_approx(Nav.distance(g),180.),"Measure along the road")
	g.truck.position=Vector3(0.,0.,-43.)
	check(Nav.guidance(g)=="Turn right now","Inside the junction")
	g.truck.position=Vector3(6.,0.,-50.)
	g.truck.rotation.y=-PI*.5
	check(Nav.guidance(g)=="Turn left in 24 m","North from east is left")
	g.truck.rotation.y=PI*.5
	check(Nav.guidance(g).begins_with("Turn around"),"Facing away from road")
	g.truck.position=Vector3(60.,0.,-50.)
	check(Nav.guidance(g).begins_with("Return to route"),"Driving off route")
	check(Nav.arrow_point(g)==Vector2(30,-50),"Closest point when off course")
	g.truck.position=Vector3(30.,0.,-149.)
	check(Nav.guidance(g).begins_with("F   Park"),"Arrived")
	g.speed=3.
	check(Nav.guidance(g).begins_with("Space"),"Moving in the bay")
	var atlas=Atlas.new()
	atlas.city={"mode":"map","shift_game":g}
	for k in [KEY_1,KEY_5,KEY_LEFT,KEY_DOWN]:
		var e=InputEventKey.new()
		e.physical_keycode=k
		atlas.shift_input(e)
		check(g.chosen_stop==3,"Map browsing must not retarget campaign")
	atlas.shift_click(atlas.SHIFT_ROWS.position+Vector2(10,10))
	check(g.chosen_stop==3,"Classic stop list disabled")
	g.chosen_stop=1
	g.campaign.path=PackedVector2Array([Vector2(30,-149.),Vector2(30,-189.)])
	check(is_equal_approx(Nav.distance(g),40.),"New leg refreshes guidance while stationary")
	check(Nav.pins(g)==[0,1],"Only yard and entry before transfer")
	check_roads(g)
	g.campaign.active=false
	check(Nav.pins(g).size()==6 and Nav.pin_label(g,2)=="3","Legacy pins are unchanged")
	for child in [atlas.streets,atlas.symbols,atlas.chart,atlas,g]: child.free()
	print("Campaign navigation checks ",checks," failures ",failures)
	quit(failures)
