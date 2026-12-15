extends RefCounted

# Garden and street plants share an eight-cell cutout atlas. Wind is driven
# by world position so the cards on either side of a twig move together.
const OLIVE=0
const CITRUS=1
const VINE=2
const HERBS=3
const PALM=4
const BLOOM=5
const DRY=6
const SHOOTS=7
const UP=Vector3.UP
const FORWARD=Vector3.BACK
const TREE=preload("res://models/orchard/tree.glb")
var rand=RandomNumberGenerator.new()
var leaves=SurfaceTool.new()
static var finish
static var orchard={}
var locations=[[],[]]

func _init():
	if finish==null:
		finish=ShaderMaterial.new()
		finish.shader=preload("res://hospital/botany.gdshader")
		finish.set_shader_parameter("sprays",preload("res://models/orchard/sprays.webp"))
	rand.seed=1266
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)

func spray(p,stem,side,kind,tint,normal):
	var origin=Vector2(kind%4*.25,floorf(kind/4.)*.5)
	var size=Vector2(.25,.5)
	leaves.set_color(tint)
	leaves.set_normal(normal.normalized())
	for uv in [Vector2(0,1),Vector2.ZERO,Vector2.RIGHT,Vector2.RIGHT,Vector2.ONE,Vector2(0,1)]:
		leaves.set_uv(origin+size*(Vector2(.011,.011)+uv*.978))
		leaves.add_vertex(p+side*(uv.x*2.-1.)+stem*(1.-uv.y))

func blossom(center,r,tint):
	var n=Vector3(rand.randf_range(-.84,.84),.8,rand.randf_range(-.84,.84)).normalized()
	var along=n.cross(Vector3.RIGHT).normalized()*r
	spray(center-along,along*2.,along.cross(n),BLOOM,tint,n)

func branch(p,r,kind,tint,count):
	# A flowering shoot carries a terminal blossom and smaller side buds.
	# Wall cascades and ordinary branches use the same call as before.
	if tint.r>tint.g*1.3 and kind==VINE:
		for j in count:
			blossom(p+FORWARD.rotated(UP,j*2.35)*r*.31,r*rand.randf_range(.24,.47),tint)
		return
	for i in count:
		var d=FORWARD.rotated(UP,2.4*i+rand.randf_range(-.41,.4))
		var e=(d+UP*rand.randf_range(-.78,1.85)).normalized()
		var spread=d.cross(UP).rotated(e,rand.randf_range(-1.3,1.3))
		var t=tint.lerp(Color.WHITE,.49)*rand.randf_range(.74,1.12)
		var stem=e*r*rand.randf_range(.81,1.51)
		spray(p,stem,spread*r*.57,kind,t,UP*.93+e*.72)

func flowerbed(p,w,d,kind=CITRUS):
	var step=.37 if kind==HERBS else .51
	var nx=ceili(w/step)
	var nz=ceili(d/step)
	for i in nx:
		for j in nz:
			var base=p+Vector3((i+.5)*w/nx+rand.randf_range(-.12,.12)-w*.5,-.029,(j+.5)*d/nz+rand.randf_range(-.12,.12)-d*.5)
			var tint=Color("abb38a").lerp(Color("fffbd3"),rand.randf())
			var patch=sin(base.x*2.1+base.z*1.43)
			var h=rand.randf_range(.26,.55)+.12*patch
			for k in 5:
				var dir=FORWARD.rotated(UP,2.4*k+i+j)
				var species=HERBS if k<2 or (kind==HERBS and k<4) else SHOOTS
				spray(base,(dir*rand.randf_range(.21,.76)+UP)*h,dir.cross(UP)*.32,species,tint,dir*.14+UP)
			if kind==HERBS and rand.randf()<.74+.28*patch:
				var petals=Color("b38eca").lerp(Color("f3c4db"),rand.randf())
				if rand.randf()<.19: petals=Color("ffb747")
				for k in rand.randi_range(1,3):
					var d1=FORWARD.rotated(UP,k*2.6+i)
					var stem=UP*(h+.12)+d1*.122
					spray(base,stem,d1.cross(UP)*.085,SHOOTS,tint,UP)
					blossom(base+stem*.87,rand.randf_range(.043,.071),petals)

func tree(p,scale_factor,species):
	if orchard.is_empty(): prepare_trees()
	# The scanned crown leans away from the trunk. Along the back wall,
	# turn it towards the courtyard. Keep the low branches out of windows.
	var yaw=rand.randf_range(-PI,PI)
	if p.z> -27.: yaw=PI+rand.randf_range(-.81,.81)
	if p.z< -41.: yaw=rand.randf_range(-1.03,1.03)
	var size=Vector3(rand.randf_range(.92,1.12),rand.randf_range(1.05,1.27),rand.randf_range(.86,1.08))*scale_factor
	var pose=Transform3D(Basis(UP,yaw).scaled_local(size),p)
	locations[species].append(pose)

static func prepare_trees():
	var root=TREE.instantiate()
	var model=root.get_node("Orchard").mesh
	var fruit=root.get_node("Citrus").mesh.duplicate()
	root.free()
	var bark=StandardMaterial3D.new()
	bark.albedo_texture=preload("res://models/orchard/bark.webp")
	bark.normal_enabled=true
	bark.normal_texture=preload("res://models/orchard/bark_nr.webp")
	bark.roughness=.93
	bark.normal_scale=.84
	orchard["palm"]=palm(bark)
	for kind in [OLIVE,CITRUS]:
		var mesh=model.duplicate()
		var foliage=finish.duplicate()
		foliage.set_shader_parameter("canopy",kind)
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s,foliage if mesh.surface_get_material(s).resource_name=="Leaves" else bark)
		orchard[kind]=mesh
	var orange=ShaderMaterial.new()
	orange.shader=preload("res://hospital/botany_fruit.gdshader")
	fruit.surface_set_material(0,orange)
	orchard["fruit"]=fruit

func place(parent,mesh,poses,limit):
	var group=MultiMeshInstance3D.new()
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=mesh
	batch.instance_count=poses.size()
	for i in poses.size(): batch.set_instance_transform(i,poses[i])
	group.multimesh=batch
	group.lod_bias=.33
	group.visibility_range_end=limit
	parent.add_child(group)

func flush(parent):
	for kind in [OLIVE,CITRUS]:
		if locations[kind].is_empty(): continue
		place(parent,orchard[kind],locations[kind],0.)
		if kind==CITRUS: place(parent,orchard["fruit"],locations[kind],29.)
		locations[kind].clear()
	leaves.index()
	var view=MeshInstance3D.new()
	view.mesh=leaves.commit()
	view.material_override=finish
	parent.add_child(view)
	leaves.clear()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)

# Narrow arching date-palm leaves replace individual triangular leaflets.
# The same mesh stands behind the garden wall and down the side paths.
static func palm(bark):
	var trunk=SurfaceTool.new()
	var fans=SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	fans.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown=Vector3(.66,7.82,.12)
	for k in 18:
		for j in 9:
			for v in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.RIGHT]:
				var level=(k+v.y)/18.
				var u=(j+v.x)/9.
				var normal=FORWARD.rotated(UP,TAU*u)
				var width=.183+.06*pow(level,5.)+.093*pow(1.-level,8.)
				trunk.set_normal(normal)
				trunk.set_uv(Vector2(.053+.087*u,.13+.52*level))
				trunk.add_vertex(crown*level+normal*width-Vector3.RIGHT*.32*sin(level*PI))
	for i in 28:
		var angle=i*2.4
		var forward=FORWARD.rotated(UP,angle)
		var side=forward.cross(UP)
		var rank=i/27.
		var length=1.44+1.53*sin(rank*2.97)
		var lift=2.7-5.04*rank
		var axis=forward*length+UP*lift
		var tint=Color("acc287").lerp(Color("bec186"),rank)
		if i>=24: tint=Color("c59454")
		fans.set_color(tint)
		for k in 8:
			for v in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.RIGHT]:
				var t=(k+v.y)/8.
				var twist=side.rotated(forward,.43*sin(4.*t+angle))
				var tangent=axis+UP*(3.74-7.48*t)
				fans.set_normal(twist.cross(tangent).normalized())
				fans.set_uv(Vector2(.003+v.x*.244,.995-.49*t))
				fans.add_vertex(crown+axis*t+UP*3.74*t*(1.-t)+twist*(v.x-.5)*1.3)
	trunk.generate_tangents()
	trunk.set_material(bark)
	fans.set_material(finish)
	trunk.index()
	fans.index()
	var mesh=trunk.commit()
	return fans.commit(mesh)

func avenue(parent,transforms,kind):
	if orchard.is_empty(): prepare_trees()
	var model=orchard["palm"] if kind==2 else orchard[CITRUS if kind==0 else OLIVE]
	var rows={}
	for xf in transforms:
		# Lift the low sitting crown above pedestrians and parked cars.
		var street_pose=xf if kind==2 else xf.scaled_local(Vector3(1.,1.62,1.))
		# Separately cull the trees on each side of the hospital.
		var area=Vector2i(signi(int(xf.origin.x)),int(xf.origin.z>16.))
		if not rows.has(area): rows[area]=[]
		rows[area].append(street_pose)
	for poses in rows.values(): place(parent,model,poses,0.)
