extends Node3D

# Day four rides on the shared flatbed. The rack, straps, enamel, webbing and
# wood are one welded visual batch. Leave the truck's physics entirely alone.
const Kit=preload("res://architecture.gd")
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const STEEL=Color("abbab7")
const SILVER=Color("d4d8cb")
const NAVY=Color("183747")
const AMBER=Color("ffb43d")
const IVORY=Color("ffedcc")
const MOSS=Color("215646")
const RUBBER=Color("212729")
const METAL=Kit.BRASS
const COLUMNS=[-.53,.53]
const ROWS=[-.49,.65,1.79]
var kind=""
var passenger
var bag
var _glass
var _was_visible=false

func build(c,load_kind:String):
	kind=load_kind
	var m=Kit.new()
	m.begin()
	_deck(m)
	if kind in ["batch","empty"]:
		_rack(m,kind=="batch")
	else:
		_crates(m)
		if kind=="return":
			_cab(c,m)
			bag=load("res://ride_actors.gd").work_bag(self)
			bag.position=Vector3(.889,1.652,-1.207)
			bag.rotation.y=-.095
			# A short tie through the canvas grip fixes it to the front rail.
			m.beam(Vector3(1.21,1.43,-1.27),bag.position,.034,AMBER)
			m.beam(Vector3(.514,1.30,-1.22),bag.position,.034,AMBER)
	var shell=m.bake()
	m.remove_child(shell)
	m.free()
	add_child(shell)
	shell.visibility_range_end=57.

func _deck(m):
	# Floor at .92 m. The tie-down rails run inside the original side panels.
	for i in 12:
		var tint=Color("815b40").lightened(.068*sin(2.4*i))
		m.box(Vector3((i-5.5)*.195,.94,.561),.191,.04,4.35,tint,Kit.TIMBER)
	for side in [-1,1]:
		var x=side*1.14
		m.box(Vector3(x,.978,.56),.078,.04,4.36,RUBBER)
		for j in 8:
			m.drum(Vector3(x,.998,-1.45+j*.57),.019,.009,STEEL,METAL,6)
		for z in [-1.47,2.52]:
			m.box(Vector3(side*.53,.971,z),1.032,.023,.09,STEEL,METAL)

func _rack(m,full):
	for z in ROWS:
		for x in COLUMNS:
			var p=Vector3(x,1.067,z)
			m.box(p-Y*.061,.99,.088,.98,Kit.IRON,METAL)
			m.box(p-Y*.012,.923,.023,.924,NAVY)
			# Six circles are left in the rubber mat once the pots go out.
			m.drum(p,.389,.012,RUBBER,0,20)
			m.drum(p+Y*.012,.354,.009,Color("524e46"),0,20)
			for s in [-1,1]:
				m.box(p+Z*(s*.477)+Y*.037,.99,.136,.047,STEEL,METAL)
				m.box(p+X*(s*.47)+Y*.037,.044,.136,.933,STEEL,METAL)
			if full: _carrier(m,p+Y*.021)
		for side in [-1,1]:
			var anchor=Vector3(side*1.11,1.057,z+.15)
			m.box(anchor,.147,.108,.122,Kit.IRON,METAL)
			if full:
				var upper=Vector3(side*.852,1.814,z+.15)
				m.solid((anchor+upper)*.5,(upper-anchor)*.5,Vector3(.011,side*.003,0),Z*.052,AMBER)
				m.box(anchor.lerp(upper,.43),.115,.145,.138,RUBBER,METAL)
				m.box(anchor.lerp(upper,.43)+Z*.072,.066,.094,.015,STEEL,METAL)
			else:
				m.drum(anchor+Y*.054,.073,.118,AMBER,0,10)
				m.drum(anchor+Y*.172,.024,.004,RUBBER,0,10)
		if full: m.box(Vector3(0,1.815,z+.15),1.719,.022,.104,AMBER)

func _carrier(m,p):
	# The kitchen pots nest in insulated jackets. Leave a silver lid and
	# navy enamel bands exposed above each jacket to match the serving table.
	m.drum(p,.335,.47,MOSS,0,20,.355)
	for h in [.024,.397]: m.drum(p+Y*h,.359,.04,STEEL,METAL,20)
	m.drum(p+Y*.47,.348,.179,STEEL,METAL,20)
	for h in [.545,.591]: m.drum(p+Y*h,.352,.023,NAVY,0,20)
	m.drum(p+Y*.646,.369,.035,SILVER,METAL,20,.34)
	m.drum(p+Y*.681,.34,.029,STEEL,METAL,20,.18)
	m.drum(p+Y*.71,.17,.011,SILVER,METAL,20)
	m.drum(p+Y*.721,.071,.058,RUBBER)
	m.drum(p+Y*.779,.079,.023,Kit.IRON)
	for s in [-1,1]:
		m.box(p+Z*(s*.353)+Y*.245,.165,.172,.028,IVORY)
		m.box(p+Z*(s*.372)+Y*.229,.119,.047,.014,Color("af5733"))
		for k in [-1,1]:
			m.box(p+Vector3(s*.386,.52,k*.099),.112,.038,.045,STEEL,METAL)
		m.box(p+Vector3(s*.429,.523,0),.043,.056,.236,RUBBER)

func _crate(m,p,w,d,h):
	m.box(p+Y*.024,w,.048,d,MOSS)
	for s in [-1,1]:
		for t in [-1,1]:
			m.box(p+Vector3(s*(w-.065)*.5,h*.5,t*(d-.065)*.5),.067,h,.067,MOSS)
		for j in 3:
			var level=h*(.26+.284*j)
			var tint=MOSS.lightened(.035*j)
			m.box(p+Vector3(s*(w-.046)*.5,level,0),.041,h*.186,d,tint)
			m.box(p+Vector3(0,level,s*(d-.046)*.5),w,h*.186,.041,tint)
		m.box(p+Vector3(0,h,s*d*.5),w+.042,.057,.058,AMBER)
		m.box(p+Vector3(s*w*.5,h,0),.057,.057,d+.046,AMBER)

func _crates(m):
	_crate(m,Vector3(.53,.961,-1.08),1.02,.843,.287)
	_crate(m,Vector3(-.53,.961,-1.08),1.02,.843,.53)
	for k in 4:
		m.box(Vector3(.53+.012*sin(3.*k),1.04+.067*k,-1.078),.96,.068,.771,IVORY if k%2 else STEEL,Kit.CARPET)
	for side in [-1,1]:
		var p=Vector3(side*.529,.961,1.756)
		_crate(m,p,1.,1.24,.509)
		# The yellow stack lip, open handles and slatted bottom read from above.
		for i in 5: m.box(p+Vector3((i-2)*.172,.058,0),.032,.023,1.12,Kit.IRON)
		for end in [-1,1]:
			m.box(p+Z*(end*.627)+Y*.38,.302,.093,.028,RUBBER)
			m.box(p+Z*(end*.64)+Y*.449,.373,.04,.055,STEEL,METAL)
	for z in [-.82,1.59]:
		var high=1.509 if z>0. else 1.53
		m.box(Vector3(0,high,z),2.48,.022,.072,IVORY)
		m.box(Vector3(0,high+.014,z),2.48,.012,.038,Color("d66a36"))
		for side in [-1,1]:
			m.box(Vector3(1.225*side,high,z),.086,.053,.105,Kit.IRON,METAL)

func _cab(c,m):
	# Only the visual placeholder glass is replaced. Keep its matching
	# collision shape, all insignia and the door pillars in the scene.
	for part in c.truck.get_children():
		if part is MeshInstance3D and part.mesh is BoxMesh and part.position.is_equal_approx(Vector3(0,2.38,-2.62)):
			_glass=part
			_was_visible=part.visible
			part.hide()
			break
	var tinted=Color("274554")
	m.box(Vector3(0,2.38,-3.515),2.47,.98,.05,tinted)
	m.box(Vector3(-1.21,2.38,-2.62),.05,.98,1.82,tinted)
	m.box(Vector3(0,2.38,-1.761),2.45,.98,.102,RUBBER)
	m.box(Vector3(-.26,2.38,-2.62),.052,.96,1.79,tinted)
	m.box(Vector3(.76,2.075,-2.292),.607,.664,.145,NAVY)
	m.box(Vector3(.76,2.53,-2.318),.45,.269,.145,Kit.IRON)
	m.box(Vector3(.76,2.53,-2.397),.396,.222,.036,NAVY)
	for i in 3:
		m.box(Vector3(.99,1.93+i*.155,-2.371),.093,.012,.016,STEEL)
	for x in [.65,.84]:
		m.box(Vector3(x,2.397,-2.293),.022,.123,.039,STEEL,METAL)
	m.box(Vector3(.49,2.,-2.665),1.46,.019,1.63,NAVY)
	m.box(Vector3(.49,2.024,-3.35),1.46,.126,.284,RUBBER)
	m.box(Vector3(.49,2.107,-3.42),1.46,.049,.142,Kit.IRON)
	m.box(Vector3(.49,2.075,-3.203),1.46,.012,.018,STEEL,METAL)
	# The cook's thermos, a travel mug and the folded route slip.
	m.drum(Vector3(.186,2.009,-2.98),.084,.294,MOSS)
	m.drum(Vector3(.186,2.303,-2.98),.081,.059,STEEL,METAL)
	m.drum(Vector3(.186,2.362,-2.98),.069,.026,RUBBER)
	m.drum(Vector3(.27,2.091,-3.28),.056,.119,IVORY,0,10,.065)
	m.drum(Vector3(.27,2.21,-3.28),.055,.004,Kit.WOOD,0,10)
	for i in 3: m.box(Vector3(.77,2.092+i*.007,-3.273),.36,.008,.137,IVORY)
	# Three-point restraint follows the seated torso to the inner hip.
	var a=Vector3(1.175,2.626,-2.167)
	var b=Vector3(.957,2.483,-2.631)
	var d=Vector3(.825,2.206,-2.786)
	var e=Vector3(.591,2.007,-2.692)
	var path=PackedVector3Array([a,a.lerp(b,.87),b,Vector3(.949,2.409,-2.722),Vector3(.905,2.315,-2.765),d,e])
	var prior=Y*.027
	for i in range(1,path.size()):
		var end=path[i]
		var start=path[i-1]
		var side=Vector3(-.72,.69,0).normalized()*.027
		var across=prior.lerp(side,smoothstep(1.,4.,float(i)))
		m.face(start-prior,start+prior,end+across,end-across,RUBBER)
		prior=across
	for y in [1.971,2.81]:
		m.box(Vector3(1.235,y,-2.75),.067,.083,1.37,RUBBER)
	for z in [-3.418,-2.205]:
		m.box(Vector3(1.235,2.391,z),.066,.87,.038,RUBBER)
	m.box(Vector3(1.227,2.06,-2.813),.026,.092,1.17,tinted,Kit.PANE)
	passenger=preload("res://ticket_resident.gd").new()
	passenger.npc=true
	passenger.carries=false
	passenger.crew=false
	passenger.activity="sit"
	passenger.variant=2
	passenger.identity.gender=1
	passenger.identity.style=0
	passenger.identity.tone=1
	passenger.position=Vector3(.784,1.416,-2.825)
	add_child(passenger)
	passenger.fit_sleeves()
	var fill=OmniLight3D.new()
	fill.light_color=Color("ffe5bf")
	fill.light_energy=1.89
	fill.light_specular=.19
	fill.omni_range=1.9
	fill.distance_fade_enabled=true
	fill.distance_fade_begin=5.
	fill.distance_fade_length=2.
	fill.position=Vector3(1.39,2.63,-3.27)
	add_child(fill)

func shot(c,elapsed:float):
	var t=smoothstep(.08,2.,elapsed)
	var eye=Vector3(1.62-.917*t,3.126+.21*t,4.64-.24*t)
	var aim=Vector3(0,1.49,.914)
	if kind=="return":
		eye=Vector3(2.677-.448*t,2.783-.173*t,-.946-2.224*t)
		aim=Vector3(.82,1.499+1.11*t,-1.19-1.535*t)
		passenger.look_timer=1.3
		passenger.look_target=Vector2(-.75*t,-.046*t)
	c.camera.position=to_global(eye)
	c.camera.look_at(to_global(aim))
	c.camera.fov=39.-8.5*t if kind=="return" else 39.

func cleanup():
	if is_instance_valid(_glass):
		_glass.visible=_was_visible
		_glass=null

func _exit_tree():
	cleanup()
