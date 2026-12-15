extends Node3D

# Temporary street fixtures. All geometry is local to the same road frames
# used to test parking and handover. Leave both long edges of each bay open.
const ARABIC=preload("res://fonts/NotoSansArabic-Regular.ttf")
const Souq=preload("res://souq.gd")
const CREAM="fff0ce"
const STEEL="344445"
const GOLD="ffbd4f"
const SEA="147e7a"
const RUST="c05a23"
const BLUE="315f80"
const TITLES=["مركز إيواء الأرز","مطبخ الزيتون","حدائق الشمال"]
var world
var sections=[]
var staff=[]
var arms=[]
var stock=[]
var cook
var rana
var hala
var entry
var at_desk=-1
var signed=false
var foley=true
var previous_lines=0
var scribble
var strokes
var campaign=false
var steam
var cube=BoxMesh.new()
var pieces=[]

func prepare(city):
	world=city.world
	# One shared mesh, one instanced draw per static set or moving arm.
	var paint=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.roughness=.82
	cube.material=paint

# One permanent noticeboard ties the story to a walkable spot in free roam.
func street_notice(city,route):
	prepare(city)
	transform=route.frame(0.).translated_local(Vector3(-6.25,0.,1.4)).rotated_local(Vector3.UP,1.35)
	for x in [-.79,.79]:
		box(x,1.04,-.09,.075,2.08,.085,STEEL)
		box(x,.11,-.09,.24,.22,.46,"a39e8d")
	box(0,1.12,0,1.8,.82,.08,"725d46")
	box(0,2.04,0,1.98,.05,.38,STEEL,-.09)
	signboard(self,0,1.78,0,1.81,SEA,"DISPATCH","مكتب التوزيع",.205)
	for i in 3:
		var x=(i-1)*.55
		box(x,1.12,.05,.435,.62,.01,CREAM)
		box(x,1.325,.06,.36,.076,.01,[SEA,RUST,BLUE][i])
		for j in 6:
			box(x-.018*(j%3),1.22-j*.058,.06,.35-.036*(j%3),.015,.01,"978e7a")
		box(x,1.40,.065,.037,.037,.018,GOLD)
	flush(self)
	get_child(-1).visibility_range_end=90.

func build(city,route,book):
	prepare(city)
	campaign=route.campaign
	for i in route.DISTANCES.size():
		var section=world.group(self)
		section.transform=route.frame(route.DISTANCES[i])
		sections.append(section)
		if i==4 and campaign: continue
		bay(0,0,6.8,9.,GOLD)
		match i:
			0: yard(section)
			1,4: gate(section,i==1)
			_: station(section,route.SITES.find(i),book)
		flush(section)
		if i in route.SITES:
			var destination=route.SITES.find(i)
			stockpile(section,book,destination)
			if destination==1: vessels(section)
	var handover=world.group(self)
	handover.transform=route.frame(route.HANDOVER)
	sections.append(handover)
	bay(0,0,6.8,9.,SEA)
	floor_text(handover,"TRANSFER",0,3.55)
	flush(handover)

func box(x,y,z,w,h,d,tint,tilt=0.):
	var axes=Basis(Vector3.RIGHT,tilt).scaled_local(Vector3(w,h,d))
	pieces.append([Transform3D(axes,Vector3(x,y,z)),Color(tint)])

func flush(parent,shape=null):
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=cube if shape==null else shape
	mm.instance_count=pieces.size()
	for i in pieces.size():
		mm.set_instance_transform(i,pieces[i][0])
		mm.set_instance_color(i,pieces[i][1])
	var draw=MultiMeshInstance3D.new()
	draw.multimesh=mm
	parent.add_child(draw)
	pieces.clear()
	return draw

func bay(x,z,w,d,color):
	for side in [-1,1]:
		box(x+side*w*.5,.054,z,.1,.012,d,color)
		box(x,.054,z+side*d*.5,w-.1,.012,.1,color)
		for end in [-1,1]:
			box(x+side*(w*.5-.36),.061,z+end*d*.5,.84,.014,.15,CREAM)
			box(x+side*w*.5,.061,z+end*(d*.5-.4),.15,.014,.75,CREAM)

func floor_text(parent,title,x,z):
	var label=world.sign_text(parent,title,Vector3(x,.074,z),.58,CREAM)
	label.rotation.x=-PI/2
	label.visibility_range_end=35.

func signboard(parent,x,y,z,width,color,title,arabic,size):
	box(x,y,z,width,size*2.35,.105,Color(color).darkened(.38))
	box(x,y-size*1.12,z,width,.045,.12,GOLD)
	var ar=world.sign_text(parent,arabic,Vector3(x,y+size*.51,z+.061),size*.86,CREAM)
	ar.font=ARABIC
	var en=world.sign_text(parent,title,Vector3(x,y-size*.43,z+.061),size,CREAM)
	for label in [ar,en]:
		label.visibility_range_end=90.

func attendant(parent,p,yaw,variant,gender,style,worker,task=""):
	# Configure before _ready so residents here have free hands.
	var actor=preload("res://cedar_steward.gd").new() if task=="register" else preload("res://walker.gd").new()
	actor.npc=true
	actor.crew=worker
	actor.variant=variant
	actor.identity.gender=gender
	actor.identity.style=style
	actor.identity.tone=variant%3
	actor.carries=false
	actor.activity="" if task=="register" else task
	actor.position=p
	actor.scale=Vector3.ONE*(.93+.024*(variant%5))
	parent.add_child(actor)
	actor.rotation.y=yaw
	actor.base_yaw=yaw
	actor.collision_layer=0
	actor.collision_mask=0
	staff.append(actor)
	return actor

func posts(x,width,color=STEEL):
	for side in [-1,1]:
		for z in [-2.46,2.52]:
			var post=x+side*(width*.5-.15)
			box(post,1.35,z,.084,2.7,.084,color)
			box(post,.14,z,.23,.27,.23,"80766b")

func canopy(x,width,color):
	# A shallow pitched cloth roof with a contrasting, scalloped valance.
	posts(x,width)
	for side in [-1,1]:
		box(x,2.94,side*1.36,width,.058,2.8,CREAM,side*.19)
		box(x,2.72,side*2.69,width,.095,.1,STEEL)
	for j in 14:
		box(x+width*((j+.5)/14.-.5),2.62,2.74,width/14.,.19+.03*(j%2),.045,color if j%2==0 else CREAM)

func yard(parent):
	for side in [-1,1]:
		var ready=side==-1
		var x=side*6.05
		var color=SEA if ready else RUST
		bay(x,0.,4.,5.75,color)
		canopy(x,4.,color)
		signboard(parent,x,3.08,2.82,3.5,color,"READY  /  R" if ready else "DRY  /  D",
			"وجبات جاهزة" if ready else "مواد جافة",.365)
		floor_text(parent,"READY" if ready else "DRY",x,-2.)
		for i in 3:
			for j in 6:
				box(x+(j-2.5)*.24,.12+i*.135,-3.65,.21,.048,1., "bf9160")
			for end in [-1,1]:
				box(x,.06+i*.135,-3.65+end*.36,1.42,.09,.12,"8e6445")
	attendant(parent,Vector3(-4.68,.04,-2.16),-.7,1,0,1,true)

func gate(parent,is_entry):
	var color=SEA if is_entry else BLUE
	for side in [-1,1]:
		var x=side*4.05
		box(x,2.41,-5,.18,4.82,.18,STEEL)
		box(x,.52,-5,.55,1.04,.7,color)
		for i in 3:
			box(x,.24+i*.3,-5,.56,.11,.71,CREAM)
	signboard(parent,0,4.95,-5,8.35,color,"CARGO ENTRY" if is_entry else "INLAND PASSAGE",
		"دخول الشحنات" if is_entry else "العبور الداخلي",.52)
	floor_text(parent,"ENTRY" if is_entry else "INLAND",0,3.8)
	flush(parent)
	var arm=world.group(parent,Vector3(-3.92,1.03,-4.58))
	arms.append(arm)
	for j in 16:
		box((j+.5)*.49,0,0,.49,.155,.14,CREAM if j%2==0 else "ba4436")
	flush(arm)
	attendant(parent,Vector3(4.05,.04,-2.8),1.96,6 if is_entry else 7,1,0,true)

# Each signed receipt adds a strapped carton behind the right-of-way.
# One draw per stack, with no additional physics bodies.
func stockpile(parent,book,i):
	var site=book.sites[i]
	var cargo=book.cargo[site.kind]
	var count=int(cargo.count)
	for n in count:
		var y=(.81 if i==2 else .47)+.56*floor(n/2.)
		var z=-2.03+.78*(n%2)
		box(9.,y,z,.74,.53,.74,"c99257")
		box(9.,y+.245,z,.75,.046,.75,"e8bc83")
		box(9.,y,z,.752,.22,.752,cargo.color)
		for side in [-1,1]:
			box(9.,y,z+side*.26,.764,.55,.047,"ffdfad")
		box(8.62,y,z,.015,.122,.22,CREAM)
		box(8.61,y+.018,z,.01,.025,.16,STEEL)
	var draw=flush(parent)
	draw.visibility_range_end=48.
	draw.visibility_range_end_margin=3.
	var mm=draw.multimesh
	var stride=mm.instance_count/count
	mm.visible_instance_count=stride*site.received
	stock.append({"mesh":mm,"stride":stride})

func vessels(parent):
	# All parts of the stockpot and enamel bowls share one cylindrical
	# mesh. The batch dimensions are diameter, height, diameter.
	var shape=CylinderMesh.new()
	shape.radial_segments=18
	shape.top_radius=.5
	shape.bottom_radius=.5
	shape.height=1.
	shape.material=cube.material
	box(9.,.758,.18,.49,.31,.49,"909e9f")
	box(9.,.928,.18,.52,.036,.52,"bdc6bd")
	box(9.,.95,.18,.456,.012,.456,"995630")
	# Low, irregular pools of oil and lentils catch the sunlight during
	# the receipt cut. A fixed sequence keeps them still across saves.
	for n in 58:
		var t=n*2.39996
		var r=.204*sqrt((n+.5)/58.)
		var d=.007+.012*pow(sin(n*1.35),2.)
		box(9.+sin(t)*r,.957,.18+cos(t)*r,d,.003+.003*(n%2),d*1.24,
			["da9938","a65a25","c57b29","dab567","6c562a"][n%5])
	for side in [-1,1]:
		for j in 2:
			box(9.+side*.201,.888,.18+.028*side+.065*j,.023,.014,.023,"545857")
	for j in 3:
		box(9.,.643+.052*j,.70,.244,.092,.244,"e8ddbe")
		box(9.,.688+.052*j,.70,.282,.014,.282,"375b65")
	box(9.,.801,.70,.252,.012,.252,"bfb699")
	flush(parent,shape).visibility_range_end=48.

func shelter(parent):
	canopy(7.,5.25,SEA)
	# A row of privacy screens clipped to the ridge rail.
	var panels=Souq.new()
	for j in 4:
		var z=(j-1.5)*1.22
		panels.place(Souq.CLOTH,Vector3(9.49,2.58,z),Vector3.LEFT,
			Color(["bfa57d","24716b","bfa57d","974a3c"][j]),Vector3(1.19,2.37,1.))
		for side in [-1,1]:
			box(9.47,2.57,z+side*.46,.085,.15,.035,"af8256")
	panels.build(parent)
	# Folded blankets bound with cotton tape, high seams on the fold.
	for j in 4:
		var y=.973+j*.146
		var z=1.27+.026*(j%2)
		var c=Color(["466067","d0b58a","925446","587c78"][j])
		box(9.,y,z,.54,.14,.79,c)
		box(8.726,y-.017,z,.012,.014,.78,c.darkened(.38))
		for side in [-1,1]: box(9.,y,z+side*.24,.568,.148,.037,CREAM)
	# The edge nearest the writer carries the five receipt marks.
	flush(parent)
	for n in 5:
		var tip=rana.POINT+Vector3(rana.STEP*n,0,.01)
		box(tip.x,.944,tip.z,.01,.004,.021,BLUE)
	strokes=flush(parent).multimesh
	strokes.visible_instance_count=0
	box(8.96,.908,.333,.445,.016,.68,"6a4635")
	for side in [-1,1]:
		var z=.333+side*.157
		box(8.96,.928,z,.41,.026,.30,CREAM)
		box(9.114,.944,z-.016,.011,.003,.201,"975740")
		box(8.95,.942,z-.04,.336,.002,.003,"b0937e")
		for j in 6:
			var x=8.842+j*.049
			box(x-.014,.942,z,.001,.001,.264,"b4aa93")
			# Short strokes stand in for handwriting. No real names.
			for k in 4:
				box(x+.002*sin(j+k),.943,z+.108-k*.041,.004+.003*(k%2),.002,
					.013+.006*((j+2*k+side+2)%5),"5f665e")
	# Frayed green bookmark and a binding seam, visible in the close-up.
	box(8.957,.941,.334,.437,.005,.008,"856139")
	box(8.723,.942,.282,.146,.006,.02,SEA)
	box(8.686,.918,.282,.032,.006,.018,"226558")
	scribble=AudioStreamPlayer3D.new()
	scribble.position=rana.POINT
	scribble.volume_db=-6.
	scribble.max_distance=7.
	parent.add_child(scribble)
	if campaign:
		entry=preload("res://cedar_entry.gd").new()
		parent.add_child(entry)
		entry.fit(world)

func kitchen(parent):
	posts(7.,5.25)
	# A single-pitch striped awning and an open-backed kitchen rack.
	for j in 14:
		box(7.+(j-6.5)*.375,2.91,0.,.375,.06,5.46,
			"9c422b" if j%2==0 else CREAM,-.085)
		box(7.+(j-6.5)*.375,2.6,-2.69,.374,.18,.05,RUST if j%2==0 else CREAM)
	for z in [-2.5,2.52]:
		box(7.,2.87+z*.085,z,5.14,.11,.08,STEEL)
		for x in [4.525,9.475]: box(x,2.56+z*.085,z,.084,.56,.084,STEEL)
	box(9.47,1.31,.06,.085,2.61,.075,"755437")
	# Patterned tile splashback, dark enough to see the rising steam.
	box(9.46,1.09,1.23,.035,1.19,2.48,"244543")
	for j in 11:
		var z=.115+.224*j
		box(9.43,1.39,z,.025,.21,.21,"48726a")
		box(9.41,1.39,z,.022,.11,.11,"d8b27b",PI*.25)
	for y in [1.71,2.25]:
		box(9.36,y,1.23,.37,.056,2.54,"b28456")
		box(9.18,y-.03,1.23,.045,.086,2.54,"78523b")
	for j in 4:
		var z=.34+j*.34
		var h=[.27,.33,.23,.27][j]
		box(9.35,1.735+h*.5,z,.255,h,.26,["3c5a5a","88604c","3c5a5a","536569"][j])
		box(9.35,1.75+h,z,.27,.036,.275,CREAM)
		box(9.212,1.75+h*.5,z,.02,.08,.15,CREAM)
	var towels=Souq.new()
	for j in 2:
		towels.place(Souq.CLOTH,Vector3(9.21,1.69,1.80+j*.42),Vector3.LEFT,
			Color("bd7749" if j==0 else "48807f"),Vector3(.38,.57,.45))
	towels.build(parent)
	box(9.,.59,.18,.71,.084,.65,STEEL)
	box(8.64,.57,.18,.036,.134,.61,"455459")
	for side in [-1,1]: box(8.606,.57,.18+side*.2,.04,.055,.055,"141c23")

func gardens(parent):
	# Slatted pergola, jasmine planted along the upper beam and a low
	# timber trellis. Leave gaps to preserve both light and the view.
	posts(7.,5.25,"725238")
	for x in [4.52,9.48]:
		box(x,2.68,0.,.15,.18,5.47,"6f4a32")
	for j in 17:
		box(7.,2.79,(j-8)*.33,5.25,.12,.17,"96704a" if j%2 else "b18a5c")
	for j in 17:
		box(9.5,1.06,(j-8)*.3,.04,1.97,.052,"735238")
	for j in 7:
		box(9.47,.36+j*.28,0.,.055,.052,4.92,"92663f")
	var plants=Souq.new()
	for j in 5:
		plants.place(Souq.JASMINE,Vector3(9.44,2.71,j-2.),Vector3.LEFT)
		plants.place(Souq.JASMINE,Vector3(5.+j,2.80,2.50),Vector3.BACK,Color("d9d4af"),Vector3.ONE*.85)
	for z in [-1.76,-1.16,1.52,2.]:
		plants.place(Souq.JASMINE,Vector3(9.46,2.05,z),Vector3.LEFT,Color("d4d7b3"),Vector3.ONE*.9)
	plants.place(Souq.CLAY_POT,Vector3(9.,.9,.22),Vector3.LEFT,Color.WHITE,Vector3.ONE*.67)
	plants.place(Souq.CLAY_POT,Vector3(9.,.9,.68),Vector3.LEFT,Color.WHITE,Vector3.ONE*1.13)
	plants.place(Souq.JASMINE,Vector3(9.,1.16,.45),Vector3.LEFT,Color.WHITE,Vector3.ONE*.68)
	plants.build(parent)

func table_details(parent,i):
	# A single nearby draw call for the small metalwork, glaze and props.
	# Nothing extends into the loading lattice at x=6,7,8.
	var m=preload("res://architecture.gd").new()
	parent.add_child(m)
	m.begin()
	var wood=m.TIMBER
	var brass=m.BRASS
	var ceramic=m.MARBLE
	if i==1:
		# A copper backsplash rail with bowls, shared ladles and a dented lid.
		var copper=Color("da9859")
		m.beam(Vector3(9.18,1.48,.57),Vector3(9.18,1.48,1.56),.018,copper,brass)
		for j in 3:
			var p=Vector3(9.16,1.48,.72+j*.176)
			var q=p+Vector3(-.064,-.302-.084*(j%2),0)
			m.beam(p+Vector3(.034,.024,0),q,.015,m.IRON,brass)
			m.drum(q-Vector3.UP*.064,.019,.066,copper,brass,12,.065)
			m.drum(q+Vector3.UP*.003,.059,.002,Color("875238"),brass)
		m.drum(Vector3(9.22,.604,.99),.128,.01,copper,brass)
		m.dome(Vector3(9.22,.611,.99),.124,.043,copper,brass,14)
		m.drum(Vector3(9.22,.649,.99),.017,.026,m.IRON,brass)
		# A halved lemon, seeds and a sprig on the cutting board.
		m.box(Vector3(8.78,.612,.924),.218,.023,.163,Color("a67145"),wood)
		m.drum(Vector3(8.77,.624,.911),.014,.042,Color("d69315"),0,12,.044)
		m.drum(Vector3(8.77,.665,.911),.043,.003,Color("ffe5a7"),0,12)
		for n in 7:
			var radial=Vector3.RIGHT.rotated(Vector3.UP,TAU*n/7)
			m.beam(Vector3(8.77,.669,.911)+radial*.006,Vector3(8.77,.669,.911)+radial*.037,.009,Color("edc14c"))
		m.planter(Vector3(9.28,.6,1.51),.19)
		# A crate of lemons under the awning. Leave the walking aisle free.
		var fruit=Souq.new()
		for j in 2:
			var p=Vector3(7.21+j*.694,.45,2.1)
			m.box(p,.657,.05,.64,Color("995739"),wood)
			for side in [-1,1]:
				m.box(p+Vector3(side*.31,.07,0),.035,.162,.641,m.WOOD,wood)
				m.box(p+Vector3(0,.07,side*.30),.641,.162,.047,m.WOOD,wood)
				for k in [-1,1]:
					m.box(p+Vector3(side*.265,-.21,.26*k),.05,.42,.05,m.WOOD,wood)
			fruit.place(Souq.FRUIT,p+Vector3.UP*.08,Vector3.LEFT,Color("e9be3f" if j==0 else "ce6032"))
		fruit.build(parent)
	else:
		# Low limewashed garden wall and tiled bench. Two enamel cups
		# belong to Hala and her sister. A string of twine binds the stack.
		m.box(Vector3(9.52,.341,0.),.152,.66,4.809,Color("cdb286"),m.BLOCK)
		m.box(Vector3(9.5,.695,0.),.18,.042,4.832,Color("366f77"),m.INLAY)
		m.box(Vector3(7.40,.41,2.214),1.81,.12,.43,m.WOOD,wood)
		for side in [-1,1]:
			m.box(Vector3(7.4+side*.753,.21,2.214),.102,.409,.385,Color("8a5329"),wood)
		m.planter(Vector3(8.95,.058,2.061),.566,true)
		m.planter(Vector3(6.10,.058,2.175),.536)
		for j in 2:
			var p=Vector3(8.744+.182*j,.903,.751-.065*j)
			m.drum(p,.038,.105,m.TRIM,ceramic,12,.047)
			m.drum(p+Vector3.UP*.097,.05,.009,Color(BLUE),ceramic)
			m.drum(p+Vector3.UP*.107,.041,.002,Color("764628"))
			m.beam(p+Vector3(.002,.063,.029),p+Vector3(.003,.060,.076),.014,m.TRIM,ceramic)
			m.beam(p+Vector3(.003,.060,.076),p+Vector3(.002,.024,.044),.015,m.TRIM,ceramic)
		m.lamp(Vector3(7.683,2.755,1.79),.17)
		m.lamp(Vector3(6.365,2.755,-1.98),.10)
	var view=m.bake()
	view.visibility_range_end=33.
	view.visibility_range_end_margin=3.

func pennant(parent,color):
	# Delineate the near corner from the cab. The low edge is above the
	# sign and the innermost edge stays outside the painted parking bay.
	box(4.79,4.23,2.95,.069,2.04,.066,STEEL)
	box(4.23,5.183,2.95,1.31,.048,.045,GOLD)
	box(4.79,5.268,2.95,.093,.092,.093,GOLD)
	for x in [3.77,4.567]:
		box(x,5.162,2.95,.044,.127,.062,CREAM)
	var flag=Souq.new()
	flag.place(Souq.CLOTH,Vector3(4.161,5.141,2.95),Vector3.BACK,Color(color).lightened(.08),Vector3(.986,1.379,1.37))
	flag.build(parent)
	var canvas=parent.get_child(-1)
	canvas.visibility_range_end=116.
	canvas.visibility_range_end_margin=6.

func station(parent,i,book):
	var site=book.sites[i]
	var color=[SEA,RUST,BLUE][i]
	bay(7.,0.,5.,5.,color)
	for x in [4.95,9.05]:
		box(x,2.99,2.71,.075,1.1,.09,STEEL)
	box(9.48,2.61,.03,.095,.095,5.05,STEEL)
	if i==2:
		# Hala sets parcels on a low sorting table beside the jasmine.
		box(9.,.494,-1.64,.86,.066,1.62,"976942")
		for x in [8.7,9.3]:
			for z in [-2.32,-.96]: box(x,.246,z,.084,.44,.084,"684b35")
	else:
		for x in [8.7,9.3]:
			box(x,.095,-1.64,.106,.10,1.62,"805539")
		for j in 7:
			box(9.,.165,-2.33+j*.23,.87,.045,.192,"c1905b")
	# A short-range, shadowless bounce keeps faces legible in the shade.
	var bounce=OmniLight3D.new()
	bounce.position=Vector3(7.25,1.93,-.20)
	bounce.light_color=Color("ffe1bb")
	bounce.light_energy=1.6
	bounce.omni_range=3.8
	bounce.distance_fade_enabled=true
	bounce.distance_fade_begin=12.
	bounce.distance_fade_length=6.
	parent.add_child(bounce)
	signboard(parent,7.,3.13,2.82,4.7,color,site.name.to_upper(),TITLES[i],.42)
	if campaign:
		pennant(parent,color)
		var mark=world.sign_text(parent,"RECEIVE  /  "+site.kind,Vector3(6.23,.063,1.51),.338,CREAM)
		mark.rotation.x=-PI/2
		mark.visibility_range_end=27.
	else: floor_text(parent,"RECEIVE  /  "+site.kind,7.,1.85)
	if i==1:
		cook=attendant(parent,Vector3(9.1,.04,-.31),PI,6,1,2,false,"cook")
	elif i==0:
		rana=attendant(parent,Vector3(9.06,.04,-.20),2.75,2,0,1,false,"register")
	else:
		hala=attendant(parent,Vector3(8.82,.04,-.41),2.1,5,0,1,false)
	# Workbench along the far edge. Lower the kitchen stove to match
	# the reach of the stirring animation, leaving the crate slots free.
	var h=.56 if i==1 else .86
	if not campaign or i!=0:
		box(9.,h,.84,.73,.08,1.8,"b88b60")
		for x in [8.72,9.28]:
			for z in [.02,1.61]: box(x,h*.5,z,.065,h,.065,STEEL)
	if i!=0:
		if campaign: table_details(parent,i)
		box(8.91,h+.064,1.27,.33,.045,.46,CREAM)
		box(8.86,h+.093,1.27,.018,.016,.27,BLUE)
	match i:
		0: shelter(parent)
		1:
			kitchen(parent)
			for side in [-1,1]: box(9.+side*.266,.87,.18,.09,.04,.16,STEEL)
			steam=world.group(parent,Vector3(9.,1.,.18))
			var fade=GradientTexture2D.new()
			fade.gradient=Gradient.new()
			fade.gradient.colors=PackedColorArray([Color.WHITE,Color(1.,1.,1.,0.)])
			fade.fill=GradientTexture2D.FILL_RADIAL
			fade.fill_from=Vector2(.5,.5)
			fade.fill_to=Vector2(1.,.5)
			var mist=StandardMaterial3D.new()
			mist.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			mist.albedo_texture=fade
			mist.albedo_color=Color(1.,.98,.94,.27)
			mist.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			mist.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
			mist.billboard_keep_scale=true
			var puff=QuadMesh.new()
			puff.size=Vector2(.32,.44)
			puff.material=mist
			for j in 3:
				var draw=MeshInstance3D.new()
				draw.mesh=puff
				draw.position=Vector3(.07*sin(j*4),j*.16,0.)
				draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				steam.add_child(draw)
		2: gardens(parent)

func presentation(page:String,arrived:int,effects=true):
	at_desk=arrived if page in ["arrival","incident","handoff","signed"] else -1
	signed=page=="signed"
	foley=effects

func update(eye:Vector3,book,elapsed):
	for section in sections:
		section.visible=section.global_position.distance_squared_to(eye)<155.*155.
	for actor in staff:
		var distance2=actor.global_position.distance_squared_to(eye)
		actor.visible=distance2<50.*50.
		actor.attention=eye+Vector3.UP*1.52 if distance2<6.*6. else null
	if entry: entry.advance(eye,at_desk==0,elapsed,foley)
	rana.register(book.sites[0].received,at_desk==0 and signed)
	rana.work_near=at_desk==0 or rana.global_position.distance_squared_to(eye)<22.*22.
	var lines=rana.lines
	if rana.writing:
		lines=mini(lines,rana.starting_line+maxi(0,1+floori((rana.writing_time-.35)/.32+.00001)))
		if lines>previous_lines and foley:
			if not scribble.stream: scribble.stream=preload("res://cedar_entry.gd").scratch()
			scribble.pitch_scale=.97+.025*(lines%3)
			scribble.play()
	if strokes.visible_instance_count!=lines: strokes.visible_instance_count=lines
	previous_lines=lines
	if at_desk>=0:
		var actor=[rana,cook,hala][at_desk]
		actor.attention=actor.get_parent().to_global(Vector3(4.27,1.66,-.16))
	if rana.writing: rana.attention=rana.get_parent().to_global(rana.POINT)
	for i in arms.size():
		var opened=book.entry=="Cleared" if i==0 else book.sites[2].access=="Open"
		arms[i].rotation.z=move_toward(arms[i].rotation.z,1.51 if opened else 0.,elapsed*2.2)
	for i in stock.size():
		var rack=stock[i]
		var count=rack.stride*book.sites[i].received
		if rack.mesh.visible_instance_count!=count: rack.mesh.visible_instance_count=count
	# Sami has been stretching the last pot all morning. New supplies
	# bring it up to a full simmer, but the stove still goes out at noon.
	var cooking=book.minutes<720 and book.sites[1].access=="Open"
	cook.activity="cook" if cooking else ""
	steam.visible=cooking and cook.visible
	if steam.visible:
		steam.scale=Vector3.ONE if book.sites[1].received else Vector3.ONE*.58
		steam.position.y=1.12+sin(cook.idle_time*3.)*.073
