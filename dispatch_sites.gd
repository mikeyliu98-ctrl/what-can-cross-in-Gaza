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
var cook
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
	for i in route.DISTANCES.size():
		var section=world.group(self)
		section.transform=route.frame(route.DISTANCES[i])
		sections.append(section)
		bay(0,0,6.8,9.,GOLD)
		match i:
			0: yard(section)
			1,4: gate(section,i==1)
			_: station(section,route.SITES.find(i),book)
		flush(section)
	var handover=world.group(self)
	handover.transform=route.frame(route.HANDOVER)
	sections.append(handover)
	bay(0,0,6.8,9.,SEA)
	floor_text(handover,"TRANSFER",0,3.55)
	flush(handover)

func box(x,y,z,w,h,d,tint,tilt=0.):
	var axes=Basis(Vector3.RIGHT,tilt).scaled_local(Vector3(w,h,d))
	pieces.append([Transform3D(axes,Vector3(x,y,z)),Color(tint)])

func flush(parent):
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=cube
	mm.instance_count=pieces.size()
	for i in pieces.size():
		mm.set_instance_transform(i,pieces[i][0])
		mm.set_instance_color(i,pieces[i][1])
	var draw=MultiMeshInstance3D.new()
	draw.multimesh=mm
	parent.add_child(draw)
	pieces.clear()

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
	var actor=preload("res://walker.gd").new()
	actor.npc=true
	actor.crew=worker
	actor.variant=variant
	actor.identity.gender=gender
	actor.identity.style=style
	actor.identity.tone=variant%3
	actor.carries=false
	actor.activity=task
	actor.position=p
	actor.scale=Vector3.ONE*(.93+.024*(variant%5))
	parent.add_child(actor)
	actor.rotation.y=yaw
	actor.base_yaw=yaw
	actor.collision_layer=0
	actor.collision_mask=0
	staff.append(actor)
	return actor

func canopy(x,width,color):
	# A shallow pitched cloth roof with a contrasting, scalloped valance.
	for side in [-1,1]:
		for z in [-2.46,2.52]:
			var post=x+side*(width*.5-.15)
			box(post,1.35,z,.066,2.7,.066,STEEL)
			box(post,.14,z,.23,.27,.23,"80766b")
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

func gate(parent,entry):
	var color=SEA if entry else BLUE
	for side in [-1,1]:
		var x=side*4.05
		box(x,2.41,-5,.18,4.82,.18,STEEL)
		box(x,.52,-5,.55,1.04,.7,color)
		for i in 3:
			box(x,.24+i*.3,-5,.56,.11,.71,CREAM)
	signboard(parent,0,4.95,-5,8.35,color,"CARGO ENTRY" if entry else "INLAND PASSAGE",
		"دخول الشحنات" if entry else "العبور الداخلي",.52)
	floor_text(parent,"ENTRY" if entry else "INLAND",0,3.8)
	flush(parent)
	var arm=world.group(parent,Vector3(-3.92,1.03,-4.58))
	arms.append(arm)
	for j in 16:
		box((j+.5)*.49,0,0,.49,.155,.14,CREAM if j%2==0 else "ba4436")
	flush(arm)
	attendant(parent,Vector3(4.05,.04,-2.8),1.96,6 if entry else 7,1,0,true)

func station(parent,i,book):
	var site=book.sites[i]
	var color=[SEA,RUST,BLUE][i]
	bay(7.,0.,5.,5.,color)
	canopy(7.,5.25,color)
	signboard(parent,7.,3.13,2.82,4.7,color,site.name.to_upper(),TITLES[i],.42)
	floor_text(parent,"RECEIVE  /  "+site.kind,7.,1.85)
	if i==1:
		cook=attendant(parent,Vector3(9.1,.04,-.31),PI,6,1,2,false,"cook")
	else:
		attendant(parent,Vector3(8.82,.04,-1.23),2.1,2 if i==0 else 5,0,1,false)
	# Workbench along the far edge. Lower the kitchen stove to match
	# the reach of the stirring animation, leaving the crate slots free.
	var h=.56 if i==1 else .86
	box(9.,h,.84,.73,.08,1.8,"b88b60")
	for x in [8.72,9.28]:
		for z in [.02,1.61]: box(x,h*.5,z,.065,h,.065,STEEL)
	box(8.91,h+.064,1.27,.33,.045,.46,CREAM)
	box(8.86,h+.093,1.27,.018,.016,.27,BLUE)
	match i:
		0:
			for j in 5:
				box(9.,.984+j*.17,.38,.53,.162,.76,["698384","d0b58a","925446"][j%3])
				box(9.,.984+j*.17,.22,.54,.17,.052,CREAM)
		1:
			world.cylinder(parent,9.,.758,.18,.245,.31,"909e9f",18)
			world.cylinder(parent,9.,.928,.18,.26,.036,"bdc6bd",18)
			world.cylinder(parent,9.,.95,.18,.228,.012,"995630",18)
			for side in [-1,1]: box(9.+side*.266,.87,.18,.09,.04,.16,STEEL)
			steam=world.group(parent,Vector3(9.,1.,.18))
			var mist=StandardMaterial3D.new()
			mist.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			mist.albedo_color=Color(1.,.98,.94,.13)
			var puff=SphereMesh.new()
			puff.radius=.089
			puff.height=.24
			puff.radial_segments=8
			puff.rings=4
			puff.material=mist
			for j in 3:
				var draw=MeshInstance3D.new()
				draw.mesh=puff
				draw.position=Vector3(.07*sin(j*4),j*.16,0.)
				draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				steam.add_child(draw)
		2:
			var garden=Souq.new()
			garden.place(Souq.CLAY_POT,Vector3(9.,.9,.35),Vector3.LEFT)
			garden.place(Souq.JASMINE,Vector3(9.,1.16,.35),Vector3.LEFT,Color.WHITE,Vector3.ONE*.72)
			garden.build(parent)

func update(eye:Vector3,book,elapsed):
	for section in sections:
		section.visible=section.global_position.distance_squared_to(eye)<155.*155.
	for actor in staff:
		var distance2=actor.global_position.distance_squared_to(eye)
		actor.visible=distance2<50.*50.
		actor.attention=eye+Vector3.UP*1.52 if distance2<6.*6. else null
	for i in arms.size():
		var opened=book.entry=="Cleared" if i==0 else book.sites[2].access=="Open"
		arms[i].rotation.z=move_toward(arms[i].rotation.z,1.51 if opened else 0.,elapsed*2.2)
	var cooking=book.meals and book.minutes<720 and book.sites[1].access=="Open"
	cook.activity="cook" if cooking else ""
	steam.visible=cooking and cook.visible
	if steam.visible:
		steam.position.y=1.12+sin(cook.idle_time*3.)*.073
