extends RefCounted

# The six street residents are pooled. Keep a short list for this one
# sound, and drop it as soon as the city places them on another block.
var _cell: Vector2i
var _origin: Vector3
var _time := 0.
var _listeners := []

func start(game, visual_origin: Vector3) -> void:
	clear()
	if not game.driving or game.page != "" or not game.city: return
	_cell = game.city.social_cell
	_origin = visual_origin
	_time = 0.
	for person in game.city.people:
		if not person.is_visible_in_tree() or person.talking: continue
		var offset = game.truck.to_local(person.global_position)
		if offset.z > 3. or offset.length_squared() > 44. * 44.: continue
		_listeners.append({"body": person, "distance": offset.length_squared()})
	_listeners.sort_custom(func(a, b): return a.distance < b.distance)
	if _listeners.size() > 3: _listeners.resize(3)

func tick(game, dt: float) -> void:
	if _listeners.is_empty(): return
	if not game.driving or game.page != "" or not game.city or game.city.social_cell != _cell:
		clear()
		return
	_time += dt
	for i in range(_listeners.size() - 1, -1, -1):
		var person = _listeners[i].body
		if not is_instance_valid(person):
			_listeners.remove_at(i)
			continue
		# Different listeners turn at different times. Never borrow the
		# shift's random stream or change their path, speed or collision.
		var t = _time - .13 - (person.variant * 3 % 7) * .056
		var hold = 1.08 + (person.variant * 5 % 7) * .09
		if t >= hold or person.talking or not person.is_visible_in_tree():
			_release(person)
			_listeners.remove_at(i)
		elif t >= 0.:
			person.street_focus = _origin
			# Eyes and neck lead. Shoulders follow, then relax first.
			var weight = smoothstep(.12, .5, t) * (1. - smoothstep(hold - .44, hold, t))
			person.street_turn = clampf(person.look.x, -1., 1.) * .24 * weight

func _release(person) -> void:
	person.street_focus = null
	person.street_turn = 0.

func clear() -> void:
	for listener in _listeners:
		if is_instance_valid(listener.body): _release(listener.body)
	_listeners.clear()
