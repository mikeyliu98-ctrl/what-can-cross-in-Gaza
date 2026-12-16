extends Node3D
# A street to recognise on the return trip. Painted projecting signs can be
# read at an angle from either direction. A second layer of shade cloth,
# airing racks and plants shows up closer. All furnishing is wall mounted.
const Stone=preload("res://architecture.gd")
const Souq=preload("res://souq.gd")
const Arabic=preload("res://fonts/NotoSansArabic-Regular.ttf")
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const BRONZE=Color("bd884f")
const IRON=Color("413f39")
const LINEN=Color("f7e3b2")
const WOOD=Color("784536")
const SAFFRON=Color("ffb740")
const LEAF=Color("98b853")
const PAINT=[Color("155f66"),Color("993326"),Color("2e6856"),Color("325281"),Color("8b3c45"),Color("b9632c")]
const NAMES=["البحر","القهوة","البرتقال","الياسمين","الرمان","الزيتون"]
enum { SEA, COFFEE, ORANGE, JASMINE, POMEGRANATE, OLIVE }

# Hand-placed against intact facades on both city layers (including the
# reduced-detail silhouettes). x, z, outward yaw, span, storeys, colour,
# optional sign side, optional canvas width. Keep the two gates, kitchen
# serving counter, shop shutters, stop and bakery loading areas clear.
const FRONTS=[
	[217.73,517.21,2.4586,17.7,4,OLIVE,1],
	[230.71,509.19,-.7752,13.5,3,SEA,1,8.5],
	[245.51,525.40,-.8238,7.,2,COFFEE,1],
	[257.58,537.97,-.7695,13.,3,ORANGE,-1],
	[282.79,580.04,2.2813,23.3,4,JASMINE,-1],
	[289.01,568.37,-.7151,9.8,4,OLIVE],
	[293.85,544.63,.8799,9.5,2,POMEGRANATE,1,7.4],
	[299.64,600.26,2.3562,6.1,3,SEA],
	[308.24,609.91,2.3987,4.7,2,ORANGE],
	[316.32,592.89,-.8246,14.2,2,COFFEE,-1,9.8],
	[325.56,600.19,-.7967,6.1,2,SEA],
	[330.48,609.01,-.7283,9.5,2,ORANGE,1],
	[340.72,611.86,-.6857,5.4,4,POMEGRANATE],
	[356.60,633.85,-.7707,4.7,8,OLIVE,-1],
	[420.37,718.60,2.4181,7.8,6,OLIVE],
	[429.70,726.86,2.4433,10.2,3,JASMINE,-1],
	[433.93,711.81,-.7555,16.3,2,ORANGE,1,10.8],
	[445.66,723.25,-.8084,12.,5,POMEGRANATE],
	[459.80,754.93,2.4743,16.5,4,SEA,1,9.2],
	[469.74,744.36,-.7302,15.1,2,OLIVE,1,8.4],
	[471.61,766.33,2.3499,10.7,3,COFFEE],
	[481.72,754.22,-.7188,9.3,3,POMEGRANATE,-1,6.3],
	[483.66,778.74,2.3493,20.,4,ORANGE],
	[495.28,767.85,-.7395,7.5,5,JASMINE,-1],
	[453.89,723.64,.7673,11.4,5,SEA,1,7.6],
	[466.43,713.58,.7929,9.,2,OLIVE],
	[467.93,735.52,-2.3571,10.8,2,COFFEE,1,7.4],
	[473.43,699.29,.8836,14.7,3,ORANGE],
	[483.62,686.83,.8819,12.8,3,POMEGRANATE,1],
	[493.24,689.84,.7856,4.6,3,SEA]
]

# The street arcs are given in the same order as block.street. Leave a
# gap in the verge plantings wherever a crossing interrupts the kerb.
const VERGES=[
	[219.1,510.8,248.7,539.1,[[1.,39.]],[[23.,38.]]],
	[248.7,539.1,278.2,567.3,[[1.,37.]],[[12.5,16.]]],
	[278.2,567.3,299.9,589.1,[[4.,29.]],[[21.5,29.]]],
	[299.9,589.1,321.7,611.,[[1.5,29.]],[[1.5,27.]]],
	[321.7,611.,345.5,633.6,[[1.5,31.]],[[4.,31.]]],
	[345.5,633.6,369.2,656.2,[[1.5,31.]],[[1.5,31.]]],
	[369.2,656.2,393.,678.8,[[1.5,31.]],[[1.5,12.5],[21.,31.]]],
	[393.,678.8,409.,698.,[[1.5,23.]],[[1.5,23.]]],
	[409.,698.,431.9,720.5,[[1.5,30.]],[[1.5,30.]]],
	[431.9,720.5,454.9,742.9,[[1.5,27.]],[[1.5,10.5],[24.,29.]]],
	[454.9,742.9,477.4,763.3,[[3.,29.]],[[21.,29.]]],
	[477.4,763.3,500.,783.7,[[1.5,28.]],[[1.5,28.]]]
]

var _last=Vector2.INF
var _made={}
var _signs={}
var _to_build=[]
var _curbs=[]

func _init():
	for row in VERGES:
		_curbs.append(Vector2(row[0]+row[2],row[1]+row[3])*.5)

func update_view(_c,p:Vector2):
	if p.distance_squared_to(_last)>=25.:
		_last=p
		_to_build.clear()
		visible=Rect2(95,390,525,510).has_point(p)
		if not visible: return
		for i in FRONTS.size()+VERGES.size():
			var street=i>=FRONTS.size()
			var point=_curbs[i-FRONTS.size()] if street else Vector2(FRONTS[i][0],FRONTS[i][1])
			var d=p.distance_squared_to(point)
			var near=d<(76.*76. if street else 102.*102.)
			if i in _made:
				_made[i].visible=near
			elif near:
				_to_build.append([d,i])
		_to_build.sort_custom(func(a,b):return a[0]>b[0])
	# One small mesh per frame on a cold approach. The fixed-size cache
	# survives street visits and period changes without another upload.
	if not _to_build.is_empty():
		var i=_to_build.pop_back()[1]
		_made[i]=_front(FRONTS[i]) if i<FRONTS.size() else _verge(i-FRONTS.size())

func _piece(parent,mesh,limit,shadows=true):
	var view=MeshInstance3D.new()
	view.mesh=mesh
	view.material_override=Stone.finish
	view.visibility_range_end=limit
	view.visibility_range_end_margin=3.
	if not shadows: view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)
	return view

func _finish(m):
	var mesh=m.bake().mesh
	m.free()
	return mesh

func _front(a):
	var root=Node3D.new()
	root.position=Vector3(a[0],0.,a[1])
	root.rotation.y=a[2]
	var style=a[5]
	var side=a[6] if a.size()>6 else 0
	var colour=PAINT[style]
	var m=Stone.new()
	m.begin()
	var garden=Souq.new()
	# Racks on alternate sides, clear of the projecting enamel sign.
	var rack_side=-side if side else (1 if int(a[0])%2 else -1)
	var span=minf(a[3]*.28,3.8)
	var rack=Vector3(rack_side*(a[3]*.42-span*.5),3.49,1.58)
	_box_garden(m,garden,rack,span,colour,a.size()<8)
	if a[4]>2:
		var high=Vector3(-rack.x*.7,6.58,1.58)
		if int(a[0])%3:
			_airing(m,garden,high,style)
		else:
			_box_garden(m,garden,high,span,colour)
	if a.size()>7: _shade(m,colour,a[7])
	if side:
		var pivot=Vector3((a[3]*.5-.85)*side,4.37,2.15)
		_bracket(m,pivot)
		if style not in _signs: _signs[style]=_paint_sign(style)
		for s in [-1,1]:
			var plate=_piece(root,_signs[style],76.,false)
			plate.position=pivot+X*s*.054
			plate.rotation.y=s*PI*.5
			var label=Label3D.new()
			label.font=Arabic
			label.font_size=78
			label.pixel_size=.0047
			label.outline_size=0
			label.double_sided=false
			label.modulate=LINEN
			label.text=NAMES[style]
			label.position=Vector3(0,-.55,.026)
			label.visibility_range_end=55.
			plate.add_child(label)
	_piece(root,_finish(m),81.)
	garden.build(root)
	add_child(root)
	return root

# Timber window boxes with two cantilevered straps, brass end caps,
# a second strip of glazed tile and jasmine spilling over the cornice.
func _box_garden(m,g,p,w,colour,lamp=false):
	m.box(p,w,.37,.45,colour,Stone.TIMBER)
	for edge in [-1,1]:
		var pin=p+X*(w*.43)*edge
		m.box(pin-Z*.96,.09,.13,1.39,IRON,Stone.BRASS)
		m.beam(pin-Z*1.54-Y*.45,pin-Z*.25,.072,IRON)
		m.box(pin,.067,.39,.47,BRONZE,Stone.BRASS)
		m.box(p+Y*.172*edge,w+.074,.061,.49,WOOD,Stone.TIMBER)
	# Slatted pergola behind the lower box, fitted between the corbels
	# rather than protruding into an upper storey window.
	if p.y<4.:
		for i in 7:
			m.box(p-Z*(.325+i*.192)-Y*.14,w+.07,.11,.11,WOOD,Stone.TIMBER)
		var pin=p-Y*.19+Z*.046
		m.box(pin,w+.12,.09,.19,BRONZE,Stone.BRASS)
		if lamp and w>2.2 and colour in [PAINT[SEA],PAINT[COFFEE],PAINT[JASMINE]]:
			m.lamp(pin,.14)
	m.box(p+Y*.17,w-.05,.035,.43,Color("3c2823"))
	m.box(p+Z*.23,w,.046,.014,LINEN)
	var count=ceili(w/.88)
	for i in count:
		var at=p+X*w*((i+.5)/count-.5)+Y*.20
		g.place(Souq.JASMINE,at,Z,Color.WHITE,Vector3(w/count,1.35+.35*sin(i+p.x),1.25))

func _airing(m,g,p,style):
	var rail=p+Y*1.86+Z*.08
	m.box(rail,3.66,.034,.034,IRON,Stone.BRASS)
	for s in [-1,1]:
		var pin=rail+X*1.78*s
		m.box(pin-Z*.84,.054,.06,1.8,IRON)
		m.beam(pin-Z*1.59-Y*.59,pin-Z*.28,.041,IRON)
	for i in 3:
		var at=rail+X*(i-1)*1.12
		var cloth=LINEN if i==1 else PAINT[(style+i)%6].lightened(.15)
		g.place(Souq.CLOTH,at,Z,cloth,Vector3(.92,1.22+.26*sin(i+style),1.))
		for s in [-1,1]: m.box(at+X*.34*s,.032,.15,.058,BRONZE,Stone.TIMBER)

# A longer outer shade hangs over the original short awning. The inner
# roller and shop door remain operable. Natural scallops in the valance
# cast a broken shadow on the pavement, above pedestrians' head height.
func _shade(m,colour,w):
	var n=roundi(w/.78)
	var front=Vector3(0,2.664,2.28)
	var wall=Vector3(0,2.992,0.)
	m.box(front,w+.15,.064,.073,IRON,Stone.BRASS)
	for s in [-1,1]:
		var x=X*w*.474*s
		m.beam(x+wall-Y*.54,x+front-Y*.045,.059,IRON)
		m.beam(x+wall,x+front,.067,WOOD,Stone.TIMBER)
		m.box(front+x,.138,.094,.116,BRONZE,Stone.BRASS)
	for i in n:
		var a=X*w*(float(i)/n-.5)
		var b=a+X*w/n
		for k in 5:
			var cuts=[0.,.042,.125,.158,.946,1.]
			var left=a.lerp(b,cuts[k])
			var right=a.lerp(b,cuts[k+1])
			var tint=[colour.darkened(.16),LINEN,BRONZE,colour,LINEN][k]
			var low=front+Y*.038
			m.face(left+low,left+wall,right+wall,right+low,tint)
		var lip=front+Y*.039+Z*.043
		for j in 6:
			var l=lip+a.lerp(b,j/6.)
			var r=lip+a.lerp(b,(j+1)/6.)
			var u=l-Y*(.18+.104*sin(j*PI/6))
			var v=r-Y*(.18+.104*sin((j+1)*PI/6))
			m.face(u,l,r,v,colour)
			m.face(u-Y*.038,u,v,v-Y*.038,LINEN)
		var c=lip+(a+b)*.5+Z*.006-Y*.128
		m.face(c-X*.107,c+Y*.075,c+X*.107,c-Y*.075,LINEN)

func _bracket(m,p):
	var bar=p+Y*1.21-Z*2.19
	m.box(bar+Z*1.525,.08,.096,3.15,IRON,Stone.BRASS)
	m.beam(bar-Y*.88,bar+Z*1.38,.075,IRON,Stone.BRASS)
	m.box(bar+Z*.12-Y*.42,.23,1.19,.25,IRON)
	m.drum(bar+Z*3.06-Y*.108,.098,.216,BRONZE,Stone.BRASS,8)
	m.box(p-Y*.098,.106,1.63,1.595,IRON,Stone.TIMBER)
	for s in [-1,1]:
		m.box(p+Y*.944+Z*.566*s,.036,.52,.034,BRONZE,Stone.BRASS)

# Flat-cut, layered enamels. Build one reusable mesh per motif and turn
# a second copy round for the other approach so neither side reads backwards.
func _panel(m,p,w,h,tint):
	var l=X*w*.5
	var v=Y*h*.5
	m.face(p-l-v,p-l+v,p+l+v,p+l-v,tint)

func _oval(m,p,rx,ry,tint,n=16,angle=0.):
	var dx=X.rotated(Z,angle)*rx
	var dy=Y.rotated(Z,angle)*ry
	for i in n:
		var a=i*TAU/n
		var b=(i+1)*TAU/n
		m.face(p,p+dx*cos(a)+dy*sin(a),p+dx*cos(b)+dy*sin(b),p,tint)

func _stroke(m,a,b,width,tint):
	var d=(a-b).normalized().cross(Z)*width*.5
	m.face(a-d,a+d,b+d,b-d,tint)

func _paint_sign(style):
	var m=Stone.new()
	m.begin()
	var tone=PAINT[style]
	var mid=Y*.17
	# A raised circular crown and pin-striped brass edge.
	m.drum(mid+Y*.70,.049,.156,BRONZE,Stone.BRASS,6)
	_oval(m,mid,.788,.838,BRONZE,28)
	_oval(m,mid+Z*.002,.747,.781,tone,28)
	_panel(m,Z*.003-Y*.15,1.59,1.52,BRONZE)
	_panel(m,Z*.005-Y*.15,1.51,1.445,tone)
	_panel(m,Z*.007-Y*.26,1.43,.026,SAFFRON)
	for s in [-1,1]:
		for t in [-.81,.49]:
			_oval(m,X*s*.691+Y*t+Z*.009,.026,.026,LINEN,6)
	var p=mid+Z*.01+Y*.063
	match style:
		SEA:
			_oval(m,p+Y*.18+X*.18,.235,.235,SAFFRON)
			p+=Z*.002
			m.face(p-X*.465-Y*.084,p-Y*.238-X*.284,p-Y*.234+X*.27,p+X*.517-Y*.084,LINEN)
			m.face(p,p+X*.35,p+Y*.441,p,LINEN)
			m.face(p-X*.044,p-X*.044+Y*.51,p-X*.372,p-X*.372,LINEN)
			_panel(m,p-Y*.318,.88,.032,SAFFRON)
		COFFEE:
			_oval(m,p+X*.333,.176,.156,SAFFRON)
			_oval(m,p+X*.333+Z*.002,.124,.103,tone)
			p+=Z*.004
			m.face(p-X*.21-Y*.229,p-X*.364+Y*.116,p+X*.364+Y*.116,p+X*.21-Y*.229,LINEN)
			_oval(m,p+Y*.12,.364,.088,SAFFRON)
			_oval(m,p+Y*.127+Z*.002,.299,.049,WOOD)
			_oval(m,p-Y*.29,.48,.039,SAFFRON)
			for i in 3:
				var q=p+X*(i-1)*.142+Y*.455
				_stroke(m,q,q-X*.047-Y*.106,.037,LINEN)
				_stroke(m,q-X*.047-Y*.106,q-Y*.198,.037,LINEN)
		ORANGE,POMEGRANATE:
			_oval(m,p-X*.162+Y*.376,.183,.076,LEAF,12,-.46)
			_oval(m,p+X*.18+Y*.395,.18,.069,LINEN,12,.45)
			_oval(m,p,.339,.33,SAFFRON)
			p+=Z*.003
			_oval(m,p,.281,.274,LINEN)
			p+=Z*.003
			if style==ORANGE:
				for i in 7:
					var v=Y.rotated(Z,i*TAU/7.)
					m.face(p+v*.028,p+v.rotated(Z,-.367)*.235,p+v*.251,p+v.rotated(Z,.367)*.235,Color("ef7f28"))
			else:
				for i in 9:
					_oval(m,p+Y.rotated(Z,i*TAU/9.)*.183,.05,.058,tone,8)
				_oval(m,p,.095,.086,tone,8)
		JASMINE:
			for i in 6:
				_oval(m,p+Y.rotated(Z,i*TAU/6.)*.233,.086,.173,LINEN,12,i*TAU/6.)
			_oval(m,p+Z*.003,.114,.114,SAFFRON)
		OLIVE:
			_stroke(m,p-X*.388-Y*.28,p+X*.344+Y*.346,.034,LINEN)
			for i in 4:
				var q=p+Vector3((i-1.6)*.173,(i-1.6)*.146+.05,.003)
				_oval(m,q+Y*.128,.064,.175,LEAF,10,.16)
				_oval(m,q+X*.169-Y*.026,.157,.057,LINEN,10,.24)
			for j in 3:
				_oval(m,p+X*(j-1)*.168-Y*.24,.071,.104,SAFFRON,10,-.3)
	return _finish(m)

# Small dry leaves, chips of limestone, and tufts in the damp joints
# directly beside the kerb. One short-range draw per stretch, no physics.
func _verge(i):
	var row=VERGES[i]
	var a=Vector3(row[0],.017,row[1])
	var direction=a.direction_to(Vector3(row[2],.017,row[3]))
	var rng=RandomNumberGenerator.new()
	rng.seed=5021+911*i
	var m=Stone.new()
	m.begin()
	for s in [-1,1]:
		var outward=direction.cross(Y)*s
		for span in row[4 if s<0 else 5]:
			var progress=span[0]+.31
			while progress<span[1]:
				var foot=direction*progress+outward*4.43
				var tint=Color("65713b").lerp(Color("ac903f"),rng.randf()*.73)
				var h=rng.randf_range(.10,.36)
				for k in 6:
					var v=outward.rotated(Y,2.4*k)
					var w=v.cross(Y)
					var p=foot+direction*rng.randf_range(-.146,.146)
					var elbow=p+(Y*.58+v*.32)*h
					var end=p+(Y*rng.randf_range(.52,1.1)+v*.6)*h
					m.face(p-w*.024,elbow-w*.017,end,p+w*.022,tint.darkened(.13*k))
					m.face(p+w*.022,end,elbow+w*.015,p+w*.022,tint)
				# Folded leaves. A shadow triangle under each keeps them
				# grounded when the performance preset omits near shadows.
				for k in 7:
					var v=outward.rotated(Y,rng.randf()*TAU)
					var w=v.cross(Y)
					var p=foot+direction*rng.randf_range(-.78,.78)-outward*pow(rng.randf(),3)*.74+Y*.006
					var length_leaf=rng.randf_range(.084,.178)
					var tip=p+v*length_leaf
					var middle=(p+tip)*.5
					m.face(p,middle-w*.042,tip,middle+w*.041,Color("584732"))
					var leaf=[Color("b99d56"),Color("92522e"),Color("7c7e38"),Color("b6a788")][rng.randi()%4]
					m.face(p+Y*.021,middle-w*.036+Y*.006,tip+Y*.017,middle+w*.038+Y*.012,leaf)
				progress+=rng.randf_range(1.7,5.1)
	# Keep object-space coordinates near the origin. Its node provides
	# the district placement and the GPU handles frustum/distance culling.
	var view=_piece(self,_finish(m),47.,false)
	view.position=a
	return view
