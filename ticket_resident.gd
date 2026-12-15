extends "res://walker.gd"

# Each gesture is timed by its gate. The hand target and the parcel share
# that clock, including when a player skips straight to the settled shot.
var handoff = 2.
var _red: bool
var _finger_ids = []
var _upper: int
var _lower: int
var _wrist: int

func setup(red: bool):
	_red = red
	npc = true
	crew = false
	carries = false
	variant = 0 if red else 3
	identity.gender = 0 if red else 1
	identity.style = 1
	identity.tone = 0
	var side = 1. if red else -1.
	position = Vector3(1.29 * side, .04, .68)
	rotation.y = PI - .42 * side
	base_yaw = rotation.y
	scale = Vector3.ONE * (.93 + .024 * variant)

func _ready():
	super()
	collision_layer = 0
	collision_mask = 0
	var suffix = "_r" if _red else "_l"
	_upper = figure.bone["upperarm" + suffix]
	_lower = figure.bone["lowerarm" + suffix]
	_wrist = figure.bone["hand" + suffix]
	for id in figure.bone:
		if id.ends_with(suffix) and "_0" in id: _finger_ids.append(figure.bone[id])

func fit_sleeves():
	# The shared skin mask leaves the elbows clear for shorter sleeves.
	# Both return-shot outfits cover them. Extend only this instance's
	# coverage, in bind space, without changing its fingers or face poses.
	var source: ArrayMesh = figure.body.mesh
	var arrays = source.surface_get_arrays(0)
	var skin: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var elbow = figure.skeleton.get_bone_global_rest(figure.bone.lowerarm_l).origin
	var wrist = figure.skeleton.get_bone_global_rest(figure.bone.hand_l).origin
	var radius2 = elbow.distance_squared_to(wrist) * (.72 if _red else .63)
	for i in points.size():
		var p = points[i]
		p.x = absf(p.x)
		if p.distance_squared_to(elbow) < radius2: skin[i].r = 1.
	arrays[Mesh.ARRAY_COLOR] = skin
	var fitted = ArrayMesh.new()
	fitted.blend_shape_mode = source.blend_shape_mode
	for i in source.get_blend_shape_count():
		fitted.add_blend_shape(source.get_blend_shape_name(i))
	fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, source.surface_get_blend_shape_arrays(0))
	figure.body.mesh = fitted
	if _red: _fit_layers(elbow, wrist)

func _fit_layers(elbow, wrist):
	# Allow the scarf to skim the coat when the shoulders turn. Taper
	# the two cuffs about their own forearm axes, clear of the hands.
	for slot in ["hijab", "jilbab"]:
		var part = figure.parts[slot]
		var arrays = part.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in points.size():
			var p = points[i]
			if slot == "hijab":
				var drape = 1. - smoothstep(1.235, 1.338, p.y)
				p.x *= 1. + .069 * drape
				p.z += (p.z - .021) * .129 * drape
				p.y += .024 * drape * smoothstep(.063, .154, absf(p.x))
				p.y += .004 * smoothstep(1.47, 1.534, p.y)
			else:
				var side = signf(p.x)
				p.x = absf(p.x)
				var axis = wrist - elbow
				var along = (p - elbow).dot(axis) / axis.length_squared()
				var radial = p - (elbow + axis * along)
				if radial.length_squared() < .012:
					p -= radial * .18 * smoothstep(.53, .98, along)
				p.x *= side
			points[i] = p
		arrays[Mesh.ARRAY_VERTEX] = points
		var fitted = ArrayMesh.new()
		fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		part.mesh = fitted

func pull():
	return .042 * smoothstep(.83, 1.23, handoff)

func track_attention(dt, walking):
	if handoff < 1.93:
		# Follow the eyes with the shoulders. Apply before ordinary gaze
		# tracking so the head takes up only the remaining angle.
		var w = smoothstep(.07, .64, handoff) * (1. - smoothstep(1.34, 1.93, handoff))
		var spine = figure.bone.spine_02
		var parent_basis = figure.global_rest_basis(figure.skeleton.get_bone_parent(spine))
		if _red:
			figure.turn_bone(spine, parent_basis, -.25 * w, -.27 * w, -.235 * w)
		else:
			figure.turn_bone(spine, parent_basis, .43 * w, -.06 * w, .102 * w)
	super(dt, walking)

func _turn(index, from, to):
	var parent_basis = figure.global_rest_basis(figure.skeleton.get_bone_parent(index))
	var arc = Basis(Quaternion(from.normalized(), to.normalized()))
	figure.rot[index] = (parent_basis.transposed() * arc * parent_basis * Basis(figure.rot[index])).get_rotation_quaternion().normalized()

func _place_hand(p, orientation, weight):
	# Solve a two-link arm on the current idle pose. Keep its lengths,
	# tuck the elbow below the wrist and open the fingers as it arrives.
	var stage = transform * figure.transform * figure.root.transform
	var shoulder = figure.global_pose(_upper).origin
	var elbow = figure.global_pose(_lower).origin
	var wrist = figure.global_pose(_wrist).origin
	var destination = stage.affine_inverse() * p
	var direction = shoulder.direction_to(destination)
	var a = elbow.distance_to(shoulder)
	var b = elbow.distance_to(wrist)
	var length = clampf(destination.distance_to(shoulder), absf(a - b) + .001, a + b - .001)
	var along = (a * a - b * b + length * length) / (2. * length)
	var pole = Vector3(-.5, -1., -.47) if _red else Vector3(.35, -1., .18)
	var target = shoulder + direction * along + pole.slide(direction).normalized() * sqrt(maxf(0., a * a - along * along))
	var old_shoulder = figure.rot[_upper]
	var old_elbow = figure.rot[_lower]
	var old_wrist = figure.rot[_wrist]
	_turn(_upper, elbow - shoulder, target - shoulder)
	_turn(_lower, figure.global_pose(_wrist).origin - target, shoulder + direction * length - target)
	var basis = (stage.basis * figure.global_rest_basis(_lower)).orthonormalized()
	figure.rot[_wrist] = old_wrist.slerp((basis.transposed() * orientation).get_rotation_quaternion(), weight)
	figure.rot[_lower] = old_elbow.slerp(figure.rot[_lower], weight)
	figure.rot[_upper] = old_shoulder.slerp(figure.rot[_upper], weight)
	for id in _finger_ids:
		figure.rot[id] = figure.rot[id].slerp(figure.rest[id], weight)

func finish_pose():
	if handoff > .16 and handoff < 1.83:
		var w = smoothstep(.16, .64, handoff) * (1. - smoothstep(1.46, 1.83, handoff))
		if _red:
			# Land on the woven tie, slide the package along the bench,
			# then lift the fingers before bringing the hand back down.
			var lift = 1. - smoothstep(.57, .792, handoff) + smoothstep(1.25, 1.52, handoff)
			var p = Vector3(.889 + pull() + .117 * lift, .961 + .11 * lift, .678)
			_place_hand(p, Basis(Vector3.BACK, PI * .5 + .19), w)
		else:
			# Offer an open palm below the lower plate, keeping both
			# inscriptions and the bell buttons readable.
			var p = Vector3(-.918 + .051 * smoothstep(.54, 1.07, handoff), 1.066, .558)
			var fingers = Vector3(.845, .069, -.527).normalized()
			var up = Vector3.UP.slide(fingers).normalized()
			_place_hand(p, Basis(up, fingers, up.cross(fingers)), w)
	super()
