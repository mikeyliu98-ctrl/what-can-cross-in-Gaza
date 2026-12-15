extends Node3D

# +Z is the street. The space between the stone piers remains open to the
# kitchen, with the work bays on the two sides of the through path.
const Stone=preload("res://architecture.gd")
const Fixtures=preload("res://dispatch_sites.gd")
const Arabic=preload("res://fonts/NotoSansArabic-Regular.ttf")
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const NAVY=Color("193b46")
const SAGE=Color("3e7561")
const MILK=Color("f7e6c6")
const STEEL=Color("afb7af")
const SAFFRON=Color("e9ab3e")
const COPPER=Color("bc6538")
const RUBBER=Color("282a28")
const BRASS=Stone.BRASS
const WOOD=Stone.TIMBER
var van
var speaker
var _world
var _staff=Fixtures.new()
var _crowd=[]
var _steam=[]
var _mist
var _load
var _time=0.
var _travel=0.
var _choice=""
var _returned=false
var _meals=false

func build(c,outcome:String,van_pose:Transform3D,meals:bool):
	_world=c.world
	add_child(_staff)
	_returned=outcome=="pots"
	_meals=meals
	var facade=_batch(self)
	_storefront(facade)
	_serve(facade,outcome)
	facade.bake()
	van=Node3D.new()
	add_child(van)
	van.transform=van_pose
	var body=_batch(van)
	_bodywork(body)
	body.bake()
	_world.collider(body,Vector3(0,1.08,0),Vector3(1.94,2.16,4.65))
	_light(van,Vector3(.09,1.85,2.82),1.6,2.9)
	_light(self,Vector3(-1.35,2.26,1.86),1.09,3.8)
	_light(self,Vector3(2.35,2.15,2.08),1.21,3.7)
	if outcome!="returned": speaker=_person(self,Vector3(2.82,.04,1.87),2.52,5,1,0)
	if outcome=="cooks": _bench(van)
	if outcome=="pots": _rack(van,false)

func _batch(parent):
	var m=Stone.new()
	parent.add_child(m)
	m.begin()
	return m

func _person(parent,p,angle,variant,gender,style,task=""):
	var a=_staff.attendant(parent,p,angle,variant,gender,style,false,task)
	_crowd.append(a)
	return a

func _light(parent,p,energy,radius):
	var lamp=OmniLight3D.new()
	lamp.light_color=Color("ffe1af")
	lamp.light_energy=energy
	lamp.light_specular=.36
	lamp.omni_range=radius
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=12.
	lamp.distance_fade_length=6.
	lamp.position=p
	parent.add_child(lamp)

func _label(parent,text,p,size,arabic=false,angle=0.):
	var label=_world.sign_text(parent,text,p,size,MILK,angle)
	if arabic: label.font=Arabic
	label.double_sided=false
	label.visibility_range_end=50.

func _storefront(m):
	# A broad painted lintel with two open timber leaves under a striped
	# canvas. The awning ends above the work surface, clear of the street.
	m.box(Vector3(0,3.06,.12),7.,1.02,.24,Stone.STONE,Stone.BLOCK)
	m.box(Vector3(0,3.57,.20),7.04,.135,.42,Stone.TRIM,Stone.MARBLE)
	m.box(Vector3(0,3.21,.305),3.7,.58,.12,NAVY,WOOD)
	for y in [2.945,3.476]: m.box(Vector3(0,y,.37),3.68,.024,.022,SAFFRON,BRASS)
	_label(m,"مطبخ الزيتون",Vector3(0,3.26,.379),.29,true)
	_label(m,"OLIVE  KITCHEN",Vector3(0,3.043,.38),.117)
	for s in [-1,1]:
		var x=s*2.29
		m.box(Vector3(x,1.275,.076),2.42,2.55,.15,Stone.STONE,Stone.BLOCK)
		_world.collider(m,Vector3(x,1.29,.116),Vector3(2.42,2.58,.232))
		m.box(Vector3(x,.66,.17),2.41,1.29,.055,NAVY)
		for j in 10:
			for k in 5:
				m.box(Vector3(x+(j-4.5)*.24,.197+k*.241,.20),.235,.237,.016,
					SAGE if (j+k)%2 else MILK,Stone.MARBLE)
		m.box(Vector3(x,1.313,.215),2.39,.049,.048,Stone.GOLD,BRASS)
		m.window(Vector3(2.697*s,1.97,.168),1.13,1.04,X,true)
		var jamb=s*1.155
		m.box(Vector3(jamb,1.27,.214),.15,2.54,.19,Stone.TRIM,Stone.BLOCK)
		for y in [.18,2.426]: m.box(Vector3(jamb,y,.245),.196,.188,.225,Stone.TRIM,Stone.MARBLE)
		var leaf=s*1.729
		m.box(Vector3(leaf,1.29,.278),.958,2.475,.092,SAGE,WOOD)
		for z in [.54,1.385,2.19]:
			var h=.558 if z==2.19 else .73
			m.box(Vector3(leaf,z,.331),.783,h,.034,NAVY,WOOD)
			m.box(Vector3(leaf,z,.351),.719,h-.055,.024,SAGE,WOOD)
			for i in 4:
				m.box(Vector3(leaf+(i-1.5)*.155,z,.37),.026,h-.095,.02,Color("608772"),WOOD)
		m.beam(Vector3(leaf+s*.397,1.03,.403),Vector3(leaf+s*.397,1.25,.403),.046,SAFFRON,BRASS)
		for y in [1.046,1.24]: m.box(Vector3(leaf+s*.397,y,.362),.058,.061,.092,Stone.GOLD,BRASS)
		m.beam(Vector3(s*3.27,2.95,.19),Vector3(s*3.27,2.54,1.67),.046,Stone.IRON,BRASS)
		m.beam(Vector3(s*3.27,2.10,.17),Vector3(s*3.27,2.62,1.30),.044,Stone.IRON,BRASS)
		m.lamp(Vector3(s*2.105,2.664,.664),.068)
		m.planter(Vector3(s*3.23,.04,.536),.43,true)
	# Seam battens and a scalloped edge keep the canopy readable from the cab.
	var step=6.9/24.
	for i in 24:
		var x=(i-11.5)*step
		var tint=NAVY if i%2 else (SAFFRON if i%4==0 else MILK)
		m.solid(Vector3(x,2.765,.989),X*(step*.502),Vector3(0,.019,.004),Vector3(0,-.17,.833),tint,Stone.CARPET)
		m.box(Vector3(x,2.513,1.818),step,.17,.035,tint,Stone.CARPET)
		for j in 5:
			var bottom=2.415-.057*sin(PI*j/4.)
			m.box(Vector3(x+(j-2)*step*.2,(2.43+bottom)*.5,1.818),step*.201,2.43-bottom,.034,tint,Stone.CARPET)
	m.box(Vector3(0,2.425,1.84),6.91,.019,.023,SAFFRON,Stone.CARPET)
	m.box(Vector3(0,.054,.78),1.94,.014,1.47,NAVY,Stone.CARPET)
	for side in [-1,1]: m.box(Vector3(side*.89,.062,.78),.032,.006,1.42,SAFFRON)

func _counter(m,x,top):
	for side in [-1,1]:
		for z in [.86,1.42]:
			m.box(Vector3(x+side*.783,top*.5,z),.059,top,.061,Stone.IRON,BRASS)
	m.box(Vector3(x,.217,1.14),1.68,.047,.626,Stone.WOOD,WOOD)
	m.box(Vector3(x,top-.034,1.14),1.84,.068,.727,STEEL,BRASS)
	m.box(Vector3(x,top-.02,1.505),1.84,.051,.035,NAVY)
	_world.collider(m,Vector3(x,top*.5,1.02),Vector3(1.84,top,1.06))

func _pot(m,p,lid):
	m.drum(p,.209,.293,STEEL,BRASS,24,.244)
	m.drum(p+Y*.029,.216,.018,Stone.IRON,BRASS,24)
	m.drum(p+Y*.293,.253,.023,Color("dae0d9"),BRASS,24)
	for s in [-1,1]:
		for edge in [-1,1]: m.box(p+Vector3(s*.258,.234,edge*.061),.071,.024,.026,STEEL,BRASS)
		m.box(p+Vector3(s*.297,.235,0),.028,.034,.153,RUBBER)
	if lid:
		m.dome(p+Y*.313,.244,.056,STEEL,BRASS,18)
		m.drum(p+Y*.366,.048,.045,RUBBER)
	else:
		m.drum(p+Y*.314,.227,.006,Color("af5521"),0,24)
		for j in 26:
			var radial=Z.rotated(Y,j*2.39996)*(.199*sqrt((j+.5)/26.))
			m.drum(p+radial+Y*.32,.012,.007,[SAFFRON,COPPER,SAGE][j%3],0,6)

func _bowls(m,p,count):
	for j in count:
		var pt=p+Y*.044*j
		m.drum(pt,.086,.093,MILK,Stone.MARBLE,16,.146)
		m.drum(pt+Y*.091,.15,.014,SAGE if j%2 else NAVY,Stone.MARBLE)
		m.drum(pt+Y*.103,.137,.005,Color("d4c3a4"),Stone.MARBLE)

func _serve(m,outcome):
	for s in [-1,1]:
		var x=2.345*s
		var live=outcome in ["cooks","returned"] or (outcome=="" and s<0)
		var top=.60 if live else .84
		_counter(m,x,top)
		if live:
			if outcome=="returned" and s>0:
				var cook=_person(self,Vector3(x,.04,.613),PI,2,1,0,"cook")
				cook.identity.tone=1
				cook.rebuild()
				var bag=preload("res://ride_actors.gd").work_bag(self)
				# A stool beside the counter keeps the bag off the food surface.
				var stool=Vector3(x-1.13,0,1.29)
				for sx in [-1,1]:
					for sz in [-1,1]:
						m.box(stool+Vector3(sx*.148,.23,sz*.165),.036,.46,.039,Stone.WOOD,WOOD)
				m.box(stool+Y*.464,.42,.056,.46,COPPER,WOOD)
				bag.position=stool+Y*.867
				bag.rotation.y=1.14
			else:
				_person(self,Vector3(x,.04,.613),PI,2 if s<0 else 7,0 if s<0 else 1,1 if s<0 else 2,"cook")
			var p=Vector3(x-.103,top,1.103)
			_pot(m,p,false)
			_vapour(p+Y*.31)
			for j in 2: _bowls(m,Vector3(x+.445,top,.95+.35*j),2+j)
			for n in 2: _bowls(m,Vector3(x-.47+.811*n,.241,1.16),3)
		elif _returned:
			# Empty rack outlines and wet, blue-rimmed bowls replace the
			# lidded stockpots still visible in the previous shift.
			for n in 2:
				m.drum(Vector3(x-.403+.806*n,.243,1.132),.26,.012,NAVY)
				m.drum(Vector3(x-.403+.806*n,.255,1.132),.231,.009,Stone.WOOD,WOOD)
			for n in 4: _bowls(m,Vector3(x-.61+.364*n,.84,1.16),3+(n+int(s+1))%5)
		else:
			for n in 2:
				_pot(m,Vector3(x-.407+.814*n,.84,1.142),true)
				_pot(m,Vector3(x-.407+.814*n,.241,1.142),true)
	if _returned:
		for i in 2:
			var p=Vector3(-2.45 if i==0 else 1.99,.04,2.14)
			var a=_person(self,p,-1.62 if i==0 else 1.49,4+i,1-i,1)
			a.load_kind="sack"
			a.pose_still("idle","carry_sack",a.ARMS+a.TORSO)
			a.carried=Node3D.new()
			a.figure.attach("spine_03",a.carried,Transform3D(Basis(),(a.palm("l")+a.palm("r"))*.5-Y*.033))
			var stack=_batch(a.carried)
			_bowls(stack,Vector3.ZERO,3+i)
			stack.bake()
			_world.collider(m,p+Y*.78,Vector3(.44,1.52,.42))
	if _meals:
		for i in 12:
			m.drum(Vector3(-2.55+.103*(i%4),.256,1.+.105*floori(i/4.)),.049,.081,SAFFRON,0,9,.044)
		m.box(Vector3(-2.40,.264,1.315),.437,.067,.039,Stone.WOOD,WOOD)

func _vapour(p):
	if not _mist:
		var fade=GradientTexture2D.new()
		fade.gradient=Gradient.new()
		fade.gradient.colors=PackedColorArray([Color.WHITE,Color(1.,1.,1.,0.)])
		fade.fill=GradientTexture2D.FILL_RADIAL
		fade.fill_from=Vector2(.5,.5)
		fade.fill_to=Vector2(1.,.5)
		var mat=StandardMaterial3D.new()
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture=fade
		mat.albedo_color=Color(1.,.98,.93,.27)
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale=true
		_mist=QuadMesh.new()
		_mist.material=mat
		_mist.size=Vector2(.29,.54)
	for j in 4:
		var draw=MeshInstance3D.new()
		draw.mesh=_mist
		draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		draw.position=p
		draw.visibility_range_end=20.
		add_child(draw)
		_steam.append([draw,p,j*.25])

func _rim(m,p,side,r,half,tint):
	var end=p+X*(half*side)
	for i in 20:
		var a=Y.rotated(X,TAU*i/20.)*r
		var b=Y.rotated(X,TAU*(i+1)/20.)*r
		m.face(p+a,p+b,end+b,end+a,tint,BRASS)
		m.face(end,end+a,end+b,end,tint,BRASS)

func _bodywork(m):
	# The van keeps the cargo opening clear for either the restrained
	# stockpot rack or the passenger bench.
	m.box(Vector3(0,.419,.01),1.826,.204,4.418,RUBBER)
	m.box(Vector3(0,.568,.72),1.87,.156,2.945,Stone.WOOD,WOOD)
	m.box(Vector3(0,1.176,-1.159),1.825,1.443,1.108,NAVY)
	m.box(Vector3(0,1.64,-1.786),1.783,.658,.077,Stone.GLASS,Stone.PANE)
	m.solid(Vector3(0,1.591,-1.877),X*.858,Vector3(0,.335,.203),Vector3(0,-.02,.04),Stone.GLASS,Stone.PANE)
	m.box(Vector3(0,1.056,-1.861),1.832,.485,.808,MILK,BRASS)
	m.box(Vector3(0,2.022,.216),1.844,.131,3.892,MILK,BRASS)
	m.box(Vector3(0,.81,-2.262),1.78,.347,.071,NAVY)
	for z in [-2.235,2.235]:
		m.box(Vector3(0,.445,z),1.904,.166,.163,RUBBER)
		m.box(Vector3(0,.558,z),1.838,.039,.159,STEEL,BRASS)
	for j in 5: m.box(Vector3(0,.832+.055*j,-2.31),.827,.023,.024,STEEL,BRASS)
	for j in 7: m.box(Vector3((j-3)*.233,2.097,.448),.038,.029,3.139,MILK,BRASS)
	for side in [-1,1]:
		var x=.886*side
		m.box(Vector3(x,1.299,.784),.13,1.371,2.86,MILK,BRASS)
		m.box(Vector3(x,.991,-1.099),.126,.648,1.275,MILK,BRASS)
		m.box(Vector3(x,1.632,-1.139),.088,.641,1.061,Stone.GLASS,Stone.PANE)
		m.beam(Vector3(x,1.252,-2.09),Vector3(x,1.996,-1.669),.085,MILK,BRASS)
		m.box(Vector3(side*.954,.877,.02),.023,.273,4.129,SAGE,BRASS)
		m.box(Vector3(side*.955,1.041,.02),.024,.029,4.135,SAFFRON,BRASS)
		m.box(Vector3(side*.974,1.194,-.825),.048,.042,.193,RUBBER)
		m.box(Vector3(side*.96,1.554,.905),.024,.56,1.98,NAVY)
		_label(m,"مطبخ الزيتون",Vector3(side*.977,1.566,.903),.245,true,side*PI*.5)
		m.beam(Vector3(x,1.324,-1.767),Vector3(side*1.105,1.351,-1.618),.037,RUBBER)
		m.box(Vector3(side*1.099,1.439,-1.626),.162,.237,.065,RUBBER)
		m.box(Vector3(side*1.099,1.439,-1.588),.135,.207,.016,STEEL,BRASS)
		m.box(Vector3(side*.677,1.074,-2.282),.381,.172,.051,Stone.TRIM,Stone.PANE)
		m.box(Vector3(side*.879,.991,2.223),.117,.454,.034,Color("a42521"),Stone.PANE)
		m.box(Vector3(side*.879,1.122,2.246),.114,.112,.021,SAFFRON,Stone.PANE)
		for j in 6: m.box(Vector3(side*.812,1.33,-.347+.43*j),.045,1.284,.046,STEEL,BRASS)
		for z in [-1.49,1.467]:
			var p=Vector3(side*.741,.372,z)
			_rim(m,p,side,.342,.237,RUBBER)
			_rim(m,p+side*X*.236,side,.221,.016,STEEL)
			_rim(m,p+side*X*.254,side,.153,.008,Stone.IRON)
			_rim(m,p+side*X*.262,side,.081,.022,STEEL)
			for k in 6:
				_rim(m,p+side*X*.262+Y.rotated(X,TAU*k/6.)*.11,side,.017,.021,STEEL)
		m.beam(Vector3(side*.798,1.395,2.175),Vector3(side*.798,2.135,2.968),.025,RUBBER)
	# Gas struts hold a hatch clear of the cargo deck.
	m.solid(Vector3(0,2.167,2.824),X*.921,Vector3(0,.043,-.009),Vector3(0,.129,.65),MILK,BRASS)
	m.box(Vector3(0,2.271,3.474),1.85,.137,.064,NAVY,BRASS)
	m.box(Vector3(0,2.27,3.513),.324,.055,.038,RUBBER)
	m.box(Vector3(0,1.421,-.536),1.65,.91,.093,Stone.WOOD,WOOD)
	for j in 3: m.box(Vector3(0,1.21+j*.166,-.469),1.6,.032,.069,STEEL,BRASS)
	for j in 5: m.box(Vector3((j-2)*.325,.651,.781),.019,.014,2.79,Stone.IRON,BRASS)

func _bench(parent):
	var bin=_batch(parent)
	bin.box(Vector3(0,.801,1.065),1.56,.312,.482,SAGE,Stone.CARPET)
	bin.box(Vector3(0,1.155,.643),1.54,.461,.113,Stone.WOOD,WOOD)
	bin.bake()

func _rack(parent,filled):
	var bin=_batch(parent)
	for h in [.674,1.132,1.563]:
		bin.box(Vector3(0,h,1.05),1.573,.045,2.175,STEEL,BRASS)
		bin.box(Vector3(0,h+.016,2.131),1.58,.072,.054,NAVY)
	for x in [-.737,.737]:
		bin.box(Vector3(x,1.121,2.08),.045,.942,.045,Stone.IRON,BRASS)
		if filled:
			bin.box(Vector3(x*.51,1.139,2.173),.066,.982,.021,SAFFRON,Stone.CARPET)
			bin.box(Vector3(x*.51,1.183,2.191),.084,.111,.025,RUBBER,BRASS)
	_label(bin,"مطبخ الزيتون",Vector3(0,1.583,2.17),.078,true)
	bin.bake()

func dispatch(choice:String):
	if choice not in ["pots","cooks"] or _choice==choice: return
	if _load: _load.queue_free()
	_choice=choice
	_travel=0.
	_load=Node3D.new()
	van.add_child(_load)
	var m=_batch(_load)
	if choice=="pots":
		for j in 3:
			for side in [-1,1]:
				var p=Vector3(side*.365,.668,.336+j*.72)
				_pot(m,p,true)
				_pot(m,p+Y*.437,true)
		_rack(_load,true)
	else:
		_bench(_load)
		for s in [-1,1]:
			var p=Vector3(s*.348,.525,1.206)
			_person(_load,p,PI-s*.146,2 if s<0 else 7,0 if s<0 else 1,1 if s<0 else 2,"sit")
			var q=Vector3(.443*s,.673,2.036)
			m.box(q+Y*.146,.525,.289,.293,COPPER if s>0 else SAGE,Stone.CARPET)
			for sign_x in [-1,1]:
				m.box(q+X*(sign_x*.158)+Y*.149,.047,.30,.336,MILK,Stone.CARPET)
				m.beam(q+X*(sign_x*.158)+Y*.28,q+Y*.415,.033,Stone.WOOD,Stone.CARPET)
	m.bake()
	tick(0.)

func delivery_face()->Vector3:
	return van.to_global(Vector3(0,1.27,1.87))

func tick(dt):
	_time+=dt
	if _load and _travel<2.:
		_travel=minf(_travel+dt,2.)
		var t=1.-smoothstep(.07,1.82,_travel)
		_load.position.z=(.73 if _choice=="pots" else .237)*t
		_load.position.y=.019*t*sin(PI*_travel*3.)
	for puff in _steam:
		var t=fmod(_time*.534+puff[2],1.)
		puff[0].position=puff[1]+Vector3(.065*sin(6.*t),.08+t*.538,.078*cos(5.*t))
		puff[0].scale=Vector3.ONE*maxf(.013,sin(PI*t)*1.23)

func update_view(viewer:Vector3):
	visible=global_position.distance_squared_to(viewer)<94.*94.
	if not visible: return
	for person in _crowd:
		if not is_instance_valid(person): continue
		var d=person.global_position.distance_squared_to(viewer)
		person.visible=d<49.*49.
		if person==speaker: person.attention=viewer+Y*1.58 if d<27. else null
