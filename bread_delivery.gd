extends Node3D

# Two partner teams receive the bakery load at established city landmarks.
# The same tabletop and grip height let the existing two-hand rig take a case.
const Stop = preload("res://ride_stop.gd")
const Actors = preload("res://ride_actors.gd")
const Cases = preload("res://bread_load.gd")
const Stone = preload("res://architecture.gd")
const Y = Vector3.UP
const Z = Vector3.BACK
const TABLE = .84
const INK = Color("203e4a")
const PAPER = Color("f4e3bf")
const MINT = Color("489486")
const BAND = Color("eda332")
var speaker
var basket
var _bus = false
var _handing_over = false

func build(c, bus:bool):
	_bus = bus
	var stop = Stop.new()
	add_child(stop)
	stop.build(c, bus)
	if bus: _desk(c.world)
	# The cook from the breakfast table and a volunteer by the bus stop.
	speaker = Actors.Resident.new()
	speaker.prepare(false)
	if bus:
		speaker.variant = 1
		speaker.identity.tone = 1
		speaker.identity.style = 0
	add_child(speaker)
	basket = Cases.tray(self)
	receive(0.)

func update_view(viewer:Vector3):
	var d2 = global_position.distance_squared_to(viewer)
	visible = _handing_over or d2 < 106.*106.
	speaker.visible = _handing_over or d2 < 41.*41.
	if not _handing_over:
		speaker.attention = viewer + Y*1.57 if d2 < 144. else null

func receive(progress:float):
	# A complete pose can be sampled directly on resume or with motion off.
	var t = clampf(progress, 0., 1.)
	_handing_over = t > 0. and t < 1.
	basket.visible = t > 0.
	speaker.beat = 2.8*t
	var offer = smoothstep(.0, .224, t)
	var pull = smoothstep(.288, .525, t)
	var lift = smoothstep(.268, .371, t)*(1.-smoothstep(.443, .55, t))
	basket.position = Vector3(-.193*(1.-offer), TABLE+.047*lift,
		1.341+.221*(1.-offer)-.073*pull)
	speaker.contact = basket.position
	if _handing_over:
		visible = true
		speaker.visible = true
		speaker.gaze_wait = 2.
		speaker.glance_left = 0.
		var aim = basket.position + Y*.29
		if t > .53: aim = Vector3(-1.06, 1.16, 1.39)
		if t > .705: aim = Vector3(-.14, 1.55, 3.4)
		speaker.attention = to_global(aim)
	else:
		speaker.attention = null

func shot(c, elapsed:float):
	# Cut directly to the case sliding along the counter. Its load has
	# already been taken off the truck when the first shot starts.
	basket.show()
	var t = smoothstep(.065, 4., elapsed)
	var pan = smoothstep(.25, 2.65, elapsed)
	var tilt = .141*(1.-smoothstep(.0, 1.16, elapsed))
	var side = 1. if _bus else -1.
	var eye = Vector3(side*(.84-.624*t), 1.649-.21*t, 3.289-.223*t)
	var aim = Vector3(-.09+.061*pan, 1.12+.241*pan+tilt, 1.441-.463*pan)
	c.camera.position = to_global(eye)
	c.camera.look_at(to_global(aim))
	c.camera.fov = 34. + 2.5*t

func _desk(world):
	# A folding table in front of the bench with a hand-painted collection
	# sign, a little tally pad and clean folded cotton bags for the walk home.
	var m = Stone.new()
	add_child(m)
	m.begin()
	var p = Vector3(0, TABLE, 1.38)
	m.box(p-Y*.027, 2.737, .054, .716, PAPER, Stone.TIMBER)
	world.collider(m, p-Y*.42, Vector3(2.74, .84, .72))
	for s in [-1, 1]:
		var foot = p + Vector3(s*1.176, -.793, 0)
		m.box(foot, .076, .041, .732, INK, Stone.BRASS)
		for j in [-1, 1]:
			m.beam(foot + Z*(j*.263), foot + Vector3(0, .739, -j*.263), .048, INK, Stone.BRASS)
			m.box(foot + Z*(j*.34), .082, .046, .066, Stone.DARK)
		m.box(p + Vector3(0, -.047, s*.355), 2.745, .034, .024, MINT)
		m.box(p + Vector3(0, -.282, s*.245), 2.405, .038, .046, INK, Stone.BRASS)
		m.box(p + Vector3(s*1.168, -.423, 0), .11, .069, .069, BAND, Stone.BRASS)
	var panel = p + Vector3(0, -.224, .379)
	m.box(panel, 1.223, .382, .033, INK, Stone.TIMBER)
	for s in [-1, 1]:
		m.box(panel + Vector3(0, s*.158, .019), 1.178, .012, .008, BAND)
		m.box(panel + Vector3(s*.472, .196, .02), .039, .133, .017, MINT)
	var label = world.sign_text(self, "استلام الخبز", panel + Z*.025, .182, PAPER)
	label.font = Stop.Arabic
	label.visibility_range_end = 31.
	label.double_sided = false
	var pad = p + Vector3(-.759, .006, .047)
	m.box(pad, .267, .012, .355, INK)
	m.box(pad + Y*.016, .244, .021, .324, PAPER)
	for i in 9:
		m.box(pad + Vector3(0, .027, -.102+i*.027), .215, .001, .002, MINT)
	m.box(pad + Vector3(0, .038, .15), .104, .022, .035, Stone.IRON, Stone.BRASS)
	m.beam(pad + Vector3(-.14, .035, -.055), pad + Vector3(-.013, .035, -.123), .011, BAND)
	# Echo the water can on the route card when the volunteer gestures.
	var can = p + Vector3(-1.102, .0, -.085)
	m.box(can + Y*.183, .294, .366, .18, BAND)
	for s in [-1, 1]:
		m.beam(can + Vector3(-.104, .059, s*.095), can + Vector3(.104, .302, s*.095), .015, PAPER)
		m.beam(can + Vector3(.104, .059, s*.095), can + Vector3(-.104, .302, s*.095), .015, PAPER)
		m.box(can + Vector3(.04+s*.072, .394, 0), .024, .061, .041, BAND)
		m.box(can + Y*(.183+s*.154), .303, .023, .199, BAND)
	m.box(can + Vector3(.04, .419, 0), .163, .031, .041, BAND)
	m.drum(can + Vector3(-.099, .366, 0), .03, .028, INK)
	m.drum(can + Vector3(-.099, .39, 0), .034, .023, MINT)
	for i in 6:
		var bag = p + Vector3(.963+.01*sin(i*3.1), .023+i*.043, -.023+.019*cos(i*2.7))
		var fabric = PAPER.darkened(.11 if i%2 else 0.)
		m.box(bag, .412, .045, .434, fabric, Stone.CARPET)
		m.box(bag+Z*.218, .399, .012, .013, MINT if i%2 else INK)
		for s in [-1, 1]:
			m.box(bag + Vector3(s*.068, .003, .233), .019, .008, .053, fabric)
		m.box(bag+Z*.258, .151, .008, .017, fabric)
	m.bake().visibility_range_end = 57.
