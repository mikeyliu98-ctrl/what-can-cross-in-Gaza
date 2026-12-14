extends CharacterBody3D

# Procedural joint chain shared by the two modes.
var hips=[]
var knees=[]
var arms=[]
var elbows=[]
var phase=0.0
var trunk
var materials={}
const HAIR="271e1b"
const JACKET="a29780"
const BOOT="332821"
const DENIM="30383a"
const CANVAS="71543b"
const STRAP="40362a"
const Profile=preload("res://profile.gd")
const BLUE="0078bc"
const NAVY="124879"
var identity=Profile.new()
var crew=true
var variant=0
var skin
var model
var head
var npc=false
var base_yaw=0.0

func joint(parent,x,y,z):
	var j=Node3D.new()
	parent.add_child(j)
	j.position=Vector3(x,y,z)
	return j

func part(p,x,y,z,w,h,d,color,round_shape=true):
	var mesh=MeshInstance3D.new()
	if round_shape:
		var shape=SphereMesh.new()
		shape.radial_segments=20
		shape.rings=8
		shape.radius=0.5
		shape.height=1.0
		mesh.mesh=shape
	else:
		mesh.mesh=BoxMesh.new()
	if not materials.has(color):
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color(color)
		mat.roughness=0.93
		if color in [BOOT,STRAP]:
			mat.albedo_texture=preload("res://textures/worn_cracked_plaster.jpg")
			mat.albedo_color=Color(color).lightened(.15)
		materials[color]=mat
	mesh.material_override=materials[color]
	mesh.position=Vector3(x,y,z)
	mesh.scale=Vector3(w,h,d)
	p.add_child(mesh)
	return mesh

func animate(dt,pace,carrying=false):
	var moving=clampf(pace/2,0,1)
	var run=clampf((pace-3)/3,0,1)
	phase+=dt*(7+run*4)*moving
	for i in 2:
		var t=phase+i*PI
		hips[i].rotation.x=(sin(t)*(.48+run*.27)+.14)*moving
		knees[i].rotation.x=-.06-(.18+(.65+run*.66)*maxf(0,cos(t)))*moving
		arms[i].rotation.x=.94 if carrying else -.09-sin(t)*(.33+run*.31)*moving
		elbows[i].rotation.x=.65 if carrying else .22+run*.86
	trunk.rotation.x=-.045-moving*.08-run*.17
	trunk.rotation.y=sin(phase)*moving*.11
	trunk.position.y=.91-absf(cos(phase))*.048*moving+sin(Time.get_ticks_msec()*.002)*.005


func _ready():
	collision_layer=4
	collision_mask=1
	var col=CollisionShape3D.new()
	col.shape=CapsuleShape3D.new()
	col.shape.height=1.76
	col.shape.radius=.29
	col.position.y=.88
	add_child(col)
	rebuild()
	set_process(npc)

func _process(dt):
	animate(dt,0)
	var t=Time.get_ticks_msec()*.001+variant
	head.rotation.y=.27*sin(t*.71)
	head.rotation.x=.066*cos(t*.85)
	elbows[0].rotation.x=.41+.28*sin(t*1.58)

func shape(p,asset,material):
	var m=MeshInstance3D.new()
	m.mesh=asset
	p.add_child(m)
	m.material_override=material
	return m

# Each ring describes height, horizontal radius and front-to-back radius.
func cloth(parent,rings,color):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(1,rings.size()):
		for i in 20:
			for k in ([0,2,1,1,2,3] if rings[row][0]>rings[row-1][0] else [0,1,2,1,3,2]):
				var angle=(i+k%2)*TAU/20
				var ring=rings[row-1+int(k/2)]
				var fold=1+.026*sin(angle*7+row*.58)
				st.set_normal(Vector3(sin(angle),.065,cos(angle)).normalized())
				st.set_uv(Vector2((i+k%2)/20.0,ring[0]))
				st.add_vertex(Vector3(sin(angle)*ring[1]*fold,ring[0],cos(angle)*ring[2]*fold))
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(color)
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.92
	return shape(parent,st.commit(),mat)

func rebuild():
	if model: model.queue_free()
	for chain in [hips,knees,arms,elbows]: chain.clear()
	model=joint(self,0,0,0)
	var broad=identity.gender==1
	skin=identity.TONES[identity.tone]
	var shirt=[JACKET,"606c72","823d34","dcc59b","51665c","454459"][variant%6]
	var color=BLUE if crew else shirt
	var width=.235 if broad else .207
	trunk=joint(model,0,.91,0)
	cloth(trunk,[[-.073,.219,.156],[.018,.217,.151],[.14,width*.94,.146],[.28,width,.157],[.412,width+.012,.164],[.49,width+.018,.136],[.544,.124,.103],[.562,.095,.089]],color)
	part(trunk,0,-.013,0,.421,.17,.285,DENIM)
	part(trunk,0,.53,0,.16,.22,.155,skin)
	head=joint(trunk,0,.71,-.023)
	var face=ShaderMaterial.new()
	face.shader=preload("res://skin.gdshader")
	face.set_shader_parameter("complexion",Color(skin))
	face.set_shader_parameter("stubble",broad)
	shape(head,preload("res://people/head.obj"),face)
	if broad: head.scale=Vector3(1.09,1.02,1.03)
	for s in [-1,1]:
		part(head,s*.0339,0,-.082,.031,.031,.031,"d2bda6")
		part(head,s*.0339,0,-.097,.013,.013,.003,"31231b")
		part(head,s*.0339,0,-.098,.007,.007,.003,"100f0e")
		part(head,s*.0339+.002,.002,-.10,.002,.002,.001,"f6ebd9")
	headwear()
	if crew:
		uniform()
	else:
		local_clothes(shirt)
	for s in [-1,1]:
		var hip=joint(model,.104*s,.92,0)
		hips.append(hip)
		var pants="38434a" if crew else ["3d3731","364048","635142"][variant%3]
		cloth(hip,[[.064,.09,.116],[-.09,.11,.126],[-.29,.095,.101],[-.411,.087,.085]],pants)
		part(hip,s*.091,-.214,0,.027,.169,.145,pants,false)
		var knee=joint(hip,0,-.409,0)
		knees.append(knee)
		part(knee,0,0,0,.178,.174,.178,pants)
		cloth(knee,[[.01,.087,.084],[-.13,.089,.092],[-.286,.073,.075],[-.36,.083,.086],[-.394,.07,.07]],pants)
		part(knee,0,-.399,0,.148,.176,.179,BOOT)
		part(knee,0,-.439,-.054,.151,.133,.28,BOOT)
		part(knee,0,-.49,-.045,.154,.034,.25,"201f1e",false)
		var arm=joint(trunk,(width+.028)*s,.458,0)
		arms.append(arm)
		part(arm,0,-.008,0,.158,.165,.177,shirt)
		cloth(arm,[[0,.079,.089],[-.12,.08,.094],[-.251,.065,.068],[-.293,.068,.071]],shirt)
		var elbow=joint(arm,0,-.281,0)
		elbows.append(elbow)
		part(elbow,0,0,0,.134,.138,.143,shirt)
		cloth(elbow,[[.01,.068,.07],[-.087,.073,.078],[-.144,.062,.063],[-.218,.049,.05],[-.249,.055,.052]],shirt)
		part(elbow,0,-.242,0,.103,.048,.103,"51473b")
		var hand_mat=StandardMaterial3D.new()
		hand_mat.albedo_color=Color(skin)
		var hand=shape(elbow,preload("res://people/right.obj") if s>0 else preload("res://people/left.obj"),hand_mat)
		hand.rotation=Vector3(-.72,0,-.25*s)
		hand.position.y=-.248
		arm.rotation.z=.086*s
	animate(0,0)

func headwear():
	if identity.style==1:
		var fabric=["d5c9b2","754635","455468","b09177"][variant%4]
		part(head,0,.03,.021,.207,.255,.222,fabric)
		part(head,0,-.072,.063,.22,.282,.187,fabric)
		for s in [-1,1]:
			part(head,s*.082,-.049,-.016,.055,.245,.16,fabric).rotation.z=s*.103
		for i in 3:
			part(trunk,0,.543-i*.032,-.012,.302+i*.031,.083,.269,fabric).rotation.z=.12-i*.11
		return
	part(head,0,.061,.011,.183,.188,.201,HAIR)
	part(head,0,.006,.071,.168,.185,.109,HAIR)
	for s in [-1,1]:
		part(head,s*.075,.035,-.005,.037,.127,.126,HAIR)
	if identity.gender!=1:
		part(head,0,-.029,.124,.124,.102,.107,"35251e")
		for i in 8:
			part(head,.006*sin(i*1.6),-.067-i*.028,.125,.061-i*.005,.065,.055,HAIR)
	if identity.style==0:
		var cap=BLUE if crew else "4b5345"
		part(head,0,.078,.002,.215,.177,.232,cap)
		part(head,0,.044,-.111,.199,.018,.156,cap).rotation.x=-.14
		if crew: Profile.badge(head,Vector3(0,.089,-.118),.088,PI)

func uniform():
	for s in [-1,1]:
		part(trunk,s*.107,.089,-.117,.149,.139,.087,NAVY,false)
		part(trunk,s*.116,.15,-.162,.166,.041,.013,BLUE,false)
		part(trunk,s*.104,.407,-.148,.127,.024,.016,"dedacc",false).rotation.y=-s*.32
	part(trunk,0,.192,-.153,.014,.524,.028,NAVY,false)
	part(trunk,0,.015,0,.449,.039,.316,NAVY)
	Profile.badge(trunk,Vector3(.111,.349,-.172),.145,PI)
	part(trunk,-.113,.301,-.161,.087,.113,.013,"e6e2d4",false)
	part(trunk,-.113,.342,-.17,.085,.023,.009,NAVY,false)
	part(trunk,-.113,.299,-.17,.047,.046,.009,"756354",false)
	# Canvas daypack with a blue identification panel.
	var pack=joint(trunk,0,.262,.18)
	part(pack,0,0,.018,.385,.505,.211,NAVY)
	part(pack,0,-.04,.044,.342,.342,.176,BLUE,false)
	part(pack,0,.129,.054,.36,.19,.175,BLUE)
	part(pack,0,-.139,.143,.305,.133,.067,NAVY,false)
	part(pack,0,-.092,.179,.316,.025,.012,"b8c2bc",false)
	Profile.badge(pack,Vector3(0,.038,.143),.29)
	for s in [-1,1]:
		part(pack,s*.173,-.072,.012,.08,.207,.14,NAVY)
		part(trunk,s*.167,.413,.071,.056,.23,.166,NAVY)

func local_clothes(shirt):
	if variant in [2,4]:
		cloth(trunk,[[-.736,.288,.245],[-.407,.254,.192],[-.05,.235,.17],[.17,.205,.157]],shirt)
		# Geometric diamond embroidery on the bib and sleeve cuffs.
		for column in range(-2,3):
			for row in range(3-abs(column)):
				part(trunk,column*.036,.411-row*.037,-.17,.022,.022,.009,"d2a35a",false).rotation.z=PI/4
		for i in 3:
			cloth(trunk,[[-.66+i*.027,.291,.247],[-.651+i*.027,.291,.247]],"ce995a")
	else:
		part(trunk,0,.234,-.148,.015,.52,.014,"404341",false)
		for i in 5: part(trunk,0,.09+i*.084,-.163,.015,.015,.012,"ccbe9e")
