extends Node3D
const Block=preload("res://block.gd")
const Landmark=preload("res://landmark.gd")
const CELL=160
var sites=Landmark.sites
var site_index=-1
var shops=preload("res://shop_finder.gd").new()
var doorway=[]
var room
const Threshold=preload("res://threshold.gd")
var gate
var latch=AudioStreamPlayer.new()
var memories={}
var indoor_choice=0
var voice_started=false
var talk_focus=0.
var camera_distance=2.56
var first_person=false
const Interior=preload("res://interior.gd")
const DOOR_LABEL={"lobby":"Residential entrance","home":"Family home","shop":"Neighbourhood shop","hall":"Prayer hall"}
const UP=Vector3.UP
var lighting=preload("res://illumination.gd").new()
var world=preload("res://yard.gd").new()
var people=[]
var social_cell=Vector2i.MAX
var speaking_to=-1
var speech=preload("res://dialogue.gd").new()
var scene_id=""
var auto_reply=true
var reply_delay=0.0
var speech_levels=JSON.parse_string(FileAccess.get_file_as_string("res://data/speech_levels.json"))
const NAMES=["Samer","Khaled","Hanan","Omar","Salma","Lina"]
var conversation=[]
var line=0
# Branching conversations (data/talks.json): after a resident's opening
# line the player picks a reply. January 2023 keeps the voiced exchange as
# the first reply; wartime uses separate, subtitled conversations.
var talks=JSON.parse_string(FileAccess.get_file_as_string("res://data/talks.json"))
var replies=[]
var choosing=false
var highlighted=0
var voiced_lines=3
var reading=0.0
var speaker=-1
var strolls={}
var talk_heading=0.0
var player=preload("res://walker.gd").new()
var graphics=preload("res://graphics.gd").new()
var places=preload("res://places_ui.gd").new()
var ui=preload("res://atlas.gd").new()
var camera=Camera3D.new()
var db=ZIPReader.new()
var scenery=JSON.parse_string(FileAccess.get_file_as_string("res://data/streets.json"))
var materials=[]
var trees=[]
var live={}
var cell=Vector2i.MAX
var queue=[]
var pending
var pending_data=[]
const EMPTY_SCENERY={"parking":{},"walk":{},"garden":{}}
var water=PackedVector2Array()
var boundary=PackedVector2Array()
var roads=[]
var walks=JSON.parse_string(FileAccess.get_file_as_string("res://data/walks.json"))
var pins=[]
var seen={}
var guide=preload("res://footways.gd").new()
var destination=0
var pin=Vector2.ZERO
var mode="map"
# Dispatch borrows this scene's avatar, truck, camera, street stream and atlas.
# The same scene can be opened from the title or joined from a walking visit.
var shift_game
const HOSPITAL="res://hospital/visit.tscn"
var hospital
var hospital_return=""
var noticeboard
var brief_from_street=false
var shift_daylight=0
var shift_era=false
var heading=0.0
var look=-.14
var velocity=0.0
var vehicle=preload("res://vehicle_motion.gd").new()
var mounted=false
var truck
var intro=true
var restored=false
var autosave_in=30.0
const LIGHTS=["Morning","Midday","Sunset","Night"]
var daylight=0
var drive_yaw=0.0
var nearest=0
var note_index=0
var note_from_map=false
var show_hud=true
var nearby_roads={}
var engine=AudioStreamPlayer.new()
var time=0.0
var district_detail=preload("res://district_detail.gd").new()
var district_life=preload("res://district_life.gd").new()
var cycle=preload("res://street_cycle.gd").new()
var cab=preload("res://vehicle_cab.gd").new()
var street=preload("res://market_street.gd").new()
var cab_view=false
var soundscape=preload("res://city_audio.gd").new()
var foot=AudioStreamPlayer.new()
var wind=AudioStreamPlayer.new()
var shake=false
var message=""
var alert_time=0.0
var marker=Node3D.new()
var progress=ConfigFile.new()
var journal_path="user://journal.cfg"

func point(v):
	return Vector2(v.x,v.z)

func pos(p,h=0.0):
	return Vector3(p.x,h,p.y)

func coords(row,start=0):
	var output=PackedVector2Array()
	for i in range(start,row.size()-1,2):
		output.append(Vector2(row[i],row[i+1]))
	return output

func _ready():
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if db.open("res://data/city.zip")!=OK:
		push_error("Missing city database")
		get_tree().change_scene_to_file.call_deferred("res://mission.tscn")
		return
	progress.load(journal_path)
	guide.setup(progress)
	street.setup(self)
	var stored=progress.get_value("exploration","conversations",{})
	if stored is Dictionary: memories=stored
	auto_reply=progress.get_value("exploration","auto_reply",true)!=false
	var read=progress.get_value("journal","read",{})
	if read is Dictionary:
		for index in walks.size():
			if read.get(index,false)==true: seen[index]=true
	var settings=ConfigFile.new()
	settings.load("user://settings.cfg")
	shake=settings.get_value("effects","Camera shake",true)
	speech.enabled=settings.get_value("effects","Arabic voices",true)
	add_child(speech)
	var data=read_tile("index")
	water=coords(data.coast)
	water.append(Vector2(-6200,-4400))
	boundary=coords(data.boundary)
	for row in data.roads:
		roads.append([row[0],coords(row,1)])
	for item in walks:
		pins.append(Vector2(item[1],item[2]))
	add_child(world)
	world.lighting(true)
	world.add_child(district_detail)
	noticeboard=preload("res://dispatch_sites.gd").new()
	world.add_child(noticeboard)
	noticeboard.street_notice(self,preload("res://dispatch_route.gd").new())
	graphics.setup(self)
	world.add_child(lighting)
	var saved_light=progress.get_value("exploration","lighting",0)
	if saved_light is int and saved_light>=0 and saved_light<LIGHTS.size():
		daylight=saved_light
	world.set_daylight(daylight)
	for palm in [false,true]:
		trees.append(preload("res://grove.gd").new().build(palm))
	for variant in [[false,1],[false,2],[true,1]]:
		trees.append(preload("res://grove.gd").new().build(variant[0],variant[1]))
	var floor_body=StaticBody3D.new()
	world.add_child(floor_body)
	world.city_terrain(world.box(floor_body,0,-.52,0,18000,1,16000,"988b73",true),preload("res://textures/sandy_gravel.jpg"),5)
	ocean()
	var walls=ShaderMaterial.new()
	walls.shader=preload("res://facade.gdshader")
	walls.set_shader_parameter("plaster",preload("res://textures/worn_cracked_plaster.jpg"))
	walls.set_shader_parameter("damp",preload("res://textures/worn_mossy_plasterwall.jpg"))
	walls.set_shader_parameter("plaster_nr",preload("res://textures/plaster_nr.jpg"))
	var asphalt=ShaderMaterial.new()
	asphalt.shader=preload("res://asphalt.gdshader")
	asphalt.set_shader_parameter("asphalt",preload("res://textures/worn_asphalt.jpg"))
	asphalt.set_shader_parameter("sand",preload("res://textures/sandy_gravel.jpg"))
	asphalt.set_shader_parameter("asphalt_nr",preload("res://textures/asphalt_nr.jpg"))
	asphalt.set_shader_parameter("pavers_nh",preload("res://textures/pavers_nh.jpg"))
	asphalt.set_shader_parameter("rubble",preload("res://textures/rubble.jpg"))
	asphalt.set_shader_parameter("rubble_nr",preload("res://textures/rubble_nr.jpg"))
	var plain=ShaderMaterial.new()
	plain.shader=preload("res://street_detail.gdshader")
	plain.set_shader_parameter("plaster",preload("res://textures/worn_cracked_plaster.jpg"))
	plain.set_shader_parameter("patina",preload("res://textures/worn_mossy_plasterwall.jpg"))
	materials=[walls,asphalt,plain]
	add_child(player)
	player.collision_mask=5
	lighting.contact(player,1.26,.94,.068)
	for n in 6:
		var resident=world.person(Vector3.ZERO,n,[1,1,0,1,0,0][n],[0,2,1,0,2,1][n],n==0)
		resident.visible=false
		resident.collision_layer=0
		people.append(resident)
	truck=world.truck()
	truck.collision_mask=5
	lighting.contact(truck,3.8,8.2,.073)
	truck.position=Vector3(0,-100,0)
	truck.visible=false
	camera.fov=58
	camera.near=.04
	camera.far=graphics.horizon()
	add_child(camera)
	camera.add_child(cab)
	add_child(marker)
	world.cylinder(marker,0,2.1,0,.13,.24,"f4c77c",4,0).rotation.x=PI
	world.cylinder(marker,0,2.34,0,.13,.24,"f4c77c",4,0)
	add_child(foot)
	add_child(latch)
	latch.volume_db=-12.
	add_child(wind)
	add_child(engine)
	soundscape.setup(self)
	ui.city=self
	add_child(ui)
	ui.add_child(places)
	select(0)
	if shift_game:
		# Keep the free-roam destination without loading its neighbourhood.
		restore_target()
		return
	var saved_place=progress.get_value("exploration","position",Vector2.INF)
	var saved_heading=progress.get_value("exploration","heading",0.0)
	if saved_place is Vector2 and saved_place.is_finite() and allowed(saved_place):
		restored=true
		pin=saved_place
	travel()
	if restored:
		recover_old_pin()
		if saved_heading is float and is_finite(saved_heading):
			heading=saved_heading
			player.rotation.y=heading
		restore_target()
	mode="map"
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func restore_target():
	var goal=progress.get_value("exploration","destination",nearest)
	var custom=progress.get_value("exploration","pin",Vector2.INF)
	if goal is int and goal>=0 and goal<pins.size():
		select(goal)
	elif custom is Vector2 and custom.is_finite() and allowed(custom):
		destination=-1
		pin=custom
		marker.position=pos(pin)
		for i in sites.size():
			if pin.is_equal_approx(Landmark.approach(sites[i],sites[i].approach)):
				select_site(i)
				break
		# This is a walk-in doorway. Snapping it to the nearest road loses
		# the last turn on a cold restart while carrying the flask.
		if site_index<0 and places.selected<0 and not street.targets_kitchen(self,custom) and not shops.restore(self,custom):
			set_pin(custom)
	else:
		select(nearest)
	guide.restore(progress,destination)

func dispatch_yard():
	return preload("res://dispatch_route.gd").START

func by_noticeboard():
	return mode=="" and not mounted and player.position.distance_squared_to(noticeboard.position)<64.

# The hospital is a January memory within Explore. Keep the streamed
# neighbourhood, truck, pin and atlas in memory while its dated set replaces
# the street. Only one set has lighting, collision and active NPCs at a time.
func visit_hospital():
	if shift_game or mode not in ["map",""]: return
	if mounted and absf(velocity)>.45 and mode=="":
		caution("Stop with Space to visit the hospital.")
		return
	save_place()
	hospital_return=mode
	mode="hospital"
	velocity=0.
	marker.hide()
	graphics.pause_timer()
	soundscape.stop()
	for source in [wind,foot,engine,latch]: source.stop()
	ui.reset_drag()
	places.hide()
	ui.queue_redraw()
	get_viewport().disable_3d=true
	# Load the detailed ward and garden only after choosing the visit. The
	# headless renderer needs the same synchronous fallback as street blocks.
	var scene
	if DisplayServer.get_name()!="headless" and ResourceLoader.load_threaded_request(HOSPITAL,"PackedScene")==OK:
		while ResourceLoader.load_threaded_get_status(HOSPITAL)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		scene=ResourceLoader.load_threaded_get(HOSPITAL)
	else: scene=load(HOSPITAL)
	if not scene:
		mode=hospital_return
		get_viewport().disable_3d=mode=="map"
		places.show()
		ui.queue_redraw()
		caution("Couldn’t open the hospital.")
		return
	ui.hide()
	# A street probe may still be capturing its six faces over successive
	# frames. Retire it before the renderer loses the street scenario.
	if lighting.probe:
		lighting.probe.free()
		lighting.probe=null
		lighting.previous=-1
	remove_child(player)
	remove_child(world)
	hospital=scene.instantiate()
	hospital.city=self
	hospital.journal_path=journal_path
	add_child(hospital)
	hospital.camera.current=true

func finish_hospital(to_title:bool):
	if not hospital: return
	if to_title:
		# Let _exit_tree release the suspended blocks without uploading them again.
		menu()
		return
	var tier=hospital.graphics.tier
	remove_child(hospital)
	hospital.queue_free()
	hospital=null
	add_child(world)
	add_child(player)
	camera.current=true
	# Leaving the visit restores the shared shader parameters. Rebuilding
	# the wartime layer would also discard the original street blocks.
	Block.wartime=world.wartime
	RenderingServer.global_shader_parameter_set("war",1. if world.wartime else 0.)
	if graphics.tier!=tier:
		graphics.tier=tier
		graphics.apply(self)
	else: world.set_daylight(daylight)
	mode=hospital_return
	ui.show()
	places.show()
	ui.queue_redraw()
	get_viewport().disable_3d=mode=="map"
	if mode=="": close_map()

func start_shift():
	if shift_game or (mode!="map" and not by_noticeboard()): return
	brief_from_street=mode==""
	save_place()
	var game=load("res://mission.tscn").instantiate()
	game.city=self
	game.journal_path=journal_path
	game.page="brief"
	shift_game=game
	mode="brief"
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	places.process_mode=Node.PROCESS_MODE_DISABLED
	places.hide()
	world.set_process_unhandled_input(false)
	ui.hide()
	add_child(game)

func begin_shift(game):
	shift_game=game
	district_life.helped=false
	shift_daylight=daylight
	noticeboard.hide()
	shift_era=world.wartime
	mounted=false
	velocity=0.
	daylight=0
	show_hud=true
	first_person=false
	places.process_mode=Node.PROCESS_MODE_DISABLED
	places.hide()
	world.set_process_unhandled_input(false)
	marker.hide()
	doorway=[]
	speaking_to=-1
	social_cell=Vector2i.MAX
	heading=truck.rotation.y
	look=-.24
	# The roster and damage period are temporary. Keep the saved atlas,
	# its era and journal independent until the user chooses to explore.
	if not world.wartime: world.set_wartime(true)
	world.set_daylight(daylight)
	stream(point(player.position),true)
	update_nearest(point(player.position))
	resume_shift(true)

func show_shift_atlas():
	if not shift_game: return
	mode="map"
	shift_game.ui.hide()
	shift_game.engine.stop()
	ui.show()
	ui.focus_shift()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	ui.queue_redraw()

func resume_shift(board=false):
	if not shift_game: return
	mode="shift"
	ui.hide()
	shift_game.ui.show()
	shift_game.page="board" if board else ""
	shift_game.ui.queue_redraw()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if board or shift_game.overhead else Input.MOUSE_MODE_CAPTURED

func release_shift(cancelled=false):
	shift_game=null
	district_life.helped=street.status=="returned"
	ui.show()
	places.process_mode=Node.PROCESS_MODE_INHERIT
	places.show()
	world.set_process_unhandled_input(true)
	noticeboard.show()
	if cancelled:
		if brief_from_street:
			close_map()
			return
		mode="map"
		ui.queue_redraw()
		return
	ui.exit_shift()
	mode=""
	mounted=false
	velocity=0.
	truck.hide()
	truck.position=Vector3(0,-100,0)
	player.show()
	player.collision_layer=4
	player.velocity=Vector3.ZERO
	daylight=shift_daylight
	if world.wartime!=shift_era: world.set_wartime(shift_era)
	world.set_daylight(daylight)
	stream(point(player.position),true)
	update_nearest(point(player.position))
	social_cell=Vector2i.MAX
	lighting.previous=-1
	intro=false
	save_place()
	close_map()
	caution("Off duty    /    M   City atlas")

func save_place():
	if shift_game:
		# Preserve the shared graphics preference without autosaving a
		# temporary mission position or changing the exploration period.
		if progress.has_section_key("exploration","graphics"):
			progress.save(journal_path)
		return
	if ui.city==null or not player or not truck: return
	var here=point(truck.position if mounted else player.position)
	if not allowed(here): return
	guide.save(progress)
	progress.set_value("exploration","position",here)
	progress.set_value("exploration","heading",heading)
	progress.set_value("exploration","destination",destination)
	progress.set_value("exploration","pin",pin)
	progress.set_value("exploration","shop",shops.selected)
	progress.set_value("exploration","lighting",daylight)
	progress.set_value("exploration","conversations",memories)
	progress.set_value("exploration","auto_reply",auto_reply)
	if progress.save(journal_path)!=OK:
		caution("Could not save your place on this device.")
	autosave_in=30.0

func cycle_light():
	daylight=(daylight+1)%LIGHTS.size()
	world.set_daylight(daylight)
	save_place()
	ui.queue_redraw()

func ocean():
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(UP)
	for index in Geometry2D.triangulate_polygon(water):
		st.add_vertex(pos(water[index],.055))
	var mesh=MeshInstance3D.new()
	mesh.mesh=st.commit()
	mesh.material_override=ShaderMaterial.new()
	mesh.material_override.shader=preload("res://sea.gdshader")
	world.add_child(mesh)
	# Follow the measured coast, excluding the added offshore closing point.
	var shore=SurfaceTool.new()
	shore.begin(Mesh.PRIMITIVE_TRIANGLES)
	shore.set_normal(UP)
	var edge=[]
	for i in water.size()-1:
		var tangent=water[mini(i+1,water.size()-2)]-water[maxi(i-1,0)]
		var inland=Vector2(tangent.y,-tangent.x).normalized()
		var ends=[pos(water[i]-inland*3.,.073),pos(water[i]+inland*3.8,.073)]
		if i>0:
			for corner in [0,1,2,2,1,3]:
				var side=corner%2
				shore.set_uv(Vector2(0,-3. if side==0 else 3.8))
				shore.add_vertex(edge[side] if corner<2 else ends[side])
		edge=ends
	var foam=MeshInstance3D.new()
	foam.mesh=shore.commit()
	foam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam.material_override=ShaderMaterial.new()
	foam.material_override.shader=preload("res://surf.gdshader")
	foam.material_override.set_shader_parameter("sand",preload("res://textures/sandy_gravel.jpg"))
	world.add_child(foam)

# Geometry, the atlas and travel all read the same immutable outlines.
# Keep a neighbourhood of decoded rows, never the large city-wide index.
const ROW_LIMIT=32
var tile_rows={}

func read_tile(key):
	if tile_rows.has(key):
		var rows=tile_rows[key]
		tile_rows.erase(key)
		tile_rows[key]=rows
		return rows
	if not db.file_exists(key): return [[],[]]
	var data=JSON.parse_string(db.read_file(key).get_string_from_utf8())
	if key!="index":
		if tile_rows.size()>=ROW_LIMIT: tile_rows.erase(tile_rows.keys()[0])
		tile_rows[key]=data
	return data

func discard_pending():
	if pending:
		pending.free()
		pending=null
		pending_data=[]

const StreetCache=preload("res://streets_cache.gd")
var use_bakes=true
var stream_anchor=Vector2.INF
var desired={}
var bake_hits=0
var loading_block=""
var streamed_bakes=0

# Keep the last few detailed blocks when their distant versions take over.
# Removing them from the tree stops rendering, processing and collisions.
# Limit both the number of blocks and generated vertices, since a single
# dense block can cost much more than several quiet streets.
const RETURN_LIMIT=[1,2,3]
const RETURN_VERTICES=[180000,400000,550000]
var return_blocks={}
var return_vertices=0
var return_hits=0

func release_block(k):
	var entry=return_blocks[k]
	return_blocks.erase(k)
	return_vertices-=entry[1]
	return entry[0]

func trim_blocks(extra=0):
	var tier=graphics.tier
	var slots=RETURN_LIMIT[tier]-int(extra>0)
	while return_blocks.size()>slots or return_vertices+extra>RETURN_VERTICES[tier]:
		release_block(return_blocks.keys()[0]).free()

func keep_block(k):
	var tile=live[k]
	var count=0
	for child in tile.find_children("*","MeshInstance3D",true,false):
		if child.mesh is ArrayMesh:
			for surface in child.mesh.get_surface_count():
				count+=child.mesh.surface_get_array_len(surface)
	if count==0 or count>RETURN_VERTICES[graphics.tier]:
		tile.queue_free()
		return
	trim_blocks(count)
	world.remove_child(tile)
	return_blocks[k]=[tile,count]
	return_vertices+=count

# Only one compressed block can be in flight. A teleport or a layer swap
# retires the request without ever attaching its geometry to the new world.
func take_loaded_block():
	if loading_block.is_empty(): return null
	var file=loading_block
	loading_block=""
	return ResourceLoader.load_threaded_get(file)


# Distance to the edge of a block, including diagonal approaches. A small
# movement across a cell border should never discard the whole build queue.
func tile_distance(k,p):
	var d=(p-(Vector2(k)+Vector2(.5,.5))*CELL).abs()-Vector2.ONE*CELL*.5
	return d.max(Vector2.ZERO).length()

func stream(p,immediate=false,background=false):
	district_detail.update_view(self,p)
	var current=Vector2i((p/CELL).floor())
	if current!=cell or immediate or stream_anchor.distance_squared_to(p)>64.:
		stream_anchor=p
		cell=current
		var distances={}
		var next={}
		for x in range(-2,3):
			for y in range(-2,3):
				var k=cell+Vector2i(x,y)
				var d=tile_distance(k,p)
				var retained=live.has(k)
				if d>graphics.horizon()+(16. if retained else 0.): continue
				var key="%d_%d"%[k.x,k.y]
				if not db.file_exists(key) and not Block.Greenery.has_tile(key): continue
				distances[k]=d
				# Hysteresis keeps a near block when pacing along its boundary.
				var range_m=graphics.detail_distance()+(18. if mounted else 0.)
				if retained and not live[k].distant: range_m+=18.
				next[k]=d>range_m
		for k in live.keys():
			if next.has(k): continue
			live[k].queue_free()
			nearby_roads.erase(k)
			live.erase(k)
		# A layer change clears live. A tile that left the streaming
		# radius also loses its detached copy, even on a long teleport.
		for k in return_blocks.keys():
			if not live.has(k): release_block(k).free()
		trim_blocks()
		desired=next
		queue.clear()
		for k in desired:
			if not live.has(k) or live[k].distant!=desired[k]: queue.append(k)
		queue.sort_custom(func(a,b): return distances[a]>distances[b])
		if pending:
			var old=Vector2i(int(pending.tile_key.get_slice("_",0)),int(pending.tile_key.get_slice("_",1)))
			if old not in queue or desired[old]!=pending.distant or (old!=queue.back() and distances[queue.back()]<36.):
				discard_pending()
			else:
				queue.erase(old)
				queue.append(old)
	if not loading_block.is_empty() and queue.is_empty():
		if ResourceLoader.load_threaded_get_status(loading_block)!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			take_loaded_block()
	# Load the collision envelope on travel. Other blocks are constructed
	# incrementally, or restored from their compressed scene in the Mac build.
	var deadline=0 if immediate else Time.get_ticks_usec()+1900
	while not queue.is_empty():
		var k=queue.back()
		var distant=desired[k]
		var distance=tile_distance(k,p)
		if immediate and distance>36.: return
		var key="%d_%d"%[k.x,k.y]
		var cached=false
		if not pending and not distant and return_blocks.has(k):
			pending=release_block(k)
			pending_data=read_tile(key)
			return_hits+=1
			cached=true
		elif not pending:
			var path=StreetCache.path(key,world.wartime)
			var baked=use_bakes and not distant and key in StreetCache.KEYS and Block.Kit.enabled and ResourceLoader.exists(path)
			var resource=null
			var state_ok=true
			if not loading_block.is_empty():
				var state=ResourceLoader.load_threaded_get_status(loading_block)
				var needed=baked and loading_block==path
				# A teleport can strand a worker on another neighbourhood.
				# Wait only for this exact scene inside the collision envelope.
				if state==ResourceLoader.THREAD_LOAD_IN_PROGRESS and baked and background and distance>24.: return
				if needed or state!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					state_ok=not needed or state==ResourceLoader.THREAD_LOAD_LOADED
					var ready=take_loaded_block()
					if needed and ready!=null:
						resource=ready
						streamed_bakes+=1
			# Godot 4.6 can race in the dummy renderer even if the request
			# is joined immediately. Headless checks use StreetCache.read's
			# synchronous path. Every graphical build keeps worker streaming.
			if baked and resource==null and background and state_ok and distance>24. and DisplayServer.get_name()!="headless":
				if ResourceLoader.load_threaded_request(path,"PackedScene")==OK:
					loading_block=path
					return
			pending_data=read_tile(key)
			if baked:
				pending=StreetCache.read(key,world.wartime,resource)
				cached=pending!=null
			if cached: bake_hits+=1
			else:
				pending=Block.new()
				pending.tile_key=key
				pending.prepare(trees,distant)
		# A fast truck must never outrun the collision loader.
		if not cached and not pending.build_slice(pending_data,materials,scenery.get(key,EMPTY_SCENERY),0 if distance<18. else deadline):
			return
		if k in live:
			if distant: keep_block(k)
			else: live[k].queue_free()
		nearby_roads[k]=pending_data[0]
		live[k]=pending
		world.add_child(pending)
		pending=null
		pending_data=[]
		queue.pop_back()
		if not immediate: return

func select_site(index):
	shops.clear()
	guide.pause()
	site_index=index
	destination=-1
	pin=Landmark.approach(sites[index],sites[index].approach)
	marker.position=pos(pin)

func select(index):
	shops.clear()
	if guide.active!=index: guide.pause()
	site_index=-1
	destination=index
	pin=pins[index]
	marker.position=pos(pin)

func next_unread():
	for step in range(1,pins.size()+1):
		var index=posmod(destination+step,pins.size())
		if not seen.has(index):
			select(index)
			return

func set_pin(at):
	var snapped=guide.street_point(at)
	if not snapped.is_finite() or not allowed(snapped): return
	guide.pause()
	shops.clear()
	site_index=-1
	pin=snapped
	destination=-1
	marker.position=pos(pin)

# Older releases let a saved pin sit inside an ordinary solid shell.
# Preserve legitimate visits to open, walk-in sites and the old landmarks.
func recover_old_pin():
	var here=point(player.position)
	for k in live:
		if tile_distance(k,here)>65.: continue
		var key=live[k].tile_key
		var rows=read_tile(key)[1]
		for i in rows.size():
			if not Geometry2D.is_point_in_polygon(here,coords(rows[i],1)): continue
			for site in sites:
				if site.tile==key and site.get("replace",-1)==i: return
			for mark in places.marks:
				if mark.get("tile","")==key and mark.building==i and not places.closed_in_layer(mark): return
			var safe=guide.street_point(here)
			if safe.is_finite() and allowed(safe):
				stand_outside(safe)
				stream(safe,true)
				update_nearest(safe)
			return

func allowed(p):
	return Geometry2D.is_point_in_polygon(p,boundary) and not Geometry2D.is_point_in_polygon(p,water)

func update_nearest(here):
	for i in pins.size():
		if here.distance_squared_to(pins[i])<here.distance_squared_to(pins[nearest]): nearest=i

func travel():
	graphics.delay=1.5
	doorway=[]
	camera_distance=2.56
	mounted=false
	velocity=0
	player.visible=true
	player.collision_layer=4
	truck.visible=false
	truck.position=Vector3(0,-100,0)
	stream(pin,true)
	social_cell=Vector2i.MAX
	speaking_to=-1
	update_nearest(pin)
	alert_time=0
	player.position=pos(pin,.08)
	player.velocity=Vector3.ZERO
	heading=0
	look=-.14
	# Face along the nearest mapped road.
	var best=INF
	var key="%d_%d"%[cell.x,cell.y]
	var streets=read_tile(key)[0] if db.file_exists(key) else []
	for row in streets:
		var a=Vector2(row[1],row[2])
		var b=Vector2(row[3],row[4])
		var d=Geometry2D.get_closest_point_to_segment(pin,a,b).distance_to(pin)
		if d<best:
			best=d
			heading=atan2(a.x-b.x,a.y-b.y)
	if site_index>=0:
		heading=deg_to_rad(sites[site_index].yaw)
		look=.29 if sites[site_index].id in ["omari","church","hashim"] else .16
		camera_distance=4.2
	elif shops.selected:
		heading=shops.selected[3]
		look=-.06
	elif places.selected>=0:
		heading=places.arrival_heading()
	player.rotation.y=heading
	clear_landmark_spawn()
	if shops.selected:
		nearby_door()
		if not doorway or doorway[3]!=int(shops.selected[0]) or not clear_at(player.position,.32,.32,0):
			# A modified map or a legacy order can reference a stale entrance.
			set_pin(pin)
			stand_outside(pin)
			stream(pin,true)
			caution("Shop entrance unavailable    /    Arrived on the street")
	if destination<0 and site_index<0 and places.selected<0 and not clear_at(player.position,.32,.32,0):
		# A parked vehicle or a pile of rubble can occupy a historical road.
		# Keep the pin and arrive alongside it on the closest clear stretch.
		for offset in [2.,4.,7.]:
			var found=false
			for axis_dir in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
				var nearby=guide.street_point(pin+axis_dir*offset)
				if nearby.is_finite() and nearby.distance_to(pin)<9. and allowed(nearby) and clear_at(pos(nearby,.08),.33,.33,0):
					stand_outside(nearby)
					found=true
					break
			if found: break
	close_map()

# Old saves and the damage layer may place the visitor in an area occupied
# by a historical wall. Preserve the journal and goal, and use the porch.
func stand_outside(at):
	player.position=pos(at,.08)
	player.velocity=Vector3.ZERO
	if mounted:
		mounted=false
		truck.visible=false
		truck.position=Vector3(0,-100,0)
		player.collision_layer=4
		player.visible=true
		velocity=0.

func clear_landmark_spawn():
	shops.changed_period(self)
	var visitor=truck if mounted else player
	if world.wartime:
		# An open walk-in hall can be a sealed shell in the other era.
		# A wall query alone misses the free space inside its polygon.
		for i in places.marks.size():
			var mark=places.marks[i]
			if not places.closed_in_layer(mark): continue
			if not tile_is_near(mark.tile,point(visitor.position)): continue
			var ring=coords(read_tile(mark.tile)[1][int(mark.building)],1)
			if Geometry2D.is_point_in_polygon(point(visitor.position),ring):
				stand_outside(places.entrance(i))
				return
		return
	var margin=Vector2(1.37,3.54) if mounted else Vector2(.31,.31)
	for tile in live.values():
		if tile.distant: continue
		for model in tile.get_children():
			if not model is Landmark: continue
			var local=point(model.to_local(visitor.position))
			for shape in model.get_children():
				if not shape is CollisionShape3D: continue
				var distance=(local-point(shape.position)).abs()
				var half_size=point(shape.shape.size)*.5+margin
				if distance.x>=half_size.x or distance.y>=half_size.y: continue
				var site=model.site
				stand_outside(Landmark.approach(site,site.approach))
				return

func tile_is_near(key,here):
	var tile=Vector2i(int(key.get_slice("_",0)),int(key.get_slice("_",1)))
	return tile_distance(tile,here)<96.

func district_walk():
	if shift_game or mode not in ["map","note",""]: return
	if guide.active>=0:
		guide.pause()
		marker.position=pos(pin)
		if mode=="note": close_note()
		save_place()
		caution("Walk paused    /    R on the atlas to continue")
		ui.queue_redraw()
		return
	var district=destination if mode=="map" else (note_index if mode=="note" else nearest)
	var from_atlas=mode=="map" or (mode=="note" and note_from_map)
	if district<0 or (not from_atlas and (mounted or point(player.position).distance_to(pins[district])>14.)): return
	select(district)
	# Resume where the player paused when they are already on this walk.
	var here=point(player.position)
	var progress_count=guide.counts.get(district,0)
	var nearby=not mounted and progress_count in [1,2] and here.distance_to(pin)<240.
	if from_atlas and not nearby: travel()
	else: close_map()
	guide.begin(district)
	if guide.active<0: return
	seen[district]=true
	progress.set_value("journal","read",seen)
	guide.update(point(player.position),pin)
	var next=guide.bearing(point(player.position),pin)
	heading=atan2(-next.x,-next.y)
	player.rotation.y=heading
	marker.position=pos(guide.focus(pin))
	show_hud=true
	intro=false
	alert_time=0.
	save_place()
	ui.queue_redraw()

func read_memory():
	guide.collect()
	mode="memory"
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	save_place()
	ui.queue_redraw()

func close_memory():
	guide.close_page()
	marker.position=pos(guide.focus(pin))
	close_map()
	save_place()

func open_note(index,from_map=false):
	if index<0 or index>=pins.size(): return
	if from_map and not seen.has(index): return
	note_index=index
	note_from_map=from_map
	if not from_map and not seen.has(index):
		seen[index]=true
		progress.set_value("journal","read",seen)
		if progress.save(journal_path)!=OK:
			caution("Journal could not be saved to this device.")
	mode="note"
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	ui.queue_redraw()

func close_note():
	if note_from_map: atlas()
	else: close_map()

func close_map():
	if mode=="talk":
		player.head.rotation=Vector3.ZERO
		player.gesture=0
		clear_mouths()
		people[speaker].talking=false
		player.talking=false
		speech.cue("")
	if shift_game:
		shift_game.yaw=heading
		shift_game.pitch=look
		resume_shift()
		return
	mode=""
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	ui.queue_redraw()

func atlas():
	if shift_game:
		show_shift_atlas()
		return
	save_place()
	mode="map"
	ui.reset_drag()
	intro=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	ui.queue_redraw()

func menu():
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://mission.tscn")

func caution(msg):
	message=msg
	alert_time=3

func toggle_truck():
	if mounted:
		if abs(velocity)>.45:
			caution("Stop with Space before getting out.")
			return
		for delta in [Vector3.RIGHT*2.2,Vector3.LEFT*2.2,Vector3.BACK*4.3]:
			var p=truck.to_global(delta)
			if allowed(point(p)) and clear_at(p,.38,.38,drive_yaw,true):
				player.position=p+UP*.04
				player.visible=true
				player.collision_layer=4
				player.rotation.y=heading
				mounted=false
				return
		caution("Find more room to park.")
	elif truck.visible and truck.position.distance_to(player.position)<5:
		mounted=true
		player.visible=false
		player.collision_layer=0
		drive_yaw=truck.rotation.y
		heading=drive_yaw
		velocity=0
	else:
		var p=player.position
		p.y=0
		if not clear_at(p,1.52,3.8,heading,true):
			caution("Move to a wider street to call the truck.")
			return
		drive_yaw=heading
		truck.position=p
		truck.rotation.y=heading
		player.visible=false
		player.collision_layer=0
		truck.visible=true
		mounted=true
		velocity=0

func clear_at(p,w,d,yaw=drive_yaw,check_people=false):
	var q=PhysicsShapeQueryParameters3D.new()
	q.shape=BoxShape3D.new()
	q.shape.size=Vector3(w*2,2,d*2)
	q.transform=Transform3D(Basis(UP,yaw),p+UP*1.25)
	q.collision_mask=5 if check_people else 1
	q.exclude=[truck.get_rid(),player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

func axis(a,b):
	return float(Input.is_physical_key_pressed(a))-float(Input.is_physical_key_pressed(b))

func listen():
	speaker=speaking_to
	people[speaker].walk_speed=0
	line=0
	mode="talk"
	alert_time=0
	scene_id=speech.script_data.districts[walks[nearest][0]] if speaker==1 else NAMES[speaker].to_lower()
	conversation=speech.script_data.residents[scene_id]
	replies=[]
	choosing=false
	highlighted=0
	voiced_lines=3
	var options=talks.get(scene_id,{})
	if world.wartime and options.has("war"):
		conversation=[options.war.open]
		voiced_lines=0
		replies=options.war.choices
	elif options.has("peace"):
		replies=[{"say":conversation[1],"reply":[conversation[2]],"voiced":true}]+options.peace
	speak_line()
	var toward=people[speaker].position-player.position
	talk_heading=atan2(-toward.x,-toward.z)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	ui.queue_redraw()

func clear_mouths():
	for actor in [player,people[speaker]]:
		actor.face.set_shader_parameter("speech_open",0.0)

func animate_speech(dt):
	var actor=player if line==1 else people[speaker]
	var levels=speech_levels.get(speech.clip,"")
	var pos=speech.get_playback_position()*25 if speech.playing else -1.0
	var amount=0.0
	if pos>=0 and int(pos)+1<levels.length():
		amount=lerpf(float(levels[int(pos)]),float(levels[int(pos)+1]),fposmod(pos,1.0))/9.0
	if not line_voiced() and not choosing and reply_delay>reading*.25:
		# Unvoiced subtitle lines: a soft syllable rhythm instead of a clip.
		var t=Time.get_ticks_msec()*.001
		amount=maxf(0,.22+.2*sin(t*13.)+.12*sin(t*7.3))
	actor.face.set_shader_parameter("speech_open",amount)
	player.animate_gesture(dt)

func speak_line():
	clear_mouths()
	people[speaker].talking=line!=1
	player.talking=line==1
	reading=clampf(maxi(conversation[line][0].length(),conversation[line][1].length())*.068,2.65,9.)
	speech.cue(speech.line_id(scene_id,line,player.identity) if line<voiced_lines else "")
	voice_started=speech.playing
	reply_delay=.55 if voice_started else reading

func line_voiced():
	return voice_started and speech.enabled

func advance_talk():
	if choosing:
		choose(highlighted)
		return
	if line==0 and not replies.is_empty():
		choosing=true
		speech.stop()
		clear_mouths()
		people[speaker].talking=false
		ui.queue_redraw()
		return
	line+=1
	if line>=conversation.size(): close_map()
	else: speak_line()

func choose(i):
	if not choosing or i<0 or i>=replies.size(): return
	var pick=replies[i]
	choosing=false
	conversation=[conversation[0],pick.say]+pick.reply
	voiced_lines=3 if pick.get("voiced",false) else mini(voiced_lines,1)
	line=1
	speak_line()

func door_label(key):
	if DOOR_LABEL.has(key): return DOOR_LABEL[key]
	for data in sites:
		if data.id==key: return data.name
	return ""

func nearby_door():
	doorway=[]
	if mounted: return
	var here=point(player.position)
	var sector=Vector2i((here/8.).floor())
	var best=INF
	for k in live:
		if live[k].distant: continue
		var grid=live[k].doors
		for x in range(sector.x-2,sector.x+3):
			for z in range(sector.y-2,sector.y+3):
				var bin_key=Vector2i(x,z)
				if not grid.has(bin_key): continue
				for door in grid[bin_key]:
					var normal=point(door[1])
					var delta=here-point(door[0])
					var regular=DOOR_LABEL.has(door[2])
					var dist=delta.length()
					if dist>(2.65 if regular else 10.) or delta.dot(normal)<-.12: continue
					if absf(delta.cross(normal))>(1.64 if regular else 4.7): continue
					# Prefer the door directly in view. Avoid jumping to a distant
					# landmark when standing right at a neighbouring house.
					var toward=Vector2(sin(heading),cos(heading))
					var score=dist+1.25*(1.-toward.dot(delta.normalized()))
					if not regular and site_index>=0 and sites[site_index].id==door[2]: score-=8.
					if shops.selected and door[2]=="shop" and door[3]==int(shops.selected[0]): score-=8.
					if score>=best: continue
					var target=door[0]+UP*1.35+door[1]*.19
					var ray=PhysicsRayQueryParameters3D.create(player.position+UP*1.35,target,1)
					if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): continue
					doorway=door
					best=score

func enter_room():
	if mounted or mode not in ["","shift"]: return
	nearby_door()
	if doorway.is_empty():
		caution("Walk up to a door to enter.")
		return
	save_place()
	room=Interior.new()
	room.auto_reply=auto_reply
	var key="%s_%s_%s"%[doorway[2],doorway[3] if DOOR_LABEL.has(doorway[2]) else 0,world.wartime]
	if not memories.get(key) is Dictionary: memories[key]={}
	room.memory=memories[key]
	if doorway[2]=="shop" and not world.wartime:
		var facing=doorway[1]
		room.memory["shop"]=[doorway[3],player.position.x,player.position.z,atan2(facing.x,facing.z)]
		shops.origin=Vector2.INF
	room.position=Vector3(0,-80,0)
	room.build(doorway[2],door_label(doorway[2]),doorway[3],daylight,world.sky_environment,doorway[4] if doorway.size()>4 else 0)
	add_child(room)
	world.hide()
	mode="inside"
	soundscape.enter(self)
	camera.environment=room.env
	camera.fov=74
	camera.far=54
	room.walk(self,0.)
	var knock=room.kind=="home"
	latch.stream=Threshold.sound(knock)
	latch.pitch_scale=1.08 if room.kind=="shop" else .93
	latch.play()
	if shake:
		gate=Threshold.new()
		room.add_child(gate)
		gate.setup(doorway,room.eye,knock)
		gate.advance(camera,0.)
	ui.queue_redraw()

func finish_entry():
	if gate:
		gate.queue_free()
		gate=null
		camera.position=room.position+room.eye
		ui.queue_redraw()

func focus_replies():
	var talking=room and room.speaking>=0
	var mouse=Input.MOUSE_MODE_VISIBLE if talking else Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode!=mouse: Input.mouse_mode=mouse
	if not talking or not room.choosing: indoor_choice=0
	ui.queue_redraw()

func across_market():
	return room and room.kind=="market" and room.eye.z< -room.depth*.5+3.

func leave_room(crossing=false):
	if not room: return
	finish_entry()
	latch.stop()
	save_place()
	if crossing and across_market():
		for site in sites:
			if site.id!="market": continue
			var n=-doorway[1]
			var exit_point=Vector3(site.x,0,site.z)+n*(site.depth*.5+1.85)
			if clear_at(exit_point,.39,.39,0.,true):
				player.position=exit_point
				heading=atan2(-n.x,-n.z)
				player.rotation.y=heading
				look=-.09
				doorway=[]
			break
	room.queue_free()
	room=null
	world.show()
	lighting.previous=-1
	camera.environment=null
	camera.fov=58
	camera.far=graphics.horizon()
	alert_time=0.
	close_map()

func horn():
	if soundscape.horn(self):
		district_life.horn(self)
		cycle.horn(self)

# All driving modes share the truck's suspension. Apply after chase collision
# or the cab pose has been computed, never to the collision body.
func ride_camera(in_cab:bool,speed:float):
	if in_cab:
		cab.drive(truck,speed,vehicle.steer,graphics.tier,get_physics_process_delta_time())
	elif cab.visible: cab.hide()
	if not shake or (shift_game and not shift_game.options["Camera shake"]): return
	camera.position+=camera.basis*vehicle.camera_offset()
	camera.rotate_object_local(Vector3.BACK,vehicle.camera_roll())

func _input(e):
	if mode=="hospital": return
	if shift_game and mode in ["shift","brief"]: return
	if mode=="map" and not shift_game and ui.search_input(e):
		get_viewport().set_input_as_handled()
		return
	if shift_game and mode in ["inside","talk"]: get_viewport().set_input_as_handled()
	if shift_game and mode=="map":
		ui.map_input(e)
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ENTER,KEY_KP_ENTER] and by_noticeboard():
		get_viewport().set_input_as_handled()
		start_shift()
		return
	if mode=="map" and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_D:
		get_viewport().set_input_as_handled()
		start_shift()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode==KEY_G and mode in ["","map"]:
			graphics.cycle(self)
			return
		if e.physical_keycode==KEY_I:
			graphics.stats=not graphics.stats
			ui.queue_redraw()
			return
	if mode=="inside":
		if room.inspecting:
			if e is InputEventKey and e.pressed and not e.echo:
				if e.physical_keycode==KEY_ESCAPE: room.inspecting=false
				elif e.physical_keycode in [KEY_ENTER,KEY_E,KEY_SPACE]: room.search_tray()
				ui.queue_redraw()
			return
		if gate and (e is InputEventKey or e is InputEventMouseButton) and e.pressed: finish_entry()
		if e is InputEventMouseMotion:
			if room.choosing:
				var row=ui.room_reply_at(e.position)
				if row>=0 and row!=indoor_choice:
					indoor_choice=row
					ui.queue_redraw()
			elif not gate: room.turn(-e.relative.x*.0032,-e.relative.y*.0028)
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and room.speaking>=0:
			if room.choosing:
				var row=ui.room_reply_at(e.position)
				if row>=0: room.pick(row)
			else: room.advance()
			focus_replies()
		if e is InputEventKey and e.pressed and not e.echo:
			var key=e.physical_keycode
			if room.speaking>=0:
				if key==KEY_ESCAPE: room.end_talk()
				elif key==KEY_P:
					auto_reply=not auto_reply
					room.auto_reply=auto_reply
				elif room.choosing and key in [KEY_W,KEY_UP,KEY_S,KEY_DOWN]:
					indoor_choice=posmod(indoor_choice+(1 if key in [KEY_S,KEY_DOWN] else -1),room.replies().size())
				elif room.choosing and key>=KEY_1 and key<=KEY_5: room.pick(key-KEY_1)
				elif key in [KEY_E,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
					if room.choosing: room.pick(indoor_choice)
					else: room.advance()
				focus_replies()
				return
			match key:
				KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
					if room.can_search:
						room.search_tray()
						ui.queue_redraw()
					elif room.near>=0:
						room.interact()
						focus_replies()
				KEY_B: leave_room(true)
				KEY_ESCAPE: leave_room()
				KEY_H:
					show_hud=not show_hud
					ui.queue_redraw()
				KEY_M:
					leave_room()
					atlas()
		return
	if mode=="" and e is InputEventMouseButton and e.pressed and not mounted:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP: camera_distance=maxf(1.82,camera_distance-.52)
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN: camera_distance=minf(5.4,camera_distance+.52)
	if mode=="talk":
		if choosing and e is InputEventMouseMotion:
			var row=ui.reply_at(e.position)
			if row>=0 and row!=highlighted:
				highlighted=row
				ui.queue_redraw()
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			if choosing:
				var row=ui.reply_at(e.position)
				if row>=0: choose(row)
			else:
				advance_talk()
		elif e is InputEventKey and e.pressed and not e.echo:
			if choosing:
				match e.physical_keycode:
					KEY_1,KEY_2,KEY_3,KEY_4:
						choose(e.physical_keycode-KEY_1)
						return
					KEY_UP,KEY_W:
						highlighted=posmod(highlighted-1,replies.size())
						ui.queue_redraw()
						return
					KEY_DOWN,KEY_S:
						highlighted=posmod(highlighted+1,replies.size())
						ui.queue_redraw()
						return
			match e.physical_keycode:
				KEY_ESCAPE: close_map()
				KEY_R:
					if not choosing and line_voiced(): speak_line()
				KEY_P:
					auto_reply=not auto_reply
				KEY_E,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER: advance_talk()
		return
	if mode=="map" and ui.map_input(e): return
	if mode=="memory":
		if (e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT) or (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E]):
			close_memory()
		return
	if mode=="note" and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		close_note()
		return
	if e is InputEventMouseMotion and mode=="":
		heading-=e.relative.x*.0032
		look=clampf(look-e.relative.y*.0028,-.81,1.18)
	if not e is InputEventKey or not e.pressed or e.echo: return
	var k=e.physical_keycode
	if k==KEY_R and mode in ["map","note",""]:
		district_walk()
		return
	if k==KEY_L and mode in ["","map"]:
		cycle_light()
		return
	if mode=="map":
		if k==KEY_T:
			street.visit(self)
			return
		if k==KEY_O:
			select_site(4)
			travel()
			return
		if k==KEY_TAB:
			ui.toggle_sites()
			return
		if ui.landmarks and k in [KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN]:
			var step=1 if k in [KEY_DOWN,KEY_RIGHT] else -1
			select_site(posmod(site_index+step,sites.size()))
			ui.reveal(pin)
			ui.queue_redraw()
			return
		match k:
			KEY_ENTER,KEY_KP_ENTER: travel()
			KEY_N:
				if ui.landmarks: ui.toggle_sites()
				next_unread()
			KEY_J: open_note(destination,true)
			KEY_EQUAL,KEY_PLUS,KEY_KP_ADD: ui.zoom_at(ui.bounds.get_center(),1.5)
			KEY_MINUS,KEY_KP_SUBTRACT: ui.zoom_at(ui.bounds.get_center(),1.0/1.5)
			KEY_0: ui.reset_view()
			KEY_DOWN,KEY_RIGHT: select((destination+1)%pins.size())
			KEY_UP,KEY_LEFT: select(posmod(maxi(0,destination)-1,pins.size()))
			KEY_M,KEY_ESCAPE: close_map()
			KEY_Q: menu()
		if k in [KEY_DOWN,KEY_RIGHT,KEY_UP,KEY_LEFT,KEY_N]: ui.reveal(pin)
		ui.queue_redraw()
	elif mode=="note":
		if k in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_J,KEY_ESCAPE]: close_note()
	else:
		match k:
			KEY_M,KEY_ESCAPE: atlas()
			KEY_F: toggle_truck()
			KEY_X:
				if mounted: horn()
			KEY_V:
				if mounted: cab_view=not cab_view
				else: first_person=not first_person
			KEY_B: enter_room()
			KEY_H: show_hud=not show_hud
			KEY_E:
				if not mounted and street.interact(self): return
				if not mounted and guide.at_stop(point(player.position)):
					read_memory()
				elif not mounted and speaking_to>=0:
					listen()
				elif not mounted and district_life.interact(self): return
				elif not mounted and point(player.position).distance_to(pins[nearest])<=14:
					open_note(nearest)
				elif not mounted and not doorway.is_empty(): enter_room()

func _physics_process(dt):
	if ui.city==null or mode=="hospital": return
	# Maintain the driveline on physics ticks, even between rendered frames.
	soundscape.update(self,dt)
	if room:
		if gate:
			camera.position=room.position+room.eye
			if gate.advance(camera,dt): finish_entry()
			return
		var previous_exit=across_market()
		var before=[room.near,room.speaking,room.line,room.choosing,room.can_search]
		room.walk(self,dt)
		if across_market()!=previous_exit or before!=[room.near,room.speaking,room.line,room.choosing,room.can_search]: focus_replies()
		return
	time+=dt
	alert_time-=dt
	marker.position.y=sin(time*2.3)*.14
	marker.rotation.y=time
	var avatar=truck if mounted else player
	var previous=avatar.position
	if mode=="brief": return
	if mode=="shift":
		if shift_game.page in ["","board","loading_film","plan"]:
			stream(point(previous),false,true)
			lighting.update(self,previous,dt)
			if social_cell!=cell: place_people()
			if shift_game.page=="":
				walk_residents(dt)
				update_nearest(point(previous))
				locate_interactions(point(previous))
		return
	if mode in ["map","note","memory"]:
		if mode=="map" and not shift_game and guide.ready(false):
			var goal=guide.focus(pin)
			if guide.target!=goal or guide.anchor.distance_squared_to(point(previous))>8100.:
				guide.update(point(previous),pin)
				ui.symbols.queue_redraw()
		lighting.update(self,previous,dt)
		return
	stream(point(previous),false,true)
	lighting.update(self,previous,dt)
	if social_cell!=cell:
		place_people()
	if mode=="talk":
		var turn=minf(1,dt*6)
		heading=lerp_angle(heading,talk_heading,turn)
		player.rotation.y=lerp_angle(player.rotation.y,talk_heading,turn)
		people[speaker].rotation.y=lerp_angle(people[speaker].rotation.y,talk_heading+PI,turn)
		look=lerpf(look,-.09,turn)
		player.animate(dt,0)
		animate_speech(dt)
		# A final line stays on screen until the player leaves.
		var more=line<conversation.size()-1 or (line==0 and not replies.is_empty())
		if not choosing and more and auto_reply:
			if voice_started and not speech.enabled:
				voice_started=false
				reply_delay=reading
			if not speech.playing:
				reply_delay-=dt
				if reply_delay<=0: advance_talk()
	if mode=="":
		walk_residents(dt)
		autosave_in-=dt
		if autosave_in<=0: save_place()
		heading+=axis(KEY_LEFT,KEY_RIGHT)*dt*1.95
		look=clampf(look+axis(KEY_UP,KEY_DOWN)*dt,-.81,1.18)
		if mounted:
			var gas=axis(KEY_W,KEY_S)
			var brake=Input.is_physical_key_pressed(KEY_SPACE)
			var trip=shift_game.journal.trip if shift_game and shift_game.page=="tickets" else null
			vehicle.sample(self,shift_game.options["Camera shake"] if trip else shake)
			var turn=vehicle.advance(dt,velocity,gas,brake,axis(KEY_A,KEY_D),trip.payload_kg() if trip else 0.,vehicle.CITY)
			velocity=vehicle.speed
			drive_yaw+=turn
			if turn!=0 and not clear_at(truck.position,1.26,3.57,drive_yaw,true): drive_yaw-=turn
			truck.rotation.y=drive_yaw
			if truck.move_and_collide(-truck.basis.z*velocity*dt): velocity=0
			if abs(velocity)>1: heading=lerp_angle(heading,drive_yaw,dt*3)
			for tire in world.tires:
				tire.rotation.x-=velocity*dt/.55
		else:
			if vehicle.active: vehicle.park()
			var v=Vector3(axis(KEY_D,KEY_A),0,axis(KEY_S,KEY_W)).normalized().rotated(UP,heading)
			var pace=6.1 if Input.is_physical_key_pressed(KEY_SHIFT) else 2.64
			if v.length()>.1:
				player.rotation.y=lerp_angle(player.rotation.y,atan2(-v.x,-v.z),minf(1,dt*12))
			player.velocity=v*pace-UP*3
			player.move_and_slide()
			player.animate(dt,player.velocity.length())
			if v.length()>.1: step_sound(pace)
		if not allowed(point(avatar.position)):
			avatar.position=previous
			velocity=0
			caution("Edge of the walking map   /   M  Choose another street")
		if mounted: vehicle.present(self,velocity)
	var here=point(avatar.position)
	locate_interactions(here)
	guide.update(here,pin)
	var goal=guide.focus(pin)
	marker.position=pos(goal,marker.position.y)
	marker.visible=show_hud and here.distance_to(goal)>(2. if guide.active>=0 else 6.) and here.distance_to(goal)<110
	update_nearest(here)
	if mounted:
		var hood=cab_view
		if shift_game and shift_game.page=="tickets":
			hood=shift_game.journal.trip.hood_view
		var rear=Input.is_physical_key_pressed(KEY_Q)
		if preload("res://campaign_drive.gd").cab_view(camera,truck,hood,rear):
			ride_camera(hood and not rear,velocity)
			if show_hud: ui.queue_redraw()
			return
	var pivot=avatar.position+UP*(2.7 if mounted else 1.52)
	var basis_view=Basis(UP,heading)*Basis(Vector3.RIGHT,look)
	var eye=pivot+basis_view.z*(8.6 if mounted else camera_distance)+basis_view.x*(0 if mounted else .62)+UP*(2.1 if mounted else .26)
	if not mounted: eye.y=maxf(.53,eye.y)
	talk_focus=lerpf(talk_focus,1. if mode=="talk" else 0.,1.-exp(-dt*9.))
	if not mounted and talk_focus>.001:
		eye=eye.lerp(pivot+basis_view.z*.80+basis_view.x*.55+UP*.13,talk_focus)
	var street_view=first_person and not mounted and mode!="talk"
	player.visible=not mounted and not street_view
	if street_view: eye=pivot+UP*.11
	camera.fov=73 if street_view else lerpf(58.,43.,talk_focus)
	var query=PhysicsRayQueryParameters3D.create(pivot,eye,1,[truck.get_rid()] if mounted else [])
	var hit={} if street_view else get_world_3d().direct_space_state.intersect_ray(query)
	camera.position=eye if hit.is_empty() else hit.position.move_toward(pivot,.18)
	if mode=="talk":
		basis_view=basis_view.slerp(Basis.looking_at(people[speaker].position+UP*1.34-camera.position,UP),talk_focus)
	if shake and not mounted and mode=="":
		camera.position.y+=sin(player.phase*2)*.019*minf(1,player.velocity.length()/3)
	camera.basis=basis_view
	if mounted: ride_camera(false,velocity)
	if show_hud or mode=="talk" or graphics.stats: ui.queue_redraw()

func step_sound(pace):
	soundscape.step(self,pace)

func locate_interactions(here):
	speaking_to=-1
	var closest=2.7
	if not mounted:
		for n in people.size():
			var distance=people[n].position.distance_to(player.position)
			if not people[n].visible or distance>=closest: continue
			var ray=PhysicsRayQueryParameters3D.create(player.position+UP*1.5,people[n].position+UP*1.5,1)
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				speaking_to=n
				closest=distance
	if mode in ["","shift"]: nearby_door()

# On curves and junctions the pavement of one street can extend across
# another. Check the whole conversation or stroll against nearby lanes.
func clear_pavement(a,b,streets):
	for pair in streets:
		var closest=Geometry2D.get_closest_points_between_segments(a,b,pair[0],pair[1])
		if closest[0].distance_squared_to(closest[1])<1.8*1.8: return false
	return true

func place_people():
	social_cell=cell
	strolls.clear()
	for person in people:
		person.visible=false
		person.collision_layer=0
		person.walk_speed=0
	var center=point(truck.position if mounted else player.position)
	var street_list=[]
	var streets=[]
	for k in live.keys():
		if k.distance_squared_to(cell)>2: continue
		var rows=nearby_roads[k]
		for row in rows:
			var a=Vector2(row[1],row[2])
			var b=Vector2(row[3],row[4])
			if a!=b and center.distance_squared_to(Geometry2D.get_closest_point_to_segment(center,a,b))<138.*138.:
				streets.append([a,b])
			var midpoint=a.lerp(b,.5)
			var d=center.distance_to(midpoint)
			if row[0]>=5 and a.distance_to(b)>10 and d<122 and d>6:
				street_list.append([d,midpoint,a.direction_to(b),row[0]])
	street_list.sort_custom(func(a,b): return a[0]<b[0])
	var n=0
	for r in street_list:
		var path=r[2]
		var base=r[1]+path.orthogonal()*(r[3]*.5+.45)
		if not allowed(base) or not clear_at(pos(base),.32,.32): continue
		# Two conversations and two people walking along the pavement.
		if n>=4:
			var start=pos(base-path*3.1)
			var end=pos(base+path*3.1)
			var yaw=atan2(path.x,path.y)
			if not allowed(point(start)) or not allowed(point(end)): continue
			if not clear_at(pos(base),.39,3.55,yaw,true): continue
			if not clear_pavement(point(start),point(end),streets): continue
			place_resident(n,start,yaw+PI)
			strolls[n]=[start,end]
			n+=1
		else:
			var left=pos(base-path*.76)
			var right=pos(base+path*.76)
			if not allowed(point(left)) or not allowed(point(right)): continue
			if not clear_at(left,.34,.34,0,true) or not clear_at(right,.34,.34,0,true): continue
			if not clear_pavement(point(left),point(right),streets): continue
			var yaw=atan2(path.x,path.y)
			place_resident(n,left,yaw+PI)
			place_resident(n+1,right,yaw)
			n+=2
		if n>=people.size(): return

func place_resident(n,p,yaw):
	var body=people[n]
	body.position=p
	body.visible=true
	body.collision_layer=4
	body.rotation.y=yaw
	body.base_yaw=yaw
	body.collision_mask=5

var stroll_wait={}

func walk_residents(dt):
	var avatar=truck if mounted else player
	for n in people.size():
		var body=people[n]
		if not body.visible: continue
		var distance=body.position.distance_to(avatar.position)
		var stop=distance<(5.8 if mounted else 2.35)
		# Residents notice someone coming close and follow them with a look.
		body.attention=avatar.global_position+UP*1.5 if distance<7. and (mode in ["","shift"] or (mode=="talk" and n==speaker)) else null
		body.walk_speed=0.0
		var yaw=body.base_yaw
		if stop:
			var facing=body.position-avatar.position
			yaw=atan2(facing.x,facing.z)
		elif n in strolls:
			var path=strolls[n]
			var destination_pos=path[1]
			var direction=body.position.direction_to(destination_pos)
			direction.y=0
			yaw=atan2(-direction.x,-direction.z)
			# Each person keeps their own pace, slows into the turn and
			# pauses at the end of the walk before heading back.
			var pace=1.02+.09*(n%4)
			var left=body.position.distance_to(destination_pos)
			if stroll_wait.get(n,0.)>0:
				stroll_wait[n]-=dt
				yaw=body.rotation.y
			elif left<.12:
				path.reverse()
				stroll_wait[n]=randf_range(1.,3.5)
			elif absf(angle_difference(body.rotation.y,yaw))<.5:
				var target=pace*clampf(left/.9,.35,1.)
				body.walk_speed=target
				var step=maxf(body.gait,.15)*dt
				if body.move_and_collide(direction*step):
					path.reverse()
					stroll_wait[n]=randf_range(.6,1.5)
		body.rotation.y=lerp_angle(body.rotation.y,yaw,minf(1,dt*(3.4 if body.gait>.4 else 4.6)))

func _exit_tree():
	soundscape.stop()
	for k in return_blocks.keys(): release_block(k).free()
	tile_rows.clear()
	guide.ready()
	take_loaded_block()
	Block.scan_meshes.clear()
	graphics.restore(get_viewport())
	save_place()
	discard_pending()
	# Also release suspended streets if the player closes the application
	# from inside the visit, before the regular return to the atlas.
	if hospital:
		world.free()
		player.free()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	db.close()

func _process(dt):
	if ui.city==null or mode=="hospital": return
	street.tick(self,dt)
	district_life.tick(self,dt)
	cycle.tick(self,dt)
	if shift_game and shift_game.page=="tickets" and mode in ["","note"] and shift_game.journal.trip:
		shift_game.journal.trip.performance.sample(self,dt)
	if mode in ["map","brief"]:
		if not get_viewport().disable_3d: get_viewport().disable_3d=true
	elif get_viewport().disable_3d:
		get_viewport().disable_3d=false
	if mode in ["","inside","talk"] or (mode=="shift" and shift_game.page==""):
		graphics.tick(get_viewport())
		if graphics.stats and room: ui.queue_redraw()
	else:
		graphics.pause_timer()
