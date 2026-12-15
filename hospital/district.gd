extends "res://hospital/palette.gd"

# A fictional Old City block in 2023. The hospital is north of the road.
# The pedestrian route from the row of shops to the entrance stays level.
const Kit=preload("res://kit.gd")
const Souq=preload("res://souq.gd")
const Nursery=preload("res://hospital/botany.gd")
const GREEN=Color("225952")
const TAN=Color("b89572")
const COPING=Color("e1cba5")
const GATE_Z=15.5
const SHOP_Z=34.0
const TONES=["dec6a3","c3b39e","e3d3b9","bcab92","d7b69a","dbc9aa","b9ada1","dbb78f"]
var street_life=Souq.new()
var plants=Nursery.new()
var canopies={}
var modules={}
var contact=SurfaceTool.new()

func build():
	ground()
	contact.begin(Mesh.PRIMITIVE_TRIANGLES)
	begin()
	boundaries()
	gates()
	finish_batch("HospitalBoundary")
	begin()
	forecourt()
	entry_garden()
	finish_batch("Forecourt")
	begin()
	street()
	finish_batch("Street")
	begin()
	shops()
	finish_batch("Shopfronts")
	begin()
	backdrop()
	finish_batch("Neighbourhood")
	instances()
	street_life.build(self)
	var shade=MeshInstance3D.new()
	shade.mesh=contact.commit()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://contact.gdshader")
	mat.set_shader_parameter("radial",true)
	shade.material_override=mat
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)

func finish_batch(label):
	mesh_tool.index()
	bake().name=label

func obstacle(base,size):
	var node=CollisionShape3D.new()
	var shape=BoxShape3D.new()
	shape.size=size
	node.position=base+Y*size.y*.5
	node.shape=shape
	add_child(node)

func grounding(p,w,d):
	# A soft contact patch also works at low shadow settings.
	var base=Vector3(p.x,.021,p.z)
	for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
		contact.set_uv(uv)
		contact.add_vertex(base+X*w*(uv.x-.5)+Z*d*(uv.y-.5))

func ground():
	begin()
	for rect in [Rect2(-40,0,80,40),Rect2(-40,-24,22,24),Rect2(18,-24,22,24)]:
		var p=Vector3(rect.position.x,.012,rect.position.y)
		var a=X*rect.size.x
		var b=Z*rect.size.y
		face(p,p+a,p+a+b,p+b,Color.WHITE)
	var paving=MeshInstance3D.new()
	paving.mesh=mesh_tool.commit()
	mesh_tool.clear()
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://hospital/block_paving.gdshader")
	mat.set_shader_parameter("road",preload("res://textures/worn_asphalt.jpg"))
	mat.set_shader_parameter("road_nr",preload("res://textures/asphalt_nr.jpg"))
	mat.set_shader_parameter("pavers",preload("res://textures/pavers_nh.jpg"))
	mat.set_shader_parameter("sand",preload("res://textures/sandy_gravel.jpg"))
	mat.set_shader_parameter("patina",preload("res://textures/worn_mossy_plasterwall.jpg"))
	paving.material_override=mat
	paving.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(paving)

func text_line(where,label,width,size,side=1,arabic=true,ink=Color("fdf4d7")):
	var sign=Label3D.new()
	sign.font=preload("res://fonts/NotoSansArabic-Regular.ttf") if arabic else preload("res://fonts/barlowcondensed-BarlowCondensed-Bold.ttf")
	sign.font_size=92
	sign.pixel_size=minf(size/92.,width/sign.font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,92).x)
	sign.text=label
	sign.outline_size=0
	sign.modulate=ink
	sign.position=where
	sign.rotation.y=PI if side<0 else 0.
	sign.double_sided=false
	sign.visibility_range_end=60.
	sign.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sign)

func boundaries():
	for s in [-1,1]:
		var centre=X*s*39.2-Z*4.25
		box(centre+Y*1.13,.36,2.26,39.5,STONE,BLOCK)
		box(centre+Y*2.33,.52,.14,39.5,TRIM)
		for j in 7:
			var p=Vector3(s*39.2,0,-18+j*6.)
			box(p+Y*1.315,.64,2.63,.64,STONE,BLOCK)
			box(p+Y*2.56,.75,.14,.75,COPING)
		obstacle(centre,Vector3(.58,2.42,39.5))
		# A low return wall down the shop end of the pavement.
		var back=Vector3(39.6*s,0,31)
		box(back+Y*.64,.54,1.28,7.8,STONE,BLOCK)
		box(back+Y*1.36,.74,.16,7.8,TRIM)
		obstacle(back,Vector3(.63,1.46,7.8))
		# A waist-high planted railing defines the limit of the playable
		# streetscape. The road remains visible through to the next block.
		var rail=Vector3(s*39.54,0,21.5)
		obstacle(rail,Vector3(.62,1.09,12.))
		for h in [.22,.83,.98]:
			box(rail+Y*h,.063,.056,12.,GREEN,BRASS)
		for j in 9:
			var post=rail+Z*1.5*(j-4)
			box(post+Y*.53,.085,1.06,.084,GREEN,BRASS)
			box(post+Y*1.064,.103,.057,.103,GOLD,BRASS)
			if j%2==1:
				box(post+Y*.32,.57,.60,1.28,TAN,BLOCK)
				box(post+Y*.62,.62,.086,1.34,COPING)
				plants.flowerbed(post+Y*.67,.51,1.2)

func gates():
	for s in [-1,1]:
		var pillar=Vector3(s*4.24,0,GATE_Z)
		box(pillar+Y*1.79,1.08,3.58,1.1,COPING,BLOCK)
		for mould in [[.17,1.31,.34],[.39,1.18,.10],[2.98,1.16,.11],[3.3,1.27,.20],[3.53,1.44,.14]]:
			box(pillar+Y*mould[0],mould[1],mould[2],mould[1],TRIM)
		drum(pillar+Y*3.6,.295,.12,IRON,BRASS,8)
		drum(pillar+Y*3.72,.17,.4,Color("ffdda3"),LIGHT,8,.215)
		for n in [-1,1]:
			box(pillar+Y*3.92+X*n*.185,.035,.43,.045,GREEN,BRASS)
		drum(pillar+Y*4.12,.29,.26,GREEN,BRASS,8,.035)
		# Open, folded iron gates frame the walk from the street.
		var entry=Vector3(s*3.84,0,GATE_Z-2.05)
		box(entry+Y*.48,.105,.76,3.28,GREEN,BRASS)
		for k in 17:
			var p=entry+Z*(k-8)*.20
			var h=2.58+.40*k/16.
			box(p+Y*(h+.80)*.5,.052,h-.80,.052,GREEN,BRASS)
			drum(p+Y*h,.042,.105,GOLD,BRASS,4,.008)
		for h in [.18,.87,1.13,2.35]:
			box(entry+Y*h,.11,.08,3.28,GREEN,BRASS)
		obstacle(entry,Vector3(.18,2.6,3.28))
		var base=Vector3(s*21.55,0,GATE_Z)
		obstacle(base,Vector3(36.,2.85,1.04))
		box(base+Y*.41,34.9,.82,.59,STONE,BLOCK)
		box(base+Y*.885,34.9,.13,.71,TRIM)
		for j in 6:
			var pier=Vector3(s*(10.+5.84*j),0,GATE_Z)
			box(pier+Y*1.31,.71,2.62,.76,COPING,BLOCK)
			box(pier+Y*2.57,.91,.16,.96,TRIM)
			var run=pier-X*s*2.92
			if j==0 and s<0: continue
			for h in [1.12,2.12,2.36]:
				box(run+Y*h,5.83,.069,.089,GREEN,BRASS)
			for k in range(-12,13):
				var mid=run+X*k*.2
				box(mid+Y*1.713,.036,1.55,.058,GREEN,BRASS)
				if k%3==0:
					face(mid+Y*2.41,mid+Y*2.5-X*.066,mid+Y*2.63,mid+Y*2.5+X*.066,GOLD,BRASS)
	# A fixed bilingual wayfinding panel on the outer gate.
	var board=Vector3(-7.12,1.72,GATE_Z)
	box(board,5.76,1.76,.59,STONE,BLOCK)
	box(board+Y*.91,5.76,.16,.76,TRIM)
	box(board+Z*.325,4.62,1.26,.084,GREEN,BRASS)
	for s in [-1,1]:
		box(board+Z*.375+Y*.575*s,4.51,.028,.022,GOLD,BRASS)
		box(board+Z*.375+X*2.24*s,.028,1.15,.022,GOLD,BRASS)
	text_line(board+Z*.39+Y*.19-X*.49,"المدخل الرئيسي",2.92,.49)
	text_line(board+Z*.39-Y*.265-X*.49,"MAIN ENTRANCE",2.92,.35,1,false)
	var arrow=board+X*1.52+Z*.388
	box(arrow,.66,.082,.026,TRIM)
	for s in [-1,1]:
		beam(arrow+X*.342,arrow+Y*.253*s+X*.079,.082,TRIM)

func tree(p,kind,scale_value):
	if not canopies.has(kind): canopies[kind]=[]
	var turn=fposmod(p.x*3.02+p.z*.66,TAU)
	canopies[kind].append(Transform3D(Basis(Y,turn).scaled(Vector3.ONE*scale_value),p))
	grounding(p,2.62,2.01)
	obstacle(p,Vector3(.53,2.24,.53))

func bench(p):
	for s in [-1,1]:
		var rest=p+X*1.05*s
		for j in [-1,1]:
			box(rest+Y*.265+Z*j*.23,.072,.46,.085,GREEN,BRASS)
		box(rest+Y*.44,.085,.12,.66,GREEN,BRASS)
		beam(rest-Z*.25+Y*.39,rest-Z*.40+Y*1.05,.068,GREEN,BRASS)
	for j in 4:
		box(p+Y*.51+Z*(j-1.5)*.136,2.56,.052,.125,WOOD,TIMBER)
	for j in 3:
		box(p+Y*(.705+.127*j)-Z*(.29+j*.03),2.56,.107,.04,WOOD,TIMBER)
	grounding(p,3.65,1.25)
	obstacle(p,Vector3(2.62,1.04,.72))

func forecourt():
	grounding(Vector3(7,0,8),3.8,8.5)
	for s in [-1,1]:
		for z in [6.24,9.854]:
			grounding(Vector3(7.+s*.85,0,z),.86,.75)
		var pot=Vector3(s*3.85,.012,4.96)
		planter(pot,1.,true)
		plants.branch(pot+Y, .52, Nursery.CITRUS,Color("789241"),21)
		grounding(pot,1.56,1.33)
		obstacle(pot,Vector3(.88,.81,.88))
	for x in [-8.,-13.2,14.4]:
		bench(Vector3(x,0,7))
	# Pergolas shelter the two side courts. Keep a straight two-way
	# passage from either side of the main building to the garden.
	for s in [-1,1]:
		for z in [-17.,-6.,6.]:
			var p=Vector3(31.*s,0,z)
			for j in [-1,1]:
				for k in [-1,1]:
					var post=p+X*j*3.2+Z*k*2.51
					box(post+Y*1.52,.184,3.04,.18,WOOD,TIMBER)
					box(post+Y*.28,.43,.56,.45,COPING,BLOCK)
					obstacle(post,Vector3(.42,3.1,.42))
				box(p+Z*2.51*j+Y*3.,7.53,.24,.16,WOOD,TIMBER)
			for j in 15:
				var beam_at=p+X*(j-7)*.51+Y*3.18
				box(beam_at,.17,.16,6.16,WOOD,TIMBER)
				if j%4==0:
					street_life.place(Souq.JASMINE,beam_at+Z*2.92,Z)
				for k in range(-2,3,2):
					if (j+k)%5:
						plants.branch(beam_at+Z*k,.65,Nursery.VINE,Color("798d45"),7)
			bench(p-Z*1.61)
			tree(p+X*5.2*s,1,1.13)
		for z in [-20.,-9.,2.,12.]:
			tree(Vector3(s*25.8,0,z),2,1.1+.2*s)
		for j in 4:
			var planter_at=Vector3(s*(13.9+j*7.14),0,13.2)
			box(planter_at+Y*.233,4.3,.46,1.73,STONE,BLOCK)
			box(planter_at+Y*.49,4.46,.10,1.88,COPING)
			box(planter_at+Y*.551,4.05,.021,1.52,Color("66513c"))
			obstacle(planter_at,Vector3(4.44,.58,1.83))
			tree(planter_at+Y*.42,(j+1)%3,.92+.09*j)
			plants.flowerbed(planter_at+Y*.56,3.8,1.22,Nursery.HERBS)
			for k in [-1,1]:
				street_life.place(Souq.CLAY_POT,planter_at+X*k*1.53+Y*.55,Z)
		tree(Vector3(s*18.62,0,6.22),0,1.19)
		# Bed of herbs below the eastern and western rows of windows.
		for i in 3:
			var plot=Vector3(18.91*s,0,-4.-7.1*i)
			box(plot+Y*.198,1.1,.37,4.91,COPING,BLOCK)
			box(plot+Y*.39,.95,.044,4.69,Color("62432c"))
			plants.flowerbed(plot+Y*.422,.76,4.51,Nursery.HERBS)
			obstacle(plot,Vector3(1.13,.53,4.93))
		plants.flush(self)
	# A tactile border and low bollards protect the pedestrian lane.
	for i in [-1,1]:
		for j in 3:
			var p=Vector3(i*2.65,0,6.2+2.6*j)
			drum(p,.09,.75,GREEN,BRASS,8,.082)
			drum(p+Y*.62,.094,.058,TRIM,0,8)
			drum(p+Y*.75,.1,.047,GOLD,BRASS,8,.08)
			grounding(p,.66,.55)
			obstacle(p,Vector3(.19,.8,.19))

func limb(base,end,radius,tip,count):
	var axis=(end-base).normalized()
	var normal=axis.cross(X).normalized()
	for i in count:
		var a=normal.rotated(axis,i*TAU/count)
		var b=normal.rotated(axis,(i+1)*TAU/count)
		face(base+a*radius,end+a*tip,end+b*tip,base+b*radius,Color("65503b")*(.87+.09*sin(i*3.4)),TIMBER)

func gate_tree():
	# Trained over the gateway, leaving the sightline to the ambulance
	# open beneath the crown. The leaf sprays share the garden's atlas.
	var p=Vector3(6.31,.016,17.13)
	var fork=p+Vector3(-.14,2.52,.07)
	var knee=p+Vector3(.09,.95,.034)
	limb(p,knee,.32,.217,11)
	limb(knee-Y*.04,fork,.226,.173,11)
	var turns=RandomNumberGenerator.new()
	turns.seed=1703
	for j in 14:
		var dir=X.rotated(Y,2.4*j)
		var lift=turns.randf_range(1.47,2.85)+maxf(-dir.x,0.)*.6
		var span=turns.randf_range(.85,2.32)
		if j==4:
			span=3.11
			lift=2.62
		var lower=fork-Y*turns.randf_range(.03,.38)
		var mid=lower+dir*span*.42+Y*lift*.68
		var end=lower+dir*span+Y*lift
		limb(lower,mid,.096,.054,7)
		limb(mid-Y*.045,end,.063,.029,6)
		for i in 4:
			var radial=dir.rotated(Y,i*1.67)
			var tip=end+radial*.55+Y*turns.randf_range(-.27,.64)
			limb(end,tip,.032,.009,5)
			var tint=Color("51702d").lerp(Color("acc455"),turns.randf())
			plants.branch(tip,.77,Nursery.CITRUS,tint,16)
		plants.branch(mid,.61,Nursery.CITRUS,Color("607d3e"),12)
	box(p+Y*.078,1.42,.156,1.34,COPING,BLOCK)
	box(p+Y*.158,1.26,.041,1.18,Color("58402d"))
	plants.flowerbed(p+Y*.18,1.,1.,Nursery.HERBS)
	plants.flush(self)
	grounding(p,2.95,2.18)
	obstacle(p,Vector3(.61,2.5,.61))

func entry_garden():
	# One small batch for the climbing jasmine and windblown leaves caught
	# against the two grates. Use its own seed to keep the orchard unchanged.
	var hedge=Nursery.new()
	var rng=RandomNumberGenerator.new()
	rng.seed=895
	for side in [-1,1]:
		var root=Vector3(4.95*side,0,15.92)
		var prev=root
		for i in 12:
			var t=(i+1)/12.
			var at=root+Vector3((.08*sin(t*12.)-.21*t)*side,2.95*t,.18*t)
			beam(prev,at,.026,WOOD,TIMBER)
			prev=at
			var stretch=.14+.25*t
			if i>7: stretch*=1.33
			hedge.branch(at,stretch,Nursery.VINE,Color("608239"),6)
			if i%2==0:
				hedge.blossom(at+Z*stretch*.8,.055,Color("fff1dc"))
		for j in 6:
			var at=root-X*side*(.21+.171*j)+Y*(3.28-.038*j)+Z*.19
			beam(prev,at,.021,WOOD,TIMBER)
			prev=at
			hedge.branch(at,.33,Nursery.VINE,Color("597536"),5)
			hedge.blossom(at+Z*.22,.062,Color("ffe1dc"))
		# Sprays spring up at mortar joints away from the walking lane.
		for i in 14:
			var p=Vector3(side*rng.randf_range(3.92,9.86),.022,15.99+rng.randf_range(.04,.12))
			hedge.branch(p,rng.randf_range(.1,.26),Nursery.SHOOTS,Color("839643"),5)
		for z in [6.2,8.8,11.4]:
			var foot=Vector3(2.65*side,.019,z)
			drum(foot,.135,.022,IRON,BRASS,16,.129)
			for i in 4:
				drum(foot+Y*.022+Z.rotated(Y,PI*.5*i+.4)*.111,.012,.014,IRON,BRASS,6)
		for pocket in [Vector3(4.2*side,.025,18.55),Vector3(4.32*side,.024,16.33),Vector3(3.9*side,.023,4.6)]:
			for i in 36:
				var p=pocket+X*rng.randfn(0.,.82)+Z*rng.randfn(0.,.33)
				var axis=Z.rotated(Y,rng.randf_range(0.,TAU))
				var r=rng.randf_range(.053,.133)
				hedge.spray(p,axis*r+Y*.004,axis.cross(Y)*r*.58,Nursery.DRY,Color("b9945b"),Y)
		# Iron strap hinges on the open leaves.
		for y in [.48,2.32]:
			var at=Vector3(3.674*side,y,14.97)
			drum(at-Y*.13,.041,.26,IRON,BRASS,10)
			box(at-Z*.23,.051,.103,.58,IRON,BRASS)
			for i in 3:
				var rivet=at-X*.026*side+Z*(-.14-i*.16)
				beam(rivet,rivet-X*side*.021,.027,GOLD,BRASS)
	hedge.flush(self)

func street():
	gate_tree()
	for s in [-1,1]:
		var curb=18.94 if s<0 else 27.06
		for edge in [-1,1]:
			# Short, chamfered kerbstones, including a flush opening at the crossing.
			for i in 40:
				var tint=Color("afa492").lerp(Color("dbcfb6"),.5+.32*sin(i*7.12+edge))
				var p=Vector3(edge*(3.66+.92*i),.048,curb)
				box(p,.909,.087,.201,tint)
				box(p+Y*.047,.897,.013,.169,tint)
				grounding(p,.96,.46)
			for k in 6:
				var p=Vector3(edge*(4.15+6*k),.038,curb-.35*s)
				box(p,1.08,.025,.32,IRON,BRASS)
				for m in 10:
					box(p+Y*.018+X*(m-4.5)*.101,.043,.012,.30,DARK)
	# Ficus over the parked cars and two timber posts for a gently sagging
	# group of wires. Keep the centre line free from poles and branches.
	for x in [-35.,-23.,-10.5,12.,24.,34.5]:
		tree(Vector3(x,0,17.33),0 if absf(x)<25 else 1,1.22 if x<0 else 1.11)
		var grate=Vector3(x,.048,17.33)
		for j in [-1,1]:
			box(grate+X*.56*j,.09,.074,1.18,IRON)
			box(grate+Z*.56*j,1.18,.074,.09,IRON)
		for k in [1,2,3,4,5]:
			for j in [-1,1]:
				box(grate+Z*.067*(k+2)*j,1.02,.04,.034,IRON,BRASS)
	parked(-16.5,20.18,1,Color("dda13a"),true)
	parked(22.7,20.2,1,Color("4c6e7c"))
	parked(-31.5,25.9,-1,Color("a5a9a2"))
	parked(13.,25.86,-1,Color("f0ede3"))
	var last=null
	for x in [-37.,-18.,8.,30.,48.]:
		var p=Vector3(x,0,28.27)
		drum(p,.112,6.34,Color("585149"),TIMBER,8,.084)
		beam(p+Y*6.-Z*.79,p+Y*6.+Z*.79,.09,IRON)
		obstacle(p,Vector3(.24,6.34,.24))
		for k in [-1,0,1]:
			var anchor=p+Y*6.18+Z*k*.55
			drum(anchor-Y*.16,.07,.17,GLASS,PANE,6)
			if last==null: continue
			var start=last+Y*6.18+Z*k*.55
			var prev=start
			for i in range(1,11):
				var t=i*.1
				var next=start.lerp(anchor,t)-Y*t*(1.-t)*(2.37+.24*k)
				face(prev,next,next+Y*.027,prev+Y*.027,DARK)
				face(prev,next,next+Z*.023,prev+Z*.023,DARK)
				prev=next
		last=p
		beam(p+Y*5.31,p+Y*5.76-Z*1.6,.064,IRON,BRASS)
		box(p+Y*5.75-Z*1.77,.35,.15,.78,IRON,BRASS)
		box(p+Y*5.69-Z*1.77,.32,.068,.62,Color("fff1ce"),LIGHT)

func parked(x,z,d,paint,taxi=false):
	# A compact saloon with a raked windscreen, wheel lips and a separate
	# roof. Draw the body as a loft through seven rounded sections.
	var p=Vector3(x,.017,z)
	var along=X*d
	var side=Z*d
	var sections=[[-2.15,.66,.68],[-2.0,.84,.80],[-1.28,.884,.82],[-.2,.884,.82],[1.04,.882,.805],[1.936,.83,.68],[2.125,.705,.566]]
	var last=[]
	for section in sections:
		var base=p+along*section[0]
		var w=section[1]
		var h=section[2]
		var profile=[Vector2(-w+.12,.257),Vector2(-w,.362),Vector2(-w+.018,h-.07),Vector2(-w+.12,h),Vector2(w-.12,h),Vector2(w-.018,h-.07),Vector2(w,.362),Vector2(w-.12,.257)]
		var pts=[]
		for point in profile: pts.append(base+side*point.x+Y*point.y)
		if last.size():
			for j in pts.size():
				face(last[j-1],last[j],pts[j],pts[j-1],paint if j!=0 else DARK,0 if j!=0 else TIMBER)
		else:
			for j in pts.size(): face(base+Y*.46,pts[j-1],pts[j],base+Y*.46,paint)
		last=pts
	for j in last.size():
		var centre=p+along*2.125+Y*.405
		face(centre,last[j],last[j-1],centre,paint)
	var glass=Color("354348")
	var rim=Color("bfc3be")
	var roof=p+Y*1.39-along*.17
	box(roof,1.76,.083,1.37,paint)
	if taxi:
		box(roof+Y*.12,.34,.18,.61,Color("fff6cf"))
		box(roof+Y*.11,.351,.078,.55,IRON)
	for s in [-1,1]:
		var top=roof+side*s*.665
		var sill=p+side*s*.751+Y*.799
		var left=sill-along*1.49
		var right=sill+along*1.23
		face(left,top-along*.87,top+along*.87,right,glass,PANE)
		var back=p-along*1.49+Y*.799
		var front=p+along*1.23+Y*.799
		if s==1:
			face(back-side*.751,roof-along*.87-side*.665,roof-along*.87+side*.665,back+side*.751,glass,PANE)
			face(front+side*.751,roof+along*.87+side*.665,roof+along*.87-side*.665,front-side*.751,glass,PANE)
		beam(left,top-along*.87,.083,paint)
		beam(right,top+along*.87,.076,paint)
		beam(sill-along*.22,top,.09,IRON)
		beam(left,right,.046,rim,BRASS)
		box(sill+along*.84+side*s*.186+Y*.104,.158,.121,.238,paint)
		box(p+side*s*.885+Y*.53,3.54,.04,.022,IRON)
		for door in [-.99,.024]:
			box(p+side*s*.87+Y*.694+along*door,.152,.036,.051,rim,BRASS)
		box(p+along*2.108+side*s*.498+Y*.531,.062,.157,.41,Color("eae2ca"),PANE)
		box(p-along*2.139+side*s*.514+Y*.58,.078,.151,.292,Color("991e1c"))
		for cx in [-1.36,1.36]:
			var hub=p+along*cx+side*s*.787+Y*.315
			for k in 12:
				var a=Y.rotated(side,k*TAU/12)
				var b=Y.rotated(side,(k+1)*TAU/12)
				var front_hub=hub+side*s*.135
				face(hub+a*.315-side*s*.084,hub+b*.315-side*s*.084,front_hub+b*.315,front_hub+a*.315,DARK)
				face(front_hub+a*.315,front_hub+b*.315,front_hub+b*.186,front_hub+a*.186,DARK)
				face(front_hub+a*.186,front_hub+b*.186,front_hub,front_hub,rim if k%2==0 else IRON,BRASS)
		box(p+along*s*2.093+Y*.332,.142,.135,1.48,IRON)
		box(p+along*s*2.17+Y*.444,.026,.13,.416,Color("e4decb"))
		box(p+along*s*2.182+Y*.44,.027,.039,.316,IRON)
	box(p+along*2.122+Y*.515,.052,.086,.74,IRON,BRASS)
	for i in 5:
		box(p+along*2.153+Y*.519+side*(i-2)*.12,.025,.094,.023,rim,BRASS)
	grounding(p,6.69,3.37)
	obstacle(p,Vector3(4.33,1.47,1.88))

func pieces(kind,p,heading,colour=Color.WHITE):
	if not modules.has(kind): modules[kind]=[]
	modules[kind].append([Transform3D(Basis(Y,heading),p),colour])

func instances():
	for kind in canopies:
		plants.avenue(self,canopies[kind],kind)
	Kit.load_meshes()
	for kind in modules:
		if Kit.meshes.has(kind): batch(Kit.meshes[kind],modules[kind])

func batch(mesh,rows):
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=mesh
	mm.instance_count=rows.size()
	for i in rows.size():
		mm.set_instance_transform(i,rows[i][0])
		mm.set_instance_color(i,rows[i][1])
	var draw=MultiMeshInstance3D.new()
	draw.multimesh=mm
	add_child(draw)

func shops():
	var names=["خياطة","بن ومحمصة","مخبز الحارة","ورد وياسمين","مكتبة","صيدلية","عصائر","أقمشة"]
	var signs=["774030","344547","814130","2e624b","2a5368","257870","b0642b","6d393a"]
	for i in 8:
		var centre=Vector3((i-3.5)*9.9,0,SHOP_Z)
		var store=Color(signs[i])
		var walls=Color(TONES[i])
		var floors=[3,5,4,3,4,2,4,3][i]
		var roof=centre+Y*3.1*floors
		# Reserve the depth of the kit's window recesses and shallow shop
		# interiors. Shoppers can step up to a counter under the canvas.
		box(centre+Y*1.55*floors+Z*6.32,9.89,3.10*floors,7.53,walls,BLOCK)
		box(roof+Z*4.85,9.9,.18,9.97,COPING)
		var aisle=(i+1)%3
		for j in 3:
			var opening=centre+X*(j-1)*3.3
			var ground_type="entrance" if j==aisle else ("shop_closed" if (i+j)%4==0 else "shop_open")
			pieces(ground_type,opening,PI,walls)
			if ground_type=="shop_open":
				for s in [-1,1]:
					obstacle(opening+X*s*1.547+Z*1.2,Vector3(.24,2.77,2.52))
				obstacle(opening+Z*2.15,Vector3(3.3,2.72,.47))
				box(opening+Z*1.21+Y*2.52,1.27,.048,.12,Color("ffdca0"),LIGHT)
				grounding(opening,4.27,1.55)
			else: obstacle(opening+Z*1.14,Vector3(3.3,2.8,2.34))
			for f in range(1,floors):
				var bay=opening+Y*3.1*f
				var kind=["win_shutter","win_framed","win_shutter_low","win_stone","balcony_rail","balcony_stone","win_grille"][(3*j+f*2+i)%7]
				pieces(kind,bay,PI,walls)
				if kind.begins_with("balcony"):
					street_life.place(Souq.JASMINE,bay-Z*1.08+Y*1.05,-Z)
					if (i+j)%3==0:
						var cloth=Color(["863e41","527384","c4946c"][(i+f)%3])
						street_life.place(Souq.CLOTH,bay-Z*1.19+Y*1.026-X*.662,-Z,cloth,Vector3(.8,.755,1.))
			pieces("parapet",opening+Y*floors*3.1,PI,walls)
		pieces("tanks_3" if i%2 else "tanks_1",roof+X*2.+Z*1.4,PI)
		pieces("dish" if i%2 else "solar_heater",roof-X*2.15+Z*1.68,PI)
		pieces("stair_hut",roof+Z*4.6,PI)
		var board=centre+Y*3.136-Z*.255
		box(board,5.3,.77,.23,store,BRASS)
		for s in [-1,1]:
			box(board+Y*.348*s-Z*.12,5.29,.032,.04,TRIM)
		text_line(board-Z*.129,names[i],4.66,.47,-1)
		# Curved, scalloped valance and worn stripes on alternating stores.
		for j in range(2):
			var bay=centre+X*(j*2-1)*2.28+Y*2.67-Z*.28
			var drop=bay-Y*.391-Z*1.47
			for n in 12:
				var a=X*(n-6)*.37
				var b=a+X*.37
				var cloth=store.lerp(TRIM,.17 if (i%2 and n%2==0) else .68 if n%2 else .0)
				face(bay+a,bay+b,drop+b,drop+a,cloth)
				var mid=drop+(a+b)*.5
				face(drop+a,mid,mid-Y*.206,drop+a-Y*.14,cloth)
				face(mid,drop+b,drop+b-Y*.14,mid-Y*.206,cloth)
			for s in [-1,1]:
				beam(drop+X*s*2.14,bay+X*s*2.14-Y*.82,.04,IRON,BRASS)
	# Pot buckets, a flower stand and a bookseller's tilted display, grouped
	# around the shade, away from the visitor's crossing and pavement.
	for row in 2:
		for i in 6:
			var p=Vector3(-6.19+i*.73,.013,32.28+row*.65)
			var lift=.43 if row else .0
			var size=.79+.3*absf(sin(i+5.1*row))
			if row: box(p+Y*.215,.728,.43,.63,WOOD,TIMBER)
			planter(p+Y*lift,size,true)
			grounding(p,1.56,1.16)
	obstacle(Vector3(-4.37,0,32.61),Vector3(4.44,1.12,1.42))
	var ink=["40566a","ece1b7","7c3a2f","54735b","915831","912d38"]
	for n in 2:
		var counter=Vector3(3.46+n*2.2,0,32.48)
		box(counter+Y*.45,2.12,.88,.68,WOOD,TIMBER)
		for level in 3:
			var shelf=counter+Y*(.64+.239*level)+Z*(level-1)*.201
			box(shelf,2.14,.073,.27,COPING)
			for i in 8:
				var book=shelf+X*(i-3.5)*.251
				var binding=Color(ink[(i+2*level+n)%6])
				box(book+Y*.15,.217,.254,.065,binding)
				box(book+Y*.21-Z*.035,.132,.02,.007,TRIM)
		grounding(counter,3.17,1.7)
	obstacle(Vector3(4.57,0,32.48),Vector3(4.37,1.4,.74))
	for i in 4:
		var stand=Vector3(22.7+i*.923,0,32.38)
		box(stand+Y*.32,.88,.6,.77,WOOD,TIMBER)
		box(stand+Y*.64,.91,.08,.8,TAN)
		street_life.place(Souq.FRUIT,stand+Y*.696,-Z,Color(["d17522","e3bc4b","abc54a","b34129"][i]),Vector3(1.41,1.,1.43))
	obstacle(Vector3(24.1,0,32.38),Vector3(3.68,.78,.85))
	# Keep the rear edge enclosed at the two end corners.
	obstacle(Vector3(0,0,37.),Vector3(80,4.,1.))

func backdrop():
	# Apartments behind the two boundary walls have shadowed sills and
	# shutters. Further away, flat roof volumes alone break up the skyline.
	for s in [-1,1]:
		for i in 8:
			var base=Vector3(s*(45.4+i%3*1.23),0,-29.+i*8.7)
			var floors=2+posmod((i*3+s)*7,5)
			var tone=Color(TONES[(i+2+s)%8])
			box(base+Y*1.55*floors+X*s*4.5,8.94,3.1*floors,8.69,tone,BLOCK)
			var top=base+Y*3.1*floors
			box(top+X*s*4.4,9.24,.18,8.77,COPING)
			box(top+X*s*1.41+Y*1.02,2.,2.,3.12,tone,BLOCK)
			for f in range(1,floors):
				var lip=base+Y*3.1*f
				box(lip,.37,.16,8.7,TRIM)
				for k in [-1,0,1]:
					var frame=lip-X*s*.03+Z*(2.73*k)+Y*1.62
					box(frame,.16,1.59,1.64,COPING)
					box(frame-X*s*.09,.04,1.46,1.48,GLASS,PANE)
					box(frame-X*s*.127,.04,1.46,.06,TRIM)
					if (i+k+f)%3==0:
						box(frame-X*s*.185+Y*.34,.066,.78,1.56,IRON)
	# Let the road continue beyond both ends of the interactive strip.
	for s in [-1,1]:
		box(Vector3(s*58,-.113,23),36,.22,14,Color("535551"))
		var end=Vector3(s*75,0,23)
		box(end+Y*7.,8.4,14.,19.,STONE,BLOCK)
		for j in 4:
			box(end+Y*(3.28+j*3.1)-X*s*4.5,1.04,.215,19.,TRIM)
