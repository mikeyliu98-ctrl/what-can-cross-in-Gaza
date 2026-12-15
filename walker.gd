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
var walk_speed=0.0
var talking=false
var gesture=0.0
var face:ShaderMaterial
var eyes=[]
var hair=HAIR
var seated=false
# Indoor residents: what they are doing, and the height they sit at.
var activity=""
var seat=.45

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

# Walking keeps feet planted: cadence follows the real ground speed and the
# stride lengthens with pace. The pelvis drops at double support and shifts
# over the standing leg, the shoulders counter-rotate and the head stays
# level. Standing people breathe, shift their weight and glance around.
var gait=0.0
var weight=0.0
var weight_target=0.0
var weight_timer=0.0
var look=Vector2.ZERO
var look_target=Vector2.ZERO
var look_timer=0.0
var head_base=Vector2.ZERO
var attention=null
var load_kind=""
var carried
var carries=true

func animate(dt,pace,carrying=false):
	if dt>0:
		gait=move_toward(gait,pace,dt*(3.2 if pace>gait else 4.5))
	else:
		gait=pace
	var walking=clampf(gait/.45,0,1)
	var moving=clampf(gait/2,0,1)
	var clock=Time.get_ticks_msec()*.001+variant*1.37
	var blink=absf(fposmod(clock,4.33+variant*.21)-2.17)
	for eye in eyes:
		eye.scale.y=lerpf(.1,1,smoothstep(.0,.081,blink))
	var run=clampf((gait-3)/3,0,1)
	var stride=.85+.42*minf(gait,2.64)
	var amp=lerpf(asin(clampf(stride/3.32,0,.62)),.75,run)
	var rate=lerpf(TAU*gait/stride,11.5,run)
	phase=fmod(phase+dt*rate,TAU*8.)
	var hauling=load_kind=="can" and carried!=null and carried.visible
	var hugging=carrying or (load_kind=="sack" and carried!=null and carried.visible)
	# The pelvis is lowest when both feet are down and rises over the
	# standing leg; it also sways a little towards that leg.
	var drop=absf(sin(phase))*.03*walking*(1+run)
	var sway=cos(phase)*.018*walking*(1-run*.5)
	if dt>0:
		weight_timer-=dt
		if weight_timer<=0:
			weight_timer=randf_range(3.5,9.)
			weight_target=[-1.,-.6,0.,.6,1.][randi()%5]
		weight=move_toward(weight,weight_target,dt*.55)
	var rest=1-walking
	var lean=weight*rest
	for i in 2:
		var t=phase+i*PI
		var side=1. if i==0 else -1.
		var free=maxf(0,-lean*side)
		hips[i].position=Vector3(.104*(1 if i==1 else -1)+sway+lean*.022,.92-drop-free*.018,0)
		hips[i].rotation.x=(sin(t)*amp+.08)*walking+free*.09
		hips[i].rotation.z=-lean*.035
		knees[i].rotation.x=-.04-(.1*maxf(0,-cos(t))*(1-run)+(.62+run*.7)*maxf(0,cos(t)))*walking-free*.16
		var swing=sin(t-.3)*(.24+.2*moving+run*.3)*walking
		if hugging:
			arms[i].rotation.x=.94
			elbows[i].rotation.x=.65
		elif hauling and i==1:
			arms[i].rotation.x=.04-swing*.25
			arms[i].rotation.z=.16
			elbows[i].rotation.x=.08
		else:
			arms[i].rotation.x=-.07-swing
			arms[i].rotation.z=(.086+(.2 if hauling else 0.)+.02*walking)*(1 if i==1 else -1)
			elbows[i].rotation.x=.2+maxf(0,-swing)*.55+run*.86+.06*sin(clock*.9+i)*rest
	var breath=sin(clock*1.55)
	trunk.position=Vector3(sway*.6+lean*.02,.91-drop+breath*.0035*rest,0)
	trunk.rotation.x=-.04-moving*.07-run*.17+breath*.008*rest
	trunk.rotation.y=sin(phase)*.085*walking*(1+run*.4)
	trunk.rotation.z=-cos(phase)*.025*walking+lean*.035+(.07 if hauling else 0.)
	# Glances: quick turns to something new, then a hold.
	if npc and dt>0:
		look_timer-=dt
		if attention is Vector3:
			var to=(attention-global_position)
			var rel=angle_difference(atan2(-to.x,-to.z),global_rotation.y)
			look_target=Vector2(clampf(rel,-1.05,1.05),-.04)
		elif look_timer<=0:
			look_timer=randf_range(1.2,4.5)
			look_target=Vector2(randf_range(-.7,.7)*(.4 if walking>.5 else 1.),randf_range(-.12,.06)) if randf()<.7 else Vector2.ZERO
		look=look.lerp(look_target,1-exp(-dt*7))
	# The head holds steady against the trunk's swing and bob.
	head_base=Vector2(-trunk.rotation.x*.7+look.y,-trunk.rotation.y*.85+look.x)
	head.rotation=Vector3(head_base.x,head_base.y,-trunk.rotation.z*.6)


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
	if not visible: return
	if carried: carried.visible=preload("res://block.gd").wartime
	animate(dt,walk_speed)
	if activity!="": pose()
	animate_gesture(dt)

func animate_gesture(dt):
	var t=Time.get_ticks_msec()*.001+variant
	gesture=move_toward(gesture,1.0 if talking else 0.0,dt*3)
	# Nods and small turns while speaking, on top of the steadied head.
	head.rotation.x=head_base.x+.05*gesture*sin(t*4.9)*maxf(0,sin(t*1.3))
	head.rotation.y=head_base.y+.07*gesture*sin(t*.83)
	if gait<.2 and gesture>0:
		arms[0].rotation.x+=gesture*(.34+.14*sin(t*2.7))
		elbows[0].rotation.x=lerpf(elbows[0].rotation.x,.4+.2*sin(t*1.58)+(.65+.25*cos(t*3.1)),gesture)
		elbows[1].rotation.x=lerpf(elbows[1].rotation.x,.3+.1*sin(t*1.47),gesture)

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
	var key="fabric_"+color
	if not materials.has(key):
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://fabric.gdshader")
		mat.set_shader_parameter("dye",Color(color))
		materials[key]=mat
	return shape(parent,st.commit(),materials[key])

func rebuild():
	if model: model.queue_free()
	for chain in [hips,knees,arms,elbows,eyes]: chain.clear()
	carried=null
	load_kind=""
	model=joint(self,0,0,0)
	var broad=identity.gender==1
	skin=identity.TONES[identity.tone]
	var shirt=[JACKET,"606c72","823d34","dcc59b","51665c","454459"][variant%6]
	var color=BLUE if crew else shirt
	var width=.235 if broad else .207
	# January in Gaza runs from about 10 to 18 C: most people on the street
	# wear a jacket, a sweater or, for many women, a long coat (jilbab).
	var outer=""
	if not crew:
		if broad: outer=["jacket","sweater","jacket","jacket","sweater","jacket","sweater","jacket"][variant%8]
		elif identity.style==1 and not variant in [2,4]: outer="jilbab"
	var sleeve=shirt
	if outer=="sweater": sleeve=["5d4a3c","606c72","3f4a52","6e6658"][variant%4]
	elif outer=="jacket": sleeve=["2b2724","4f5340","3c4048","5a4636"][variant%4]
	elif outer=="jilbab": sleeve=["2d2f38","3a3230","24272b","4a4038"][variant%4]
	if outer=="sweater": color=sleeve
	hair=HAIR if crew else ["271e1b","1d1816","3a2a20","2b201a","241c18"][variant%5]
	if not crew and broad and variant%8==3: hair="8d8780"
	trunk=joint(model,0,.91,0)
	cloth(trunk,[[-.073,.219,.156],[.018,.217,.151],[.14,width*.94,.146],[.28,width,.157],[.412,width+.012,.164],[.49,width+.018,.136],[.544,.124,.103],[.562,.095,.089]],color)
	part(trunk,0,-.013,0,.421,.17,.285,DENIM)
	part(trunk,0,.53,0,.16,.22,.155,skin)
	head=joint(trunk,0,.71,-.023)
	face=ShaderMaterial.new()
	face.shader=preload("res://skin.gdshader")
	face.set_shader_parameter("complexion",Color(skin))
	face.set_shader_parameter("stubble",broad)
	shape(head,preload("res://people/head.obj"),face)
	if broad: head.scale=Vector3(1.09,1.02,1.03)
	for s in [-1,1]:
		var eye=joint(head,s*.0339,0,-.082)
		eyes.append(eye)
		part(eye,0,0,0,.031,.031,.031,"d2bda6")
		part(eye,0,0,-.015,.013,.013,.003,"31231b")
		part(eye,0,0,-.016,.007,.007,.003,"100f0e")
		part(eye,.002,.002,-.018,.002,.002,.001,"f6ebd9")
	headwear()
	if crew:
		uniform()
	else:
		local_clothes(shirt,outer,sleeve,width)
	for s in [-1,1]:
		var hip=joint(model,.104*s,.92,0)
		hips.append(hip)
		var pants="38434a" if crew else ["3d3731","364048","635142"][variant%3]
		if outer=="jilbab": pants=sleeve
		cloth(hip,[[.064,.09,.116],[-.09,.11,.126],[-.29,.095,.101],[-.411,.087,.085]],pants)
		part(hip,s*.091,-.214,0,.027,.169,.145,pants,false)
		var knee=joint(hip,0,-.409,0)
		knees.append(knee)
		part(knee,0,0,0,.178,.174,.178,pants)
		cloth(knee,[[.01,.087,.084],[-.13,.089,.092],[-.286,.073,.075],[-.36,.083,.086],[-.394,.07,.07]],pants)
		# Work boots for the crew; trainers or leather shoes for residents.
		var shoe=BOOT if crew else ["2a211c","3b3f45","4a3a2e","23252a"][variant%4]
		var sole="201f1e" if crew or variant%2==1 else "c9c2b4"
		part(knee,0,-.399,0,.148,.176 if crew else .12,.179,shoe)
		part(knee,0,-.439,-.054,.151,.133 if crew else .11,.28 if crew else .272,shoe)
		part(knee,0,-.49,-.045,.154,.034,.25 if crew else .262,sole,false)
		var arm=joint(trunk,(width+.028)*s,.458,0)
		arms.append(arm)
		part(arm,0,-.008,0,.15 if crew else .136,.16,.168 if crew else .15,sleeve)
		if crew:
			# Reinforced sleeve pocket, button flap and reflective band.
			part(arm,s*.069,-.143,0,.034,.127,.118,shirt,false)
			part(arm,s*.081,-.101,0,.021,.04,.125,CANVAS,false)
			part(arm,s*.092,-.107,0,.009,.012,.012,STRAP)
			cloth(arm,[[-.215,.074,.081],[-.236,.073,.079]],"d5cfba")
		cloth(arm,[[0,.079,.089],[-.12,.08,.094],[-.251,.065,.068],[-.293,.068,.071]],sleeve)
		var elbow=joint(arm,0,-.281,0)
		elbows.append(elbow)
		part(elbow,0,0,0,.134,.138,.143,sleeve)
		cloth(elbow,[[.01,.068,.07],[-.087,.073,.078],[-.144,.062,.063],[-.218,.049,.05],[-.249,.055,.052]],sleeve)
		if outer=="sweater":
			cloth(elbow,[[-.2,.052,.053],[-.24,.056,.054]],sleeve)
		part(elbow,0,-.242,0,.107,.049,.112,"51473b")
		if crew and s<0:
			part(elbow,-.053,-.242,0,.023,.052,.054,"24292a")
			part(elbow,-.061,-.242,0,.019,.04,.04,"8b9994")
		var hand_mat=StandardMaterial3D.new()
		hand_mat.albedo_color=Color(skin)
		var hand=shape(elbow,preload("res://people/right.obj") if s>0 else preload("res://people/left.obj"),hand_mat)
		hand.rotation=Vector3(-.72,0,-.25*s)
		hand.position.y=-.248
		arm.rotation.z=.086*s
	if npc and carries and not crew and not seated:
		war_load()
	if activity!="": activity_props()
	animate(0,0)

func scarf(color):
	# A single continuous drape around the crown, jaw and shoulders. The front
	# opening narrows at forehead and chin, leaving the face unobstructed.
	var rows=[
		[.163,.006,.008,0.0],[.151,.053,.08,0.0],[.112,.089,.117,0.0],
		[.075,.102,.127,0.0],[.062,.104,.129,.37],[.042,.105,.131,.60],
		[.007,.106,.133,.69],[-.046,.108,.13,.65],[-.089,.106,.129,.51],
		[-.11,.107,.128,.31],[-.128,.112,.128,0.0],[-.16,.124,.133,0.0],
		[-.188,.141,.15,0.0],[-.213,.162,.148,0.0]]
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(1,rows.size()):
		for i in 42:
			for k in [0,1,2,1,3,2]:
				var r=rows[row-1+int(k/2)]
				var u=(i+k%2)/42.0
				var a=lerpf(-PI+r[3],PI-r[3],u)
				var fold=1+(.008+.035*maxf(0,-r[0]*6))*sin(a*9+row*.36)
				var shift=.12*maxf(0,-r[0]-.09)
				var slope=clampf((r[0]-.067)*12.,-.06,1.)
				st.set_normal(Vector3(sin(a),slope,cos(a)).normalized())
				st.set_uv(Vector2(u,r[0]))
				st.add_vertex(Vector3(sin(a)*r[1]*fold+shift,r[0],cos(a)*r[2]*fold-.008))
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://fabric.gdshader")
	mat.set_shader_parameter("dye",Color(color))
	shape(head,st.commit(),mat)
	for i in 3:
		var wrap=joint(trunk,0,.536-i*.028,.0)
		wrap.rotation.z=.12-i*.105
		cloth(wrap,[[.048,.13,.135],[.016,.161+i*.015,.16],[-.02,.16+i*.016,.17],[-.04,.132,.155]],color)

func headwear():
	if identity.style==1:
		scarf(["d5c9b2","754635","455468","b09177"][variant%4])
		return
	part(head,0,.061,.011,.183,.188,.201,hair)
	part(head,0,.006,.071,.168,.185,.109,hair)
	for s in [-1,1]:
		part(head,s*.075,.035,-.005,.037,.127,.126,hair)
	if identity.gender==1 and not crew and variant%8==3:
		# An older neighbour: short grey beard and moustache.
		part(head,0,-.092,-.06,.1,.06,.085,hair)
		part(head,0,-.044,-.09,.058,.014,.02,hair)
	if identity.gender!=1:
		part(head,0,-.029,.124,.124,.102,.107,"35251e")
		for i in 8:
			part(head,.006*sin(i*1.6),-.067-i*.028,.125,.061-i*.005,.065,.055,hair)
	if identity.style==0:
		var cap=BLUE if crew else "4b5345"
		part(head,0,.078,.002,.215,.177,.232,cap)
		part(head,0,.044,-.111,.199,.018,.156,cap).rotation.x=-.14
		if crew: Profile.badge(head,Vector3(0,.089,-.118),.088,PI)

func uniform():
	if identity.style!=1:
		cloth(trunk,[[.492,.137,.134],[.545,.112,.111],[.575,.111,.113]],NAVY)
	for s in [-1,1]:
		part(trunk,s*.16,.493,0,.061,.137,.308,NAVY).rotation.z=-.22*s
		part(trunk,s*.179,.361,.095,.047,.32,.107,STRAP).rotation.z=.15*s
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
		part(pack,s*.155,.003,.138,.016,.28,.013,NAVY,false)
		part(pack,s*.104,-.158,.183,.034,.089,.017,STRAP,false)
		part(pack,s*.104,-.143,.194,.044,.032,.011,"838781",false)
		part(trunk,s*.167,.413,.071,.056,.23,.166,NAVY)

func local_clothes(shirt,outer="",sleeve="",width=.207):
	if variant in [2,4] and identity.gender!=1:
		cloth(trunk,[[-.736,.288,.245],[-.407,.254,.192],[-.05,.235,.17],[.17,.205,.157]],shirt)
		# Geometric diamond embroidery on the bib and sleeve cuffs.
		for column in range(-2,3):
			for row in range(3-abs(column)):
				part(trunk,column*.036,.411-row*.037,-.17,.022,.022,.009,"d2a35a",false).rotation.z=PI/4
		for i in 3:
			cloth(trunk,[[-.66+i*.027,.291,.247],[-.651+i*.027,.291,.247]],"ce995a")
	elif outer=="jilbab":
		# A long buttoned coat over trousers, closed to the collar.
		var rings=[[-.08,.236,.172],[.14,width*.94+.012,.154],[.28,width+.014,.165],[.42,width+.022,.172],[.5,width+.026,.144],[.552,.128,.108],[.575,.104,.1]]
		if not seated: rings=[[-.79,.27,.236],[-.44,.25,.2]]+rings
		cloth(trunk,rings,sleeve)
		for i in (6 if seated else 11):
			part(trunk,0,.47-i*.085,-(.174 if i<7 else .19+(i-7)*.013),.016,.016,.01,"14110f")
		part(trunk,0,.02,0,.48,.03,.36,sleeve)
	else:
		if outer=="sweater":
			# Ribbed hem and crew neck with a shirt collar showing.
			cloth(trunk,[[-.09,.226,.162],[-.03,.224,.158]],sleeve)
			cloth(trunk,[[.53,.13,.112],[.567,.112,.104]],sleeve)
			cloth(trunk,[[.556,.104,.1],[.592,.098,.094]],"d8d3c6")
		else:
			cloth(trunk,[[.499,.137,.131],[.57,.108,.107]],"3a3933")
			part(trunk,0,.234,-.159,.015,.52,.014,"404341",false)
			for i in 5: part(trunk,0,.09+i*.084,-.17,.015,.015,.012,"ccbe9e")
		if identity.gender==1:
			# Belt and buckle.
			part(trunk,0,.045,0,.44,.034,.305,"2b211b")
			part(trunk,0,.045,-.152,.038,.03,.012,"a3967a",false)
		if outer=="jacket":
			# An open zip jacket: collar, zip line, pockets and a hem band.
			cloth(trunk,[[-.09,.24,.176],[.0,.234,.17],[.14,width*.94+.016,.162],[.28,width+.018,.173],[.42,width+.028,.18],[.495,width+.032,.152],[.535,.152,.126]],sleeve)
			cloth(trunk,[[.5,.155,.13],[.6,.128,.12]],sleeve)
			cloth(trunk,[[-.09,.242,.178],[-.05,.24,.176]],Color(sleeve).darkened(.25).to_html(false))
			part(trunk,0,.21,-.178,.012,.6,.012,"18171a",false)
			for side in [-1,1]:
				part(trunk,side*.12,.08,-.17,.11,.012,.02,"18171a",false).rotation.y=side*.28

func war_load():
	# Wartime: water in jerrycans and flour from the distributions are
	# carried home on foot.
	var kind=["", "can_down", "", "sack_down", "can", "sack"][variant%6]
	if kind=="": return
	load_kind=kind
	if kind=="can": carried=joint(elbows[1],0,-.27,0)
	elif kind=="sack": carried=joint(trunk,0,.17,-.29)
	else: carried=joint(model,0,0,0)
	carried.visible=preload("res://block.gd").wartime
	if kind.begins_with("can"):
		var at=Vector3(0,-.19,.02) if kind=="can" else Vector3(.33,.18,.06)
		part(carried,at.x,at.y,at.z,.15,.34,.27,"d6ab2c",false)
		part(carried,at.x,at.y+.19,at.z+.06,.05,.05,.05,"2c5b8a")
		part(carried,at.x,at.y+.185,at.z-.04,.03,.03,.12,"c49c28",false)
	else:
		var at=Vector3.ZERO if kind=="sack" else Vector3(-.32,.2,-.04)
		# A 25 kg woven flour sack with a printed band, tied at the neck.
		var sack=joint(carried,at.x,at.y,at.z)
		if kind=="sack_down": sack.rotation=Vector3(.1,.3,.14)
		var tall=.26 if kind=="sack" else .4
		part(sack,0,0,0,.4,tall,.22,"e3ded0",false)
		for e in [-1,1]: part(sack,0,e*tall*.5,0,.4,.06,.22,"e3ded0")
		part(sack,0,tall*.08,-.111 if kind=="sack" else .111,.3,.07,.004,"4f86c6",false)

func activity_props():
	match activity:
		"read":
			# A newspaper held open in both hands, or a small book.
			var paper=joint(trunk,0,.27,-.34)
			paper.rotation.x=-.9
			if seat>.5:
				part(paper,0,0,0,.52,.36,.006,"e8e3d6",false)
				part(paper,-.13,.05,-.004,.2,.12,.002,"5c5c58",false)
			else:
				part(paper,0,0,0,.3,.21,.03,"2f5a43",false)
				part(paper,0,0,-.016,.28,.19,.004,"ece5d0",false)
		"sweep":
			var broom=joint(elbows[1],0,-.25,0)
			broom.rotation.x=.9
			part(broom,0,-.35,0,.026,1.2,.026,"8a6a43",false)
			part(broom,0,-.96,0,.28,.12,.07,"2f3a5a",false)
		"cook":
			var spoon=joint(elbows[1],0,-.25,0)
			spoon.rotation.x=.4
			part(spoon,0,-.14,0,.018,.34,.018,"a07a4c",false)

func pose():
	# Indoor activities layered over the breathing, glances and weight shifts.
	var t=Time.get_ticks_msec()*.001+variant*2.3
	var busy=1-gesture
	model.position.y=0
	match activity:
		"cook":
			arms[1].rotation.x=1.0
			arms[1].rotation.z=.12+.16*sin(t*3.1)*busy
			elbows[1].rotation.x=1.0+.2*cos(t*3.1)*busy
			arms[0].rotation.x=.55
			elbows[0].rotation.x=1.05
			trunk.rotation.x-=.1
			head_base.x-=.36*busy
		"sit","read":
			var hip=seat+.03
			model.position.y=hip-.92
			var a=acos(clampf((hip-.49)/.41,-1,1))
			for i in 2:
				hips[i].rotation=Vector3(a,0,.05*(1 if i==1 else -1))
				knees[i].rotation.x=-a+.08
				arms[i].rotation.x=.42
				elbows[i].rotation.x=.75
			if activity=="read":
				for i in 2:
					arms[i].rotation.x=.62
					elbows[i].rotation.x=1.3
					arms[i].rotation.z=-.18*(1 if i==1 else -1)
				head_base.x-=.42*busy
				trunk.rotation.x-=.06
		"hug":
			# Sitting on a mattress with the knees drawn up.
			model.position.y=seat+.05-.92
			for i in 2:
				hips[i].rotation=Vector3(2.35,0,.1*(1 if i==1 else -1))
				knees[i].rotation.x=-2.35
				arms[i].rotation.x=.95
				arms[i].rotation.z=.05*(1 if i==1 else -1)
				elbows[i].rotation.x=.7
			trunk.rotation.x-=.14
			head_base.x-=.12*busy
		"sweep":
			var stroke=sin(t*1.8)*busy
			arms[1].rotation.x=.55
			arms[0].rotation.x=.75
			elbows[1].rotation.x=.35
			elbows[0].rotation.x=.9
			for i in 2: arms[i].rotation.z=.25*stroke
			trunk.rotation.x-=.2*busy
			trunk.rotation.y=.25*stroke
			head_base.x-=.3*busy
		"lean":
			# Hands resting on the counter top.
			for i in 2:
				arms[i].rotation.x=.5
				elbows[i].rotation.x=.85
			trunk.rotation.x-=.06
		"browse":
			if gait<.1:
				var reach=smoothstep(.6,1.,sin(t*.7))*busy
				arms[1].rotation.x=-.07+1.35*reach
				elbows[1].rotation.x=.2+.25*reach
				head_base.x+=.12*reach
	head.rotation=Vector3(head_base.x,head_base.y,head.rotation.z)
