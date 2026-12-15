extends SceneTree

# Godot 4.6 --headless --fixed-fps 60 --script tests/city_coverage.gd
# Travel with the atlas, exercise the live player capsule, then switch layers
# from *inside* the walk-through buildings that lose their doors.
var city
var journal="user://coverage-%d.cfg"%OS.get_process_id()
var failures=0
var checks=0
var visits=0
var closures=[]

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func key(k,down):
	var e=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func press(k):
	key(k,true)
	key(k,false)

func settle():
	await physics_frame
	await physics_frame

func open_city():
	city=load("res://city.tscn").instantiate()
	city.journal_path=journal
	root.add_child(city)
	# Manually step the city between visits, with physics frames for Jolt
	# to attach new collision geometry and retire the last street.
	city.set_physics_process(false)
	await settle()

func close_city():
	for audio in [city.wind,city.engine,city.speech,city.foot,city.latch]:
		audio.stop()
	city.queue_free()
	for i in 6:
		await process_frame
		OS.delay_msec(15)

func movable():
	# A gap the size of the capsule is not enough. At least one of the
	# eight walking directions should lead out of the landing area.
	var start=city.player.position
	for n in 8:
		var step=Vector3.FORWARD.rotated(Vector3.UP,city.heading+n*TAU/8.)*.09
		for i in 28:
			if city.player.move_and_collide(step): break
			if not city.allowed(city.point(city.player.position)): break
			if i==27:
				city.player.position=start
				return true
		city.player.position=start
	return false

func arrival(label):
	var sought=city.pin
	press(KEY_ENTER)
	await settle()
	city._physics_process(1./60.)
	await physics_frame
	var p=city.player.position
	check(city.mode=="" and city.allowed(city.point(p)),label+" inside the city")
	check(city.point(p).distance_to(sought)<1.,label+" near the chosen arrival")
	check(city.live.has(city.cell) and not city.live[city.cell].distant,label+" collision block loaded")
	check(city.clear_at(p,.28,.28,0,true) and movable(),label+" clear spawn and walking space")
	visits+=1

func visit_journal(i):
	var label=city.walks[i][0]
	city.select(i)
	await arrival(label)
	press(KEY_E)
	check(city.mode=="note" and city.note_index==i,label+" journal accessible")
	if city.mode!="": press(KEY_ESCAPE)
	var start=city.player.position
	key(KEY_W,true)
	for j in 10: city._physics_process(1./60.)
	key(KEY_W,false)
	check(city.point(city.player.position).distance_to(city.point(start))>.28,label+" walking input moves player")
	press(KEY_M)

func visit_site(i,war):
	var site=city.sites[i]
	city.select_site(i)
	await arrival(site.name)
	city.nearby_door()
	var door=city.doorway and city.doorway[2]==site.id
	check(door!=war,site.name+" door matches the era")
	if not war and door:
		var p=city.player.position
		press(KEY_B)
		check(city.room and city.room.kind==site.id and city.room.walkable(city.room.eye),site.name+" interior opens safely")
		if city.room: press(KEY_ESCAPE)
		check(city.mode=="" and city.player.position.is_equal_approx(p),site.name+" room exit preserves the street")
	press(KEY_M)

func footprint(mark):
	return city.coords(city.read_tile(mark.tile)[1][int(mark.building)],1)

func walk_to_threshold(mark):
	var aim=Vector2(mark.threshold[0],mark.threshold[1])-city.point(city.player.position)
	var step=city.pos(aim.normalized())*.08
	for j in ceili((aim.length()+.95)/.08):
		if city.player.move_and_collide(step): break
	return Geometry2D.is_point_in_polygon(city.point(city.player.position),footprint(mark))

func visit_place(i,war):
	var mark=city.places.marks[i]
	city.places.choose(i)
	await arrival(mark.name)
	city.places._process(.01)
	check(city.places.near==i,mark.name+" plaque at arrival")
	if mark.has("tile"):
		var closed=city.places.closed_in_layer(mark)
		if war and closed: closures.append(i)
		var start=city.player.position
		check(walk_to_threshold(mark)!=closed,mark.name+" physical entrance matches plaque")
		city.player.position=start
	press(KEY_M)

func switch_inside(i):
	var mark=city.places.marks[i]
	city.places.choose(i)
	city.travel()
	await settle()
	check(walk_to_threshold(mark),mark.name+" enter before layer change")
	var pin=city.pin
	city.world.toggle_layer()
	await settle()
	var p=city.player.position
	check(city.world.wartime and not Geometry2D.is_point_in_polygon(city.point(p),footprint(mark)),mark.name+" exits before the walls close")
	check(city.clear_at(p,.28,.28,0) and movable(),mark.name+" can walk after the layer change")
	check(city.progress.get_value("exploration","position",Vector2.INF).distance_to(city.point(p))<.1,mark.name+" safe location saved")
	city.world.toggle_layer()
	await settle()
	check(not city.world.wartime and city.pin==pin and movable(),mark.name+" can return to historical layer")
	city.atlas()

func custom_pins():
	# In this historical extract some road lines overlap closed building
	# footprints. A collision-free point strictly inside a ring is a trap.
	for row in [[Vector2(839.3,-4302.),"5_-27",3],[Vector2(1949.1,248.4),"12_1",5]]:
		var ring=city.coords(city.read_tile(row[1])[1][row[2]],1)
		city.set_pin(row[0])
		press(KEY_ENTER)
		await settle()
		var p=city.point(city.player.position)
		check(not Geometry2D.is_point_in_polygon(p,ring) and city.allowed(p) and p.distance_to(row[0])<35. and movable(),"Custom pin clear of closed building in "+row[1])
		city.atlas()
	# Mimic an old saved position inside a now-closed building.
	var mark=city.places.marks[closures.front()]
	var outline=footprint(mark)
	var point=Vector2(mark.threshold[0],mark.threshold[1])
	point+=city.places.entrance(closures.front()).direction_to(point)
	var spot=city.places.entrance(closures.front())
	await close_city()
	var save=ConfigFile.new()
	save.set_value("exploration","position",point)
	save.set_value("exploration","wartime",true)
	save.save(journal)
	await open_city()
	var restored=city.point(city.player.position)
	check(city.world.wartime and not Geometry2D.is_point_in_polygon(restored,outline) and restored.distance_to(spot)<15. and movable(),"Old journal inside closed building restores outside")
	# These road points can be occupied by debris or parked cars in wartime.
	# The map must retain the intended pin when arrival shifts to one side.
	for at in [Vector2(2009.3,-677.3),Vector2(216.9,725.2),Vector2(939.9,1128.2),Vector2(-1822.4,-364.8)]:
		city.set_pin(at)
		var target=city.pin
		press(KEY_ENTER)
		await settle()
		var p=city.player.position
		check(city.mode=="" and city.pin==target and city.point(p).distance_to(target)<9.,"Wartime pin retained at "+str(at))
		check(city.allowed(city.point(p)) and city.clear_at(p,.28,.28,0) and movable(),"Wartime pin has room to walk at "+str(at))
		city.atlas()

func historical_save():
	# A saved custom destination can be both the spawn and the active pin.
	var point=Vector2(1949.1,248.4)
	var ring=city.coords(city.read_tile("12_1")[1][5],1)
	await close_city()
	var save=ConfigFile.new()
	save.set_value("exploration","position",point)
	save.set_value("exploration","destination",-1)
	save.set_value("exploration","pin",point)
	save.save(journal)
	await open_city()
	for stage in ["restore","travel again"]:
		if stage=="travel again":
			press(KEY_ENTER)
			await settle()
		var here=city.point(city.player.position)
		check(city.restored and not city.world.wartime and city.destination==-1,"Legacy custom destination active on "+stage)
		check(here.distance_to(point)<35. and not Geometry2D.is_point_in_polygon(here,ring) and city.allowed(here) and movable(),"Legacy custom pin avoids closed footprint on "+stage)

func run():
	await open_city()
	check(city.pins.size()==10 and city.sites.size()==6 and city.places.marks.size()==25,"All atlas destinations present")
	for war in [false,true]:
		city.world.set_wartime(war)
		print("Checking ", "wartime" if war else "historical", " city")
		for i in city.pins.size(): await visit_journal(i)
		for i in city.sites.size(): await visit_site(i,war)
		for i in city.places.marks.size(): await visit_place(i,war)
	check(closures.size()==6,"Six damaged venues close their physical entrances")
	city.world.set_wartime(false)
	await settle()
	for i in closures: await switch_inside(i)
	if closures: await custom_pins()
	await historical_save()
	await close_city()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	print("City coverage ",visits," arrivals, ",checks," checks, failures ",failures)
	quit(1 if failures else 0)
