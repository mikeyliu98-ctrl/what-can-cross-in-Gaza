extends SceneTree

var city
var failures=0
var checks=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if ok: print("PASS ",label)
	else:
		failures+=1
		push_error(label)

func press(k):
	var event=InputEventKey.new()
	event.physical_keycode=k
	event.pressed=true
	city._input(event)

func settle():
	await physics_frame
	await physics_frame
	city.nearby_door()

func try_room(key):
	var outside=city.player.position
	var direction=city.heading
	press(KEY_B)
	check(city.mode=="inside" and city.room and city.room.kind==key,key+" opens its own room")
	if not city.room: return
	var visit=city.room
	check(visit.walkable(visit.eye) and not visit.walkable(Vector3(80,0,0)),key+" clear spawn and bounded walls")
	var mesh=visit.get_children().filter(func(node): return node is MeshInstance3D and node.mesh is ArrayMesh)
	check(not mesh.is_empty() and mesh.back().mesh.get_surface_count()==1,key+" batched geometry")
	check(city.camera.environment==visit.env and not city.world.visible,key+" interior lighting isolated")
	check(visit.get_children().any(func(node):return node is ReflectionProbe),key+" local reflection capture")
	var solid=true
	for obstacle in visit.blocked:
		var mid=obstacle.get_center()
		solid=solid and not visit.walkable(Vector3(mid.x,1.58,mid.y))
	check(not visit.blocked.is_empty() and solid,key+" furniture collision")
	if key=="bath":
		check(visit.reflected_view and visit.reflected_view.own_world_3d,"Dedicated water reflection viewport")
		visit.walk(city,0.)
		var expected=2.*visit.WATERLINE-visit.eye.y
		check(is_equal_approx(visit.mirror_camera.position.y,expected),"Bath mirror follows eye height")
	var start=visit.eye
	var input=InputEventKey.new()
	input.physical_keycode=KEY_W
	input.pressed=true
	Input.parse_input_event(input)
	Input.flush_buffered_events()
	for j in 8: visit.walk(city,1./60)
	input=input.duplicate()
	input.pressed=false
	Input.parse_input_event(input)
	Input.flush_buffered_events()
	check(start.distance_to(visit.eye)>.12,key+" indoor forward movement")
	if key in ["home","shop","hall"]:
		await talk_inside(visit,key)
	press(KEY_F)
	press(KEY_L)
	check(not city.mounted and visit.day==city.daylight,key+" no outdoor actions indoors")
	city.save_place()
	check(city.progress.get_value("exploration","position").distance_to(city.point(outside))<.01,key+" outside save")
	press(KEY_B if checks%2 else KEY_ESCAPE)
	check(city.mode=="" and city.room==null and city.world.visible and city.camera.environment==null,key+" returns to street")
	check(city.player.position.is_equal_approx(outside) and is_equal_approx(city.heading,direction),key+" return position and direction")
	await physics_frame

func talk_inside(visit,key):
	var people=visit.occupants.filter(func(o):return o.role!="")
	check(not people.is_empty(),key+" has people to talk to")
	if people.is_empty(): return
	var body=people[0].body
	await physics_frame
	var front=body.position+body.basis.z*-1.3
	visit.eye=Vector3(front.x,1.58,front.z)
	var to=body.position-visit.eye
	visit.yaw=atan2(-to.x,-to.z)
	visit.pitch=-.2
	visit.walk(city,0.)
	check(visit.near==visit.occupants.find(people[0]),key+" resident noticed when facing them")
	press(KEY_E)
	check(visit.speaking>=0 and visit.lines[0][0]==0,key+" resident opens a conversation")
	check(body.attention!=null,key+" resident looks at the visitor")
	press(KEY_E)
	check(visit.choosing and visit.replies().size()==4,key+" three questions and goodbye")
	press(KEY_2)
	check(visit.lines[0][0]==1 and visit.lines[1][0]==0 and visit.options.size()==2,key+" chosen question answered and used up")
	for i in visit.lines.size(): press(KEY_E)
	check(visit.choosing and visit.replies().size()==3,key+" remaining questions offered")
	press(KEY_3)
	for i in 2: press(KEY_E)
	check(visit.speaking==-1 and city.mode=="inside",key+" goodbye ends the conversation")

func run():
	city=load("res://city.tscn").instantiate()
	var journal="user://architecture-%d.cfg"%OS.get_process_id()
	city.journal_path=journal
	root.add_child(city)
	await settle()
	var tags=city.Block.mosques
	var matches=0
	var halls=0
	for key in tags:
		var data=city.read_tile(key)
		var tile=city.Block.new()
		tile.tile_key=key
		tile.prepare(city.trees,false)
		for index in tags[key]:
			matches+=1
			tile.building_index=int(index)
			tile.building(data[1][int(index)])
		var visited={}
		for group in tile.doors.values():
			for door in group:
				if door[2]=="hall": visited[door[3]]=true
		halls+=visited.size()
		tile.free()
	check(matches==196 and halls==matches,"All 196 mapped neighbourhood mosques receive prayer hall entrances (%d)"%halls)
	press(KEY_TAB)
	check(city.ui.landmarks and city.site_index==0 and city.destination==-1,"Landmark keyboard tab")
	press(KEY_LEFT)
	check(city.site_index==city.sites.size()-1,"Landmark navigation wraps")
	press(KEY_RIGHT)
	check(city.site_index==0,"Next landmark")
	for i in city.sites.size():
		var site=city.sites[i]
		var key=site.id
		city.ui.click(Vector2(1111,160+i*74))
		check(city.site_index==i and city.allowed(city.pin),key+" atlas selection and approach")
		press(KEY_ENTER)
		await settle()
		check(city.player.position.distance_to(city.pos(city.pin))<.25,key+" travel outside collision")
		check(not city.doorway.is_empty() and city.doorway[2]==key,key+" unobstructed line to door")
		if not city.doorway.is_empty():
			var door=city.doorway[0]
			var delta=door-city.player.position
			delta.y=0.
			# Test actual walking increments. A single long sweep starting at
			# floor contact is unstable with the Jolt capsule on this terrain.
			var start=city.player.position
			var contact=false
			for j in ceili((delta.length()+.84)/.09):
				if city.player.move_and_collide(delta.normalized()*.09):
					contact=true
					break
			var distance=start.distance_to(city.player.position)
			check(distance>delta.length()-.52,key+" can walk to door")
			check(contact and distance<delta.length()+.32,key+" solid exterior")
			city.player.position=start
		await try_room(key)
		if key=="market":
			var origin=city.player.position
			for crossing in 2:
				press(KEY_B)
				if not city.room: break
				var clear=true
				for z in range(-17,17):
					clear=clear and city.room.walkable(Vector3(0,1.58,z))
				check(clear,"Market central passage is clear")
				city.room.eye.z=-16.6
				press(KEY_B)
				await settle()
				check(city.player.position.distance_to(origin)>40 if crossing==0 else city.player.position.distance_to(origin)<5,"Market crossing "+str(crossing))
				check(not city.doorway.is_empty() and city.doorway[2]=="market","Opposite entrance usable")
		press(KEY_M)
	press(KEY_TAB)
	check(not city.ui.landmarks and city.destination>=0 and city.ui.zoom==1,"Journal tab resets focus")
	city.select(5)
	city.travel()
	await settle()
	press(KEY_V)
	await settle()
	check(not city.player.visible and city.camera.fov>65,"Unobstructed first-person view")
	press(KEY_V)
	await settle()
	check(city.player.visible and city.camera.fov==58,"Over-shoulder view restores")
	var found={}
	for tile in city.live.values():
		for group in tile.doors.values():
			for door in group:
				var key=door[2]
				if found.has(key) or not city.DOOR_LABEL.has(key): continue
				var p=door[0]+door[1]*1.66
				if city.point(p).distance_to(city.pin)>128: continue
				if not city.clear_at(p,.4,.4,0.): continue
				city.player.position=p
				city.nearby_door()
				if city.doorway==door: found[key]=p
	for key in ["home","shop"]:
		check(key in found,key+" found in streamed streets")
		if key in found:
			city.player.position=found[key]
			await try_room(key)
	# Wartime rooms keep people, with their own lines.
	var Interior=preload("res://interior.gd")
	for key in ["home","shop","hall"]:
		var peace=Interior.new()
		peace.build(key,"",7,0,city.world.sky_environment,0)
		var war=Interior.new()
		war.build(key,"",7,0,city.world.sky_environment,2)
		var talkers=war.occupants.filter(func(o):return o.role!="")
		check(not talkers.is_empty() and war.talk_data(talkers[0].role).open!=peace.talk_data(peace.occupants[0].role).open,key+" wartime residents with their own lines")
		peace.free()
		war.free()
	city.select_site(0)
	city.travel()
	await settle()
	press(KEY_B)
	press(KEY_M)
	check(city.room==null and city.mode=="map","Atlas closes interior safely")
	var saved=city.pin
	city.world.toggle_layer()
	await settle()
	check(city.world.wartime and (city.doorway.is_empty() or city.DOOR_LABEL.has(city.doorway[2])),"No historical visits in wartime")
	# Standing homes, shops and mosques keep a door; landmark visits close.
	check(city.live.values().all(func(tile):return tile.doors.values().all(func(group):return group.all(func(d):return d[2] in ["home","shop","hall"] and d[4]>=1))),"Only standing homes, shops and mosques open in wartime")
	var ruins=[]
	for tile in city.live.values():
		for model in tile.get_children():
			if model.get("ruined")!=null: ruins.append(model)
	check(not ruins.is_empty() and ruins.all(func(model):return model.ruined),"Wartime shows landmarks as ruins")
	city.player.position=Vector3(city.sites[0].x,.04,city.sites[0].z)
	city.world.toggle_layer()
	await settle()
	check(city.point(city.player.position).distance_to(saved)<.2,"A historical wall never traps a returning visitor")
	check(not city.world.wartime and not city.doorway.is_empty(),"Historical doors restored")
	press(KEY_M)
	press(KEY_L)
	press(KEY_L)
	press(KEY_L)
	await settle()
	check(city.lighting.probe and city.lighting.previous==3,"Reflection capture updates at night")
	check(city.lighting.bulbs.size()<=3 and not city.lighting.bulbs.is_empty(),"Bounded local lights at night")
	city.save_place()
	city.wind.stop()
	city.foot.stop()
	city.queue_free()
	await process_frame
	city=load("res://city.tscn").instantiate()
	city.journal_path=journal
	root.add_child(city)
	await settle()
	check(city.pin.is_equal_approx(saved) and city.site_index==0 and city.daylight==3,"Restore chosen landmark and time of day")
	city.wind.stop()
	city.foot.stop()
	city.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	OS.delay_msec(300)
	await process_frame
	print("Architecture checks ",checks,", failures ",failures)
	quit(1 if failures else 0)
