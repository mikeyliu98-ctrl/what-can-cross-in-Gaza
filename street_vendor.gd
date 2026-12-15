extends "res://walker.gd"

# A handcart on two spoked wheels. Its frame follows the street, independently
# of the vendor's gait. Both wrists reach the rail until he raises one hand.
const Kit = preload("res://architecture.gd")
const RADIUS = .287
const TEAL = Color("177367")
const PAINT = Color("50ada0")
const RIM = Color("ded3bb")
const AXLE = Color("344244")
const HANDLE = Vector3(0., 1.03, -.435)
var wheels = []
var wave = 0.

func _ready():
	npc = true
	crew = false
	carries = false
	variant = 8
	identity.gender = 1
	identity.style = 0
	identity.tone = 1
	super()
	collision_layer = 0
	collision_mask = 0
	# Run the gait on the same simulated clock as the crossing and wheels.
	set_process(false)
	var cart = Kit.new()
	add_child(cart)
	cart.begin()
	cart.box(Vector3(0., .565, -1.08), .81, .10, 1.14, TEAL)
	cart.beam(HANDLE + Vector3.LEFT * .378, HANDLE + Vector3.RIGHT * .378, .043, AXLE)
	for side in [-1, 1]:
		var x = side * .37
		cart.beam(HANDLE + Vector3.RIGHT * x, Vector3(x, .54, -.73), .044, TEAL)
		cart.beam(Vector3(x, RADIUS, -1.07), Vector3(x, .54, -1.07), .066, AXLE)
		for y in [.66, .779]:
			cart.box(Vector3(x, y, -1.08), .048, .093, 1.13, PAINT if y > .7 else TEAL)
			cart.box(Vector3(0., y, -1.08 + side * .54), .76, .093, .05, PAINT)
		for z in [-.57, -1.59]:
			cart.box(Vector3(x, .68, z), .068, .33, .072, TEAL)
		var rotor = Node3D.new()
		rotor.position = Vector3(side * .435, RADIUS, -1.07)
		add_child(rotor)
		wheels.append(rotor)
		var rim = Kit.new()
		rotor.add_child(rim)
		rim.rotation.z = PI / 2.
		rim.begin()
		rim.drum(Vector3(0., -.037, 0.), RADIUS, .074, Color("2a3036"), 0, 20, -1., false)
		rim.drum(Vector3(0., -.05, 0.), .044, .1, RIM, 0, 10)
		for i in 20:
			var a = Vector3.BACK.rotated(Vector3.UP, TAU * i / 20.) * (RADIUS - .013)
			var b = Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 20.) * (RADIUS - .013)
			rim.beam(a, b, .053, Color("303338"))
			rim.beam(Vector3.ZERO, a, .012, RIM)
		rim.bake()
	# Stacked oranges with a few lemon leaves. One mesh for all the fruit.
	cart.low = true
	for i in 5:
		for j in 7:
			var p = Vector3((i - 2) * .131, .77, -.69 - .13 * j)
			if i in [1, 2, 3] and j in [1, 2, 3, 4, 5]: p.y += .083
			p.y += .012 * sin(i * 7. + j)
			var c = [Color("de6127"), Color("fab02e"), Color("ed8a1e")][(i * 3 + j * 7 + i) % 3]
			cart.drum(p - Vector3.UP * .093, .049, .094, c, 0, 7, .07, false)
			cart.dome(p, .07, .067, c, 0, 7)
			if (i + j) % 6 == 1: cart.beam(p + Vector3.UP * .053, p + Vector3(.048, .088, .04), .026, Color("497733"))
	cart.bake()

func cross_street(distance: float, dt: float, pace: float, driver: Vector3):
	attention = driver if distance > 1. and distance < 7.5 else null
	wave = smoothstep(3., 3.62, distance) * (1. - smoothstep(4.36, 5.30, distance))
	for wheel in wheels:
		wheel.rotation.x = -distance / RADIUS
	gait = pace
	pose_actor(dt, false)

func _rotate(index, original, target):
	var base = figure.global_rest_basis(figure.skeleton.get_bone_parent(index))
	var arc = Basis(Quaternion(original.normalized(), target.normalized()))
	figure.rot[index] = (base.transposed() * arc * base * Basis(figure.rot[index])).get_rotation_quaternion().normalized()

func _arm(side: String, sign_x: float, lift: float):
	var a = figure.bone["upperarm_" + side]
	var b = figure.bone["lowerarm_" + side]
	var h = figure.bone["hand_" + side]
	var shoulder = figure.global_pose(a).origin
	var elbow = figure.global_pose(b).origin
	var wrist = figure.global_pose(h).origin
	var aim = HANDLE + Vector3(.231 * sign_x, .035, .064)
	aim = aim.lerp(Vector3(.34, 1.57, -.25), lift)
	var goal = (figure.transform * figure.root.transform).affine_inverse() * aim
	var upper = shoulder.distance_to(elbow)
	var lower = elbow.distance_to(wrist)
	var direction = (goal - shoulder).normalized()
	var length = clampf(shoulder.distance_to(goal), absf(upper - lower) + .001, upper + lower - .001)
	var projection = (upper * upper - lower * lower + length * length) / (2. * length)
	var pole = Vector3(-sign_x * .56, -1., -.26).slide(direction).normalized()
	var mid = shoulder + direction * projection + pole * sqrt(maxf(0., upper * upper - projection * projection))
	_rotate(a, elbow - shoulder, mid - shoulder)
	_rotate(b, figure.global_pose(h).origin - mid, shoulder + direction * length - mid)
	var palm_dir = figure.global_pose(figure.bone["middle_01_" + side]).origin - figure.global_pose(h).origin
	_rotate(h, palm_dir, Vector3(0., -.4, 1.).lerp(Vector3(.05, 1., .09), lift))

func finish_pose():
	if wheels:
		_arm("l", -1., 0.)
		_arm("r", 1., wave)
	super()
