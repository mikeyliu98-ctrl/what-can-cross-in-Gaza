extends RefCounted

# A close insert on the chosen manifest, the yard attendant's eyeline,
# then a lift behind the truck into the normal driving camera.
const CREW_AT := 1.65
const ROAD_AT := 3.2
const DURATION := 5.8

var elapsed := 0.
var _running := false
var _original_pose: Transform3D
var _original_fov: float
var _original_lens: CameraAttributes
var _lens: CameraAttributesPractical
var _cargo: Vector3
var _attendant: Vector3
var _bounce: OmniLight3D

func begin(game):
	if _running:
		finish(game)
	_original_pose = game.cam.transform
	_original_fov = game.cam.fov
	_original_lens = game.cam.attributes
	if game.city.graphics.tier > 0 and RenderingServer.get_current_rendering_method() == "forward_plus":
		_lens = CameraAttributesPractical.new()
		_lens.dof_blur_far_enabled = true
		_lens.dof_blur_far_transition = 6.5
		game.cam.attributes = _lens

	# Frame the rearmost occupied row even when only one crate was sent.
	var last := -1
	_cargo = Vector3(0, 1.55, 0)
	for id in game.book.ids("truck"):
		var slot: int = game.book.crates[id].slot
		if slot > last:
			last = slot
			_cargo = game.truck.to_local(game.slot(id))
			_cargo.y += .28
			_cargo.x = -.35 if slot % 2 == 0 else 0.
	_attendant = game.truck.to_local(game.sites_root.staff[0].global_position)
	# Soft fill from the sunlit yard into the shadow of the awning.
	_bounce = OmniLight3D.new()
	_bounce.hide()
	_bounce.light_color = Color("ffe6cc")
	_bounce.light_energy = 1.15
	_bounce.light_specular = .3
	_bounce.omni_range = 2.45
	_bounce.position = _attendant + Vector3(1.05, 1.96, .21)
	game.truck.add_child(_bounce)
	_running = true
	elapsed = 0.
	tick(game, 0.)

func tick(game, dt: float) -> bool:
	if not _running:
		return true
	elapsed = minf(elapsed + maxf(0., dt), DURATION)
	var eye: Vector3
	var aim: Vector3
	var fov: float
	var blur := .065
	_bounce.visible = elapsed >= CREW_AT and elapsed < ROAD_AT
	if elapsed < CREW_AT:
		# Stay above the rails and fill the frame with the load while the
		# city streams in. The labels are the physical ones on the crates.
		var t := elapsed / CREW_AT
		eye = _cargo + Vector3(-1.04, 1.47, 2.12).lerp(Vector3(-.54, 1.29, 1.92), t)
		aim = _cargo + Vector3(-.09, 0., -.08)
		fov = 34.
	elif elapsed < ROAD_AT:
		var t := (elapsed - CREW_AT) / (ROAD_AT - CREW_AT)
		# Keep the canopy post outside the frame as her gaze leads to the truck.
		eye = _attendant + Vector3(1.03, 1.44, .865).lerp(Vector3(.92, 1.42, .95), t)
		aim = _attendant + Vector3(.054, 1.31, -.056)
		fov = 23.
	else:
		var t := smoothstep(ROAD_AT, DURATION, elapsed)
		eye = Vector3(-3.17, 2.73, 6.94).lerp(Vector3(0., 5.1, 9.3), t)
		aim = Vector3(-.26, 1.37, -1.).lerp(Vector3(0., 1.12, -6.), t)
		fov = lerpf(42., 61., t)
		blur = 0.
	game.cam.global_position = game.truck.to_global(eye)
	game.cam.look_at(game.truck.to_global(aim))
	game.cam.fov = fov
	if _lens:
		_lens.dof_blur_amount = blur
		_lens.dof_blur_far_enabled = blur > 0.
		_lens.dof_blur_far_distance = eye.distance_to(aim) + .25
	return elapsed >= DURATION

func finish(game):
	if not _running:
		return
	game.cam.transform = _original_pose
	game.cam.fov = _original_fov
	game.cam.attributes = _original_lens
	_bounce.free()
	_lens = null
	_original_lens = null
	_running = false
