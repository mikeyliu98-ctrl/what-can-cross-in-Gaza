extends RefCounted

# A grocer walks a loaded roadster round the open shoulder beyond the
# striped awning. The pedestrian and bike are a single non-blocking prop.
const Stone=preload("res://architecture.gd")
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const R=.352
const TURN=.80
const RUN=13.
const AXIS=Vector2(.70710678,.70710678)
const CENTER=Vector2(325,614)+AXIS*16.5+Vector2(.70710678,-.70710678)*3.38
const RUBBER=Color("26252a")
const STEEL=Color("b3b5ab")
const FRAME=Color("166962")
const HONEY=Color("b37a48")
const RED=Color("b73322")
const CRANK=Vector3(.084,.312,.034)
const FRONT=Vector3(0,R,-.525)
const REAR=Vector3(0,R,.525)
const GRIP=Vector3(.264,1.064,-.351)
const WALKER=Vector3(.562,0,-.074)

class Grocer extends "res://district_actor.gd":
	func finish_pose():
		_reach("l",Vector3(-.298,1.064,-.277),-1.)
		super()

var rig
var courier
var wheels=[]
var crank
var pedals=[]
var chain=[]
var distance=4.
var speed=0.
var alert=0.
var pose_time=0.
var spin=0.

func _mesh(builder,parent):
	var mesh=builder.bake()
	builder.remove_child(mesh)
	builder.free()
	parent.add_child(mesh)
	return mesh

func _ring(m,center,radius,thick,tint,count):
	for i in count:
		var a=Y.rotated(X,i*TAU/count)
		var b=Y.rotated(X,(i+1)*TAU/count)
		m.beam(center+a*radius,center+b*radius,thick,tint)

func _wheel():
	var m=Stone.new()
	m.begin()
	_ring(m,Vector3.ZERO,R-.018,.035,RUBBER,40)
	_ring(m,Vector3.ZERO,R-.04,.015,STEEL,36)
	_ring(m,Vector3.ZERO,R-.029,.009,Color("94704d"),36)
	m.beam(-X*.067,X*.067,.043,STEEL)
	for i in 28:
		var side=1. if i%2 else -1.
		var v=Y.rotated(X,TAU*i/28.)
		m.beam(X*.028*side+v.rotated(X,side*.6)*.024,v*(R-.041),.004,STEEL)
		m.solid(v*(R-.001),X*.014,v*.003,X.cross(v)*.011,Color("38383a"))
	for sign_y in [-1,1]:
		m.box(Y*.242*sign_y,.021,.022,.069,Color("e5892d"))
	return _mesh(m,rig)

func _frame():
	var m=Stone.new()
	m.begin()
	var seat=Vector3(0,.852,.143)
	var head=Vector3(0,.829,-.388)
	var bottom=Vector3(0,.646,-.442)
	var hub=CRANK-X*CRANK.x
	for pair in [[seat,hub],[head,bottom],[bottom,hub],[seat,head]]:
		m.beam(pair[0],pair[1],.038,FRAME)
	for t in [.14,.18,.79]:
		m.beam(bottom.lerp(hub,t),bottom.lerp(hub,t+.022),.041,Color("ddb765"),Stone.BRASS)
	# A rolled mudguard clears the rotating tyre just under the fruit rack.
	for j in 23:
		var up=Y.rotated(X,-.94+.111*j)
		m.solid(REAR+up*.373,X*.032,up*.004,X.cross(up)*.022,FRAME)
	m.box(REAR+Z*.38+Y*.071,.058,.048,.015,RED)
	m.box(REAR+Z*.375-Y*.043,.061,.079,.007,RUBBER)
	m.beam(head,head+Y*.133,.026,STEEL)
	m.beam(head+Y*.124,Vector3(0,GRIP.y,-.452),.023,STEEL)
	m.beam(seat,seat+Y*.084,.024,STEEL)
	m.box(seat+Y*.088,.175,.057,.171,Color("553625"))
	m.box(seat+Y*.083-Z*.101,.074,.042,.151,Color("553625"))
	for s in [-1,1]:
		var grip=Vector3(.209*s,GRIP.y,GRIP.z)
		m.beam(Vector3(0,GRIP.y,-.452),grip,.021,STEEL)
		m.beam(grip,grip+X*.119*s,.033,RUBBER)
		m.beam(grip-Z*.051,grip-Z*.046+X*.088*s,.009,STEEL)
		m.beam(bottom,FRONT+X*.054*s,.024,FRAME)
		for p in [seat,hub]: m.beam(p,REAR+X*.057*s,.021,FRAME)
		m.beam(REAR+X*.061*s,Vector3(s*.14,.737,.655),.013,STEEL)
		m.beam(REAR+X*.061*s,Vector3(s*.14,.737,.394),.013,STEEL)
	# Reflector, brass bell, front lamp and the brake cable.
	m.box(Vector3(0,.749,-.481),.087,.079,.075,STEEL)
	m.box(Vector3(0,.749,-.521),.075,.069,.009,Color("ffeac3"))
	m.dome(Vector3(.182,1.081,-.375),.032,.024,HONEY,Stone.BRASS,9)
	var a=Vector3(-.212,1.062,-.41)
	for i in range(1,11):
		var t=i*.1
		var b=Vector3(-.212*(1.-t),1.062-.44*t,-.41-.134*sin(PI*t)-.059*t)
		m.beam(a,b,.006,RUBBER)
		a=b
	# Dual sprockets and two moving runs of chain.
	_ring(m,CRANK,.095,.013,STEEL,20)
	_ring(m,REAR+X*.084,.047,.012,STEEL,16)
	for s in [-1,1]:
		m.beam(CRANK+Y*.095*s,REAR+X*.084+Y*.047*s,.012,RUBBER)
	_basket(m)
	_mesh(m,rig)
	for s in [-1,1]:
		m=Stone.new()
		m.begin()
		for i in 20:
			m.box(Z*(i*.0245)+Y*(.002-.0024*s)*i,.016,.014,.013,STEEL)
		chain.append(_mesh(m,rig))
	m=Stone.new()
	m.begin()
	for i in 5: m.beam(Vector3.ZERO,Y.rotated(X,i*TAU/5.)*.096,.013,FRAME)
	for s in [-1,1]:
		var p=X*(s*.101-CRANK.x)
		m.beam(p,p+Y*.15*s,.018,STEEL)
		var pedal=Node3D.new()
		rig.add_child(pedal)
		pedals.append(pedal)
		var block=Stone.new()
		block.begin()
		block.box(Vector3.ZERO,.088,.022,.064,RUBBER)
		block.box(Z*.033,.058,.013,.005,HONEY)
		_mesh(block,pedal)
	crank=_mesh(m,rig)
	crank.position=CRANK

func _basket(m):
	var p=Vector3(0,.742,.547)
	m.box(p,.438,.032,.448,HONEY,Stone.TIMBER)
	for s in [-1,1]:
		for t in [-1,1]: m.box(p+Vector3(s*.2,.122,t*.203),.034,.24,.036,HONEY,Stone.TIMBER)
		for row in 3:
			var h=.047+.079*row
			m.box(p+Vector3(.218*s,h,0),.017,.053,.446,HONEY,Stone.TIMBER)
			m.box(p+Vector3(0,h,.22*s),.424,.053,.017,HONEY.lightened(.1),Stone.TIMBER)
	m.box(p+Vector3(0,.052,.245),.114,.042,.014,RED)
	m.box(p+Y*.112,.372,.16,.372,Color("743e26"))
	for i in 4:
		for j in 4:
			var q=p+Vector3((i-1.5)*.094,.208+.017*sin(i*7.+j),(j-1.5)*.094)
			m.dome(q,.049,.051,RED if (i+j)%3 else Color("ee9c29"),0,8)
			var leaf=Vector3(.024,.012,.007).rotated(Y,i*4+j*.63)
			m.beam(q+Y*.049,q+Y*.049+leaf,.012,Color("52703b"))

func _build(c):
	rig=Node3D.new()
	c.world.add_child(rig)
	wheels=[_wheel()]
	var other=wheels[0].duplicate()
	rig.add_child(other)
	wheels.append(other)
	wheels[0].position=FRONT
	wheels[1].position=REAR
	_frame()
	courier=Grocer.new()
	courier.npc=true
	courier.crew=false
	courier.carries=false
	courier.variant=6
	courier.identity.gender=1
	courier.identity.style=0
	courier.position=WALKER
	rig.add_child(courier)
	c.lighting.contact(courier,.91,.72,.022)
	c.lighting.contact(rig,.54,1.92,.025)
	_pose(c)

func _pose(c):
	# A capsule keeps the wheels turning in one direction through both
	# ends. The grocer is on the inside and takes smaller steps there.
	var half=RUN+PI*TURN
	var along=fposmod(distance,half)
	var flip=1. if distance<half else -1.
	var bend=clampf((along-RUN)/TURN,0.,PI)
	var offset=Vector2(-cos(bend)*TURN,RUN*.5-minf(along,RUN)-sin(bend)*TURN)*flip
	rig.position=c.pos(CENTER+AXIS*offset.y+AXIS.orthogonal()*offset.x,.024)
	rig.rotation.y=PI*.25-bend-(PI if flip<0 else 0.)
	var curve=smoothstep(RUN-.6,RUN+.32,along)*(1.-smoothstep(half-.41,half,along))
	wheels[0].rotation=Vector3(-spin,-.45*curve,0.)
	wheels[1].rotation.x=-spin
	crank.rotation.x=-spin*.5
	for i in 2:
		var s=float(i*2-1)
		pedals[i].position=Vector3(.145*s,CRANK.y,CRANK.z)+Y.rotated(X,crank.rotation.x)*(.15*s)
		chain[i].position=CRANK+Y*(.095*s)+Z*(.0245-fposmod(spin*.047,.0245))*s
	return curve

func horn(c):
	if rig and rig.position.distance_squared_to(c.truck.position)<24.*24.: alert=2.2

func tick(c,dt):
	if c.mode!="" and not (c.mode=="shift" and c.shift_game and c.shift_game.page==""): return
	var eye=c.truck.position if c.mounted else c.player.position
	var d=c.point(eye).distance_squared_to(CENTER)
	if d>61.*61. and rig:
		rig.queue_free()
		rig=null
		courier=null
		wheels.clear()
		chain.clear()
		pedals.clear()
		crank=null
		alert=0.
	if not rig:
		if d>48.*48.: return
		_build(c)
	dt=minf(dt,.1)
	alert=maxf(0.,alert-dt)
	var local=rig.to_local(eye)
	var stop=absf(local.x-.27)<(2.5 if c.mounted else 1.28) and absf(local.z)<(6.6 if c.mounted else 1.95)
	var pace=.67 if fposmod(distance,RUN+PI*TURN)>RUN-.48 else 1.18
	speed=move_toward(speed,0. if stop or alert>0. else pace,dt*2.7)
	distance=fposmod(distance+dt*speed,2.*(RUN+PI*TURN))
	spin=fposmod(spin+dt*speed/R,TAU*2.)
	var bend=_pose(c)
	# Yield in advance. If a truck is deliberately parked right on this
	# non-blocking prop, avoid drawing spokes through the cab or cargo.
	var inside=c.truck.to_local(rig.position)
	rig.visible=not (c.truck.visible and absf(inside.x)<2.13 and absf(inside.z)<4.59)
	pose_time+=dt
	if not rig.visible or (d>22.*22. and pose_time<.085): return
	courier.street_focus=eye+Y*1.52 if alert>0. or stop else null
	courier.waving=smoothstep(.15,.55,alert)*(1.-smoothstep(1.47,2.,alert))
	courier.animate(minf(pose_time,.12),speed*(1.-bend*.68))
	pose_time=0.
