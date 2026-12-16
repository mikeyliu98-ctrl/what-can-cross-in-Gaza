extends RefCounted

# A dented enamel vacuum flask appears on both sides of the street.
# Keep the tray, glasses and engraved bands in one static mesh per set.
const Batch=preload("res://architecture.gd")
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const BLUE=Color("277373")
const INK=Color("23363d")
const MILK=Color("fff0d0")
const COPPER=Color("d69449")

static func flask(m,p):
	m.drum(p,.072,.022,INK,0,20,.083)
	m.drum(p+Y*.022,.083,.231,BLUE,0,24,.073)
	for h in [.036,.049,.218,.232]:
		m.drum(p+Y*h,.086-h*.041,.006,MILK,0,24)
	for i in 12:
		var ray=Z.rotated(Y,TAU*i/12.)
		var a=p+Y*.134+ray*.081
		var b=ray.cross(Y)*.013
		m.face(a-b,a+Y*.025,a+b,a-Y*.025,COPPER)
	m.drum(p+Y*.253,.073,.028,INK,0,24,.044)
	m.drum(p+Y*.281,.044,.019,COPPER,Batch.BRASS,20)
	m.drum(p+Y*.300,.054,.072,MILK,0,20,.048)
	m.drum(p+Y*.371,.045,.009,BLUE,0,18)
	# Browning on the seam and the wrapped carrying handle.
	m.drum(p+Y*.302,.055,.008,Color("b65530"),0,20)
	var h=[Vector3(.048,.264,0),Vector3(.107,.255,0),Vector3(.12,.229,0),
		Vector3(.12,.103,0),Vector3(.108,.081,0),Vector3(.075,.073,0)]
	for i in h.size()-1: m.beam(p+h[i],p+h[i+1],.017,INK)
	m.box(p+Vector3(.12,.169,0),.026,.111,.023,COPPER)

static func mint(m,p):
	for i in 6:
		var axis=Z.rotated(Y,TAU*i/6.)
		var end=p+axis*.075+Y*(.079+(i%3)*.022)
		m.beam(p,end,.003,Color("577346"))
		for k in 3:
			var start=p.lerp(end,.53+k*.2)
			var tip=start+axis*.047+Y*.022+(1 if k%2 else -1)*X*.008
			var edge=axis.cross(Y)*.015
			var mid=(start+tip)*.5
			m.face(start,mid-edge,tip,mid+edge,Color("769a44"))
			m.face(start,mid+edge,tip,mid-edge,Color("487539"))

static func tray(parent,point,has_flask=true,full=true):
	var m=Batch.new()
	parent.add_child(m)
	m.position=point
	m.begin()
	m.drum(Vector3.ZERO,.282,.024,COPPER,Batch.BRASS,32,.296)
	m.drum(Y*.024,.273,.004,INK,0,32)
	if has_flask: flask(m,Vector3(-.12,.028,-.071))
	else:
		m.drum(Vector3(-.11,.028,-.063),.053,.066,BLUE,0,14,.075)
		mint(m,Vector3(-.11,.094,-.063))
	for i in 3:
		var b=[Vector3(.125,.028,-.087),Vector3(.124,.028,.094),Vector3(-.054,.028,.129)][i]
		glass(m,b,full)
	m.bake()
	return m

static func table(parent):
	var m=Batch.new()
	parent.add_child(m)
	m.position=Vector3(.69,0,1.56)
	m.begin()
	for x in [-1,1]:
		for z in [-1,1]:
			var p=Vector3(x*.193,.038,z*.193)
			m.beam(p,p+Y*.73,.049,Batch.WOOD,Batch.TIMBER)
		m.box(Vector3(x*.193,.264,0),.04,.054,.40,INK)
	m.drum(Y*.728,.336,.048,Batch.WOOD,Batch.TIMBER,24)
	m.drum(Y*.758,.339,.009,COPPER,Batch.BRASS,24)
	m.bake()
	tray(m,Y*.776)
	return m

static func glass(m,b,full):
	m.drum(b,.06,.008,MILK,0,16,.077)
	m.drum(b+Y*.008,.038,.012,Color("ba9b69"),0,16)
	m.drum(b+Y*.02,.032,.078,Color("a35022") if full else Color("7a938a"),0,16,.045)
	for h in [.047,.087,.100]: m.drum(b+Y*h,.031+h*.164,.004,COPPER,Batch.BRASS,16)
	m.drum(b+Y*.104,.041,.002,Color("60290f") if full else INK,0,16)
	m.beam(b+Y*.084,b+Y*.148+X*.043,.005,MILK)
