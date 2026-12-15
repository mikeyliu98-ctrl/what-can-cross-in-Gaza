extends Node3D

# Olive kitchen. +Z leads back outside. The three spots on the range
# are also the anchors for positional sound and screen prompts.
const ENTRY = Vector3(0, .04, -.65)
const COUNTER = Vector3(0, .04, -2.36)
const LIDS = [Vector3(-.94, 1.18, -3.58), Vector3(0, 1.18, -3.58), Vector3(.94, 1.18, -3.58)]
const Stone = preload("res://architecture.gd")
const Souq = preload("res://souq.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const TEAL = Color("286965")
const NAVY = Color("1e414a")
const CREAM = Color("f6e1ba")
const COPPER = Color("d58250")
const STEEL = Color("adbabc")
const IRON = Color("364145")
const GOLD = Color("e4b058")
const INK_COLOR = Color("443925")
const TINTS = [Color("c7532b"), TEAL, Color("c48c27")]
var cook
var _pot = 0
var _lids = []
var _steam
var _age = 0.
var _ring = 2.
var _open = 0.
var _serving = false

func build(c, stock: int, meals: bool, lid: int):
	_pot = clampi(lid, 0, 2)
	var m = Stone.new()
	add_child(m)
	m.begin()
	_room(c.world, m)
	_back_shelf(m)
	_pantry(c.world, m, clampi(stock, 0, 5))
	_range(c.world, m, meals)
	m.bake()
	for i in 3:
		_pot_lid(i)
	_vapour()
	var host = preload("res://dispatch_sites.gd").new()
	cook = host.attendant(self, Vector3(1.515, .04, -4.49), PI, 6, 1, 2, false, "cook")
	host.free()
	# Soft sky from the high windows, warmth under the task lamps.
	_light(Vector3(-2.39, 2.12, -2.53), "c1e4ff", 3.2, 5.2)
	_light(Vector3(.29, 2.4, -2.96), "ffdaa0", 3.2, 5.55)
	_light(Vector3(2.26, 2.17, -4.58), "ffd19e", 2.15, 3.75)
	tick(0.)

func _light(p, color, strength, reach):
	var light = OmniLight3D.new()
	light.position = p
	light.light_color = Color(color)
	light.light_energy = strength
	light.light_specular = .62
	light.omni_range = reach
	light.omni_attenuation = 1.07
	light.distance_fade_enabled = true
	light.distance_fade_begin = 9.
	light.distance_fade_length = 4.
	add_child(light)

func _room(world, m):
	# A flush sill, shallow slab and full-height enclosure. Keep the two
	# aisles around the stove clear, including the return behind Sami.
	for box in [
		[Vector3(0, -.048, -3), Vector3(7, .116, 6)],
		[Vector3(0, 3.28, -3), Vector3(7, .14, 6)],
		[Vector3(0, 1.62, -5.94), Vector3(7, 3.24, .12)],
		[Vector3(0, 2.904, -.06), Vector3(7, .708, .12)]]:
		_solid(world, m, box[0], box[1])
	for s in [-1, 1]:
		_solid(world, m, Vector3(s * 3.44, 1.623, -3), Vector3(.12, 3.246, 6))
		_solid(world, m, Vector3(s * 2.29, 1.275, -.06), Vector3(2.42, 2.55, .12))
		m.box(Vector3(s * 3.345, .684, -3), .044, 1.344, 5.74, CREAM, Stone.TILE)
		m.box(Vector3(s * 3.316, 1.39, -3), .048, .162, 5.74, TEAL, Stone.INLAY)
		m.box(Vector3(s * 1.129, 1.28, -.121), .088, 2.54, .061, NAVY, Stone.TIMBER)
		for j in 3:
			m.window(Vector3(3.361 * s, 2.06, -1.32 - j * 1.63), .931, 1.036, Z * s, true, true)
	for j in 4:
		m.box(Vector3(0, 3.078, -.718 - j * 1.508), 6.8, .263, .161, Stone.WOOD, Stone.TIMBER)
	m.box(Vector3(0, .022, -3), 6.748, .021, 5.727, Color("967662"), Stone.TILE)
	m.box(Vector3(0, 1.13, -5.841), 6.685, 2.185, .052, CREAM, Stone.TILE)
	for j in 17:
		for row in 2:
			var hue = TEAL if (j + row) % 2 else CREAM
			m.box(Vector3((j - 8) * .385, 1.166 + row * .384, -5.808), .377, .375, .021, hue, Stone.MARBLE)
	m.box(Vector3(0, 1.844, -5.787), 6.594, .137, .042, NAVY, Stone.INLAY)
	for x in [-1.19, 1.19]:
		m.lamp(Vector3(x, 2.98, -3.737), .27)
	m.lamp(Vector3(0, 3.15, -1.14), .104)

func _solid(world, m, p, size):
	world.collider(m, p, size)
	m.box(p, size.x, size.y, size.z, Stone.STONE, Stone.BLOCK)

func _back_shelf(m):
	# The pan rack and spice shelves read as separate silhouettes against
	# pale tile. Leave the space directly behind the cook's face quiet.
	m.beam(Vector3(-1.497, 2.189, -5.475), Vector3(.65, 2.189, -5.475), .038, IRON, Stone.BRASS)
	for x in [-1.457, .603]:
		m.beam(Vector3(x, 2.189, -5.475), Vector3(x, 2.189, -5.848), .056, IRON, Stone.BRASS)
	for j in 5:
		var x = -1.242 + j * .405
		var p = Vector3(x, 1.708 + .095 * (j % 2), -5.48)
		m.beam(p, Vector3(x, 2.205, -5.48), .044, IRON, Stone.BRASS)
		if j % 2:
			m.drum(p - Y * .046, .016, .076, STEEL, Stone.BRASS, 12, .084)
		else:
			var r = .181 + j * .006
			for i in 18:
				var a = Y.rotated(Z, TAU * i / 18.)
				var b = Y.rotated(Z, TAU * (i + 1) / 18.)
				var tone = IRON if j == 2 else COPPER
				m.face(p, p + b * r, p + a * r, p, tone, Stone.BRASS)
				m.face(p + a * r, p + b * r, p + b * r * 1.09 - Z * .085, p + a * r * 1.09 - Z * .085, tone.darkened(.22), Stone.BRASS)
				m.beam(p + a * r, p + b * r, .013, GOLD, Stone.BRASS)
	for s in [-1, 1]:
		var x = s * 2.475
		for row in 2:
			var y = 1.41 + .648 * row
			m.box(Vector3(x, y, -5.617), 1.55, .069, .422, Stone.WOOD, Stone.TIMBER)
			for k in [-1, 1]:
				var foot = Vector3(x + k * .60, y - .035, -5.452)
				m.beam(foot, foot - Z * .337 - Y * .246, .049, IRON, Stone.BRASS)
			for i in 5:
				var p = Vector3(x - .543 + i * .273, y + .038, -5.582)
				var h = .217 + .056 * ((i * 5 + row) % 4)
				var color = [Color("8d4127"), TEAL, CREAM, GOLD, NAVY][(i + row) % 5]
				m.drum(p, .089, h, color, Stone.MARBLE, 12, .11)
				m.drum(p + Y * h, .112, .039, Stone.WOOD, Stone.TIMBER, 12)
				m.box(p + Vector3(0, h * .53, .097), .118, .078, .019, CREAM)
				m.box(p + Vector3(0, h * .54, .109), .076, .012, .008, INK_COLOR)

func _pantry(world, m, stock):
	# Open stock on the left pallet. A cinched neck, turned seam and
	# blue woven bands keep each sack countable from the threshold.
	var pallet = Vector3(-2.81, .137, -3.05)
	world.collider(m, pallet + Y * .293, Vector3(.916, .811, 2.836))
	for j in 5:
		m.box(pallet + X * ((j - 2) * .184), .17, .149, 2.853, Stone.WOOD, Stone.TIMBER)
	for z in [-1.22, 0., 1.22]:
		m.box(pallet - Y * .09 + Z * z, .891, .076, .112, IRON)
	for j in stock:
		var p = pallet + Vector3(.086 if j % 2 else -.055, .073, 1.11 - j * .553)
		var h = .557 + .054 * (j % 3)
		m.drum(p, .216, .078, CREAM, 0, 12, .259)
		m.drum(p + Y * .078, .26, h, Color("dfc8a6"), 0, 12, .22)
		for k in 2:
			m.drum(p + Y * (.212 + k * .056), .258, .032, NAVY, 0, 12)
		m.drum(p + Y * (h + .074), .221, .137, CREAM, 0, 12, .048)
		m.drum(p + Y * (h + .203), .062, .038, TEAL, 0, 12)
		m.drum(p + Y * (h + .24), .055, .076, CREAM, 0, 12, .124)
	# A prep bench with produce, stacked plates and a kitchen towel.
	var bench = Vector3(2.919, .797, -2.14)
	world.collider(m, bench - Y * .38, Vector3(.804, .799, 2.36))
	m.box(bench, .823, .08, 2.33, Stone.WOOD, Stone.TIMBER)
	var props = Souq.new()
	for s in [-1, 1]:
		for t in [-1, 1]:
			m.box(bench + Vector3(s * .304, -.389, t * 1.016), .073, .754, .074, NAVY, Stone.TIMBER)
		var crate = bench + Z * (.657 * s)
		props.place(Souq.FRUIT, crate + Y * .09, X, Color("dc5c31" if s < 0 else "ffbc48"))
		for k in [-1, 1]:
			m.box(crate + Vector3(k * .277, .098, 0), .041, .16, .706, COPPER, Stone.TIMBER)
			m.box(crate + Vector3(0, .112, k * .342), .59, .119, .038, Stone.WOOD, Stone.TIMBER)
	props.place(Souq.CLOTH, Vector3(2.508, .84, -2.14), -X, TEAL, Vector3(.46, .504, .59))
	props.place(Souq.JASMINE, Vector3(-2.502, 2.434, -5.539), Z, Color.WHITE, Vector3(.81, .71, .8))
	props.build(self)
	m.planter(Vector3(-2.519, .04, -.545), .592, true)
	world.collider(m, Vector3(-2.519, .33, -.545), Vector3(.569, .623, .569))

func _range(world, m, meals):
	var base = Vector3(0, .426, -3.58)
	world.collider(m, base, Vector3(3.417, .824, .897))
	world.collider(m, Vector3(1.422, .776, -4.413), Vector3(.73, 1.542, .934))
	m.box(base, 3.362, .712, .809, NAVY, Stone.TIMBER)
	m.box(base + Y * .37, 3.414, .074, .893, STEEL, Stone.BRASS)
	for row in 2:
		for j in 10:
			m.box(base + Vector3((j - 4.5) * .329, .13 - .304 * row, .415),
				.321, .298, .043, TEAL if (j + row) % 2 else CREAM, Stone.MARBLE)
	m.box(base + Vector3(0, .311, .442), 3.403, .068, .043, COPPER, Stone.BRASS)
	m.box(base + Vector3(0, -.302, .448), 3.343, .088, .023, NAVY, Stone.INLAY)
	for i in 3:
		var p = LIDS[i]
		var tone = [COPPER, STEEL, NAVY][i]
		m.drum(p - Y * .346, .26, .044, IRON, Stone.BRASS, 24)
		m.drum(p - Y * .30, .253, .282, tone, Stone.BRASS, 32, .302, false)
		m.drum(p - Y * .036, .313, .028, STEEL, Stone.BRASS, 32, .313, false)
		for s in [-1, 1]:
			var handle = p + Vector3(s * .375, -.097, 0)
			m.box(handle, .069, .045, .211, IRON, Stone.BRASS)
			for k in [-1, 1]:
				m.box(handle + Vector3(-s * .047, .007, k * .083), .109, .022, .026, STEEL, Stone.BRASS)
		# Two strap hinges keep the open cover tied to the pot rim.
		for s in [-1, 1]:
			var pin = p + Vector3(s * .082, 0, -.291)
			m.box(pin - Y * .035, .039, .124, .06, IRON, Stone.BRASS)
			m.beam(pin - X * .045, pin + X * .045, .046, GOLD, Stone.BRASS)
		var badge = p + Vector3(0, -.151, .291)
		m.box(badge, .262, .223, .031, CREAM, Stone.MARBLE)
		m.box(badge + Z * .019, .242, .203, .018, TINTS[i].darkened(.21))
		var number = world.sign_text(self, str(i + 1), badge + Z * .033 + Y * .009, .205, "fff4d8")
		number.double_sided = false
		_soup(m, p - Y * .052, .281)
	# The spoon's measured orbit lies in this mixing bowl, clear of the lids.
	var bowl = Vector3(1.418, .758, -4.201)
	m.box(bowl - Y * .047, .63, .087, .539, Stone.WOOD, Stone.TIMBER)
	m.drum(bowl, .128, .211, TEAL, Stone.MARBLE, 20, .216, false)
	m.drum(bowl + Y * .192, .22, .027, CREAM, Stone.MARBLE, 20, .224, false)
	_soup(m, bowl + Y * .162, .191)
	for s in [-1, 1]:
		var plates = Vector3(s * 1.478, .834, -3.451)
		for j in (5 if meals else 2):
			var p = plates + Y * (.041 * j)
			m.drum(p, .123, .07, CREAM, Stone.MARBLE, 14, .166)
			m.drum(p + Y * .063, .168, .012, TEAL, Stone.MARBLE, 14)
		if meals:
			_soup(m, plates + Y * .24, .144)

func _soup(m, p, r):
	m.drum(p - Y * .047, r * .8, .048, Color("be5d1b"), 0, 28, r)
	# Oil spreads in uneven pools. Small flecks of parsley break the
	# meniscus and float among the lentils.
	for j in 16:
		var at = p + Z.rotated(Y, j * 2.4) * sqrt((j + .5) / 16.) * r * .804
		m.drum(at, r * (.05 + .1 * pow(sin(j * 9.17), 2)), .0018, Color("db8a2f"), 0, 10)
	for j in 64:
		var at = p + Z.rotated(Y, j * 2.397) * sqrt((j + .5) / 64.) * r * .937
		var tint = [GOLD, Color("e49f42"), Color("894a23"), Color("728046")][j % 4]
		m.drum(at, .005 + .004 * (j % 3), .003 + .0012 * (j % 5), tint, 0, 6, .003)

func _rim(angle, radius, dent):
	var bend = maxf(0., 1. - absf(angle_difference(-.46, angle)) / .51) if dent else 0.
	return Z.rotated(Y, angle) * (radius - .055 * bend) - Y * .063 * bend

func _pot_lid(i):
	var lid = Stone.new()
	add_child(lid)
	lid.position = LIDS[i]
	lid.begin()
	var dent = i == _pot
	var tint = [COPPER, STEEL, Color("507681")][i]
	for j in 36:
		var a = TAU * j / 36.
		var b = TAU * (j + 1) / 36.
		var u = _rim(a, .313, dent)
		var v = _rim(b, .313, dent)
		var l = Z.rotated(Y, a) * .16 + Y * .066
		var r = Z.rotated(Y, b) * .16 + Y * .066
		lid.face(u, v, r, l, tint, Stone.BRASS)
		lid.face(l, r, Y * .079, Y * .079, tint, Stone.BRASS)
		lid.beam(u, v, .016, STEEL, Stone.BRASS)
		if dent and j in [32, 33, 34]:
			lid.beam(u, u.lerp(l, .69), .009, IRON, Stone.BRASS)
	# Red loop, teal knob, ochre bar. Match the white tick marks and
	# front enamel numbers even when looking down over the stove.
	if i == 1:
		lid.drum(Y * .074, .043, .048, IRON, Stone.BRASS)
		lid.drum(Y * .115, .079, .044, TEAL, Stone.MARBLE)
		lid.drum(Y * .159, .068, .009, CREAM, Stone.MARBLE)
	else:
		var span = .084 if i == 0 else .125
		for s in [-1, 1]:
			lid.box(Vector3(s * span, .105, 0), .033, .086, .05, IRON, Stone.BRASS)
		lid.box(Y * .155, 2 * span + .034, .053, .067, TINTS[i], Stone.TIMBER)
	for k in i + 1:
		lid.box(Vector3((k - .5 * i) * .036, .083, .117), .015, .018, .049, CREAM)
	lid.bake()
	_lids.append(lid)

func _vapour():
	var fade = GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color.WHITE, Color(1., 1., 1., 0.)])
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(.5, .5)
	fade.fill_to = Vector2(1., .5)
	var mist = StandardMaterial3D.new()
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.albedo_texture = fade
	mist.vertex_color_use_as_albedo = true
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mist.billboard_keep_scale = true
	var puff = QuadMesh.new()
	puff.size = Vector2(.257, .368)
	puff.material = mist
	_steam = MultiMesh.new()
	_steam.transform_format = MultiMesh.TRANSFORM_3D
	_steam.use_colors = true
	_steam.mesh = puff
	_steam.instance_count = 12
	var draw = MultiMeshInstance3D.new()
	draw.multimesh = _steam
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(draw)

func knock():
	if _serving: return
	_ring = 0.
	cook.attention = to_global(LIDS[_pot])

func resolve():
	# A quick selection can catch the lid in mid-rattle. Re-seat the
	# hinge before it opens so replay and immediate choices match.
	_lids[_pot].rotation.z = 0.
	_serving = true
	_ring = 2.
	cook.attention = to_global(LIDS[_pot])

func tick(dt):
	_age += dt
	var lid = _lids[_pot]
	if _serving and _open < 1.:
		_open = minf(1., _open + dt * 1.19)
		var progress = smoothstep(.04, .94, _open)
		lid.rotation.x = -1.73 * progress
		lid.position = LIDS[_pot] - Z * .298 + lid.basis.z * .298
		if _open >= 1.: cook.attention = to_global(COUNTER + Y * 1.44)
	elif _ring < 1.:
		# The two contacts in knock.ogg are 260 ms apart.
		_ring = minf(1., _ring + dt)
		var strike = _ring - (.28 if _ring >= .28 else .02)
		var tap = sin(PI * clampf(strike / .238, 0., 1.)) * (1. if _ring < .28 else -.79)
		lid.rotation.z = .198 * tap
		lid.position = LIDS[_pot] + Y * absf(tap) * .079
		if _ring >= 1.: cook.attention = null
	for i in 12:
		var pot = i % 3
		var phase = fposmod(_age * .702 + i * .267, 1.)
		var plume = pot == _pot
		var steam = _open if plume else 0.
		var pos = LIDS[pot] + Vector3(.091 * sin(_age * 2.25 + phase * 3.), .076 + phase * .732, .233 * (1. - steam))
		var width = .44 + phase * .89 + steam * .72
		_steam.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(width, width, width)), pos))
		_steam.set_instance_color(i, Color(1., .95, .855, (.107 + (.116 if plume else 0.) + steam * .148) * sin(phase * PI)))
