extends Node3D

# One reusable case for the bread truck and both handoffs. Two bagged bundles
# fit between the handles. The load and allocation sizes are fictional.
const Stone = preload("res://architecture.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const BLUE = Color("15518d")
const RIM = Color("548bbd")
const NAVY = Color("1c3548")
const BAND = Color("eda332")
const FLOUR = Color("f7ce8c")
const CRUST = Color("a65b2b")
const LIP = Color("efdcba")
const LINEN = Color("eca964")
const STEEL = Color("b9c9c4")
static var _case_mesh
static var _bag_mesh
static var _film
var pallets = []

# The same tray on the truck and on the table. The film only renders at
# arm's length. The pair of transparent bags share a single draw call.
static func tray(parent):
	if not _case_mesh:
		var solid = Stone.new()
		var film = Stone.new()
		solid.begin()
		film.begin()
		_case(solid)
		for s in [-1, 1]:
			var p = X*(s*.132) + Y*.019
			_bundle(solid, p, s)
			_bag(solid, film, p, s)
		_case_mesh = solid.bake().mesh
		_bag_mesh = film.bake().mesh
		solid.free()
		film.free()
		_film = StandardMaterial3D.new()
		_film.vertex_color_use_as_albedo = true
		_film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_film.albedo_color = Color(1., 1., 1., .23)
		_film.roughness = .24
	var shell = MeshInstance3D.new()
	shell.mesh = _case_mesh
	shell.material_override = Stone.finish
	shell.visibility_range_end = 42.
	parent.add_child(shell)
	var film = MeshInstance3D.new()
	film.mesh = _bag_mesh
	film.material_override = _film
	film.visibility_range_end = 9.
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.add_child(film)
	return shell

static func _case(m):
	m.box(Y*.011, .571, .022, .34, BLUE)
	for s in [-1, 1]:
		for t in [-1, 1]:
			m.box(Vector3(s*.272, .117, t*.155), .028, .234, .031, BLUE)
		# Rounded grip, centred on the two-hand rig's contact point.
		m.box(Vector3(s*.306, .24, 0), .033, .031, .172, RIM)
		for j in [-1, 1]:
			m.beam(Vector3(s*.28, .152, j*.077), Vector3(s*.306, .24, j*.077), .026, BLUE)
		for h in [.051, .114, .177]:
			m.box(Vector3(s*.277, h, 0), .018, .036, .328, BLUE)
			m.box(Vector3(0, h, s*.159), .554, .036, .018, BLUE.lightened(h*.33))
		for j in range(-4, 5):
			m.box(Vector3(j*.061, .115, s*.164), .014, .197, .02, BLUE)
		m.box(Vector3(0, .208, s*.16), .583, .022, .031, RIM)
		m.box(Vector3(0, .108, s*.175), .126, .114, .009, BLUE)
		m.box(Vector3(0, .112, s*.181), .111, .072, .005, LIP)
		for j in [-1, 0, 1]:
			m.solid(Vector3(j*.026, .111, s*.185), Vector3(.009, .008, 0), Vector3(-.011, .012, 0), Z*.002, BLUE)

static func _bundle(m, p, s):
	# Vary the turn, rise and colour along each edge in the stack.
	var crown
	for i in 11:
		var base = p + Vector3(.004*cos(i*2.7), .022*i, .008*sin(i*2.39+s))
		var r = .115 + .005*cos(3.43*i+s*.71)
		var tint = FLOUR.lerp(CRUST, .183 + .135*cos(i*1.72+s))
		m.drum(base, r*.897, .007, CRUST, 0, 18, r, false)
		m.drum(base + Y*.007, r, .016, tint, 0, 18, r*.874, i == 10)
		crown = base + Y*.023
	# A slightly puffed last loaf with blistered patches on the crust.
	m.drum(crown, .099, .009, FLOUR.lerp(LINEN, .36), 0, 18, .084, false)
	m.drum(crown + Y*.009, .084, .003, FLOUR, 0, 18, .056)
	for j in 23:
		var radius = .003 + j*.0034
		var rise = .011 - .003*clampf((radius-.056)/.028, 0., 1.)
		var center = crown + Z.rotated(Y, 2.41*j+s)*radius + Y*rise
		var r = .007 + .005*sin(3.47*j+s)
		m.drum(center, r, .0018, LINEN.lerp(CRUST, .55 + .36*cos(j*2.87)), 0, 7, .69*r)

static func _bag(solid, m, p, s):
	# Gather the transparent sleeve near one edge, leaving the top visible.
	var knot = Vector3(-s*.041, 0., -.048)
	var rows = [
		[.114, .004, .0], [.127, .187, .0], [.124, .252, .0],
		[.019, .287, .9], [.013, .301, 1.], [.039, .343, 1.28]
	]
	var prior = []
	for row in rows:
		var ring = []
		for i in 18:
			var crease = cos(i*2.946 + s)
			var radius = row[0]*(1. + crease*(.045 if row[2] == 0. else .26))
			var v = p + knot*row[2] + Z.rotated(Y, TAU*i/18.)*radius
			ring.append(v + Y*(row[1] + .009*crease*row[2]))
		if prior:
			for i in 18:
				var tint = Color("e1e9ed") if i%2 else Color("fff7e2")
				m.face(prior[i-1], ring[i-1], ring[i], prior[i], tint)
		prior = ring
	solid.drum(p + knot + Y*.292, .019, .008, Color("69adad"), 0, 10)

func build(_c):
	# The original flatbed floor is .92 m above the road. Leave its sides,
	# chassis and collisions intact when the two loads come off.
	var deck = Stone.new()
	add_child(deck)
	deck.begin()
	for side in [-1, 1]:
		deck.box(Vector3(side*1.12, .95, .57), .067, .055, 4.32, NAVY)
		for i in 8:
			deck.drum(Vector3(side*1.12, .978, -1.46+i*.58), .017, .008, STEEL, Stone.BRASS, 6)
	for i in 15:
		deck.box(Vector3(0, .938, -1.46+i*.29), 2.11, .036, .284, Color("8c6347"), Stone.TIMBER)
	deck.bake().visibility_range_end = 57.
	for i in 2:
		var pallet = Node3D.new()
		add_child(pallet)
		pallets.append(pallet)
		pallet.position = Vector3(0, .956, -.447+i*2.03)
		_manifest(pallet, i)

func _manifest(parent, index):
	var m = Stone.new()
	parent.add_child(m)
	m.begin()
	var cloth = Color("2c7481") if index == 0 else Color("29577c")
	for i in [-1, 0, 1]:
		m.box(Vector3(i*.807, .044, 0), .139, .088, 1.82, Stone.WOOD, Stone.TIMBER)
	m.box(Y*.107, 1.972, .039, 1.85, Color("c9986a"), Stone.TIMBER)
	for height in [.126, .46]:
		m.box(Y*(height+.16), 1.897, .32, 1.8, NAVY)
		for j in 4:
			var h = height + .044 + j*.078
			for s in [-1, 1]:
				m.box(Vector3(0, h, s*.91), 1.923, .051, .023, BLUE)
				m.box(Vector3(s*.95, h, 0), .024, .051, 1.848, BLUE)
		for s in [-1, 1]:
			for j in 4:
				m.box(Vector3((j-1.5)*.636, height+.163, s*.923), .039, .325, .033, RIM)
			for j in 6:
				m.box(Vector3(s*.965, height+.163, (j-2.5)*.364), .037, .325, .039, RIM)
	m.box(Y*.787, 1.968, .025, 1.862, BLUE)
	for j in [-1, 0, 1]:
		var basket = tray(parent)
		basket.position = Vector3(j*.637, .8, .733)
		basket.rotation.y = PI if j == 0 else 0.
	# Rain cover rolled back over the last row. Fold narrow hems down the
	# sides. Run webbing over the rolls and into the deck tie-downs.
	m.box(Vector3(0, .938, -.179), 1.932, .267, 1.451, cloth, Stone.CARPET)
	for j in 18:
		var x = (j-8.5)*.107
		var a = Vector3(x-.0535, 1.09+.013*sin(j*2.2), .553)
		var b = Vector3(x+.0535, 1.09+.013*sin((j+1)*2.2), .553)
		m.face(a, a-Z*1.47, b-Z*1.47, b, cloth)
		m.face(a, b, b-Y*.194, a-Y*.194, cloth.lightened(.11))
		# A continuous rolled edge follows each fold without gaps.
		for k in 6:
			var start = Z.rotated(X, TAU*k/6.)*.026
			var end = Z.rotated(X, TAU*(k+1)/6.)*.026
			m.face(a+start, b+start, b+end, a+end, LIP)
	for s in [-1, 1]:
		for z in [-.594, .48]:
			var low = Vector3(s*1.118, .03, z)
			var high = Vector3(s*.968, 1.129, z)
			m.solid((low+high)*.5, (high-low)*.5, Vector3(-.01, -.001*s, 0), Z*.037, BAND)
			m.box(low.lerp(high, .636), .054, .112, .098, STEEL, Stone.BRASS)
			m.box(low.lerp(high, .636)+X*(s*.026), .033, .081, .054, NAVY)
	for z in [-.594, .48]:
		m.box(Vector3(0, 1.129, z), 1.954, .018, .074, BAND)
	m.bake().visibility_range_end = 57.

func batches(count:int):
	for i in pallets.size():
		pallets[i].visible = i < count

func shot(c, elapsed:float):
	var t = smoothstep(.065, 4., elapsed)
	var eye = Vector3(-.61+1.31*t, 2.704+.791*t, 3.641+.791*t)
	var aim = Vector3(.019, 1.967-.178*t, 2.315-1.219*t)
	c.camera.position = to_global(eye)
	c.camera.look_at(to_global(aim))
	c.camera.fov = 34. + 5.*t
