extends "res://walker.gd"

# A fictional civilian wardrobe, cut on the game's existing skinned meshes.
# The shared cloth shader stitches the details to their moving surfaces.
const UNIFORM=preload("res://hospital/staff.gdshader")
# Outer, trim, trousers, footwear, palette index.
const FABRICS={
	"receptionist":["763d50","d6b69b","3e343d","453633",0],
	"pharmacist":["d5d9d3","335475","304051","372d2b",1],
	"nurse":["257f81","9ddbd4","236a71","dfdfd7",2],
	"gardener":["65724b","b69765","73614b","48382d",3],
	"driver":["314361","9dacb4","3e4756","352c26",4]
}
var role=""
var task_clip=""
var task_blend=0.
var sweeping=1.
var reply_left=0.
var speech_level=-1.
var smile=0.
var contact=0.
var line_time=0.
var question_at=0.
var glance_at=0.
var listening=0.
var head_accent=Vector2.ZERO
var shaft
var brush

func outfit():
	var look=super.outfit()
	var palette=FABRICS[role]
	var dye=look[2]
	look[1]=["jacket","trousers","shoes"]
	match role:
		"receptionist":
			look[1].append("hijab")
			dye.hijab="dbbaa2"
		"pharmacist":
			look[1].append("hair_short")
		"nurse":
			look[1].append("hijab")
			dye.hijab="dce3d6"
		"gardener":
			look[1].append_array(["hair_short","beard","cap"])
			dye.cap="a38b66"
		"driver":
			look[1].append_array(["hair_short","beard"])
	dye.jacket=palette[0]
	dye.base_layer=palette[1] if role=="pharmacist" else "283849"
	dye.trousers=palette[2]
	dye.shoes=palette[3]
	dye.denim=false
	return look

func rebuild():
	super.rebuild()
	if role in ["receptionist","nurse"]:
		# The hospital cut shares the same skin, bone order and cloth UVs.
		var sample=preload("res://models/hospital/scarf.glb").instantiate()
		figure.parts.hijab.mesh=sample.find_child("hijab",true,false).mesh
		sample.free()
		var drape=figure.parts.hijab.material_override.duplicate()
		drape.set_shader_parameter("pattern",8)
		drape.set_shader_parameter("accent",Color("844439" if role=="receptionist" else "70948f"))
		figure.parts.hijab.material_override=drape
	var material=ShaderMaterial.new()
	material.shader=UNIFORM
	material.set_shader_parameter("fabric_scan",preload("res://textures/fabric/weave.png"))
	var palette=FABRICS[role]
	material.set_shader_parameter("dye",Color(palette[0]))
	material.set_shader_parameter("trim",Color(palette[1]))
	material.set_shader_parameter("cut",palette[4])
	var skel=figure.skeleton
	material.set_shader_parameter("neck_y",1.-skel.get_bone_global_rest(figure.bone.neck_01).origin.y)
	material.set_shader_parameter("belt_y",1.-skel.get_bone_global_rest(figure.bone.pelvis).origin.y)
	figure.parts.jacket.material_override=material
	# Simulate occlusion inside the mouth under the bright courtyard sky.
	var teeth=figure.parts.teeth.material_override
	teeth.albedo_color=Color("927f72")
	teeth.roughness=.85
	teeth.metallic_specular=.085
	# At distance, use the standard cloth material in the same colour.
	task_clip={"receptionist":"lean","pharmacist":"reach","nurse":"browse"}.get(role,"")

func begin_line(subtitle:String):
	speech_level=-1.
	line_time=0.
	listening=0.
	glance_left=0.
	gaze_wait=2.35+.09*variant
	# Keep the eyes on the visitor at the start of the reply. Rania
	# glances down at the postcard and Samir at the pen on his counter.
	glance_at=0.
	if role=="receptionist" and subtitle.contains("خلّيني أشوف"): glance_at=.51
	if role=="pharmacist" and subtitle.contains("الخيط"): glance_at=.68
	var mark=subtitle.find("؟")
	question_at=float(mark+1)/subtitle.length() if mark>=0 else 0.
	# A speaking beat with room for breaths at punctuation. The player
	# keeps control of the subtitle after the worker finishes a sentence.
	var words=subtitle.split(" ",false).size()
	var pauses=subtitle.count("،")+subtitle.count(".")+subtitle.count("؟")
	reply_left=clampf(words*.35+pauses*.22,1.3,8.5) if words>0 else 3.8
	talking=true

func end_line():
	speech_level=-1.
	reply_left=0.
	talking=false

func speech():
	var level=speech_level if speech_level>=0. else super.speech()*smoothstep(0.,.21,reply_left)
	# Compress loud vowels gently. The rig's full-open pose moves
	# the lower incisors 29 mm, well past conversational articulation.
	return level/(1.+1.48*level)

func pose_actor(dt,carrying):
	if talking:
		line_time+=dt
		reply_left-=dt
		if reply_left<=0.: end_line()
	# A visitor interrupts a task. Keep the gardener's hands on his
	# broom and ease its movement to a stop as he turns to the player.
	if role=="gardener":
		sweeping=move_toward(sweeping,0. if attention!=null else .77,dt*1.9)
		act_time-=dt*(1.-sweeping)
	elif task_clip!="":
		var cycle=fposmod(idle_time+variant*1.63,9.5+variant*.23)
		var work=smoothstep(.0,.85,cycle)*(1.-smoothstep(3.,4.1,cycle))
		if attention!=null or talking: work=0.
		task_blend=move_toward(task_blend,work,dt*2.7)
	super.pose_actor(dt,carrying)

func track_attention(dt,walking):
	# The dialogue lens sits above one shoulder. Ease the gaze near
	# the lens while the subtitle is held, then back to the visitor.
	var visitor=attention
	var engaged=visitor is Vector3 and is_inside_tree() and get_parent().get("speaker")==role
	contact=move_toward(contact,1. if engaged else 0.,dt*3.8)
	if contact>0. and visitor is Vector3 and is_inside_tree():
		var camera=get_viewport().get_camera_3d()
		if camera: attention=visitor.lerp(camera.global_position,.88*contact)
		if talking and glance_at>0. and line_time>=glance_at:
			glance_at=0.
			glance=Vector2(.084 if role=="pharmacist" else -.047,-.245)
			glance_left=.54
		if talking and reply_left<.67:
			# Return eye contact as a sentence ends.
			gaze_wait=maxf(gaze_wait,.84)
	super.track_attention(dt,walking)
	attention=visitor

func animate_gesture(dt):
	# Fold the expression into the existing pose. One face update and
	# one skeleton commit, even for the current speaker.
	if contact<=0. and attention==null and smile<=0.:
		super.animate_gesture(dt)
		return
	gesture=move_toward(gesture,1. if talking else 0.,dt*3.)
	var tilt=0.
	var nod=0.
	var warmth=.105 if attention!=null else 0.
	if contact>0.:
		var side=1. if variant%2 else -1.
		if talking:
			# Match a slight head lift to the question mark's position
			# in the line, using the recorded duration when available.
			var progress=line_time/maxf(.01,line_time+reply_left)
			var ask=0.
			if question_at>0.:
				ask=1.-smoothstep(.0,.18,absf(progress-question_at+.066))
			var ending=1.-smoothstep(.02,.58,reply_left)
			nod=.044*ask-.021*sin(PI*ending)
			tilt=side*(.014+.046*ask)
			warmth+=.11*ask+.052*ending
		else:
			listening+=dt
			# A small acknowledgment as the voice stops. Stay attentive
			# if the player takes their time reading.
			var settle=1.-smoothstep(.0,.31,absf(listening-.31))
			nod=-.044*settle
			tilt=side*(.021+.019*settle)
			warmth+=.088+.087*settle
		# Ease between expressions even when a line is advanced early.
		head_accent=head_accent.move_toward(Vector2(nod,tilt),dt*.43)
		head.rotation=Vector3(
			head_base.x+contact*head_accent.x,
			head_base.y+.027*gesture*sin(line_time*2.7),
			weight*.021+contact*head_accent.y)
	else:
		head_accent=Vector2.ZERO
	smile=move_toward(smile,warmth,dt*.57)
	# A smile slightly narrows the eyelids. Preserve the full blink
	# and the original voice-driven jaw envelope.
	var lids=lerpf(blink_amount,1.,smile*.32+contact*.067)
	figure.face(speech(),lids,smile)
	finish_pose()

func activity_props():
	if activity!="sweep": return
	broom=joint(figure,0,0,0)
	shaft=part(broom,0,0,0,.026,1.4,.026,"996f46",false)
	brush=joint(broom,0,0,0)
	part(brush,0,.024,0,.32,.052,.065,"bd8851",false)
	part(brush,0,-.045,0,.313,.09,.055,"6a5237",false)

# Keep the broom head in contact with the path as the grip rises
# and falls. The shaft continues above the upper hand.
func hold_broom():
	var top=palm("l")
	var down=(palm("r")-top).normalized()
	var along=Vector3(down.x,minf(down.y,-.75),down.z).normalized()
	var side=along.cross(Vector3.FORWARD).normalized()
	var length=(top.y-.09)/-along.y
	brush.position=top+along*length
	shaft.basis=Basis(side,-along,side.cross(-along)).scaled_local(Vector3(.026,length+.115,.026))
	shaft.position=top+along*((length-.115)*.5)

func finish_pose():
	if role=="gardener":
		# This elder's arm is shorter than the source rig's. Carry the
		# lower grip forward so the shaft clears his knees and coat.
		var arm=figure.bone.upperarm_r
		var shoulder=figure.skeleton.get_bone_parent(arm)
		figure.turn_bone(arm,figure.global_rest_basis(shoulder),0.,.34,0.)
		head.rotation.x-=.73*sweeping
	if task_blend>.001:
		# Transfer the upper body only. The feet stay planted behind
		# the counter while a worker leans or reaches for a packet.
		var sample_time=act_time
		if task_clip=="reach":
			sample_time=.5+.4*sin(act_time*1.65)
		figure.blend(task_clip,sample_time,task_blend,ARMS+TORSO)
		head.rotation.x-=.21*task_blend
	super.finish_pose()
