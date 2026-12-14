extends Node3D
const Block=preload("res://block.gd")
const CELL=160
const UP=Vector3.UP
var world=preload("res://yard.gd").new()
var people=[]
var social_cell=Vector2i.MAX
var speaking_to=-1
var player=preload("res://walker.gd").new()
var ui=preload("res://atlas.gd").new()
var camera=Camera3D.new()
var db=ZIPReader.new()
var materials=[]
var trees=[]
var live={}
var cell=Vector2i.MAX
var queue=[]
var water=PackedVector2Array()
var boundary=PackedVector2Array()
var roads=[]
var walks=JSON.parse_string(FileAccess.get_file_as_string("res://data/walks.json"))
var pins=[]
var seen={}
var destination=0
var pin=Vector2.ZERO
var mode="map"
var heading=0.0
var look=-.14
var velocity=0.0
var mounted=false
var truck
var intro=true
var drive_yaw=0.0
var nearest=0
var time=0.0
var last_step=0.0
var foot=AudioStreamPlayer.new()
var wind=AudioStreamPlayer.new()
var shake=false
var message=""
var alert_time=0.0
var marker=Node3D.new()
var progress=ConfigFile.new()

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
	progress.load("user://journal.cfg")
	seen=progress.get_value("journal","read",{})
	var settings=ConfigFile.new()
	settings.load("user://settings.cfg")
	shake=settings.get_value("effects","Camera shake",true)
	var data=read_tile("index")
	water=coords(data.coast)
	water.append(Vector2(-6200,-4400))
	boundary=coords(data.boundary)
	for row in data.roads:
		roads.append([row[0],coords(row,1)])
	for item in walks:
		pins.append(Vector2(item[1],item[2]))
	add_child(world)
	world.lighting()
	for palm in [false,true]:
		trees.append(preload("res://grove.gd").new().build(palm))
	var floor_body=StaticBody3D.new()
	world.add_child(floor_body)
	world.terrain(world.box(floor_body,0,-.52,0,18000,1,16000,"988b73",true),preload("res://textures/sandy_gravel.jpg"),5)
	ocean()
	var walls=ShaderMaterial.new()
	walls.shader=preload("res://facade.gdshader")
	walls.set_shader_parameter("plaster",preload("res://textures/worn_cracked_plaster.jpg"))
	walls.set_shader_parameter("damp",preload("res://textures/worn_mossy_plasterwall.jpg"))
	var asphalt=StandardMaterial3D.new()
	asphalt.albedo_texture=preload("res://textures/worn_asphalt.jpg")
	asphalt.cull_mode=BaseMaterial3D.CULL_DISABLED
	asphalt.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var plain=StandardMaterial3D.new()
	plain.cull_mode=BaseMaterial3D.CULL_DISABLED
	plain.vertex_color_use_as_albedo=true
	materials=[walls,asphalt,plain]
	add_child(player)
	for n in 6:
		var resident=world.person(Vector3.ZERO,n,[1,1,0,1,0,0][n],[0,2,1,0,2,1][n],n==0)
		resident.visible=false
		people.append(resident)
	truck=world.truck()
	truck.collision_mask=5
	truck.position=Vector3(0,-100,0)
	truck.visible=false
	camera.fov=58
	camera.near=.04
	camera.far=510
	add_child(camera)
	add_child(marker)
	world.cylinder(marker,0,2.1,0,.13,.24,"f4c77c",4,0).rotation.x=PI
	world.cylinder(marker,0,2.34,0,.13,.24,"f4c77c",4,0)
	add_child(foot)
	add_child(wind)
	foot.stream=noise(.18,false)
	foot.volume_db=-20
	wind.stream=noise(5,true)
	wind.volume_db=-21
	wind.play()
	ui.city=self
	add_child(ui)
	select(0)
	travel()
	mode="map"
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func noise(duration,looping):
	var pcm=PackedByteArray()
	var n=int(22050*duration)
	pcm.resize(2*n)
	var rng=RandomNumberGenerator.new()
	var a=0.0
	for i in n:
		var u=float(i)/n
		a=lerpf(a,rng.randf_range(-1,1),.065 if looping else .36)
		var gain=(.48+.38*sin(u*TAU)) if looping else exp(-u*6)
		pcm.encode_s16(i*2,int(a*gain*32000))
	var wave=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=22050
	wave.data=pcm
	if looping:
		wave.loop_end=n
		wave.loop_mode=AudioStreamWAV.LOOP_FORWARD
	return wave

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

func read_tile(key):
	return JSON.parse_string(db.read_file(key).get_string_from_utf8())

func stream(p,immediate=false):
	var current=Vector2i((p/CELL).floor())
	if current!=cell or immediate:
		cell=current
		for k in live.keys():
			var offset=(k-cell).abs()
			if maxi(offset.x,offset.y)>2:
				live[k].queue_free()
				live.erase(k)
		queue.clear()
		for x in range(-2,3):
			for y in range(-2,3):
				var key=cell+Vector2i(x,y)
				if key not in live:
					queue.append(key)
		queue.sort_custom(func(a,b): return a.distance_squared_to(cell)>b.distance_squared_to(cell))
	for n in (9 if immediate else 1):
		if queue.is_empty(): return
		var k=queue.pop_back()
		var key="%d_%d"%[k.x,k.y]
		if not db.file_exists(key): continue
		var block=Block.new()
		world.add_child(block)
		block.build(key,read_tile(key),materials,trees)
		live[k]=block

func select(index):
	destination=index
	pin=pins[index]
	marker.position=pos(pin)

func set_pin(at):
	var best=INF
	for route in roads:
		if route[0]<3: continue
		var pts=route[1]
		for j in range(1,pts.size()):
			var q=Geometry2D.get_closest_point_to_segment(at,pts[j-1],pts[j])
			var dist=q.distance_squared_to(at)
			if dist<best and allowed(q):
				best=dist
				pin=q
	destination=-1
	marker.position=pos(pin)

func allowed(p):
	return Geometry2D.is_point_in_polygon(p,boundary) and not Geometry2D.is_point_in_polygon(p,water)

func travel():
	mounted=false
	velocity=0
	player.visible=true
	player.collision_layer=4
	truck.visible=false
	truck.position=Vector3(0,-100,0)
	stream(pin,true)
	social_cell=Vector2i.MAX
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
	player.rotation.y=heading
	close_map()

func close_map():
	mode=""
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	ui.queue_redraw()

func atlas():
	mode="map"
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
			if allowed(point(p)) and clear_at(p,.38,.38):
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
		truck.position=Vector3(0,-100,0)
		truck.visible=false
		drive_yaw=heading
		var p=player.position
		p.y=0
		if not clear_at(p,1.52,3.8):
			caution("Move to a wider street to call the truck.")
			return
		truck.position=p
		truck.rotation.y=heading
		player.visible=false
		player.collision_layer=0
		truck.visible=true
		mounted=true
		velocity=0

func clear_at(p,w,d):
	var q=PhysicsShapeQueryParameters3D.new()
	q.shape=BoxShape3D.new()
	q.shape.size=Vector3(w*2,2,d*2)
	q.transform=Transform3D(Basis(UP,drive_yaw),p+UP*1.25)
	q.collision_mask=1
	q.exclude=[truck.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

func axis(a,b):
	return float(Input.is_physical_key_pressed(a))-float(Input.is_physical_key_pressed(b))

func _input(e):
	if mode=="map" and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		ui.click(e.position)
	if e is InputEventMouseMotion and mode=="":
		heading-=e.relative.x*.0032
		look=clampf(look-e.relative.y*.0028,-.81,.44)
	if not e is InputEventKey or not e.pressed or e.echo: return
	var k=e.physical_keycode
	if mode=="map":
		match k:
			KEY_ENTER: travel()
			KEY_DOWN,KEY_RIGHT: select((destination+1)%pins.size())
			KEY_UP,KEY_LEFT: select(posmod(destination-1,pins.size()))
			KEY_M,KEY_ESCAPE: close_map()
			KEY_Q: menu()
		ui.queue_redraw()
	elif mode=="note":
		if k in [KEY_E,KEY_ENTER,KEY_ESCAPE]: close_map()
	else:
		match k:
			KEY_M,KEY_ESCAPE: atlas()
			KEY_F: toggle_truck()
			KEY_E:
				if not mounted and speaking_to>=0:
					caution(["The intake crew is here. I’ll stay until everyone has checked in.","I’m waiting for my brother. He always brings the bread.","I learned that stitch from my aunt. It took a summer.","We’ve kept a spare chair for you. Come have tea.","My neighbour grows mint on her balcony. She gave me a cutting.","Do you remember the old bookshop on this street?"][speaking_to])
				elif not mounted and point(player.position).distance_to(pins[nearest])<=14:
					mode="note"
					seen[nearest]=true
					progress.set_value("journal","read",seen)
					progress.save("user://journal.cfg")
					Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _physics_process(dt):
	if ui.city==null: return
	time+=dt
	alert_time-=dt
	marker.position.y=sin(time*2.3)*.14
	marker.rotation.y=time
	var avatar=truck if mounted else player
	var previous=avatar.position
	stream(point(previous))
	if social_cell!=cell:
		place_people()
	if mode=="":
		heading+=axis(KEY_LEFT,KEY_RIGHT)*dt*1.95
		look=clampf(look+axis(KEY_UP,KEY_DOWN)*dt,-.81,.44)
		if mounted:
			var gas=axis(KEY_W,KEY_S)
			var brake=Input.is_physical_key_pressed(KEY_SPACE)
			velocity=move_toward(velocity,0 if brake else gas*(15 if gas>0 else 6),dt*(14 if brake else 4.1))
			var turn=axis(KEY_A,KEY_D)*minf(1,absf(velocity)/3)*signf(velocity)*dt*1.43
			drive_yaw+=turn
			if turn!=0 and not clear_at(truck.position,1.26,3.57): drive_yaw-=turn
			truck.rotation.y=drive_yaw
			if truck.move_and_collide(-truck.basis.z*velocity*dt): velocity=0
			if abs(velocity)>1: heading=lerp_angle(heading,drive_yaw,dt*3)
			for tire in world.tires:
				tire.rotation.x-=velocity*dt/.55
		else:
			var v=Vector3(axis(KEY_D,KEY_A),0,axis(KEY_S,KEY_W)).normalized().rotated(UP,heading)
			var pace=6.1 if Input.is_physical_key_pressed(KEY_SHIFT) else 2.64
			if v.length()>.1:
				player.rotation.y=lerp_angle(player.rotation.y,atan2(-v.x,-v.z),minf(1,dt*12))
			player.velocity=v*pace-UP*3
			player.move_and_slide()
			player.animate(dt,player.velocity.length())
			if v.length()>.1 and time-last_step>(.31 if pace>4 else .45):
				last_step=time
				foot.pitch_scale=randf_range(.8,1.2)
				foot.play()
		if not allowed(point(avatar.position)):
			avatar.position=previous
			velocity=0
			caution("Edge of the walking map   /   M  Choose another street")
	var here=point(avatar.position)
	speaking_to=-1
	for n in people.size():
		if people[n].visible and people[n].position.distance_to(player.position)<2.6:
			speaking_to=n
			break
	marker.visible=here.distance_to(pin)>6 and here.distance_to(pin)<110
	for i in pins.size():
		if here.distance_squared_to(pins[i])<here.distance_squared_to(pins[nearest]): nearest=i
	var pivot=avatar.position+UP*(2.7 if mounted else 1.52)
	var basis_view=Basis(UP,heading)*Basis(Vector3.RIGHT,look)
	var eye=pivot+basis_view.z*(8.6 if mounted else 2.56)+basis_view.x*(0 if mounted else .62)+UP*(2.1 if mounted else .26)
	var query=PhysicsRayQueryParameters3D.create(pivot,eye,1,[truck.get_rid()] if mounted else [])
	var hit=get_world_3d().direct_space_state.intersect_ray(query)
	camera.position=eye if hit.is_empty() else hit.position.move_toward(pivot,.18)
	if shake and not mounted and mode=="":
		camera.position.y+=sin(player.phase*2)*.019*minf(1,player.velocity.length()/3)
	camera.basis=basis_view
	if mode!="map": ui.queue_redraw()

func place_people():
	social_cell=cell
	for person in people:
		person.visible=false
	var center=point(truck.position if mounted else player.position)
	var street_list=[]
	for k in live.keys():
		if k.distance_squared_to(cell)>2: continue
		var rows=read_tile("%d_%d"%[k.x,k.y])[0]
		for row in rows:
			var a=Vector2(row[1],row[2])
			var b=Vector2(row[3],row[4])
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
		for s in [-1,1]:
			var p=pos(base+s*path*.76)
			var body=people[n]
			if clear_at(p,.28,.28):
				body.position=p
				body.visible=true
				body.rotation.y=atan2(path.x*s,path.y*s)
			n+=1
		if n>=people.size(): return

func _exit_tree():
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	db.close()
