extends SceneTree
# Run with Godot 4.6 --headless --fixed-fps 60 --script tests/places.gd.
# Pass -- --baked to check locally generated scenes after tools/bake_city.gd.
# These gold markers are separate from the six historical B-key visits.
var failures=0
var city
var places

func _initialize():
	call_deferred("run")

func check(ok,label):
	if not ok:
		failures+=1
		push_error(label)
	else:
		print("PASS ",label)

func open_city(journal):
	city=load("res://city.tscn").instantiate()
	city.journal_path=journal
	city.use_bakes="--baked" in OS.get_cmdline_user_args()
	root.add_child(city)
	city.set_physics_process(false)
	places=city.places

func walk_through(mark):
	var ring=city.coords(city.read_tile(mark.tile)[1][int(mark.building)],1)
	var start=city.player.position
	if Geometry2D.is_point_in_polygon(city.point(start),ring): return false
	var target=Vector2(mark.threshold[0],mark.threshold[1])
	var delta=target-city.point(start)
	var step=city.pos(delta.normalized())*.09
	var inside=8. if mark.kind in ["hospital","university","cultural","civic","church"] else 4.
	var steps=ceili((delta.length()+inside)/.09)
	# Exercise the real player capsule both ways, including the jambs.
	for i in steps:
		if city.player.move_and_collide(step): return false
	if not Geometry2D.is_point_in_polygon(city.point(city.player.position),ring): return false
	for i in steps:
		if city.player.move_and_collide(-step): return false
	return city.player.position.distance_to(start)<.03

func walk_ground(mark):
	# A valid map pin can still point to a missing asset, as at the port
	# when the unstreamed offshore tile held all of the harbour geometry.
	var found=false
	for block in city.live.values():
		if block.distant: continue
		for node in block.get_children():
			if node is Label3D and node.text==mark.name.to_upper():
				found=true
	if not found: return false
	var start=city.player.position
	var step=city.pos((Vector2(mark.x,mark.z)-city.point(start)).normalized())*.1
	var count=58 if mark.kind=="stadium" else 21
	for j in count:
		if city.player.move_and_collide(step) or not city.allowed(city.point(city.player.position)): return false
	for j in count:
		if city.player.move_and_collide(-step): return false
	return city.player.position.distance_to(start)<.03

func run():
	var journal="user://places-%d.cfg"%OS.get_process_id()
	open_city(journal)
	await physics_frame
	for i in places.marks.size():
		var icon=city.ui.project(places.centers[i])
		check(places.marker_at(icon)==i,places.marks[i].name+" marker reachable at city scale")
	places.choose(0)
	city.select(5)
	check(places.selected<0,"Journal replaces gold marker")
	places.choose(1)
	city.select_site(0)
	check(places.selected<0,"Historical visit replaces gold marker")
	places.choose(2)
	check(city.site_index<0 and places.selected==2,"Gold marker replaces historical visit")
	city.set_pin(Vector2.ZERO)
	check(places.selected<0,"Custom pin replaces gold marker")
	for wartime in [false,true]:
		city.world.set_wartime(wartime)
		print("Wartime" if wartime else "January 2023")
		await visit_all()
	city.wind.stop()
	city.queue_free()
	await process_frame
	open_city(journal)
	check(city.restored and places.selected==places.marks.size()-1,"Saved gold marker restored")
	city.wind.stop()
	city.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	OS.delay_msec(300)
	print("Failures: ",failures)
	quit(1 if failures else 0)

func visit_all():
	var visited=0
	var open=0
	for i in places.marks.size():
		var mark=places.marks[i]
		places.choose(i)
		check(places.selected==i and city.allowed(city.pin),mark.name+" valid arrival")
		city.travel()
		await physics_frame
		await physics_frame
		places._process(.01)
		check(places.near==i and city.clear_at(city.player.position,.28,.28,0),mark.name+" clear spawn and matching plaque")
		check(absf(angle_difference(places.arrival_heading(),city.heading))<.01,mark.name+" visible ahead")
		if mark.has("tile"):
			var loaded=city.live.values().any(func(tile):return tile.tile_key==mark.tile and not tile.distant)
			var closed=places.closed_in_layer(mark)
			check(loaded and walk_through(mark)!=closed,mark.name+(" closed" if closed else " walk in and out"))
			visited+=1
		else:
			check(walk_ground(mark),mark.name+" loaded and walkable in both directions")
			open+=1
		city.atlas()
	check(visited==19 and open==6,"All 19 buildings and 6 open sites checked")
