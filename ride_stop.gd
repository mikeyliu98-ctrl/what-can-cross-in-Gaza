extends Node3D

# The same footprint faces the road in both neighbourhoods. A single
# close-up mesh holds small fittings and the things people left behind.
const Stone = preload("res://architecture.gd")
const Arabic = preload("res://fonts/NotoSansArabic-Regular.ttf")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const BLUE = Color("185258")
const SEA = Color("2c8a83")
const INK = Color("192d35")
const MILK = Color("f6e8cd")
const GOLD = Color("efa94a")
const WOOD = Color("a9683c")
const RUST = Color("ae472f")
const SLATE = Color("585349")
const STEEL = Color("b0b9af")

func build(c, pickup: bool):
	var shell = Stone.new()
	var detail = Stone.new()
	add_child(shell)
	add_child(detail)
	shell.begin()
	detail.begin()
	var world = c.world
	shell.box(Vector3(0, .002, .98), 5.18, .056, 1.96, Color("bbaa95"), Stone.TILE)
	shell.box(Vector3(0, .095, .14), 5.05, .18, .28, SLATE, Stone.BLOCK)
	world.collider(shell, Vector3(0, 1.24, .12), Vector3(5., 2.48, .24))
	if pickup:
		_shelter(shell, detail, world)
		_bench(shell, detail, world)
		_light(Vector3(-.72, 2.17, 1.56), "ffe9be", 1.2)
		# The cook steps beyond the shelter as he recognises the driver.
		_light(Vector3(.85, 2.24, 3.12), "ffe3ca", 1.31)
	else:
		_breakfast(shell, detail, world)
		_table(shell, detail, world)
		_light(Vector3(.54, 2.09, 1.87), "ffdea4", 1.69)
	_light(Vector3(-1.67 if not pickup else 1.67, 1.47, 1.93), "d9edff", .74)
	shell.bake()
	detail.bake().visibility_range_end = 29.

func update_view(viewer: Vector3):
	visible = global_position.distance_squared_to(viewer) < 106. * 106.

func _light(p, tint, energy):
	var light = OmniLight3D.new()
	light.position = p
	light.light_color = Color(tint)
	light.light_energy = energy
	light.light_specular = .36
	light.omni_range = 3.48
	light.distance_fade_enabled = true
	light.distance_fade_begin = 9.
	light.distance_fade_length = 5.
	add_child(light)

func _label(world, text, p, size):
	var label = world.sign_text(self, text, p, size, MILK)
	label.font = Arabic
	label.visibility_range_end = 46.
	label.double_sided = false

func _shelter(m, d, world):
	# A freestanding blue ceramic screen with a continuous diamond frieze.
	m.box(Vector3(0, 1.33, .108), 4.93, 2.41, .18, Color("a59170"), Stone.BLOCK)
	for i in 20:
		var x = (i - 9.5) * .241
		for j in 9:
			var p = Vector3(x, .294 + j * .241, .202)
			var hue = MILK if j >= 4 else SEA
			if j == 0 or j == 3: hue = BLUE
			if (i * 3 + j * 7) % 29 == 0: hue = hue.darkened(.16)
			# The mortar bed hides all but the glazed face.
			var tile = p + Z*.0095
			m.face(tile - X*.118 - Y*.118, tile - X*.118 + Y*.118,
				tile + X*.118 + Y*.118, tile + X*.118 - Y*.118, hue, Stone.MARBLE)
			if j == 3:
				d.solid(p + Z * .012, Vector3(.081, .081, 0), Vector3(-.081, .081, 0), Z * .004, MILK, Stone.MARBLE)
				d.solid(p + Z * .017, Vector3(.051, .051, 0), Vector3(-.051, .051, 0), Z * .003, GOLD if i % 2 else SEA, Stone.MARBLE)
	m.box(Vector3(0, 2.28, .23), 4.84, .405, .06, BLUE, Stone.MARBLE)
	_label(world, "موقف الحافلات", Vector3(.23, 2.30, .27), .233)
	for y in [2.096, 2.458]:
		m.box(Vector3(0, y, .266), 4.83, .019, .025, GOLD, Stone.BRASS)
	for s in [-1, 1]:
		var x = s * 2.431
		m.box(Vector3(x, 1.34, .225), .131, 2.65, .148, BLUE, Stone.BRASS)
		m.beam(Vector3(x, 1.77, .233), Vector3(x, 2.64, 1.53), .065, BLUE, Stone.BRASS)
		m.beam(Vector3(x, 2.05, .263), Vector3(x, 2.29, .811), .036, BLUE, Stone.BRASS)
	# Roll the leading edge down toward the gutter. Each roof panel has
	# a raised folded seam which breaks the silhouette from the approach.
	var edge = [Vector3(0, 2.56, .018), Vector3(0, 2.75, .88), Vector3(0, 2.72, 1.45), Vector3(0, 2.62, 1.83)]
	for j in 3:
		var a = edge[j]
		var b = edge[j + 1]
		m.solid((a+b)*.5, X*2.569, Y*.038, (b-a)*.5, Color("b9beae"), Stone.BRASS)
		for i in range(-8, 9):
			var offset = X * (i * .314)
			m.beam(a + offset, b + offset, .095 if abs(i) == 8 else .045, BLUE, Stone.BRASS)
	m.box(Vector3(0, 2.618, 1.854), 5.18, .117, .057, SEA, Stone.BRASS)
	m.box(Vector3(0, 2.584, 1.891), 5.15, .023, .022, MILK)
	_route_board(d)
	_bus_sign(m, world)

func _route_board(d):
	# Worn noticeboard with an invented line diagram under brass clips.
	var p = Vector3(1.34, 1.604, .225)
	d.box(p, .814, .866, .036, INK, Stone.BRASS)
	d.box(p + Z*.024, .758, .796, .024, MILK)
	d.box(p + Vector3(0, .34, .04), .617, .056, .013, SEA)
	var points = [Vector2(-.28, -.16), Vector2(-.18, -.03), Vector2(-.11, -.03),
		Vector2(.05, .15), Vector2(.27, .15)]
	for i in points.size():
		var a = p + Vector3(points[i].x, points[i].y, .047)
		if i: d.beam(a, p + Vector3(points[i-1].x, points[i-1].y, .047), .021, RUST)
		d.box(a + Z*.017, .045, .045, .014, INK)
	for i in 3:
		d.box(p + Vector3(.044, -.215 - i*.047, .041), .546, .014, .012, SLATE)
	for s in [-1, 1]:
		d.box(p + Vector3(.275*s, .382, .062), .071, .071, .025, Stone.GOLD, Stone.BRASS)

func _bus_sign(m, world):
	var post = Vector3(-2.187, .03, 1.45)
	m.drum(post, .114, .26, INK, Stone.BRASS, 8, .082)
	m.drum(post, .042, 2.07, STEEL, Stone.BRASS, 8)
	for i in 4: m.drum(post + Y*(.28 + i*.224), .044, .111, GOLD, 0, 8)
	world.collider(m, post + Y, Vector3(.193, 2.0, .193))
	var p = post + Y*2.041 + Z*.071
	m.box(p, .625, .719, .069, INK, Stone.BRASS)
	m.box(p + Z*.039, .58, .676, .012, MILK)
	m.box(p + Z*.052, .509, .588, .02, BLUE)
	m.box(p + Z*.068 + Y*.032, .37, .369, .018, MILK)
	m.box(p + Z*.082 + Y*.082, .31, .154, .019, INK)
	for s in [-1, 1]:
		m.box(p + Vector3(.13*s, -.176, .07), .077, .078, .019, MILK)
		m.box(p + Vector3(.13*s, -.082, .081), .052, .052, .013, GOLD)

func _bench(m, d, world):
	var center = Vector3(-1.38, .463, .635)
	for i in 5:
		m.box(center + Z*((i-2)*.098), 1.882, .054, .089, WOOD, Stone.TIMBER)
		if i < 3:
			m.box(center + Vector3(0, .191+i*.126, -.242-i*.013), 1.882, .107, .042, WOOD, Stone.TIMBER)
	for s in [-1, 1]:
		var p = center + X*(s*.746)
		m.box(p - Y*.063, .056, .069, .56, BLUE, Stone.BRASS)
		m.beam(p + Vector3(0, -.439, .204), p + Vector3(0, -.06, .171), .069, BLUE, Stone.BRASS)
		m.beam(p + Vector3(0, -.439, -.192), p + Vector3(0, .495, -.318), .069, BLUE, Stone.BRASS)
		for j in 3: d.box(p + Vector3(0, .191+j*.126, -.219-j*.013), .022, .022, .016, STEEL, Stone.BRASS)
	world.collider(m, Vector3(-1.38, .371, .597), Vector3(1.891, .744, .576))
	# A screw-top thermos with a plastic carrying strap and a half-full tea.
	var flask = center + Vector3(-.566, .028, .003)
	d.drum(flask, .072, .243, RUST, 0, 14)
	d.drum(flask + Y*.243, .071, .056, STEEL, Stone.BRASS, 14, .051)
	d.drum(flask + Y*.299, .054, .065, INK, Stone.BRASS, 14)
	for h in [.051, .216]:
		d.box(flask + Vector3(.084, h, 0), .081, .018, .029, INK)
	d.box(flask + Vector3(.121, .132, 0), .019, .17, .029, INK)
	_tea(d, flask + Vector3(.252, 0, .104))
	d.planter(Vector3(2.011, .031, .721), .731, true)
	world.collider(m, Vector3(2.011, .306, .721), Vector3(.65, .613, .65))

func _tea(d, p):
	d.drum(p, .073, .012, MILK, Stone.MARBLE)
	d.drum(p + Y*.014, .031, .097, Color("873516"), Stone.BRASS, 12, .046)
	d.drum(p + Y*.111, .049, .008, STEEL, Stone.BRASS, 12)
	d.drum(p + Y*.119, .042, .003, Color("6c3115"), Stone.PANE, 12)
	d.beam(p + Y*.119, p + X*.052 + Y*.171, .007, STEEL, Stone.BRASS)

func _breakfast(m, d, world):
	# A former shop counter. Keep a plain weathered wall behind the cook,
	# flanked by arched windows and painted timber shutters.
	m.box(Vector3(0, 1.56, .075), 5.048, 3.12, .15, Stone.STONE, Stone.BLOCK)
	m.box(Vector3(0, 3.078, .177), 5.16, .139, .329, Stone.TRIM, Stone.MARBLE)
	m.box(Vector3(0, .477, .168), 4.91, .842, .066, Color("904531"), Stone.TILE)
	m.box(Vector3(0, .907, .177), 4.91, .079, .095, Stone.TRIM, Stone.MARBLE)
	for s in [-1, 1]:
		var x = 1.532*s
		m.window(Vector3(x, 1.46, .149), .846, 1.05, X, true)
		m.arch(Vector3(x, 1.984, .299), .586, .637, .084, .143, Stone.TRIM, X, null, true, Stone.BLOCK)
		for j in [-1, 1]:
			var panel_x = x + j*.702
			m.box(Vector3(panel_x, 1.51, .229), .322, 1.158, .081, BLUE, Stone.TIMBER)
			for k in 8:
				d.solid(Vector3(panel_x, 1.084 + k*.122, .271), X*.122, Y*.041, Vector3(0, -.024, .022), SEA, Stone.TIMBER)
		m.box(Vector3(s*2.452, 1.468, .169), .145, 2.92, .186, Stone.TRIM, Stone.BLOCK)
		m.beam(Vector3(s*2.386, 2.794, .163), Vector3(s*2.386, 2.408, 1.838), .055, Stone.IRON, Stone.BRASS)
		m.beam(Vector3(s*2.386, 1.91, .163), Vector3(s*2.386, 2.474, 1.38), .043, Stone.IRON, Stone.BRASS)
		m.lamp(Vector3(s*1.018, 2.603, 1.06), .114)
	# Roll-out rust cloth, with sun-faded crests and a cream hem.
	for i in 32:
		var x = (i - 15.5)*.16
		var tint = Color("c95c35") if i%2 else RUST
		var h = .079 + .024*cos(i*PI*.54)
		m.solid(Vector3(x, 2.643, 1.027), X*.08, Y*.019, Vector3(0, -.199, .878), tint, Stone.CARPET)
		m.box(Vector3(x, 2.45-h*.5, 1.9), .16, h, .023, tint, Stone.CARPET)
		m.box(Vector3(x, 2.45-h, 1.9), .16, .024, .026, MILK)
	m.box(Vector3(0, 2.746, 1.817), 2.39, .468, .073, RUST, Stone.TIMBER)
	for y in [2.551, 2.945]: m.box(Vector3(0, y, 1.861), 2.383, .023, .017, GOLD, Stone.BRASS)
	_label(world, "فطور الحارة", Vector3(0, 2.764, 1.867), .251)
	# The two lanterns hang from one cross bar under the canopy.
	m.box(Vector3(0, 2.62, 1.065), 4.832, .047, .057, Stone.IRON, Stone.BRASS)
	for s in [-1, 1]: m.beam(Vector3(.983*s, 2.529, 1.812), Vector3(.983*s, 2.445, 1.91), .049, Stone.IRON, Stone.BRASS)
	d.planter(Vector3(-2.01, .032, .857), .766, true)
	world.collider(m, Vector3(-2.01, .312, .857), Vector3(.671, .626, .669))
	_bread_rack(m, d, world)

func _bread_rack(m, d, world):
	var p = Vector3(2.027, .034, 1.012)
	for j in 2:
		var shelf = p + Y*(.127 + j*.429)
		m.box(shelf, .715, .044, .576, WOOD, Stone.TIMBER)
		for s in [-1, 1]:
			for k in 3:
				m.box(shelf + Vector3(0, .063 + k*.079, s*.272), .702, .056, .027, WOOD, Stone.TIMBER)
				m.box(shelf + Vector3(.344*s, .063 + k*.079, 0), .026, .056, .519, WOOD, Stone.TIMBER)
		# A cloth covers the reserve stack. Only model individual loaves
		# where they show above the upper crate.
		if j == 0:
			d.box(shelf + Y*.135, .63, .22, .492, MILK, Stone.CARPET)
			d.box(shelf + Y*.243, .557, .026, .409, Stone.TRIM, Stone.CARPET)
		else:
			for k in 4:
				_bread(d, shelf + Vector3(-.164 + (k%2)*.328, .024, -.122 if k < 2 else .122), 5 + k%3)
	for s in [-1, 1]:
		for t in [-1, 1]:
			m.box(p + Vector3(s*.326, .424, t*.257), .061, .848, .053, Stone.WOOD, Stone.TIMBER)
	world.collider(m, p + Y*.427, Vector3(.741, .861, .577))

func _bread(d, p, count):
	for j in count:
		var q = p + Vector3(.015*sin(j*3.4), j*.039, .015*cos(j*2.1))
		d.drum(q, .112, .02, Color("be7d3e"), 0, 10, .129, false)
		d.drum(q + Y*.02, .129, .023, Color("efbd77"), 0, 10, .112, j == count-1)
	for i in 8:
		var q = p + Y*(count*.039 + .005) + Z.rotated(Y, i*2.446)*(.028 + i*.009)
		d.drum(q, .012, .002, WOOD, 0, 6)

func _table(m, d, world):
	# The moving handoff uses the middle 1.60 m. Preserve the exact top
	# height of .84 m and the gap behind it for the attendant's feet.
	var center = Vector3(0, .84, 1.38)
	m.box(center - Y*.029, 3., .058, .72, Stone.TRIM, Stone.MARBLE)
	world.collider(m, Vector3(0, .42, 1.38), Vector3(3., .84, .72))
	for s in [-1, 1]:
		for t in [-1, 1]:
			m.box(center + Vector3(1.364*s, -.425, .276*t), .073, .789, .073, Stone.WOOD, Stone.TIMBER)
		m.box(center + Vector3(0, -.103, .271*s), 2.712, .135, .068, WOOD, Stone.TIMBER)
		m.beam(center + Vector3(1.36*s, -.644, .276), center + Vector3(.787*s, -.164, .276), .054, WOOD, Stone.TIMBER)
		var cloth = center + X*(s*1.134)
		m.box(cloth + Y*.006, .637, .012, .725, RUST, Stone.CARPET)
		for j in 14:
			var x = (j-6.5)*.0455
			var h = .349 + .026*cos(j*.906+s)
			var p = cloth + Vector3(x, 0, .366 + .004*sin(j*2.2))
			d.box(p - Y*(h*.5), .046, h, .018, RUST, Stone.CARPET)
			d.box(p - Y*(h-.06) + Z*.012, .046, .044, .012, INK, Stone.INLAY)
			d.box(p - Y*(h+.016), .013, .054, .009, MILK)
	for i in 3:
		var stack = center + Vector3(-1.315 + .167*i, .014, -.145 if i%2 == 0 else .161)
		for j in 4 + i:
			var bowl = stack + Y*(j*.041)
			d.drum(bowl, .074, .089, MILK, Stone.MARBLE, 16, .131, false)
			d.drum(bowl + Y*.089, .136, .012, BLUE if j%2 else SEA, Stone.MARBLE, 16, .136, j == 3+i)
			if j == 3+i:
				d.drum(bowl + Y*.101, .12, .003, Color("d9c7aa"), Stone.MARBLE)
	_bread(d, center + Vector3(.994, .014, -.144), 4)
	_tea(d, center + Vector3(.923, .014, .134))
	_tea(d, center + Vector3(1.086, .014, .192))
	var jug = center + Vector3(1.282, .014, -.076)
	d.drum(jug, .123, .193, Color("b76f43"), Stone.BRASS, 16, .097)
	d.drum(jug + Y*.193, .106, .048, Stone.GOLD, Stone.BRASS, 16, .053)
	d.drum(jug + Y*.241, .027, .024, INK, 0, 8)
	d.beam(jug + Vector3(-.092, .081, .006), jug + Vector3(-.149, .187, .085), .038, Stone.GOLD, Stone.BRASS)
	for h in [.054, .167]:
		d.beam(jug + Vector3(.089, h, 0), jug + Vector3(.166, h, 0), .014, INK)
	d.beam(jug + Vector3(.166, .054, 0), jug + Vector3(.166, .167, 0), .014, INK)
