extends RefCounted

# Small repeating items on the Old City walk. Make one indexed mesh for
# each pattern, then instance it on many stalls, balconies and thresholds.
# The large silhouette of the stand or planter remains in the tile mesh.
const UP=Vector3.UP
const CELLS=40.0
const FRUIT=0
const JASMINE=1
const CLAY_POT=2
const CLOTH=3
static var meshes={}
var groups={}

func place(kind,p,outward,tone=Color.WHITE,scale=Vector3.ONE):
	var key=Vector3i(floori(p.x/CELLS),kind,floori(p.z/CELLS))
	if not groups.has(key): groups[key]=[]
	var orient=Basis(UP,atan2(outward.x,outward.z)).scaled_local(scale)
	groups[key].append([Transform3D(orient,p),tone])

func build(parent):
	for key in groups:
		var kind=key.y
		var rows=groups[key]
		if not meshes.has(kind): meshes[kind]=make_shape(kind)
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=meshes[kind]
		mm.instance_count=rows.size()
		for i in rows.size():
			mm.set_instance_transform(i,rows[i][0])
			mm.set_instance_color(i,rows[i][1])
		var draw=MultiMeshInstance3D.new()
		draw.multimesh=mm
		# 40 m clusters keep the full detail around the player. These
		# decorative pieces never trigger extra directional shadow passes.
		draw.visibility_range_end=57.
		draw.visibility_range_end_margin=3.
		draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(draw)
	groups.clear()

static func make_shape(kind):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roll=RandomNumberGenerator.new()
	roll.seed=771+kind
	match kind:
		FRUIT:
			# Two layers of loosely piled citrus in a shallow tray.
			for j in 4:
				for i in 5:
					var centre=Vector3((i-2)*.116,.016,(j-1.5)*.117)
					centre.y+=roll.randf_range(-.012,.013)
					fruit(st,centre,roll.randf_range(.052,.064),roll)
			for j in 2:
				for i in 3:
					var centre=Vector3((i-1)*.119,.10,(j-.5)*.11)
					fruit(st,centre,roll.randf_range(.053,.06),roll)
		JASMINE:
			for n in 9:
				var p=Vector3((n-4)*.123,.0,.12)
				var lean=roll.randf_range(-.22,.22)
				var end=p+Vector3(lean,roll.randf_range(-.72,-.26),.11)
				var crown=p+Vector3(lean*.24,roll.randf_range(.17,.43),.20)
				sprig(st,p,crown,roll,4)
				sprig(st,p+Vector3.BACK*.105,end,roll,6)
		CLOTH:
			# Pleats open towards the hem. UV.y=0 stays pinned to the line.
			st.set_color(Color.WHITE)
			for j in 3:
				for i in 12:
					for vertex in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
						var uv=(Vector2(i,j)+vertex)/Vector2(12.,3.)
						var fold=uv.x*PI*7.+uv.y*.75
						st.set_uv(uv)
						st.set_normal(Vector3(-.57*cos(fold),.0,1.).normalized())
						st.add_vertex(Vector3((uv.x-.5)*(1.+uv.y*.08),-uv.y,.038*uv.y*sin(fold)))
		CLAY_POT:
			# Thrown earthenware with a dark lip, slip band and soil.
			var profile=[Vector2(.123,0),Vector2(.136,.04),Vector2(.195,.204),Vector2(.188,.24),Vector2(.18,.28),Vector2(.204,.285),Vector2(.204,.326),Vector2(.169,.326),Vector2(.169,.293),Vector2(0,.29)]
			var glazes=["88472e","b36241","d6ad70","b25c38","87472e","a15836","c78255","804937","4c3722"]
			for j in glazes.size():
				var a=profile[j]
				var b=profile[j+1]
				st.set_color(Color(glazes[j]))
				var ring=[]
				for i in 12:
					var k=i*TAU/12
					var dir=Vector3(cos(k),0,sin(k))
					ring.append([dir*a.x+UP*a.y,dir*b.x+UP*b.y])
				for i in 12:
					var pair=ring[i]
					var prior=ring[i-1]
					var n=(pair[0]-prior[0]).cross(pair[1]-pair[0]).normalized()
					st.set_normal(-n)
					for v in [prior[0],pair[0],pair[1],prior[0],pair[1],prior[1]]: st.add_vertex(v)
			for i in 8:
				var a=TAU*i/8
				sprig(st,UP*.29,Vector3(.23*cos(a),roll.randf_range(.57,.97),.23*sin(a)),roll,5)
	st.index()
	var mesh=st.commit()
	if kind==CLOTH:
		var fabric=ShaderMaterial.new()
		fabric.shader=preload("res://souq_cloth.gdshader")
		mesh.surface_set_material(0,fabric)
		return mesh
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.65 if kind==FRUIT else .87
	mesh.surface_set_material(0,mat)
	return mesh

static func fruit(st,p,r,roll):
	st.set_color(Color.WHITE*roll.randf_range(.72,1.0))
	# Smooth normals give round silhouettes with two rings of vertices.
	for i in 6:
		var a=i*TAU/6.
		var b=(i+1)*TAU/6.
		var l=Vector3(cos(a),0,sin(a))
		var h=Vector3(cos(b),0,sin(b))
		var u=l*.80+UP*.60
		var v=h*.80+UP*.60
		for n in [Vector3.DOWN,h,l,l,v,u,l,h,v,u,v,UP]:
			st.set_normal(n)
			st.add_vertex(p+n*r)

static func sprig(st,start,end,roll,count):
	var stem=(end-start).normalized()
	var width=stem.cross(Vector3.BACK).normalized()*.006
	st.set_color(Color("4a5a27"))
	st.set_normal(Vector3.BACK)
	for v in [start-width,start+width,end+width,start-width,end+width,end-width]: st.add_vertex(v)
	var leaves=["4a6b30","577c32","798c33","34562a","61702e"]
	var phase=roll.randf_range(.0,TAU)
	for i in count:
		var p=start.lerp(end,(i+.75)/count)
		var theta=phase+i*2.39
		var radial=Vector3(cos(theta),0,sin(theta))
		var blade=radial*roll.randf_range(.07,.135)+UP*roll.randf_range(-.07,.08)
		var side=radial.cross(UP)*roll.randf_range(.027,.051)
		var mid=p+blade*.46+UP*.026
		var tip=p+blade
		st.set_color(Color(leaves[roll.randi()%leaves.size()]))
		st.set_normal((UP+radial*.5).normalized())
		for v in [p,tip,mid+side,p,mid-side,tip]: st.add_vertex(v)
	if roll.randf()<.58:
		st.set_color(Color("f4e3ba"))
		st.set_normal(UP)
		for j in 5:
			var a=j*TAU/5.
			var petal=Vector3(cos(a),.3,sin(a))*.036
			var across=petal.cross(UP)*.51
			for v in [end,end+petal+across,end+petal-across]: st.add_vertex(v)
