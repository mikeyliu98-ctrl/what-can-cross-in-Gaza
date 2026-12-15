extends Node3D

# The fanlights are the ones drawn on the two halves of the ticket.
# A round seal marks the west door, a diamond marks the east door.
# +Z faces the street. All furniture and the full hinge sweep fit on
# the pavement between z=0 and z=1.15.
const Stone = preload("res://architecture.gd")
const Arabic = preload("res://fonts/NotoSansArabic-Regular.ttf")
const INK = Color("183735")
const HONEY = Color("e4b565")
const LINEN = Color("fff0cb")
const RED = Color("c04a29")
const GREEN = Color("187869")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const HALF = .71
const HINGE = .36

var recipient
var _leaves = []
var _delivery
var _resolved = false
var _inviting = false
var _travel = 0.
var _settle = 0.
var _visitor = null
var _glance: Vector3

func build(c, red: bool, helped: bool):
	var side = 1. if red else -1.
	var center = -.57 * side
	var color = RED if red else GREEN
	var frame = _batch(self)
	_stonework(frame, center, side, color, red)
	_fanlight(frame, center, color, red)
	var number = c.world.sign_text(self, "01" if red else "02", Vector3(center, 2.385, .479), .292, LINEN)
	number.double_sided = false
	number.visibility_range_end = 48.
	_vestibule(frame, center, color, helped)
	for direction in [-1, 1]:
		_leaf(c.world, center, direction, color, red)

	# Only the leaves move. One backstop keeps the inset hallway shallow,
	# and two small pads keep the player clear of the bench and planter.
	c.world.collider(frame, Vector3(0, 1.53, .14), Vector3(3.88, 3.06, .28))
	c.world.collider(frame, Vector3(side, .71, .61), Vector3(1.36, 1.42, .72))
	c.world.collider(frame, Vector3(-1.72 * side, .27, .49), Vector3(.43, .54, .62))
	frame.bake()
	var garden = _batch(self)
	garden.planter(Vector3(-1.714 * side, .047, .55), .366, red)
	garden.planter(Vector3(1.732 * side, .039, .489), .31, not red)
	garden.bake().visibility_range_end = 31.
	_delivery = _batch(self)
	if red:
		_parcel(_delivery)
		_glance = Vector3(.61, .89, .78)
	else:
		_household(c.world, _delivery, -.629, 1.2, true)
		_glance = Vector3(-.629, 1.22, .39)
	_delivery.bake().visibility_range_end = 44.
	_delivery.hide()
	if not red:
		var first = _batch(self)
		_household(c.world, first, -.629, 1.493, false)
		first.bake().visibility_range_end = 44.
	var host = preload("res://dispatch_sites.gd").new()
	recipient = host.attendant(self, Vector3(1.29 * side, .04, .68), PI - .42 * side,
		0 if red else 3, 0 if red else 1, 1, false)
	host.free()
	var bounce = OmniLight3D.new()
	bounce.light_color = Color("ffe0b6")
	bounce.light_energy = 1.12
	bounce.light_specular = .24
	bounce.omni_range = 2.85
	bounce.distance_fade_enabled = true
	bounce.distance_fade_begin = 9.
	bounce.distance_fade_length = 4.
	bounce.position = Vector3(.52 * side, 2.04, 1.084)
	add_child(bounce)

func _batch(parent):
	var m = Stone.new()
	parent.add_child(m)
	m.begin()
	return m

func _stonework(m, center, side, color, red):
	m.box(Vector3(0, 1.545, .058), 3.87, 3.09, .116, Stone.STONE, Stone.BLOCK)
	m.box(Vector3(0, 3.035, .159), 3.94, .08, .315, Stone.SHALE, Stone.BLOCK)
	m.box(Vector3(0, 3.123, .185), 3.982, .108, .37, Stone.TRIM, Stone.MARBLE)
	m.box(Vector3(0, .144, .109), 3.878, .24, .216, Stone.SHALE, Stone.BLOCK)
	m.box(Vector3(center, .052, .57), 1.92, .076, 1.089, Stone.TRIM, Stone.MARBLE)
	m.box(Vector3(center, .094, .726), 1.18, .012, .68, color.darkened(.32), Stone.CARPET)
	for s in [-1, 1]:
		var x = center + s * (HALF + .131)
		m.box(Vector3(x, 1.089, .211), .25, 2.156, .232, Stone.TRIM, Stone.BLOCK)
		m.box(Vector3(x + s * .104, 1.13, .33), .044, 1.88, .068, Stone.SHALE, Stone.MARBLE)
		m.box(Vector3(x, .18, .266), .314, .22, .318, Stone.SHALE, Stone.BLOCK)
		m.box(Vector3(x, 2.074, .273), .304, .114, .31, Stone.TRIM, Stone.MARBLE)
		for y in [.29, 2.01, 2.14]:
			m.box(Vector3(x, y, .256), .318, .034, .324, HONEY, Stone.MARBLE)
	# Shuttered side window, carved sill and a lamp hooked to a forged arm.
	var jamb = side * 1.402
	m.window(Vector3(jamb, 1.675, .103), .625, 1.25, X, false)
	for s in [-1, 1]:
		for k in 9:
			m.box(Vector3(jamb + .153 * s, 1.145 + k * .132, .189), .274, .116, .029,
				(INK if red else Stone.WOOD).lightened(.025 * (k % 3)), Stone.TIMBER)
	m.box(Vector3(jamb, 2.483, .184), .973, .144, .237, color, Stone.INLAY)
	m.planter(Vector3(side * 1.747, 1.131, .273), .216, true)
	var hook = Vector3(side * .645, 2.563, .772)
	m.beam(hook, hook - Z * .66, .037, Stone.IRON, Stone.BRASS)
	m.beam(hook - Z * .12, hook - Z * .592 - Y * .316, .03, Stone.IRON, Stone.BRASS)
	m.lamp(hook, .096)
	if red:
		# A low slatted bench with space for one parcel.
		for i in 4:
			m.box(Vector3(.608, .538, .471 + i * .145), .626, .056, .135, Stone.WOOD.lightened(.025 * i), Stone.TIMBER)
		for x in [.381, .835]:
			for z in [.53, .882]:
				m.box(Vector3(x, .27, z), .055, .496, .055, Stone.WOOD, Stone.TIMBER)
			m.box(Vector3(x, .462, .69), .058, .097, .501, INK, Stone.TIMBER)
		m.box(Vector3(.608, .188, .681), .469, .072, .057, Stone.WOOD, Stone.TIMBER)
	else:
		m.box(Vector3(-.629, 1.347, .223), .57, .702, .221, Stone.WOOD, Stone.TIMBER)
		for y in [1.052, 1.348, 1.643]:
			m.box(Vector3(-.629, y, .348), .52, .026, .035, HONEY, Stone.BRASS)

func _fanlight(m, center, color, red):
	var foot = Vector3(center, 2.156, .369)
	m.arch(foot, HALF, .606, .201, .244, Stone.TRIM, X, Stone.GLASS, red, Stone.BLOCK, 0.)
	m.arch(foot + Z * .014, .918, .816, .038, .258, Stone.SHALE, X, null, false, Stone.MARBLE, 0.)
	m.arch(foot + Z * .039, .667, .561, .054, .081, color, X, null, false, Stone.TIMBER, 0.)
	for i in range(1, 6):
		var angle = PI * i / 6.
		var ray = X * cos(angle) * .669 + Y * sin(angle) * .57
		m.beam(foot + Z * .044, foot + Z * .044 + ray, .028, HONEY, Stone.BRASS)
	m.box(foot, 1.48, .074, .148, color.darkened(.2), Stone.TIMBER)
	var centerplate = Vector3(center, 2.392, .45)
	var sides = 24 if red else 4
	var radius = .236 if red else .289
	_seal(m, centerplate, radius, sides, LINEN)
	_seal(m, centerplate + Z * .006, radius - .022, sides, color.darkened(.3))

func _seal(m, p, radius, sides, color):
	for i in sides:
		var a = p + Y.rotated(Z, TAU * i / sides) * radius
		var b = p + Y.rotated(Z, TAU * (i + 1) / sides) * radius
		m.face(p, b, a, p, color)

func _vestibule(m, x, color, helped):
	# Revealed behind the doors, a half-height tiled dado, inner grille
	# and folded curtains give a sense of the rooms beyond the threshold.
	m.box(Vector3(x, 1.105, .141), 1.45, 2.07, .047, Stone.DARK)
	m.box(Vector3(x, .514, .178), 1.39, .87, .029, color.darkened(.58), Stone.INLAY)
	m.box(Vector3(x, .963, .205), 1.4, .039, .062, Stone.WOOD, Stone.TIMBER)
	m.box(Vector3(x, 1.62, .18), .794, .775, .021, Color("906237"), Stone.LIGHT)
	for i in range(-4, 5):
		m.box(Vector3(x + i * .096, 1.614, .204), .024, .789, .023, Stone.WOOD, Stone.TIMBER)
	for j in 4:
		m.box(Vector3(x, 1.244 + j * .252, .218), .794, .031, .021, INK, Stone.TIMBER)
	for s in [-1, 1]:
		for i in 6:
			m.box(Vector3(x + s * (.351 + i * .061), 1.142, .227 + .029 * (i % 2)),
				.073, 1.944, .046, Color("896346").lightened(.082 * (i % 2)), Stone.CARPET)
	if helped:
		# Yesterday's runner leaves a punched ticket in the inner rail.
		var stub = Vector3(x, 1.047, .24)
		m.box(stub, .216, .13, .009, LINEN)
		m.box(stub + Y * .035 + Z * .007, .192, .027, .005, GREEN)
		for i in 4:
			m.box(stub + Vector3(.091, .037 - i * .027, .013), .013, .013, .004, INK)

func _leaf(world, center, side, color, red):
	var leaf = _batch(self)
	leaf.position = Vector3(center + side * HALF, 0, HINGE)
	var x = -side * .355
	var shadow = color.darkened(.34)
	leaf.box(Vector3(x, 1.105, 0), .697, 1.99, .063, shadow, Stone.TIMBER)
	for i in 4:
		var offset = x - .253 + i * .169
		leaf.box(Vector3(offset, 1.11, .037), .16, 1.95, .026, color.lightened(.024 * (i % 3)), Stone.TIMBER)
		leaf.box(Vector3(offset - .074, 1.11, .052), .009, 1.95, .007, color.lightened(.19), Stone.TIMBER)
	for y in [.209, 1.04, 2.005]:
		leaf.box(Vector3(x, y, .055), .679, .119, .042, shadow, Stone.TIMBER)
		leaf.box(Vector3(x, y + .021, .078), .654, .021, .01, color.lightened(.09), Stone.TIMBER)
		for pin in [-1, 1]:
			leaf.box(Vector3(x + .278 * pin, y, .088), .023, .024, .02, HONEY, Stone.BRASS)
	for y in [.361, 1.851]:
		leaf.drum(Vector3(0, y - .073, .045), .033, .144, Stone.IRON, Stone.BRASS, 8)
		leaf.box(Vector3(x * .51, y, .072), .329, .042, .027, Stone.IRON, Stone.BRASS)
	var latch = Vector3(-.567 * side, 1.057, .104)
	leaf.box(latch, .091, .254, .039, Stone.IRON, Stone.BRASS)
	var knob = latch + Y * .017 + Z * .079
	leaf.beam(latch + Y * .082, knob + Y * .071, .035, HONEY, Stone.BRASS)
	var n = 12 if red else 4
	for i in n:
		leaf.beam(knob + Y.rotated(Z, TAU * i / n) * .073,
			knob + Y.rotated(Z, TAU * (i + 1) / n) * .073, .018, HONEY, Stone.BRASS)
	leaf.bake().visibility_range_end = 86.
	world.collider(leaf, Vector3(x, 1.104, .03), Vector3(.691, 1.99, .095))
	_leaves.append(leaf)

func _parcel(m):
	var p = Vector3(.609, .722, .692)
	m.box(p, .508, .307, .396, Color("c2925c"))
	m.box(p + Y * .129, .526, .069, .412, Color("dfb67c"))
	for s in [-1, 1]:
		m.box(p + X * .16 * s, .027, .346, .425, LINEN)
	m.box(p + Y * .014, .539, .038, .424, INK)
	m.box(p + Z * .216, .204, .159, .011, LINEN)
	m.box(p + Vector3(0, .049, .225), .181, .032, .01, RED)
	for i in 3:
		m.box(p + Vector3(-.014 * i, .007 - i * .023, .225), .149 - i * .028, .009, .008, INK)

func _household(world, m, x, y, second):
	var p = Vector3(x, y, .353)
	m.box(p, .481, .236, .044, Stone.TRIM, Stone.MARBLE)
	m.box(p + Z * .026, .462, .212, .014, GREEN.darkened(.32), Stone.TIMBER)
	for s in [-1, 1]:
		m.box(p + Vector3(s * .208, 0, .038), .018, .018, .012, HONEY, Stone.BRASS)
	var sign = world.sign_text(m, "بيت ٢" if second else "بيت ١", p + Z * .045, .117, LINEN)
	sign.font = Arabic
	sign.double_sided = false
	sign.visibility_range_end = 23.

func update_view(viewer: Vector3):
	var d2 = global_position.distance_squared_to(viewer)
	visible = d2 < 84. * 84.
	recipient.visible = d2 < 38. * 38.
	_visitor = viewer + Y * 1.52 if d2 < 72. else null
	_inviting = d2 < (21. if _inviting else 15.) and to_local(viewer).z > .25
	if not _resolved or _settle >= 1.: recipient.attention = _visitor

func resolve():
	if _resolved: return
	_resolved = true
	_delivery.show()
	_delivery.position.y = .058
	recipient.attention = to_global(_glance)

func advance(dt: float):
	if _resolved and _settle < 1.:
		_settle = minf(_settle + dt, 1.)
		_delivery.position.y = .058 * (1. - smoothstep(0., .39, _settle))
		if _settle >= 1.: recipient.attention = _visitor
	var target = 1. if _resolved else (.52 if _inviting else 0.)
	if target == _travel: return
	_travel = move_toward(_travel, target, dt * 1.18)
	for i in 2:
		_leaves[i].rotation.y = (-1. if i == 0 else 1.) * 1.29 * smoothstep(.08 * i, .92 + .08 * i, _travel)
