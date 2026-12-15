extends RefCounted

# Prepared by tools/greenery.py. The city owns these meshes only while
# their block is in view. A planted block need not have streets or houses.
const Plants=preload("res://hospital/botany.gd")
const UP=Vector3.UP
const CELL=160
static var land
static var fields
static var shrubs
static var trees={}

static func has_tile(key):
	if land==null:
		land=JSON.parse_string(FileAccess.get_file_as_string("res://data/greenery.json"))
	return land.has(key)

static func soil(block,origin,patches):
	if fields==null:
		fields=ShaderMaterial.new()
		fields.shader=preload("res://greenery.gdshader")
		fields.set_shader_parameter("gravel",preload("res://textures/sandy_gravel.jpg"))
		fields.set_shader_parameter("organic",preload("res://textures/worn_mossy_plasterwall.jpg"))
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(UP)
	var offset=0
	for patch in patches:
		surface.set_color(Color(patch[0]*.25,0.,0.))
		var heading=deg_to_rad(patch[1])
		for packed in patch[2]:
			var n=int(packed)
			var p=origin+Vector3(n%1601,0,n/1601)*.1
			surface.set_uv(Vector2(p.x,p.z).rotated(-heading))
			surface.add_vertex(p+UP*.006)
		# GEOS triangulation yields upward-facing cross products. Godot
		# expects clockwise faces viewed from above.
		var idx=patch[3]
		for i in range(0,idx.size(),3):
			surface.add_index(offset+int(idx[i]))
			surface.add_index(offset+int(idx[i+2]))
			surface.add_index(offset+int(idx[i+1]))
		offset+=patch[2].size()
	var view=MeshInstance3D.new()
	view.mesh=surface.commit()
	view.material_override=fields
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	block.add_child(view)

static func thicket():
	var garden=Plants.new()
	var rng=garden.rand
	for i in 12:
		var d=Vector3.BACK.rotated(UP,2.4*i)
		var base=d*rng.randf_range(.04,1.53)-UP*.06
		var h=rng.randf_range(.33,.79)
		var color=Color("bebd95").lerp(Color("f4f3c1"),rng.randf())
		for j in 3:
			var side=d.rotated(UP,j*1.95)
			var stem=UP*h+side*rng.randf_range(.09,.31)
			garden.spray(base,stem,side.cross(UP)*.43,Plants.HERBS if j<2 else Plants.SHOOTS,color,UP+.28*side)
		if i%2==0:
			garden.blossom(base+UP*h*.91,.08,Color("f7c758") if i%3 else Color("f5edda"))
	garden.branch(UP*.35,.87,Plants.CITRUS,Color("a4aa69"),13)
	garden.branch(Vector3(.68,.24,.63),.64,Plants.OLIVE,Color("a9af91"),6)
	garden.leaves.set_material(Plants.finish)
	garden.leaves.index()
	return garden.leaves.commit()

static func bough(st,a,b,r1,r2):
	var axis=a.direction_to(b)
	var side=axis.cross(Vector3.RIGHT).normalized()
	for i in 5:
		var u=side.rotated(axis,i*TAU/5.)
		var v=side.rotated(axis,(i+1)*TAU/5.)
		for uv in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.RIGHT]:
			var radial=u if uv.x==0. else v
			st.set_normal(radial)
			st.set_uv(Vector2((i+uv.x)*.2,uv.y*.7))
			st.add_vertex((a+radial*r1) if uv.y==0. else (b+radial*r2))

# Two small shared models use the same leaf cutouts as the courtyard.
# The shorter orchard trees keep their grey-green leaves in shadow.
static func crown(olive,distant):
	var garden=Plants.new()
	var bark=SurfaceTool.new()
	var rng=RandomNumberGenerator.new()
	rng.seed=1234 if olive else 547
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fork=Vector3(.17,1.45 if olive else 2.26,.075)
	bough(bark,Vector3.DOWN*.06,fork,.27,.15)
	var leaves=Plants.OLIVE if olive else Plants.CITRUS
	var tint=Color("aab185") if olive else Color("98a863")
	for k in 6:
		var reach=Vector3.BACK.rotated(UP,k*2.39)
		var tip=fork+reach*rng.randf_range(.77,1.58)+UP*(.24+k*.22)
		if not distant: bough(bark,fork-UP*.29,tip,.11,.036)
		garden.branch(tip,1.53 if distant else 1.28,leaves,tint,3 if distant else 9)
	garden.branch(fork+UP*1.69,1.3,leaves,tint,3 if distant else 8)
	var finish=StandardMaterial3D.new()
	finish.albedo_texture=preload("res://models/orchard/bark.webp")
	finish.roughness=.91
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	finish.vertex_color_use_as_albedo=true
	bark.set_material(finish)
	bark.index()
	garden.leaves.set_material(Plants.finish)
	garden.leaves.index()
	return garden.leaves.commit(bark.commit())

# The existing contact material fades across UV.y. A tiny fan around
# each trunk keeps it grounded when directional shadows are out of range.
static func contact(st,p,r):
	var center=p+UP*.023
	st.set_normal(UP)
	var edge=Vector3.RIGHT*r
	for j in 6:
		var next=edge.rotated(UP,PI/3.)
		st.set_uv(Vector2(.5,0))
		st.add_vertex(center)
		st.set_uv(Vector2(.5,1))
		st.add_vertex(center+next)
		st.add_vertex(center+edge)
		edge=next

static func plant(block,origin,sites,woody,olive):
	var poses=[]
	var tones=[]
	var rng=RandomNumberGenerator.new()
	rng.seed=hash(block.tile_key)+(31 if woody else 13)
	for cell in sites:
		var n=int(cell)
		var p=origin+Vector3(n%CELL+.5,0.,n/CELL+.5)
		var yaw=rng.randf()*TAU
		var width=rng.randf_range(.73,1.09)
		var height=rng.randf_range(.79,1.22)
		var tint=Color("d4d7b8").lerp(Color("ffffff"),rng.randf())
		var fate=rng.randf()
		if block.wartime:
			if fate<(.49 if woody else .62): continue
			tint*=Color("b29a76")
		if not block.distant: contact(block.contact,p,width*(1.71 if woody else 1.33))
		poses.append(Transform3D(Basis(UP,yaw).scaled_local(Vector3(width,height,width)),p))
		tones.append(tint)
	if poses.is_empty(): return
	var instances=MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D
	instances.use_colors=true
	if woody:
		var key=int(olive)*2+int(block.distant)
		if not trees.has(key): trees[key]=crown(olive,block.distant)
		instances.mesh=trees[key]
	else:
		if shrubs==null: shrubs=thicket()
		instances.mesh=shrubs
	instances.instance_count=poses.size()
	for i in poses.size():
		instances.set_instance_transform(i,poses[i])
		instances.set_instance_color(i,tones[i])
	var batch=MultiMeshInstance3D.new()
	batch.multimesh=instances
	if not woody or block.distant: batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	block.add_child(batch)

static func build(block):
	if not has_tile(block.tile_key): return
	var tile=land[block.tile_key]
	var origin=Vector3(int(block.tile_key.get_slice("_",0)),0,int(block.tile_key.get_slice("_",1)))*CELL
	if tile[0]: soil(block,origin,tile[0])
	if tile[1]:
		var olive=tile[0].any(func(patch): return patch[0]==1.) or hash(block.tile_key)%2==0
		plant(block,origin,tile[1],true,olive)
	if not block.distant and tile[2]: plant(block,origin,tile[2],false,false)
