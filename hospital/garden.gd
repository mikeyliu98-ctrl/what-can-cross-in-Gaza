extends "res://hospital/palette.gd"

# A fictional garden beyond the hospital's rear doors. Keep the middle path
# and the two transverse walks open for visitors and wheelchair users.
const Plants=preload("res://hospital/botany.gd")
const FOUNTAIN=Vector3(0,0,-35)
const LEAF=Color("537440")
const TEAL=Color("17626d")
const SAFFRON=Color("d9a64e")
const BARK=Color("6b5b40")
const SOIL=Color("493426")
var rng=RandomNumberGenerator.new()
var plants
var pool_surface
var contact=SurfaceTool.new()

func build():
	rng.seed=907
	contact.begin(Mesh.PRIMITIVE_TRIANGLES)
	plants=Plants.new()
	begin()
	paving()
	below_water()
	boundaries()
	cluster()
	begin()
	water_feature()
	arbour(Vector3(-10,0,-34.5))
	for side in [-1,1]:
		var stair=Vector3(3.2*side,0,-25.5)
		jar(stair,.85)
		roses(stair+Y*.68,.48,10)
		bed(Vector3(11.5*side,0,-25.9),14,1.56)
		for j in 6:
			var spot=Vector3((5.7+j*2.35)*side,.42,-25.9)
			roses(spot,.57,9)
			if j%2==1: tree(spot,.89,Plants.CITRUS)
		bench(Vector3(3.48*side,0,-41.4))
		lantern(Vector3(side*5.2,0,-41.5))
	sanctuary()
	plants.flush(self)
	cluster()
	begin()
	bed(Vector3(11.94,0,-34.35),12.8,5.9,Plants.HERBS)
	for x in [7.4,11.95,16.3]:
		for z in [-32.65,-36.]:
			tree(Vector3(x,.42,z),rng.randf_range(.86,1.18),Plants.CITRUS)
	bed(Vector3(-17.3,0,-34.35),3.7,6.1)
	tree(Vector3(-17,.42,-34.3),1.22,Plants.OLIVE)
	plants.flush(self)
	cluster()
	# The outlying orchards are two independent batches for frustum culling.
	for side in [-1,1]:
		begin()
		bed(Vector3(side*19,0,-43.1),25.2,3.8)
		for x in [8.6,14.,19.,24.6,29.3]:
			tree(Vector3(x*side,.42,-43.2),rng.randf_range(.84,1.34),Plants.OLIVE)
		bed(Vector3(30.2*side,0,-33.5),12.4,6.6)
		for x in [25.9,30.1,34.4]:
			tree(Vector3(side*x,.42,rng.randf_range(-32.8,-34.9)),1.28,Plants.OLIVE)
		for x in [26,30,34]:
			bench(Vector3(side*x,0,-37.32),-1)
		for z in [-30.,-40.2]:
			lantern(Vector3(side*23.35,0,z))
		plants.flush(self)
		cluster()
	plants=null
	begin()
	scattered_leaves()
	tea_break(Vector3(-11.1,0,-35.52))
	cluster()
	sparrows()
	var shade=MeshInstance3D.new()
	shade.layers=2
	shade.mesh=contact.commit()
	contact.clear()
	shade.material_override=ShaderMaterial.new()
	shade.material_override.shader=preload("res://contact.gdshader")
	shade.material_override.set_shader_parameter("radial",true)
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)

func below_water():
	mesh_tool.index()
	bake().layers=2
	begin()

func cluster():
	mesh_tool.index()
	bake()

func shadow(p,w,d):
	for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
		contact.set_uv(uv)
		contact.add_vertex(p+X*w*(uv.x-.5)+Z*d*(uv.y-.5)+Y*.022)

func blocker(p,w,h,d):
	var c=CollisionShape3D.new()
	c.position=p+Y*h*.5
	c.shape=BoxShape3D.new()
	c.shape.size=Vector3(w,h,d)
	add_child(c)

func stop_round(p,r,h):
	var c=CollisionShape3D.new()
	c.position=p+Y*h*.5
	c.shape=CylinderShape3D.new()
	c.shape.radius=r
	c.shape.height=h
	add_child(c)

func paving():
	# A narrow double border joins the carved circle and follows the axis
	# of the entrance. Small chips of yellow limestone interrupt the green.
	box(Vector3(0,-.038,-35),80,.1,22,Color("d5bd98"),TILE)
	for side in [-1,1]:
		for x in [1.73,1.95]:
			box(Vector3(x*side,.015,-27.3),.084,.005,6.6,TEAL,INLAY)
		for z in [-29.78,-40.22]:
			box(Vector3(0,.015,z),78,.005,.12,TEAL,INLAY)
	for item in [[4.92,TEAL],[4.83,TRIM],[4.77,TEAL],[4.42,SAFFRON],[4.33,TEAL],[4.26,STONE]]:
		var y=.02+(5.-item[0])*.009
		drum(FOUNTAIN+Y*y,item[0],.003,item[1],INLAY if item[1]==TEAL else TILE,64)
	for j in 64:
		var dir=Z.rotated(Y,j*TAU/64)
		var d=dir.cross(Y)
		var p=FOUNTAIN+dir*4.602+Y*.032
		face(p-d*.133,p+dir*.127,p+d*.133,p-dir*.127,TRIM if j%2==0 else SAFFRON,MARBLE)

func boundaries():
	for s in [-1,1]:
		var p=Vector3(s*39.2,0,-35)
		box(p+Y*1.13,.36,2.26,22,STONE,BLOCK)
		box(p+Y*2.33,.52,.14,22,TRIM)
		blocker(p,.44,2.3,22)
		for z in [-27,-33,-39,-45]: box(Vector3(s*39.2,1.315,z),.64,2.63,.64,STONE,BLOCK)
	var rear=Vector3(0,0,-45.77)
	box(rear+Y*1.13,79.,2.26,.4,STONE,BLOCK)
	box(rear+Y*2.33,79.,.14,.55,TRIM)
	blocker(rear,79,2.4,.46)
	for j in range(-6,7):
		var pier=rear+X*j*5.94
		box(pier+Y*1.35,.67,2.7,.67,STONE,BLOCK)
		box(pier+Y*2.71,.85,.16,.85,TRIM)
	# Rooftops and palms outside the wall close the silhouette.
	low=true
	# Continue the neighbouring apartments around the far corners.
	for s in [-1,1]:
		for i in 2:
			var west=Vector3(s*(43.8+1.23*i),0,-37.32-7.99*i)
			var floors=3+i if s<0 else 2+i
			var h=floors*3.1
			box(west+X*s*4.5+Y*h*.5,9.,h,7.99,STONE,BLOCK)
			box(west+X*s*4.5+Y*h,9.42,.25,8.17,TRIM)
			drum(west+Y*h+X*1.56*s,.78,1.53,IRON)
			for k in range(1,floors):
				var story=west+Y*k*3.1
				box(story,.24,.14,8.,TRIM)
				for j in [-1,0,1]:
					window(story+Z*j*2.52+Y*1.65,1.37,1.64,Z*s,false)
	for i in range(-4,5):
		var p=Vector3(i*12,0,-49.1-rng.randf_range(0,8))
		var stories=[3,2,4,2,3,2,1,3,2][i+4]
		var h=stories*3.1
		var hue=[Color("d9b590"),Color("eacda9"),Color("bf9d7f"),Color("e6caaa")][posmod(i,4)]
		box(p+Y*h*.5-Z*5,11.74,h,10,hue,BLOCK if i%2 else 0)
		box(p+Y*h-Z*5,12,.28,10.36,TRIM)
		box(p+Y*(h+.54)-Z*5,11.67,.88,10,hue,BLOCK)
		if i%2:
			box(p+Y*(h+1.42)-X*3-Z*3,3.8,2.8,4,hue*.88)
			box(p+Y*(h+2.88)-X*3-Z*3,4,.21,4.2,STONE)
		drum(p+Y*(h+.93)+X*3-Z*1.29,.82,1.66,IRON)
		drum(p+Y*(h+2.57)+X*3-Z*1.29,.86,.21,IRON,0,16,.47)
		beam(p+Y*h-Z*2,p+Y*(h+4.4)-Z*2,.056,IRON,BRASS)
		for j in 4:
			beam(p+Y*(h+3.7+.17*j)-Z*2-X*.52,p+Y*(h+3.7+.17*j)-Z*2+X*.52,.034,IRON,BRASS)
		for story in range(1,stories):
			var row=p+Y*(1.46+story*3.1)
			for k in 4:
				var win=row+X*(k-1.5)*2.65
				window(win,1.23,1.64,X,i%3==0)
				box(win+Z*.13,.056,1.67,.07,IRON,BRASS)
				box(win+Z*.13+Y*.23,1.23,.057,.07,IRON,BRASS)
				for s in [-1,1]:
					box(win+X*s*.96+Z*.145,.53,1.77,.093,Color("476457") if i%2 else WOOD,TIMBER)
			if posmod(i+story,3)==0:
				box(row-Y*1.29+Z*.89,9.3,.24,1.83,TRIM)
				box(row-Y*.81+Z*1.73,9.13,.74,.15,hue,BLOCK)
				box(row-Y*.4+Z*1.73,9.29,.12,.23,TRIM)
	low=false
	var grove=preload("res://grove.gd").new()
	var date_palms=MultiMeshInstance3D.new()
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=grove.build(true,1)
	batch.instance_count=13
	for i in 13:
		var rot=Basis(Y,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(.72,1.34))
		batch.set_instance_transform(i,Transform3D(rot,Vector3((i-6)*6.31+rng.randf_range(-1.6,1.6),0,-47.25)))
	date_palms.multimesh=batch
	add_child(date_palms)

func sanctuary():
	# An open-sided limestone loggia at the end of the walk.
	var p=Vector3(0,0,-44.3)
	box(p+Y*2-Z,9.5,4,.47,STONE,BLOCK)
	blocker(p-Z,9.5,4,.52)
	for x in [-4.5,-1.5,1.5,4.5]:
		column(p+X*x+Z*1.2,2.55,.18)
		stop_round(p+X*x+Z*1.2,.26,2.55)
	for x in [-3,0,3]:
		var q=p+X*x
		arch(q+Y*2.55+Z*1.43,1.3,1.14,.21,.45,TRIM,X,null,true,0,.17,STONE)
		box(q-Z*.72+Y*1.4,2.61,2.8,.12,TEAL,INLAY)
		lamp(q+Y*3.94,.72)
	box(p+Y*4,9.78,.26,3.27,TRIM)
	box(p+Y*4.21,9.39,.18,2.98,STONE,BLOCK)
	for i in 21:
		var q=p+Y*4.44+X*(i-10)*.45+Z*1.41
		box(q,.28,.32,.2,TRIM)
		drum(q+Y*.16,.16,.19,TRIM,0,6,.035)
	bench(p-Z*.22)
	for s in [-1,1]:
		jar(p+X*3*s,.82)
		roses(p+X*3*s+Y*.65,.6,11)
		var base=p+X*s*4.71+Y*4.37
		for j in 5: roses(base-X*s*j*.67+Z*1.34,.57,8)

func bed(p,w,d,kind=Plants.CITRUS):
	box(p+Y*.19,w,.38,d,STONE,BLOCK)
	box(p+Y*.385,w+.07,.11,d+.07,TRIM,MARBLE)
	box(p+Y*.435,w-.36,.019,d-.36,SOIL)
	blocker(p,w,.5,d)
	plants.flowerbed(p+Y*.43,w-.52,d-.52,kind)

func jar(p,s):
	shadow(p,1.81*s,1.81*s)
	drum(p,.22*s,.1*s,Color("a65332"))
	drum(p+Y*.09*s,.21*s,.56*s,Color("a9603e"),0,18,.4*s)
	drum(p+Y*.59*s,.394*s,.082*s,TEAL,INLAY,18,.41*s)
	drum(p+Y*.69*s,.435*s,.13*s,Color("a65332"),0,18)
	drum(p+Y*.82*s,.361*s,.01*s,SOIL)
	stop_round(p,.36*s,.8*s)

func roses(p,r,count):
	plants.branch(p,r,Plants.VINE,Color("749043"),count)
	for j in 4:
		var pos=p+(Z.rotated(Y,j*2.4)+Y*.54)*r*.77
		plants.branch(pos,.16,Plants.VINE,Color("e26275") if j%3!=0 else Color("f5abb0"),3)

func trunk(a,b,r,tip,sides):
	# Horizontal rings keep both halves of a knotted trunk joined, even
	# where the trunk leans away from its roots. Smaller twigs overlap.
	var main=sides==9
	var axis=Y if main else (b-a).normalized()
	var side=axis.cross(X).normalized()
	if not main: a-=axis*.042
	for i in sides:
		var u=side.rotated(axis,i*TAU/sides)
		var v=side.rotated(axis,(i+1)*TAU/sides)
		if main:
			u*=1.+.096*cos(TAU*i*4./sides)
			v*=1.+.096*cos(TAU*(i+1)*4./sides)
		face(a+u*r,b+u*tip,b+v*tip,a+v*r,BARK*rng.randf_range(.74,1.),TIMBER)

func tree(p,s,kind):
	var olive=kind==Plants.OLIVE
	var axis=X.rotated(Y,rng.randf()*TAU)
	var mid=p+(Y*.74-axis*.11)*s
	var crotch=p+(Y*1.55+axis*.19)*s
	var radius=.28 if olive else .165
	trunk(p,mid,(radius+.09)*s,radius*s,9)
	trunk(mid,crotch,radius*s,radius*s*.72,9)
	for i in 7:
		var dir=axis.rotated(Y,i*2.4)
		var root=crotch-Y*rng.randf_range(.04,.44)*s
		var reach=rng.randf_range(1.05,1.91) if olive else rng.randf_range(.72,1.28)
		var height=rng.randf_range(.45,1.26) if olive else rng.randf_range(.46,1.48)
		if i==6:
			reach=.27
			height=1.69
		var limb=root+(dir*reach*.52+Y*height*.3)*s
		trunk(root,limb,radius*.58*s,.062*s,6)
		for k in [-1,1]:
			var end=limb+(dir.rotated(Y,k*.58)*reach*.56+Y*height*.71)*s
			trunk(limb,end,.055*s,.022*s,5)
			var hue=Color("97a478").lerp(Color("697d53"),rng.randf()) if olive else LEAF.lerp(Color("84a64e"),rng.randf())
			plants.branch(end,(1.24 if olive else .87)*s,kind,hue,14)
			if not olive and i%2==0:
				var fruit=end-Y*(.257+.11*cos(i*3.1+k))
				beam(end,fruit,.013,BARK)
				drum(fruit-Y*.071,.036,.046,Color("fc970b"),0,8,.078,false)
				drum(fruit-Y*.025,.078,.068,Color("fb9c12"),0,8,.069,false)
				drum(fruit+Y*.043,.069,.032,Color("ec8f07"),0,8,.032)

func bench(p,direction=1):
	shadow(p,4.,1.62)
	var n=Z*direction
	for j in 5:
		box(p+Y*.426+n*(j-2)*.116,2.31,.068,.106,WOOD,TIMBER)
	for j in 3:
		box(p+Y*(.63+j*.137)-n*(.287+j*.018),2.31,.113,.054,WOOD,TIMBER)
	for i in [-1,1]:
		var q=p+X*i*.916
		box(q+Y*.36,.09,.088,.6,IRON,BRASS)
		for k in [-1,1]:
			beam(q+n*.18*k+Y*.38,q+n*.258*k,.069,IRON,BRASS)
			box(q+n*.255*k+Y*.035,.14,.049,.12,IRON,BRASS)
		beam(q+Y*.33-n*.304,q+Y*.976-n*.393,.07,IRON,BRASS)
		beam(q+Y*.43+n*.23,q+Y*.67+n*.18,.047,IRON,BRASS)
		box(q+Y*.68-n*.077,.085,.044,.59,IRON,BRASS)
	blocker(p-n*.045,2.35,.9,.71)

func arbour(p):
	for side in [-1,1]:
		var row=p+Z*side*3.
		for i in [-1,0,1]:
			var post=row+X*i*4.13
			shadow(post,1.73,1.73)
			box(post+Y*1.57,.221,3.14,.223,WOOD,TIMBER)
			box(post+Y*.31,.47,.62,.47,STONE,BLOCK)
			box(post+Y*.606,.52,.12,.52,TRIM)
			blocker(post,.46,3.15,.46)
			for j in [-1,1]:
				beam(post+Y*2.3,post+Y*3.06+X*j*.86,.137,WOOD,TIMBER)
			beam(post+Y*2.3,post+Y*3.12-Z*side*.85,.154,WOOD,TIMBER)
			var vine=post+X*.18+Y*.64
			for j in 9:
				var top=vine+Y*.312+X*.116*sin(j*.91)
				beam(vine,top,.048,BARK,TIMBER)
				if j>=4: plants.branch(top,.45,Plants.VINE,Color("667639"),7)
				vine=top
		box(row+Y*3.05,9.92,.22,.208,WOOD,TIMBER)
	for j in 20:
		var slat=p+Y*3.22+X*(j-9.5)*.49
		box(slat,.107,.18,7.27,WOOD,TIMBER)
		for s in [-1,1]:
			var q=slat+Z*s*3.34
			roses(q,.57,9)
			for k in rng.randi_range(1,4):
				plants.branch(q-Z*s*(k+.41)*.81,.68,Plants.VINE,LEAF,9)
			if j%3==1:
				for k in rng.randi_range(2,7):
					plants.branch(q+Z*s*.25-Y*k*.17,.25,Plants.VINE,Color("8da452"),5)
	for k in range(-6,7):
		box(p+Y*3.33+Z*k*.5,9.86,.05,.077,WOOD,TIMBER)
	for j in [-1,0,1]:
		bench(p+X*j*2.8-Z*2)
		lamp(p+X*j*2.94+Y*3.13,.38)

func lantern(p):
	shadow(p,1.55,1.55)
	stop_round(p,.215,3.23)
	drum(p,.23,.47,IRON,BRASS,8,.15)
	drum(p+Y*.47,.071,2.34,IRON,BRASS,8,.052)
	drum(p+Y*2.76,.08,.23,IRON,BRASS,6,.237)
	drum(p+Y*2.99,.209,.48,Color("ffd290"),LIGHT,6,.29)
	drum(p+Y*3.47,.36,.33,IRON,BRASS,6,.043)
	for j in 6:
		var dir=Z.rotated(Y,j*TAU/6.)
		beam(p+Y*2.97+dir*.22,p+Y*3.49+dir*.3,.036,IRON,BRASS)

func water_feature():
	shadow(FOUNTAIN+Y*.018,7.,7.)
	stop_round(FOUNTAIN,2.3,.59)
	drum(FOUNTAIN,2.3,.14,TRIM,MARBLE,56)
	drum(FOUNTAIN+Y*.14,2.19,.39,TEAL,INLAY,56)
	# Cut coping stones around the basin, with a bevel catching the sun.
	for i in 48:
		var a=Z.rotated(Y,TAU*i/48)
		var b=Z.rotated(Y,TAU*(i+.989)/48)
		var tone=TRIM*rng.randf_range(.88,1.04)
		var p=FOUNTAIN+Y*.49
		for edge in [[2.08,.04,2.08,.171],[2.08,.171,2.107,.194],[2.107,.194,2.28,.194],[2.28,.194,2.31,.17],[2.31,.17,2.31,.047],[2.31,.047,2.18,.007]]:
			var base=p+Y*edge[1]
			var end=p+Y*edge[3]
			face(base+a*edge[0],end+a*edge[2],end+b*edge[2],base+b*edge[0],tone,MARBLE)
	for height in [.16,.46]:
		drum(FOUNTAIN+Y*height,2.221,.024,SAFFRON,BRASS,48,-1.,false)
	below_water()
	# Turned marble pedestal and a fluted bowl above eight bronze spouts.
	var profile=[[.54,.48],[.74,.47],[.81,.38],[.87,.37],[.92,.26],[1.08,.21],[1.13,.29],[1.29,.29],[1.38,.54],[1.46,.65],[1.53,.68],[1.57,.64],[1.59,.18],[1.72,.15],[1.8,.22],[1.94,.18],[2.03,.04]]
	for i in range(1,profile.size()):
		var h=profile[i-1][0]
		var gilt=i in [3,7,10,14,16]
		drum(FOUNTAIN+Y*h,profile[i-1][1],profile[i][0]-h,GOLD if gilt else TRIM,BRASS if gilt else MARBLE,24,profile[i][1],i==16)
	var water=SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	water.set_uv(Vector2.ZERO)
	water.set_normal(Y)
	for j in 48:
		for v in [Vector3.ZERO,Z.rotated(Y,TAU*(j+1)/48)*2.12,Z.rotated(Y,TAU*j/48)*2.12]:
			water.add_vertex(FOUNTAIN+v+Y*.611)
	water.set_uv(Vector2(1.,0.))
	for j in 8:
		var dir=Z.rotated(Y,j*TAU/8)
		var side=dir.cross(Y)
		beam(FOUNTAIN+Y*1.17+dir*.24,FOUNTAIN+Y*1.17+dir*.5,.076,GOLD,BRASS)
		var prev=FOUNTAIN+Y*1.17+dir*.48
		for i in range(1,15):
			var t=i/14.
			var pos=FOUNTAIN+Y*(1.17+.28*t-.84*t*t)+dir*(.48+t*1.12)
			var axis=(pos-prev).normalized()
			for k in 5:
				var u=side.rotated(axis,TAU*k/5)
				var v=side.rotated(axis,TAU*(k+1)/5)
				for vert in [[prev,u],[pos,u],[pos,v],[pos,v],[prev,v],[prev,u]]:
					water.set_normal(vert[1])
					water.add_vertex(vert[0]+vert[1]*.018)
			prev=pos
	var view=MeshInstance3D.new()
	view.mesh=water.commit()
	view.layers=4
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.material_override=ShaderMaterial.new()
	view.material_override.shader=preload("res://hospital/botany_water.gdshader")
	pool_surface=view.material_override
	add_child(view)

func tea_break(p):
	shadow(p,1.45,1.45)
	# A tin tray, a glass of mint tea for each sister, and the little
	# blackened kettle mentioned in the gardener's conversation.
	stop_round(p,.36,.66)
	for j in 3:
		var dir=Z.rotated(Y,TAU*j/3)
		beam(p+dir*.245,p+dir*.168+Y*.53,.047,WOOD,TIMBER)
	drum(p+Y*.52,.351,.052,WOOD,TIMBER,12)
	drum(p+Y*.572,.29,.02,GOLD,BRASS,24)
	drum(p+Y*.592,.29,.021,GOLD,BRASS,24,-1.,false)
	var kettle=p+Y*.592-Z*.09
	drum(kettle,.102,.107,IRON,BRASS,20,.136)
	drum(kettle+Y*.107,.136,.092,IRON,BRASS,20,.082)
	drum(kettle+Y*.193,.09,.024,GOLD,BRASS,20,.062)
	drum(kettle+Y*.217,.026,.031,IRON,BRASS,10)
	beam(kettle-X*.088+Y*.066,kettle-X*.167+Y*.088,.047,IRON,BRASS)
	beam(kettle-X*.167+Y*.088,kettle-X*.21+Y*.178,.037,IRON,BRASS)
	for i in 12:
		var a=PI*i/12.
		var b=PI*(i+1)/12.
		beam(kettle+X*cos(a)*.129+Y*(.15+.185*sin(a)),kettle+X*cos(b)*.129+Y*(.15+.185*sin(b)),.014,IRON,BRASS)
	for s in [-1,1]:
		var glass=p+Y*.592+X*s*.096+Z*.13
		drum(glass,.073,.013,TRIM,MARBLE)
		drum(glass+Y*.013,.033,.073,Color("9d4115"),0,12,.042)
		drum(glass+Y*.086,.042,.016,Color("f6dae2"),PANE,12,.044,false)
		drum(glass+Y*.102,.044,.004,TRIM,MARBLE,12,-1.,false)
		beam(glass+Y*.084,glass+Y*.11+Z*.05,.004,GOLD,BRASS)
		face(glass+Y*.084,glass+Y*.091+Z*.009,glass+Y*.117+X*.021,glass+Y*.094-Z*.01,LEAF)

func scattered_leaves():
	# A sweep beside the gardener and quieter pockets under the trees.
	for pocket in [[4.31,-31.12,.47,51],[4.71,-34.5,.92,25],[-7.,-34.4,1.43,52],[-11.3,-32.1,1.3,36],[6.,-38.4,.72,30],[-5.7,-30.8,.72,19],[-5.45,-41.,.93,34]]:
		for i in pocket[3]:
			var p=Vector3(pocket[0],.035+rng.randf_range(0,.01),pocket[1])
			p+=Z.rotated(Y,rng.randf()*TAU)*pocket[2]*rng.randf()
			var dir=Z.rotated(Y,rng.randf()*TAU)
			var side=dir.cross(Y)*rng.randf_range(.012,.036)
			var c=Color("726542").lerp(Color("bfa34a"),rng.randf())
			if p.x<0 and i%3==0: c=Color("d55273")
			var length=dir*rng.randf_range(.039,.075)
			face(p-length,p+side,p+length+Y*.009,p-side,c)

func sparrows():
	# Two house sparrows share a single little mesh. Keep their idle motion
	# off the CPU and cull the pair beyond the courtyard.
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in [[Vector3(0,.061,0),Vector3(.034,.035,.057),"967351"],[Vector3(0,.061,.018),Vector3(.033,.035,.049),"d8bd90"],[Vector3(0,.097,.04),Vector3(.027,.027,.029),"73482e"],[Vector3(0,.09,.055),Vector3(.022,.016,.02),"403025"]]:
		var body=SphereMesh.new()
		body.radius=1.
		body.height=2.
		body.radial_segments=10
		body.rings=5
		var data=body.get_mesh_arrays()
		for idx in data[Mesh.ARRAY_INDEX]:
			st.set_color(Color(part[2]).srgb_to_linear().lerp(Color(part[2]),.35))
			st.set_normal(data[Mesh.ARRAY_NORMAL][idx])
			st.add_vertex(part[0]+data[Mesh.ARRAY_VERTEX][idx]*part[1])
	for s in [-1,1]:
		# Folded wing, tail feather, bill, eye and foot.
		for tri in [[Vector3(.031,.088,.022),Vector3(.035,.047,.01),Vector3(.029,.073,-.074),"453326"],[Vector3(.034,.082,.011),Vector3(.036,.077,.016),Vector3(.033,.075,-.036),"e1c79d"],[Vector3(.022,.07,-.04),Vector3(.018,.083,-.112),Vector3(0,.068,-.042),"463729"],[Vector3(0,.091,.068),Vector3(.01,.1,.058),Vector3(0,.087,.089),"b88630"],[Vector3(.025,.101,.054),Vector3(.021,.107,.057),Vector3(.021,.099,.059),"181614"],[Vector3(.014,.04,0),Vector3(.011,0,.012),Vector3(.014,0,.018),"874d2c"]]:
			st.set_color(Color(tri[3]).srgb_to_linear().lerp(Color(tri[3]),.35))
			st.set_normal((Y+X*s).normalized())
			for i in 3: st.add_vertex(tri[i]*Vector3(s,1,1))
	var geo=st.commit()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://hospital/botany_bird.gdshader")
	for angle in [-.48,1.29]:
		var bird=MeshInstance3D.new()
		bird.mesh=geo
		bird.material_override=mat
		bird.position=FOUNTAIN+Y*.684+Z.rotated(Y,angle)*2.12
		bird.rotation.y=angle+PI
		bird.extra_cull_margin=.14
		bird.visibility_range_end=16.
		add_child(bird)
