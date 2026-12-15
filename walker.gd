extends CharacterBody3D

# A person in the city: the player or a resident. Who they are (identity,
# crew or not, variant) picks a rigged body and its clothes (figure.gd);
# what they are doing (walking pace, talking, carrying, sitting, cooking...)
# picks and blends motion-capture clips. Feet keep pace with the ground:
# the walk, jog and sprint cycles share one phase and their blend follows
# the real speed. Standing people breathe, shift their weight and glance
# around; heads hold steady and turn to whoever comes close.

const Profile=preload("res://profile.gd")
const Figure=preload("res://figure.gd")
const BLUE="0078bc"
const NAVY="124879"
const BOOT="332821"
const HAIR="271e1b"
# Kept for code that read the old procedural joints; the rigged figure has
# no such nodes.
var hips=[]
var knees=[]
var arms=[]
var elbows=[]
var eyes=[]
var phase=0.0
var trunk
var materials={}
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
var hair=HAIR
var seated=false
# Indoor residents: what they are doing, and the height they sit at.
var activity=""
var seat=.45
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
var figure
var idle_time=0.0
var act_time=0.0
var talk_time=0.0
var walk_clip="walk"
var broom
var base_pose=[]
var base_pelvis=Vector3.ZERO

const ARMS=["clavicle_l","upperarm_l","lowerarm_l","hand_l","clavicle_r","upperarm_r","lowerarm_r","hand_r"]
const RIGHT_ARM=["clavicle_r","upperarm_r","lowerarm_r","hand_r"]
const TORSO=["spine_01","spine_02","spine_03"]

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
		mat.roughness=0.85
		materials[color]=mat
	mesh.material_override=materials[color]
	mesh.position=Vector3(x,y,z)
	mesh.scale=Vector3(w,h,d)
	p.add_child(mesh)
	return mesh

func animate(dt,pace,carrying=false):
	if dt>0:
		gait=move_toward(gait,pace,dt*(3.2 if pace>gait else 4.5))
		idle_time+=dt
		act_time+=dt
		talk_time+=dt
	else:
		gait=pace
	if figure==null: return
	var walking=clampf(gait/.45,0,1)
	var clock=Time.get_ticks_msec()*.001+variant*1.37
	var blink=absf(fposmod(clock,4.33+variant*.21)-2.17)
	# Locomotion: idle, walk, jog and sprint placed at their own ground
	# speeds; the cycle advances by distance so the feet do not slide.
	var sw=Figure.clip_speed(walk_clip)
	var sj=Figure.clip_speed("jog")
	var ss=Figure.clip_speed("sprint")
	var a=walk_clip
	var b="jog"
	var mix=0.0
	var cycle=sw*Figure.clip_length(walk_clip)
	if gait>sj:
		a="jog"
		b="sprint"
		mix=clampf((gait-sj)/(ss-sj),0,1)
		cycle=lerpf(sj*Figure.clip_length("jog"),ss*Figure.clip_length("sprint"),mix)
	elif gait>sw:
		mix=(gait-sw)/(sj-sw)
		cycle=lerpf(cycle,sj*Figure.clip_length("jog"),mix)
	var rate=gait/maxf(cycle,.1)
	phase=fmod(phase+dt*rate*TAU,TAU*8.)
	var cyc=fmod(phase,TAU)/TAU
	figure.blend("idle",idle_time,1.)
	figure.blend(a,cyc*Figure.clip_length(a),minf(1.,gait/sw))
	if mix>0: figure.blend(b,cyc*Figure.clip_length(b),mix)
	# Weight shifts while standing: lean into one hip now and then.
	if dt>0:
		weight_timer-=dt
		if weight_timer<=0:
			weight_timer=randf_range(3.5,9.)
			weight_target=[-1.,-.6,0.,.6,1.][randi()%5]
		weight=move_toward(weight,weight_target,dt*.55)
	var hauling=load_kind=="can" and carried!=null and carried.visible
	var hugging=carrying or (load_kind=="sack" and carried!=null and carried.visible)
	if hauling: figure.blend("carry_can",0.,1.,RIGHT_ARM+TORSO)
	elif hugging: figure.blend("carry_sack",0.,1.,ARMS+TORSO)
	var still=1.-walking
	if activity!="" and is_inside_tree(): figure.rest_skirts_on(global_position.y+.005)
	if activity in ["sit","read","hug"]:
		figure.blend(activity,act_time,1.)
		if activity=="sit": figure.blend("sit_talk",talk_time,gesture)
	elif activity!="":
		figure.blend(activity,act_time,still)
	elif not hauling and not hugging:
		figure.blend("talk",talk_time,gesture*still)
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
	head_base=Vector2(look.y,look.x)
	if activity in ["read","cook"] and gesture<.5: head_base.x=look.y*.3
	head.rotation=Vector3(head_base.x,head_base.y,0)
	base_pose=figure.rot.duplicate()
	base_pelvis=figure.pelvis_pos
	figure.face(speech(),1.-smoothstep(.0,.081,blink))
	finish_pose()
	if broom: hold_broom()

func speech():
	var v=face.get_shader_parameter("speech_open") if face else null
	return float(v) if v!=null else 0.

# The head turn goes on last, over whatever the clips did.
func finish_pose():
	if figure==null or base_pose.is_empty(): return
	figure.rot=base_pose.duplicate()
	figure.pelvis_pos=base_pelvis
	figure.look(head.rotation.y,head.rotation.x,head.rotation.z)
	figure.commit()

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
	animate_gesture(dt)

func animate_gesture(dt):
	var t=Time.get_ticks_msec()*.001+variant
	gesture=move_toward(gesture,1.0 if talking else 0.0,dt*3)
	# Nods and small turns while speaking, on top of the steadied head.
	head.rotation.x=head_base.x+.05*gesture*sin(t*4.9)*maxf(0,sin(t*1.3))
	head.rotation.y=head_base.y+.07*gesture*sin(t*.83)
	if figure:
		figure.face(speech(),figure.body.get_blend_shape_value(figure.blink_shape) if figure.blink_shape>=0 else 0.)
	finish_pose()

# Who this is decides the body and the clothes.
func outfit():
	var g=identity.gender
	var style=identity.style
	var older=not crew and ((g==1 and variant%8==3) or (g==0 and style==1 and variant%7==5))
	var body=["woman","man","nonbinary"][g]
	if older: body="elder_man" if g==1 else "elder_woman"
	var wear=[]
	var colours={}
	skin=identity.TONES[identity.tone]
	colours.body=skin
	colours.eyes=["3a2414","2a1c12","4a3520","35402a"][variant%4]
	hair=HAIR if crew else ["271e1b","1d1816","3a2a20","2b201a","241c18"][variant%5]
	if older: hair="8d8780"
	colours.brows=Color(hair).get_luminance()*.6+.05
	var hair_kind="hair_long" if g==0 else "hair_short"
	if style==1:
		wear.append("kufiya" if g==1 else ("hijab_crew" if crew else "hijab"))
		colours.hijab=["d5c9b2","754635","455468","b09177","1d1c20","5b5a40"][variant%6]
		colours.hijab_crew=["1d2a44","3a3f4a","d5c9b2"][variant%3]
		colours.kufiya="e6e1d4"
	else:
		wear.append(hair_kind)
		if style==0:
			wear.append("cap")
			colours.cap=BLUE if crew else ["4b5345","2c2f36","6b5d4a"][variant%3]
	if g==1 and (older or (variant%3!=1 if not crew else variant%2==0)): wear.append("beard")
	for k in ["hair_short","hair_long","beard"]: colours[k]=hair
	colours.grey=1. if older else 0.
	if crew:
		wear+=["shirt","vest","trousers","boots","pack"]
		colours.shirt=BLUE
		colours.vest=NAVY
		colours.trousers="38434a"
		colours.denim=false
		colours.boots=BOOT
		colours.pack=NAVY
	else:
		var shirt=["a29780","606c72","823d34","dcc59b","51665c","454459"][variant%6]
		var outer=""
		# January in Gaza runs from about 10 to 18 C: most people on the
		# street wear a jacket, a sweater or, for many women, a long coat
		# (jilbab) or an embroidered thobe.
		if body=="elder_man": outer="jalabiya" if variant%2==1 else "jacket"
		elif g==1: outer=["jacket","sweater","jacket","jacket","sweater","jacket","sweater","jacket"][variant%8]
		elif g==0 and style==1: outer="thobe" if variant in [2,4] or (older and variant%2==0) else "jilbab"
		else: outer=["jacket","sweater","shirt"][variant%3]
		wear.append(outer)
		# Long dresses hang clear of the legs, which they hide.
		if not outer in ["jilbab","thobe","jalabiya"]: wear.append("trousers")
		wear.append("shoes")
		colours.shirt=shirt
		colours.sweater=["5d4a3c","606c72","3f4a52","6e6658"][variant%4]
		colours.jacket=["2b2724","4f5340","3c4048","5a4636"][variant%4]
		colours.jilbab=["2d2f38","3a3230","24272b","4a4038"][variant%4]
		colours.thobe=["1b1a1d","20263a","2a1e1c"][variant%3]
		colours.accent=["a3192a","8c1424","b5452b"][variant%3]
		colours.jalabiya=["b8b0a0","8a8578","5a5f66","d8d2c4"][variant%4]
		colours.trousers=["3d3731","364048","635142","2e3440"][variant%4]
		colours.denim=variant%2==0
		colours.shoes=["2a211c","3b3f45","4a3a2e","23252a"][variant%4]
	return [body,wear,colours]

func rebuild():
	if model: model.queue_free()
	carried=null
	broom=null
	load_kind=""
	var look_out=outfit()
	figure=Figure.new()
	model=figure
	add_child(figure)
	figure.setup(look_out[0],look_out[1],look_out[2])
	walk_clip="walk_calm" if (variant%2==1 and not crew) or look_out[0].begins_with("elder") else "walk"
	face=figure.skin_material
	head=joint(figure,0,1.6,0)
	trunk=head
	figure.position.y=seat_offset()
	if crew: badges()
	if npc and carries and not crew and not seated:
		war_load()
	if activity!="": activity_props()
	animate(0,0)

# Sitting clips are lowered or raised so the hips meet the seat.
func seat_offset():
	if not activity in ["sit","read","hug"]: return 0.
	figure.reset_pose()
	figure.blend(activity,0.,1.)
	figure.commit()
	var hips_at=figure.bone_point("pelvis").y
	return (seat+(.1 if activity=="hug" else .09))-hips_at

func pose_still(clip,overlay="",only=[]):
	figure.reset_pose()
	figure.blend(clip,0.,1.)
	if overlay!="": figure.blend(overlay,0.,1.,only)
	figure.commit()

func badges():
	# Garment surfaces are found on the rest-pose meshes, so place the
	# badges with the figure at rest.
	figure.reset_pose()
	figure.commit()
	var chest=figure.bone_point("spine_03").y+.17
	for spot in [["vest",Vector3(.085,chest,0),Vector3(0,0,-1),"spine_03",.11,PI],
			["pack",Vector3(0,chest-.12,0),Vector3(0,0,1),"spine_03",.2,0.],
			["cap",Vector3(0,figure.bone_point("head").y+.1,0),Vector3(0,0,-1),"head",.075,PI]]:
		if not spot[0] in figure.worn: continue
		var at=figure.surface_point(spot[0],spot[1],spot[2])+spot[2]*.004
		var anchor=Node3D.new()
		figure.attach(spot[3],anchor,Transform3D(Basis(),at))
		Profile.badge(anchor,Vector3.ZERO,spot[4],spot[5])

func palm(side):
	return (figure.bone_point("hand_"+side)+figure.bone_point("middle_01_"+side))*.5

func war_load():
	# Wartime: water in jerrycans and flour from the distributions are
	# carried home on foot.
	var kind=["", "can_down", "", "sack_down", "can", "sack"][variant%6]
	if kind=="": return
	load_kind=kind
	if kind=="can":
		pose_still("idle","carry_can",RIGHT_ARM+TORSO)
		carried=Node3D.new()
		figure.attach("hand_r",carried,Transform3D(Basis(),palm("r")))
	elif kind=="sack":
		pose_still("idle","carry_sack",ARMS+TORSO)
		carried=Node3D.new()
		var front=(palm("l")+palm("r"))*.5+Vector3(0,.06,.05)
		figure.attach("spine_03",carried,Transform3D(Basis(),front))
	else:
		carried=joint(figure,0,0,0)
	carried.visible=preload("res://block.gd").wartime
	if kind.begins_with("can"):
		var at=Vector3(0,-.19,0) if kind=="can" else Vector3(.33,.18,.06)
		jerrycan(carried,at)
	else:
		var at=Vector3.ZERO if kind=="sack" else Vector3(-.32,.2,-.04)
		# A 25 kg woven flour sack with a printed band, tied at the neck.
		var sack=joint(carried,at.x,at.y,at.z)
		if kind=="sack_down": sack.rotation=Vector3(.1,.3,.14)
		var tall=.26 if kind=="sack" else .4
		part(sack,0,0,0,.4,tall,.22,"e3ded0",false)
		for e in [-1,1]: part(sack,0,e*tall*.5,0,.4,.06,.22,"e3ded0")
		part(sack,0,tall*.08,-.111 if kind=="sack" else .111,.3,.07,.004,"4f86c6",false)

func jerrycan(parent,at):
	# A 20 litre jerrycan: yellow plastic, a moulded handle and blue cap.
	part(parent,at.x,at.y,at.z,.15,.34,.27,"d6ab2c",false)
	part(parent,at.x,at.y+.19,at.z+.06,.05,.05,.05,"2c5b8a")
	part(parent,at.x,at.y+.185,at.z-.04,.03,.03,.12,"c49c28",false)

func activity_props():
	match activity:
		"read":
			pose_still("read")
			var paper=Node3D.new()
			var centre=(palm("l")+palm("r"))*.5+Vector3(0,.04,-.02)
			var eye=figure.bone_point("head")+Vector3(0,.08,0)
			var frame=Transform3D(Basis.looking_at(eye-centre,Vector3.UP),centre)
			figure.attach("hand_l",paper,frame)
			if seat>.5:
				part(paper,0,0,0,.52,.36,.006,"e8e3d6",false)
				part(paper,-.13,.05,.004,.2,.12,.002,"5c5c58",false)
			else:
				part(paper,0,0,0,.3,.21,.03,"2f5a43",false)
				part(paper,0,0,.016,.28,.19,.004,"ece5d0",false)
		"sweep":
			broom=joint(figure,0,0,0)
			part(broom,0,-.6,0,.026,1.2,.026,"8a6a43",false)
			part(broom,0,-1.2,0,.28,.12,.07,"2f3a5a",false)
		"cook":
			pose_still("cook")
			var spoon=Node3D.new()
			figure.attach("hand_r",spoon,Transform3D(Basis(),palm("r")))
			part(spoon,0,-.14,0,.018,.34,.018,"a07a4c",false)

# The broom runs from the upper hand through the lower one to the floor.
func hold_broom():
	var top=palm("l")
	var low=palm("r")
	var down=(low-top).normalized()
	var x=down.cross(Vector3.FORWARD).normalized()
	if x.length()<.1: x=Vector3.RIGHT
	broom.transform=Transform3D(Basis(x,-down,x.cross(-down)).orthonormalized(),top-down*.1)

func pose():
	pass
