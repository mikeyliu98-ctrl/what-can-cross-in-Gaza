extends StaticBody3D

# Batch each block into three surfaces. Only wall faces need physics.
var wall=SurfaceTool.new()
var roads=SurfaceTool.new()
var props=SurfaceTool.new()
var collision=PackedVector3Array()
var rng=RandomNumberGenerator.new()
const UP=Vector3.UP
const palette=["aa997c","857c6c","d5c3a9","a19e8e","9d887c","b08d74","8c8d7e"]
const CONCRETE=Color("726b5e")
const METAL=Color("3b403b")
var trees=[]
var signs=0

func vertex(st,p,u,v):
	st.set_uv(Vector2(u,v))
	st.add_vertex(p)

func quad(st,a,b,c,d,tint,w=1.0,h=1.0,normal=Vector3.UP):
	st.set_color(tint)
	st.set_normal(normal)
	vertex(st,a,0,0)
	vertex(st,b,w,0)
	vertex(st,c,w,h)
	vertex(st,a,0,0)
	vertex(st,c,w,h)
	vertex(st,d,0,h)

func slab(center,x,y,z,tint):
	var n=z.normalized()
	var r=x.normalized()
	var top=center+y
	var base=center-y
	quad(props,top-x-z,top+x-z,top+x+z,top-x+z,tint)
	quad(props,base-x+z,base+x+z,top+x+z,top-x+z,tint,.8,.8,n)
	quad(props,base+x-z,base-x-z,top-x-z,top+x-z,tint,.8,.8,-n)
	quad(props,base+x+z,base+x-z,top+x-z,top+x+z,tint,.8,.8,r)
	quad(props,base-x-z,base-x+z,top-x+z,top-x-z,tint,.8,.8,-r)

func building(row):
	var ring=PackedVector2Array()
	for i in range(1,row.size(),2):
		ring.append(Vector2(row[i],row[i+1]))
	var centroid=Vector2.ZERO
	for pt in ring:
		centroid+=pt
	centroid/=ring.size()
	var floors=int(row[0])
	if floors==0:
		floors=1+rng.randi_range(0,4)
		if rng.randf()<.045: floors+=4
	var tone=Color(palette[rng.randi()%palette.size()])
	var height=UP*(floors*3.1)
	var points=PackedVector3Array()
	for pt in ring:
		var v=pt.move_toward(centroid,.22)
		points.append(Vector3(v.x,-.08,v.y))
	var center=Vector3(centroid.x,0,centroid.y)
	for i in ring.size():
		var a=points[i-1]
		var b=points[i]
		var dir=(b-a).normalized()
		var outward=dir.cross(UP)
		if outward.dot(a-center)<0: outward=-outward
		var length=a.distance_to(b)
		if length<.1: continue
		quad(wall,a,b,b+height,a+height,tone,maxi(1,roundi(length/3.3)),floors,outward)
		collision.append_array(PackedVector3Array([a,b,b+height,a,b+height,a+height]))
		if length<5: continue
		var mid=(a+b)*.5
		var lip=mid+height
		slab(lip,dir*(length*.5),UP*.12,outward*.19,CONCRETE)
		if floors>1 and length>7:
			var sunshade=mid+UP*3.13
			slab(sunshade,dir*(length*.5),UP*.088,outward*.26,Color("968978"))
		if length>6 and rng.randf()<.58:
			var shade=[Color("536359"),Color("825540"),Color("c5ad84")][rng.randi()%3]
			if signs<6 and length>=8 and rng.randf()<.34:
				signs+=1
				var board=mid+UP*3.59+outward*.18
				slab(board,dir*1.98,UP*.414,outward*.1,shade*.63)
				var label=Label3D.new()
				label.font=preload("res://fonts/NotoSansArabic-Regular.ttf")
				label.font_size=68
				label.pixel_size=.0073
				label.outline_size=0
				label.double_sided=false
				label.modulate=Color("f1e7c7")
				label.text=["مخبز الحارة","مكتبة","خضار وفواكه","حلويات","خياطة","بقالة"][rng.randi()%6]
				label.position=board+outward*.115
				label.rotation.y=atan2(outward.x,outward.z)
				label.visibility_range_end=75
				add_child(label)
			var edge=outward*1.35-UP*.34
			var start=mid+UP*2.88
			var span=dir*minf(4,length*.42)
			quad(props,start-span,start+span,start+span+edge,start-span+edge,shade)
			quad(props,start-span+edge,start+span+edge,start+span+edge-UP*.18,start-span+edge-UP*.18,shade*.76,1,1,outward)
		if floors>1 and rng.randf()<.61:
			for f in range(1,mini(5,floors)):
				var origin=mid+UP*(3.1*f+.05)
				var span=dir*minf(3.2,length*.4)
				slab(origin+outward*.52,span,UP*.115,outward*.65,CONCRETE)
				quad(props,origin-span+outward*1.14,origin+span+outward*1.14,origin+span+outward*1.14+UP*.83,origin-span+outward*1.14+UP*.83,tone*.68,1,1,outward)
				var railing=origin+outward*1.14
				slab(railing+UP*1.02,span,UP*.026,outward*.031,METAL)
				for s in [-1,0,1]:
					slab(railing+span*s+UP*.89,dir*.023,UP*.151,outward*.028,METAL)
				if f<=2 and rng.randf()<.47:
					var planter=railing+span*.43+UP*.96
					slab(planter,dir*.58,UP*.109,outward*.19,Color("975435"))
					for j in 17:
						var p=planter+dir*rng.randf_range(-.56,.56)+outward*.22
						var tip=p-UP*rng.randf_range(.04,.69)+dir*rng.randf_range(-.15,.15)
						quad(props,p+UP*.26,p+UP*.22+dir*.125,tip+dir*.05,tip,Color("4a5b32")*rng.randf_range(.7,1.3),1,1,outward)
						if j%4==0:
							slab(p+UP*.225,dir*.05,UP*.049,outward*.045,Color("b74a61"))
				if rng.randf()<.27:
					var v=origin+outward*1.18
					quad(props,v-dir+UP*.86,v+dir*.6+UP*.86,v+dir*.6-UP*.38,v-dir-UP*.38,Color("50695c"),1,1,outward)
		if rng.randf()<.28:
			var drain=a+dir*.43+height*.5+outward*.12
			slab(drain,dir*.048,height*.5,outward*.052,Color("64675e"))
		if rng.randf()<.24:
			slab(mid+outward*.18+UP*3.76,dir*.44,UP*.31,outward*.27,Color("998e74"))
	var triangles=Geometry2D.triangulate_polygon(ring)
	props.set_color(CONCRETE)
	props.set_normal(UP)
	for j in triangles:
		vertex(props,points[j]+height,0,0)
	if rng.randf()<.58:
		slab(Vector3(centroid.x,.62,centroid.y)+height,Vector3.RIGHT*.66,UP*.66,Vector3.BACK*.69,METAL)

func street(row):
	var width=row[0]
	var y=.008+width*.001
	var a=Vector3(row[1],y,row[2])
	var b=Vector3(row[3],y,row[4])
	var dir=(b-a).normalized()
	var side=dir.cross(UP)
	var crossway=side*(width*.5)
	var along=dir*minf(width*.44,1.9)
	quad(roads,a-crossway-along,a+crossway-along,b+crossway+along,b-crossway+along,Color.WHITE,width/5,a.distance_to(b)/5)
	var length=a.distance_to(b)
	if width>=8:
		for i in range(1,int(length)-1,6):
			var c=a+dir*i+UP*.023
			quad(props,c-side*.07,c+side*.07,c+side*.07+dir*2,c-side*.07+dir*2,Color("bcaa83"))
	# Reserve the first section of the right verge for parked vehicles.
	if length<7: return
	var edge=(a+b)*.5+crossway*(1 if rng.randi()%2 else -1)
	if width>=6 and length>12:
		for s in [-1,1]:
			var shoulder=side*(width*.5+1)*s
			var start=a+shoulder+dir*1.1
			var end=b+shoulder-dir*1.1
			quad(props,start-side,start+side,end+side,end-side,Color("897d69"))
			slab((a+b)*.5+(crossway+side*.12)*s,dir*(length*.5-1.1),UP*.096,side*.12,Color("948771"))
			if length>18 and rng.randf()<.75:
				var p=start+dir*rng.randf_range(8.7 if s>0 else 3.0,length-5)
				var tree=MeshInstance3D.new()
				tree.mesh=trees[1 if rng.randf()<.44 else 0]
				tree.position=p
				tree.rotation.y=rng.randf()*TAU
				tree.scale=Vector3.ONE*rng.randf_range(.72,1.34)
				tree.visibility_range_end=156
				add_child(tree)
				var trunk=CollisionShape3D.new()
				trunk.shape=CylinderShape3D.new()
				trunk.shape.radius=.22
				trunk.shape.height=3.0
				trunk.position=p+UP*1.5
				add_child(trunk)
		if rng.randf()<.46:
			var parked=a+dir*5.25+side*(width*.5+1)
			car(parked,dir,side)
	if width>=6 and rng.randf()<.68:
		slab(edge+UP*3.3,dir*.068,UP*3.3,side*.07,METAL)
		slab(edge+UP*6,dir*.1,UP*.065,side*.78,METAL)
		for j in 2:
			var start=a+crossway+UP*(5.6+j*.4)
			for k in 6:
				var end=a+crossway+dir*length*(k+1)/6+UP*(5.6+j*.4-sin(PI*(k+1)/6)*.67)
				quad(props,start,end,end+UP*.033,start+UP*.033,Color("272927"))
				start=end
	if rng.randf()<.71:
		# Low broken masonry and verge vegetation.
		for k in 9:
			var rock=edge+dir*rng.randf_range(-2.2,2.2)+side*rng.randf_range(-.72,.72)
			var radius=rng.randf_range(.04,.31)
			slab(rock,dir*radius,UP*radius*.65,side*radius*.66,CONCRETE*rng.randf_range(.56,1.1))
		for k in 28:
			var v=edge+dir*rng.randf_range(-2.7,2.7)+side*rng.randf_range(-.82,.82)
			var tip=v+UP*rng.randf_range(.19,.86)+side*rng.randf_range(-.33,.33)
			quad(props,v-dir*.066,v+dir*.066,tip+dir*.01,tip,Color("656338"))

func build(key,data,materials,tree_meshes):
	trees=tree_meshes
	rng.seed=hash(key)
	for st in [wall,roads,props]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in data[1]:
		building(row)
	for row in data[0]:
		street(row)
	var mesh=ArrayMesh.new()
	var idx=0
	for st in [wall,roads,props]:
		if not st.commit_to_arrays()[Mesh.ARRAY_VERTEX] == null:
			st.set_material(materials[idx])
			st.commit(mesh)
		st.clear()
		idx+=1
	var view=MeshInstance3D.new()
	view.mesh=mesh
	add_child(view)
	if collision.size():
		var shape=ConcavePolygonShape3D.new()
		shape.backface_collision=true
		shape.set_faces(collision)
		collision.clear()
		var c=CollisionShape3D.new()
		c.shape=shape
		add_child(c)


func car(p,d,s):
	var paint=[Color("aa9d82"),Color("535d5f"),Color("734539")][rng.randi()%3]
	slab(p+UP*.59,d*2.03,UP*.27,s*.84,paint)
	slab(p+UP*1.09,d*1.21,UP*.28,s*.76,Color("303637"))
	slab(p+UP*1.39,d*1.13,UP*.047,s*.8,paint)
	for i in [-1,1]:
		slab(p+d*2.01*i+UP*.39,d*.11,UP*.088,s*.87,METAL)
		slab(p+s*.76*i+UP*1.11,d*.061,UP*.30,s*.034,paint)
		for j in [-1,1]:
			var hub=p+d*i*1.28+s*j*.78+UP*.32
			for k in 10:
				var a=d*cos(k*TAU/10)+UP*sin(k*TAU/10)
				var b=d*cos((k+1)*TAU/10)+UP*sin((k+1)*TAU/10)
				var center=hub+s*j*.155
				quad(props,hub+a*.344,hub+b*.344,center+b*.344,center+a*.344,Color("252627"),1,1,a)
				quad(props,center+a*.344,center+b*.344,center+b*.18,center+a*.18,Color("252627"),1,1,s*j)
				quad(props,center+a*.18,center+b*.18,center+b*.038,center+a*.038,Color("706f68"),1,1,s*j)
			slab(p+d*i*2.04+s*j*.57+UP*.66,d*.027,UP*.087,s*.18,Color("7d392b") if i>0 else Color("c6b284"))
	var col=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=Vector3(1.75,1.4,4.14)
	col.position=p+UP*.7
	col.rotation.y=atan2(d.x,d.z)
	add_child(col)
