extends Node3D

# The curb is local +Z. One shared clock drives a camera move, the body,
# the hands and the prop, including a direct cut to the final pose.
const Stone=preload("res://architecture.gd")
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const TABLE=.84
const STEEL=Color("abb4b2")
const NAVY=Color("183b4b")
var speaker
var bag
var pot
var _steam=[]
var _pickup=false
var _active=false
var _clock=0.
var _age=0.

# Reuse the gate resident's two-bone solver and sleeve mask. These are
# still ordinary walkers, so gaze, lip sync, breathing and LODs are shared.
class Resident extends "res://ticket_resident.gd":
	var pickup=false
	var beat=0.
	var contact=Vector3.ZERO
	var fingers={}
	var curls={}

	func prepare(taking_ride):
		pickup=taking_ride
		npc=true
		crew=false
		carries=false
		variant=2 if pickup else 6
		identity.gender=1
		identity.tone=1 if pickup else 0
		identity.style=0 if pickup else 1
		position=Vector3(.115,.04,.95) if pickup else Vector3(0.,.04,.8)
		rotation.y=PI
		base_yaw=PI

	func _ready():
		super()
		for suffix in ["_l","_r"]:
			fingers[suffix]=[]
			curls[suffix]=[]
			for id in figure.bone:
				if id.ends_with(suffix) and "_0" in id:
					fingers[suffix].append(figure.bone[id])
					curls[suffix].append(id)
		fit_sleeves()

	func track_attention(dt,walking):
		if pickup:
			# The hand gripping the satchel follows the stride. Suppress
			# the free gestures normally played over a voiced line.
			figure.blend("carry_can",0.,1.,RIGHT_ARM+TORSO)
			var arm=figure.bone.upperarm_r
			var shoulder=figure.global_rest_basis(figure.skeleton.get_bone_parent(arm))
			figure.turn_bone(arm,shoulder,0.,0.,.21+.047*walking)
		else:
			# Lower both shoulders before reaching across the hot rim.
			figure.blend("idle",idle_time,1.,ARMS+TORSO)
			# Wait with forearms raised above the leading edge of the table.
			for arm in [figure.bone.lowerarm_r,figure.bone.lowerarm_l]:
				var elbow=figure.global_rest_basis(figure.skeleton.get_bone_parent(arm))
				figure.turn_bone(arm,elbow,0.,.76,0.)
			var bend=smoothstep(.03,.61,beat)*(1.-smoothstep(1.46,2.24,beat))
			for part in ["spine_01","spine_02"]:
				var bone=figure.bone[part]
				var parent_basis=figure.global_rest_basis(figure.skeleton.get_bone_parent(bone))
				figure.turn_bone(bone,parent_basis,.145*bend,-.32*bend,0.)
		super(dt,walking)

	func _hand(side):
		var suffix="_r" if side<0 else "_l"
		_red=side<0
		_upper=figure.bone["upperarm"+suffix]
		_lower=figure.bone["lowerarm"+suffix]
		_wrist=figure.bone["hand"+suffix]
		_finger_ids=fingers[suffix]

	func _grip(side,weight):
		_hand(side)
		# The pot ears point along Z. Lead with the heel of each palm
		# and retain the curved grasp from the carry clip as it closes.
		var reach=Vector3(-side*.65,-.42,.63).normalized()
		var thumb=reach.cross(Vector3.DOWN).normalized()
		var palm=Basis(thumb,reach,thumb.cross(reach))
		var wrist=contact+Vector3(side*.349,.281,-.07)
		wrist+=Vector3(side*.058,.045,-.06)*(1.-weight)
		_place_hand(wrist,palm,weight)
		figure.blend("carry_can",0.,weight*.86,curls["_r" if side<0 else "_l"])

	func finish_pose():
		if beat>0. and pickup and beat<1.6:
			var greeting=smoothstep(0.,.42,beat)*(1.-smoothstep(1.02,1.60,beat))
			var wave=sin((beat-.44)*TAU*1.6)*greeting
			var wrist=position+Vector3(.32+.057*wave,1.46+.03*wave,.19)
			_place_hand(wrist,Basis(Vector3.BACK,-.24*wave),greeting)
		elif beat>0. and not pickup and beat<2.8:
			var grasp=smoothstep(.11,.72,beat)*(1.-smoothstep(1.54,2.1,beat))
			if grasp>0.:
				for side in [-1,1]: _grip(side,grasp)
			# As the second phrase starts, ask for the bowls to his right.
			var ask=smoothstep(1.71,2.1,beat)*(1.-smoothstep(2.42,2.8,beat))
			if ask>0.:
				_hand(-1)
				var reach=Vector3(-.797,.18,.59).normalized()
				var thumb=reach.cross(Vector3.UP).normalized()
				_place_hand(Vector3(-.493,1.148,1.042),Basis(thumb,reach,thumb.cross(reach)),ask)
		super()

func build(_c,pickup:bool):
	_pickup=pickup
	speaker=Resident.new()
	speaker.prepare(pickup)
	add_child(speaker)
	if pickup:
		bag=work_bag(self)
		_swing()
	else:
		pot=_batch(self)
		_stockpot(pot)
		pot.bake()
		_vapour()
		pot.hide()
		speaker.attention=to_global(Vector3(0.,TABLE,1.31))

func update_view(viewer:Vector3):
	visible=_active or global_position.distance_squared_to(viewer)<41.*41.
	if not _active:
		speaker.attention=viewer+Y*1.57 if global_position.distance_squared_to(viewer)<144. else null

func resolve():
	if _active: return
	_active=true
	visible=true
	speaker.gaze_wait=3.
	speaker.glance_left=0.
	speaker.set_process(false)
	if pot: pot.show()
	tick(0.)

func tick(dt:float):
	if not visible: return
	if _active:
		var old=_clock
		_clock=minf(2.8,_clock+dt)
		speaker.beat=_clock
		var path=smoothstep(.72,2.28,_clock)
		if _pickup:
			speaker.position.z=.95+path*1.14
			speaker.attention=to_global(Vector3(-.14,1.53,3.98))
			speaker.gait=1.14*(path-smoothstep(.72,2.28,old))/maxf(dt,.00001) if _clock<2.28 else 0.
		else:
			_pass()
			var look_at_point=Vector3(-.25,1.52,3.76)
			if _clock<1.54: look_at_point=pot.position+Y*.33
			elif _clock<2.31: look_at_point=Vector3(-1.06,1.16,1.39)
			speaker.attention=to_global(look_at_point)
		speaker.pose_actor(maxf(dt,.00001),false)
	if bag: _swing()
	if pot and _active:
		_age+=dt
		for i in _steam.size():
			var u=fposmod(_age*.94+float(i)/_steam.size(),1.)
			var side=1. if i%2 else -1.
			_steam[i].position=Vector3(side*(.21+.047*u),.307+.258*u,.086+u*.049)
			_steam[i].transparency=1.-.56*sin(PI*u)
			_steam[i].scale=Vector3.ONE*(.36+u)

func _pass():
	# First the pot slides in from the driver's side. The host then
	# lifts it just off the table, draws it in and sets it down.
	var offer=smoothstep(0.,.59,_clock)
	var pull=smoothstep(.81,1.47,_clock)
	var lift=smoothstep(.75,1.04,_clock)*(1.-smoothstep(1.24,1.54,_clock))
	pot.position=Vector3(-.12*(1.-offer),TABLE+.054*(1.-offer)+.047*lift,1.61-.269*offer-.073*pull)
	speaker.contact=pot.position

func _swing():
	# Keep the handle in the closed hand and the bag below it under gravity.
	var hand=speaker.transform*speaker.figure.bone_frame("hand_r")
	bag.position=hand*Vector3(-.02,.087,.001)
	bag.rotation.x=-.14*sin(speaker.phase-.54)*speaker.gait

func shot(c,elapsed:float):
	var t=smoothstep(.04,2.8,elapsed)
	var eye:Vector3
	var focus:Vector3
	if _pickup:
		eye=Vector3(-.45+.32*t,1.36+.14*t,3.45+.47*t)
		focus=Vector3(.16-.11*t,1.04+.22*t,.95+1.14*smoothstep(.72,2.28,elapsed))
		c.camera.fov=49.-6.*t
	else:
		eye=Vector3(-.68+.46*t,1.56-.075*t,3.36-.21*t)
		focus=Vector3(-.04-.12*t,1.14+.069*t,1.12)
		c.camera.fov=37.-1.5*t
	c.camera.position=to_global(eye)
	c.camera.look_at(to_global(focus))

static func _batch(parent):
	var m=Stone.new()
	parent.add_child(m)
	m.begin()
	return m

# Grip at the origin so the same bag can ride on the cab seat.
static func work_bag(parent):
	var m=_batch(parent)
	var cloth=Color("244e47")
	var leather=Color("94573a")
	var tape=Color("e5ad53")
	# Waxed canvas gussets and rounded upper and lower seams.
	for i in 12:
		var a=TAU*i/12.
		var b=TAU*(i+1)/12.
		var start=Vector3(cos(a)*.111,-.247+sin(a)*.128,0.)
		var end=Vector3(cos(b)*.111,-.247+sin(b)*.128,0.)
		m.face(start+Z*.202,end+Z*.202,end-Z*.202,start-Z*.202,cloth,Stone.CARPET)
		for s in [-1,1]:
			var edge=Z*(.202*s)
			var first=start if s<0 else end
			var last=end if s<0 else start
			m.face(edge-Y*.247,first+edge,last+edge,edge-Y*.247,cloth.lightened(.11),Stone.CARPET)
			m.beam(start+edge,end+edge,.009,leather)
		for s in [-1,1]:
			var strap=Z*(.11*s)
			m.beam(start+strap,end+strap,.021,tape)
	for s in [-1,1]:
		var grip=Z*(.066*s)
		m.beam(grip,grip+Vector3(0.,-.127,s*.048),.018,tape)
		m.box(Vector3(.0,-.262,s*.212),.142,.117,.012,cloth)
		m.box(Vector3(.0,-.234,s*.22),.135,.045,.009,leather)
		m.box(Vector3(.0,-.237,s*.225),.021,.022,.005,Stone.GOLD,Stone.BRASS)
	m.box(Vector3.ZERO,.03,.027,.154,leather)
	m.box(Vector3(0.,-.115,0.),.026,.013,.412,Stone.IRON)
	m.box(Vector3(0.,-.104,.158),.025,.006,.029,Stone.GOLD,Stone.BRASS)
	m.bake()
	return m

func _stockpot(m):
	m.drum(Vector3.ZERO,.21,.293,STEEL,Stone.BRASS,32,.244)
	m.drum(Y*.025,.217,.015,Stone.IRON,Stone.BRASS,32)
	m.drum(Y*.17,.231,.016,NAVY,0,32,.234)
	m.drum(Y*.20,.235,.007,NAVY,0,32,.237)
	for s in [-1,1]:
		for edge in [-1,1]:
			m.box(Vector3(s*.271,.239,edge*.074),.088,.023,.025,STEEL,Stone.BRASS)
		m.box(Vector3(s*.306,.24,0.),.033,.035,.16,Stone.DARK)
	m.drum(Y*.293,.253,.023,Color("dbe4da"),Stone.BRASS,32)
	m.dome(Y*.315,.244,.056,STEEL,Stone.BRASS,32)
	m.drum(Y*.366,.048,.045,Stone.DARK)
	m.drum(Y*.412,.021,.005,STEEL,Stone.BRASS)

func _vapour():
	var fade=GradientTexture2D.new()
	fade.gradient=Gradient.new()
	fade.gradient.colors=PackedColorArray([Color.WHITE,Color(1.,1.,1.,0.)])
	fade.fill=GradientTexture2D.FILL_RADIAL
	fade.fill_from=Vector2(.5,.5)
	fade.fill_to=Vector2(1.,.5)
	var mat=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture=fade
	mat.albedo_color=Color(1.,.97,.87,.34)
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	var mist=QuadMesh.new()
	mist.material=mat
	mist.size=Vector2(.16,.33)
	for i in 6:
		var draw=MeshInstance3D.new()
		draw.mesh=mist
		draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pot.add_child(draw)
		_steam.append(draw)
