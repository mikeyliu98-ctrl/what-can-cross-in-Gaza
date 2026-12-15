extends RefCounted

# Modelled facades from the Blender building kit (models/kit/gaza_kit.glb,
# made by tools/blender/kit.py). Street-facing walls near the player are
# rebuilt from 3.3 m bays: real window reveals, aluminium sliding windows,
# roller shutters, balconies, shop shutters and, in wartime, blown-out
# windows, shell holes and hanging balconies. The flat painted facade stays
# underneath for collision and takes over beyond KIT_NEAR (facade.gdshader).
#
# Each tile collects bays into 32 m chunks and draws one MultiMesh per piece
# per chunk, so the GPU instances every bay and whole chunks drop out with
# distance.

const BAY=3.3
const FLOOR=3.1
# The modelled wall face sits just proud of the flat wall it replaces.
const PROUD=.03
const CHUNK=32.0
# Rooftop pieces have twice the draw distance of close street bays. Batch
# their infrequent variants by half a city tile, preserving street culling.
const ROOF_CHUNK=80.0
const RANGE=112.0
const UP=Vector3.UP
const PATH="res://models/kit/gaza_kit.glb"
const ROOF=["tanks_1","tanks_3","solar_heater","dish","ac","stair_hut","rebar"]

static var enabled=true
static var meshes={}

const UPPER_SETS=[
	["win_shutter","balcony_parapet","win_shutter_low"],
	["win_framed","balcony_rail","win_shutter"],
	["win_shutter","balcony_enclosed","plain"],
	["win_grille","win_shutter","balcony_parapet"],
	["win_shutter_low","balcony_rail","win_framed"],
	["balcony_enclosed","win_shutter","balcony_parapet"],
]
const STONE_SETS=[
	["win_stone","balcony_stone","plain_stone"],
	["win_stone","balcony_parapet","win_stone"],
	["balcony_stone","win_stone","win_stone"],
]

var chunks={}

static func available():
	return enabled and ResourceLoader.exists(PATH)

static func load_meshes():
	if not meshes.is_empty(): return
	var scene=load(PATH).instantiate()
	var stack=[scene]
	while stack.size():
		var n=stack.pop_back()
		if n is MeshInstance3D and n.name.begins_with("kit_"):
			var mesh=n.mesh
			for i in mesh.get_surface_count():
				var current=mesh.surface_get_material(i)
				var key=current.resource_name if current else ""
				mesh.surface_set_material(i,material(key))
			meshes[String(n.name).substr(4)]=mesh
		stack.append_array(n.get_children())
	scene.free()

static var material_cache={}

static func material(key):
	# The glTF materials carry the surface names from kit.py. Masonry and
	# glass use the game's shaders; fittings use plain PBR colours.
	if material_cache.has(key): return material_cache[key]
	var m
	var shaded={"plaster":0,"stone":1,"concrete":2,"glass":3,"dark":4}
	if key in shaded:
		m=ShaderMaterial.new()
		m.shader=preload("res://kit.gdshader")
		m.set_shader_parameter("kind",shaded[key])
		m.set_shader_parameter("plaster",preload("res://textures/worn_cracked_plaster.jpg"))
		m.set_shader_parameter("damp",preload("res://textures/worn_mossy_plasterwall.jpg"))
		m.set_shader_parameter("plaster_nr",preload("res://textures/plaster_nr.jpg"))
		m.set_shader_parameter("ashlar",preload("res://textures/ashlar.jpg"))
		m.set_shader_parameter("ashlar_nr",preload("res://textures/ashlar_nr.jpg"))
	elif key=="soot":
		m=ShaderMaterial.new()
		m.shader=preload("res://kit_soot.gdshader")
	else:
		m=StandardMaterial3D.new()
		var look={
			"aluminium":[Color("b9bcbb"),.38,.7],
			"shutter":[Color("d3cbb8"),.55,.2],
			"iron":[Color("232524"),.55,.4],
			"rust":[Color("5a3221"),.8,.3],
			"plastic":[Color("1b1c1f"),.42,0.],
			"tank_white":[Color("dddcd4"),.5,0.],
			"door":[Color("3d5a52"),.5,.3],
			"curtain":[Color("b8a184"),.9,0.],
		}.get(key,[Color("8a857c"),.85,0.])
		m.albedo_color=look[0]
		m.roughness=look[1]
		m.metallic=look[2]
		if key=="curtain": m.cull_mode=BaseMaterial3D.CULL_DISABLED
	material_cache[key]=m
	return m

func add(piece,xf,tone):
	var size=ROOF_CHUNK if piece in ROOF else CHUNK
	var key=Vector2i(floori(xf.origin.x/size),floori(xf.origin.z/size))
	if not chunks.has(key): chunks[key]={}
	var chunk=chunks[key]
	if not chunk.has(piece): chunk[piece]=[]
	chunk[piece].append([xf,tone])

func bay_transform(a,dir,outward,cell,j,f):
	# Kit bays face local +Z; X runs along the wall, scaled to the bay width.
	var x=UP.cross(outward).normalized()
	var origin=a+dir*cell*(j+.5)+UP*(FLOOR*f)+outward*PROUD
	return Transform3D(Basis(x*(cell/BAY),UP,outward),origin)

func facade(a,b,outward,floors,bays,entry,style,tone,level,kind,seed,war):
	# One street wall, floor by floor. A building keeps one family of
	# windows and balconies; bays alternate within it.
	var length=a.distance_to(b)
	var dir=(b-a)/length
	var cell=length/bays
	var r=RandomNumberGenerator.new()
	r.seed=seed
	var stone=style in [1,4,6]
	var sets=STONE_SETS if stone else UPPER_SETS
	var program=sets[r.randi()%sets.size()]
	var shift=r.randi()%3
	var shops=kind=="shop" or r.randf()<.45
	var door_bay=floori(entry) if entry>0 else -1
	# The plaster reads a little lighter than the flat facade's palette.
	var paint=tone.lightened(.12)
	paint.a=1.0
	for f in floors:
		for j in bays:
			var piece
			if f==0:
				if j==door_bay:
					piece="shop_open" if kind=="shop" else "entrance"
				elif shops:
					piece="shop_open" if r.randf()<.6 else "shop_closed"
				else:
					piece="ground_window"
				if war:
					var roll=r.randf()
					if piece.begins_with("shop"):
						# Most shops were shut for months; blast pressure
						# buckled the shutters of many.
						piece="war_shop" if roll<.12+.25*level else "shop_closed"
						if j==door_bay and level<2 and roll>.7: piece="shop_open"
			else:
				piece=program[(j+shift+(f%2 if bays>2 else 0))%program.size()]
				if bays==1 and piece.begins_with("balcony") and f%2==0: piece=program[0]
				if war:
					var roll=r.randf()
					var hit=[.12,.3,.55,.7,.8][clampi(level,0,4)]
					if roll<hit:
						var options=["war_window","war_window_b"]
						if level>=2: options.append("war_hole")
						if piece.begins_with("balcony") and level>=1: options=["war_balcony","war_window"]
						piece=options[r.randi()%options.size()]
			add(piece,bay_transform(a,dir,outward,cell,j,f),paint)
	for j in bays:
		add("parapet",bay_transform(a,dir,outward,cell,j,floors),paint)

func build(parent):
	if chunks.is_empty(): return
	load_meshes()
	for key in chunks:
		var chunk=chunks[key]
		for piece in chunk:
			if not meshes.has(piece): continue
			var rows=chunk[piece]
			var mm=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.use_colors=true
			mm.mesh=meshes[piece]
			mm.instance_count=rows.size()
			for k in rows.size():
				mm.set_instance_transform(k,rows[k][0])
				mm.set_instance_color(k,rows[k][1])
			var view=MultiMeshInstance3D.new()
			view.multimesh=mm
			# Roof equipment stays on the skyline for longer than facade detail.
			view.visibility_range_end=RANGE*2 if piece in ROOF else RANGE
			view.visibility_range_end_margin=10
			view.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			parent.add_child(view)
	chunks.clear()

func rooftop(block,ring,points,centroid,top,floors,tone,seed):
	# Modelled roof equipment in place of the box tanks: a row of plastic
	# tanks on a steel stand per building, solar water heaters facing
	# south, dishes, the stair hut and, on many homes, column stubs with
	# starter bars left for the next floor.
	var r=RandomNumberGenerator.new()
	r.seed=seed
	var radius=0.0
	for pt in ring:
		radius=maxf(radius,pt.distance_to(centroid))
	if radius<2.5: return
	var margin=minf(radius*.55,9.0)
	var paint=tone.lightened(.12)
	paint.a=1.0
	var white=Color.WHITE
	for t in r.randi_range(1,2+mini(4,int(radius/4))):
		var spot=block.roof_spot(ring,centroid,r,margin)
		if spot==null: continue
		var p=Vector3(spot.x,top,spot.y)
		var roll=r.randf()
		var yaw=r.randi_range(0,3)*PI*.5
		if roll<.5:
			add("tanks_3" if radius>5 and r.randf()<.6 else "tanks_1",Transform3D(Basis(UP,yaw),p),white)
		elif roll<.78:
			# Collectors tilt towards the southern sun (+Z in the game).
			add("solar_heater",Transform3D(Basis(UP,PI),p),white)
		elif roll<.9:
			add("dish",Transform3D(Basis(UP,r.randf()*TAU),p),white)
		else:
			add("ac",Transform3D(Basis(UP,yaw),p),white)
	if floors>1 and r.randf()<.55:
		var spot=block.roof_spot(ring,centroid,r,margin*.5)
		if spot!=null:
			add("stair_hut",Transform3D(Basis(UP,r.randi_range(0,3)*PI*.5),Vector3(spot.x,top,spot.y)),paint)
	if r.randf()<.38:
		for i in points.size():
			var a=points[i-1]
			var b=points[i]
			if a.distance_to(b)<2.5: continue
			var corner=Vector3(b.x,top,b.z)
			var inward=(Vector3(centroid.x,top,centroid.y)-corner).normalized()*.3
			add("rebar",Transform3D(Basis(UP,r.randf()*TAU),corner+inward),white)
