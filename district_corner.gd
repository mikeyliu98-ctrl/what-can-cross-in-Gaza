extends Node3D

# Pavement routines run in metres along a short, surveyed section of street.
# X follows the frontage. +Z faces the street on the right-hand pavement.
const Person=preload("res://district_actor.gd")
const Vendor=preload("res://street_vendor.gd")
const Stone=preload("res://architecture.gd")
const UP=Vector3.UP
const BOX=Color("90603d")
const EDGE=Color("c39761")
const RED=Color("ab4b34")
const JADE=Color("267971")
const PALE=Color("ead8ad")
const RADIUS=.105
const BEAT=2.25
var spec
var group=[]
var ball
var roll=0.
var trick=-1
var previous=0.
var age=0.
var horn_time=0.
var spoken=0.
var step=0.
var pace=0.
var heading=1.
var wait=0.
var covered=0.
var offset=0.
var greeted=false
var pose_left=0.
var pose_delay=0.
var street=1.
var helper=false

func build(c,s,helped):
	spec=s
	helper=helped
	position=c.pos(s.center,.038)
	rotation.y=-atan2(s.axis.y,s.axis.x)
	street=signf(s.side)
	age=fposmod(float(s.id)*2.71,BEAT*2.)
	pose_delay=fposmod(s.id*.017,.09)
	heading=1. if s.id%2 else -1.
	step=s.half*sin(s.id*13.9)*.69
	var face=PI if street>0 else 0.
	match s.kind:
		"pass":
			ball=_ball()
			for i in 2:
				var p=_actor(c,1 if i==0 else 4,1,i*2,"",true)
				p.position.x=s.half*(-1 if i==0 else 1)
				p.rotation.y=-PI/2. if i==0 else PI/2.
				p.attention=ball.global_position
			_kick(0.)
		"cart":
			var v=Vendor.new()
			add_child(v)
			group.append(v)
			c.lighting.contact(v,1.52,2.4,.022)
			v.position.x=step
			v.rotation.y=-PI*.5*heading
		"chat":
			for i in 2:
				var p=_actor(c,s.variant+i,i,1 if i==0 else 2)
				p.position.x=-.76 if i==0 else .76
				p.rotation.y=(-PI*.5 if i==0 else PI*.5)-street*(.19 if i==0 else -.19)
		"read","sweep","mend","tea","market":
			var task={"read":"read","sweep":"sweep","mend":"kneel_work","tea":"drink","market":"browse"}[s.kind]
			var who=_actor(c,s.variant,s.gender,s.style,"" if task=="drink" else task)
			who.rotation.y=face
			_furniture(s.kind,face)
		_:
			var p=_actor(c,s.variant,s.gender,s.style)
			p.rotation.y=-PI*.5*heading
			p.position.x=step
			if s.kind=="can" or s.kind=="sack":
				# Use the existing calibrated hand attachment. A shopping
				# bag or water can belongs on these streets in both eras.
				p.war_load()
				p.carried.show()
			if s.kind in ["fruit","basket"]: _basket(p,s.kind=="fruit")
	for p in group: p.base_yaw=p.rotation.y

func _actor(c,v,gender,style,task="",small=false):
	var p=Person.new()
	p.crew=false
	p.npc=true
	p.variant=v
	p.carries=false
	p.identity.gender=gender
	p.identity.tone=(v+spec.id)%3
	p.identity.style=style
	p.junior=small
	p.activity=task
	p.indoor=true
	if small:
		p.scale=Vector3.ONE*(.843 if v==1 else .882)
		p.stripe="28605c" if v==1 else "a4402f"
	add_child(p)
	group.append(p)
	c.lighting.contact(p,1.08,.82,.022)
	return p

func _ball():
	var b=Node3D.new()
	add_child(b)
	var m=MeshInstance3D.new()
	var shape=SphereMesh.new()
	shape.rings=10
	shape.radial_segments=18
	shape.radius=RADIUS
	shape.height=2.*RADIUS
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color("eadcc6")
	mat.roughness=.84
	m.mesh=shape
	m.material_override=mat
	b.add_child(m)
	var detail=Stone.new()
	b.add_child(detail)
	detail.begin()
	# A pentagon at each vertex of an icosahedron.
	for i in 12:
		var y=1. if i==0 else (-1. if i==11 else (.4472 if i<6 else -.4472))
		var az=(i%5)*TAU/5.+(.628 if i>=6 else 0.)
		var normal=UP*y+Vector3(sin(az),0.,cos(az))*sqrt(1.-y*y)
		var x=normal.cross(Vector3.RIGHT).normalized()
		for j in 5:
			var a=normal*.102+x.rotated(normal,j*TAU/5.)*.031
			var d=normal*.102+x.rotated(normal,(j+1)*TAU/5.)*.031
			detail.face(normal*.107,a,d,normal*.107,Color("26343d"))
	detail.bake()
	return b

func _kick(_dt):
	var side=int(floor(age/BEAT))%2
	var t=fposmod(age,BEAT)
	var distance=spec.half-.425
	var f=clampf((t-.55)/1.17,0.,1.)
	# Initial push and rolling resistance, with a small two-bounce arc.
	var progress=f*(1.22-.22*f)
	var along=lerpf(-distance,distance,progress)
	if side==1: along=-along
	roll-=(along-previous)/RADIUS
	previous=along
	var span=.55 if f<.55 else .28
	var u=clampf(f/span if f<.55 else (f-.55)/span,0.,1.)
	var height=(.22 if f<.55 else .048)*4.*u*(1.-u)
	if trick==int(age/BEAT): height*=2.6
	ball.position=Vector3(along,RADIUS+height,.099*(progress*2.-1.)*(1. if side==0 else -1.))
	ball.rotation.z=roll
	for i in group.size():
		var p=group[i]
		var active=1. if side==i else 0.
		p.lift=active*smoothstep(.04,.25,t)*(1.-smoothstep(.76,1.1,t))
		p.windup=active*smoothstep(.07,.31,t)*(1.-smoothstep(.32,.54,t))
		p.kick=active*smoothstep(.34,.62,t)*(1.-smoothstep(.67,.98,t))
		p.attention=ball.global_position

func _basket(p,fruit):
	p.pose_still("idle","carry_can",p.RIGHT_ARM+p.TORSO)
	p.load_kind="can"
	var m=Stone.new()
	p.carried=m
	p.figure.attach("hand_r",m,Transform3D(Basis(),p.palm("r")))
	m.begin()
	var foot=Vector3(0.,-.296,0.)
	for row in 5:
		m.drum(foot+UP*row*.034,.103+row*.012,.034,EDGE if row%2 else BOX,0,9,.121+row*.012,false)
	m.drum(foot+UP*.167,.17,.017,JADE,0,10)
	for side in [-1,1]:
		m.beam(foot+Vector3(0.,.17,.145*side),Vector3.ZERO,.018,BOX)
	for j in 5:
		var angle=TAU*j/5.
		var q=foot+Vector3(.09*sin(angle),.173,.09*cos(angle))
		m.dome(q,.055,.064,RED if fruit else EDGE,0,8)
		if not fruit: m.beam(q+UP*.052,q+Vector3(.02,.137,0.),.03,Color("688353"))
	m.bake()

func _crate(m,at):
	for side in [-1.,1.]:
		for i in 3:
			var y=.07+i*.095
			m.box(at+Vector3(side*.283,y,0.),.031,.076,.36,BOX,Stone.TIMBER)
			m.box(at+Vector3(0.,y,side*.195),.59,.074,.032,EDGE,Stone.TIMBER)
		for edge in [-1.,1.]:
			m.box(at+Vector3(side*.253,.16,edge*.153),.031,.31,.033,BOX,Stone.TIMBER)
	m.box(at+UP*.021,.58,.04,.405,BOX)

func _furniture(kind,face):
	var m=Stone.new()
	add_child(m)
	m.rotation.y=face
	m.begin()
	match kind:
		"read":
			m.position=m.basis*Vector3(0.,0.,.365)
			for x in [-1,1]:
				for z in [-1,1]: m.box(Vector3(.177*x,.218,.14*z),.045,.43,.045,BOX,Stone.TIMBER)
				m.box(Vector3(.177*x,.674,.14),.045,.61,.045,BOX,Stone.TIMBER)
				m.box(Vector3(0.,.826+x*.074,.14),.4,.084,.043,JADE,Stone.TIMBER)
			m.box(Vector3(0.,.425,0.),.43,.047,.39,EDGE,Stone.TIMBER)
		"mend":
			_crate(m,Vector3(.025,0.,-.57))
			m.beam(Vector3(.09,.342,-.68),Vector3(.238,.342,-.46),.029,JADE)
			m.beam(Vector3(.24,.34,-.53),Vector3(.203,.34,-.39),.057,Color("484a46"))
		"tea":
			m.drum(Vector3(.66,0.,-.1),.061,.61,BOX)
			m.drum(Vector3(.66,.61,-.1),.31,.04,EDGE,Stone.TIMBER)
			m.drum(Vector3(.62,.65,-.17),.094,.157,Color("a08c65"),Stone.BRASS,9,.055)
			m.drum(Vector3(.62,.80,-.17),.071,.015,BOX,Stone.BRASS,9)
			m.beam(Vector3(.57,.74,-.17),Vector3(.46,.79,-.17),.034,Color("aa8761"),Stone.BRASS)
			for i in 3:
				var p=Vector3(.564+i*.1,.65,.028)
				m.drum(p,.038,.071,RED,0,8,.043)
				m.drum(p+UP*.068,.043,.007,PALE,0,8)
		"market":
			for i in 2:
				var p=Vector3(.675 if i else -.675,0.,-.48)
				_crate(m,p)
				_crate(m,p+UP*.335)
				for k in 4:
					for j in 3:
						m.dome(p+Vector3((k-1.5)*.117,.642,(j-1)*.111),.065,.077,RED if i else Color("85a148"),0,7)
		"sweep":
			for i in 8:
				var p=Vector3(sin(i*3.2)*.7,.016,-.71+cos(i)*.27)
				m.beam(p,p+Vector3(cos(i),.01,sin(i))*.096,.019,Color("a7854a"))
	m.bake()

func notice():
	horn_time=2.2+spec.id%4*.11

func speak():
	spoken=2.65
	if ball: trick=int((age+BEAT-.43)/BEAT)

func _move(dt,stop):
	wait=maxf(0.,wait-dt)
	var edge=spec.half-step*heading
	if edge<.035 and wait<=0.:
		heading=-heading
		wait=1.27+spec.id%3*.38
		edge=2.*spec.half
	var speed=spec.speed*minf(1.,sqrt(maxf(edge,0.)*2.7))
	if stop or wait>0.: speed=0.
	pace=move_toward(pace,speed,dt*2.5)
	var advance=minf(maxf(edge,0.),pace*dt)
	step+=advance*heading
	covered+=advance
	for i in group.size():
		var p=group[i]
		p.position.x=step
		p.rotation.y=rotate_toward(p.rotation.y,-PI*.5*heading,dt*3.05)
		p.walk_speed=advance/maxf(.001,dt)

func advance(dt,viewer,vehicle,watch):
	age+=dt
	var near=to_local(viewer)
	horn_time=maxf(0.,horn_time-dt)
	spoken=maxf(0.,spoken-dt)
	if helper and not greeted and watch<13.:
		greeted=true
		notice()
	var alert=horn_time>0. and horn_time<2.1
	var dist=group[0].position.distance_to(near)
	var within=dist<(6.9 if vehicle else 2.3)
	if spec.speed>0.: _move(dt,within or alert or spoken>0.)
	if ball: _kick(dt)
	var front=viewer+UP*(1.73 if vehicle else 1.48)
	var focus=alert or spoken>0. or within
	var important=watch<15. or spoken>0. or alert
	var interval=.0 if important else (.060 if watch<31. else .147)
	pose_left+=dt
	pose_delay-=dt
	if pose_delay>0.: return
	pose_delay=interval
	for i in group.size():
		var p=group[i]
		p.street_focus=front if focus else null
		p.street_turn=lerpf(p.street_turn,p.look.x*.29 if focus else 0.,minf(1.,pose_left*5.))
		p.talking=(i==0 and spoken>0.) or (spec.kind=="chat" and not focus and fposmod(age+i*4.,8.)<3.1)
		if spec.kind=="chat": p.attention=group[1-i].global_position+UP*1.54
		if spec.kind=="cart":
			p.wave=smoothstep(.2,.72,horn_time)*(1.-smoothstep(1.43,2.08,horn_time))
			for wheel in p.wheels: wheel.rotation.x=-covered/p.RADIUS
		elif spec.kind in ["tea","chat","walk"]:
			p.waving=smoothstep(.0,.32,horn_time)*(1.-smoothstep(1.33,1.99,horn_time))
		p.animate(pose_left,p.walk_speed)
	pose_left=0.
