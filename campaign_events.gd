extends RefCounted

# A chapter may offer one encounter. Its outcome is also the idempotency
# key for the applied change. Keep this separate from ledger.incident,
# which controls the scripted emergencies in the standalone shifts.
const REVISION = 1
const RESULTS = {
	"slips": ["checked", "deferred"],
	"seat": ["runner", "cook", "solo"],
	"parcel": ["four", "split"],
	"book": ["copy", "lend"],
}
const SITES = {"slips": [1], "seat": [0, 1], "parcel": [2], "book": [2]}
const NOTES = {
	"checked": "The runner circled the striped awning on the ticket.",
	"deferred": "We left the sketches for the grocer to compare.",
	"runner": "On the ride, the runner drew the awning on a punched ticket.",
	"cook": "The cook drew the borrowed kitchen’s sign in the margin.",
	"solo": "We kept the seat free. Dima remembered the grocer’s nickname.",
	"four": "Dima pencilled in a fourth crate for Hala, one less for Rana.",
	"split": "Dima kept three crates on Hala’s line. Rana’s share stayed the same.",
	"copy": "Hala copied the sketch. We kept the drawing of the shop.",
	"lend": "We lent Hala the sketch. Rana described the shop by phone.",
}

# Local distances back along verified straight approaches to the three bays.
const CROSSING = {2: 50., 3: 45., 5: 35.}
const CROSS_LENGTH = 8.43
var _vendor
var _state: Dictionary

func _init():
	setup(0, true)

func setup(run_seed: int, quiet: bool, recent: Array = []) -> void:
	# A private stream makes the draw independent of ambient animation,
	# driving time, frame rate and when a block was streamed into view.
	var rng = RandomNumberGenerator.new()
	rng.seed = run_seed
	var skip = quiet or rng.randi_range(0, 9) >= 7
	if is_instance_valid(_vendor): _clear_vendor()
	var deck = RESULTS.keys()
	for result in recent.slice(-2):
		for id in RESULTS:
			if id == result or result in RESULTS[id]:
				deck.erase(id)
	for i in range(deck.size() - 1, 0, -1):
		var j = rng.randi_range(0, i)
		var tmp = deck[i]
		deck[i] = deck[j]
		deck[j] = tmp
	_state = {"revision": REVISION, "seed": run_seed, "quiet": skip, "deck": deck,
		"visited": [], "event": "", "outcome": "",
		"cart": 0 if skip and not quiet else -1, "walked": 0., "hold": false}

func snapshot() -> Dictionary:
	return _state.duplicate(true)

static func valid(data) -> bool:
	if not data is Dictionary or data.get("revision") != REVISION: return false
	if not data.get("seed") is int or not data.get("quiet") is bool: return false
	if data.has("cart") or data.has("walked") or data.has("hold"):
		if not data.get("cart") is int or (data.cart not in [-1, 0] and data.cart not in CROSSING): return false
		if not data.get("walked") is float or not is_finite(data.walked) or data.walked < 0. or data.walked > CROSS_LENGTH: return false
		if not data.get("hold") is bool or data.cart >= 0 and not data.quiet: return false
		if data.cart <= 0 and (data.walked != 0. or data.hold): return false
	if not data.get("deck") is Array or not data.get("visited") is Array: return false
	if data.deck.size() > RESULTS.size() or data.visited.size() > 2: return false
	for id in data.deck:
		if not id is String or not id in RESULTS or data.deck.count(id) != 1: return false
	for site in data.visited:
		if not site is int or site < 0 or site > 2 or data.visited.count(site) != 1: return false
	if not data.get("event") is String or not data.get("outcome") is String: return false
	if data.event.is_empty(): return data.outcome.is_empty()
	if data.quiet or data.event not in data.deck or data.visited.is_empty(): return false
	if data.visited.back() not in SITES[data.event]: return false
	return data.outcome.is_empty() or data.outcome in RESULTS[data.event]

func restore(data) -> bool:
	if not valid(data): return false
	_state = data.duplicate(true)
	if not _state.has("cart"): _state.merge({"cart": -1, "walked": 0., "hold": false})
	return true

func pending() -> bool:
	return not _state.event.is_empty() and _state.outcome.is_empty()

func outcome() -> String:
	return _state.outcome

func callback() -> String:
	return NOTES.get(_state.outcome, "")

# A signature starting at 11:59 counts. One starting at noon does not.
static func kitchen_limit(book, delay: int) -> int:
	var remaining = maxi(0, 720 - book.minutes - delay)
	var stock = mini(book.ids("truck", "D").size(), book.sites[1].need - book.sites[1].received)
	return mini(stock, ceili(remaining / 5.0))

static func _eligible(game, id: String) -> bool:
	var i = game.arrived
	if i not in SITES[id]: return false
	var b = game.book
	var site = b.sites[i]
	if site.access != "Open" or site.received >= site.need or not b.ids("truck", site.kind):
		return false
	if i == 1:
		var now = kitchen_limit(b, 0)
		if now == 0: return false
		# Never offer paperwork for a costless advantage.
		return id == ("slips" if now > kitchen_limit(b, 5) else "seat")
	if id == "parcel":
		var for_rana = game.plan[0] - b.sites[0].received
		return site.received == 0 and site.need >= 4 and game.plan[2] == 3 and for_rana > 0 \
			and b.sites[0].access == "Open" and b.ids("truck", "R").size() == for_rana + 3
	return true

static func _safe(game) -> bool:
	return not game.driving and game.arrived in [0, 1, 2] and game.book.entry == "Cleared" \
		and not game.book.disabled and not game.book.incident and not game.carried \
		and not game.book.ids("held") and not game.book.ids("zone")

# ShiftSave has already validated each crate and site. Re-create only the
# ledger fields used by the offer so an impossible prompt cannot soft-lock
# the next load (for example a fourth crate with just two on the truck).
static func valid_pending(data) -> bool:
	var state = data.campaign.events
	if not valid(state): return false
	if state.event.is_empty() or not state.outcome.is_empty(): return true
	if data.arrived != state.visited.back(): return false
	var book = preload("res://ledger.gd").new()
	for k in ["entry", "crates", "incident", "sites", "minutes"]:
		book.set(k, data.book[k])
	var g = {"book": book, "arrived": data.arrived, "plan": data.plan, "carried": data.carried, "driving": data.driving}
	return _safe(g) and _eligible(g, state.event)

func _prepare_vendor(game) -> void:
	if is_instance_valid(_vendor): return
	_vendor = preload("res://street_vendor.gd").new()
	_vendor.hide()
	game.sites_root.add_child(_vendor)

func _clear_vendor() -> void:
	if is_instance_valid(_vendor):
		_vendor.hide()
		_vendor.queue_free()
		_vendor = null
	_state.cart = -1
	_state.walked = 0.
	_state.hold = false

# The truck roof hides a pedestrian from the ordinary chase camera at
# stopping distance. Ease up and back down with the progress of the cart.
func chase_lift() -> float:
	var d = _state.walked
	return 3.65 * smoothstep(0., 2.95, d) * (1. - smoothstep(5.8, CROSS_LENGTH, d))

# Quiet-by-chance mornings have a silent street beat on the first full
# drive instead of a question at the desk. Explicit quiet mode disables
# both. Stored distance keeps the wheels and greeting in sync on resume.
func tick(game, dt: float) -> bool:
	var destination = game.campaign.to_stop
	if _state.cart < 0 or destination not in CROSSING: return false
	if game.campaign.assist_used or game.campaign.once_parked or (_state.cart > 0 and _state.cart != destination):
		_clear_vendor()
		return false
	if game.page == "leg":
		# Prepare the loaded rig while the driver reviews the next leg.
		_prepare_vendor(game)
		return false
	if game.page != "": return false
	var marker = game.campaign.path[-1]
	if game.city.point(game.truck.position).distance_squared_to(marker) > 125. * 125.:
		if _state.cart > 0: _clear_vendor()
		return false
	var bay = game.route.frame(game.route.DISTANCES[destination])
	var street = bay.translated_local(Vector3(0., 0., CROSSING[destination]))
	var local = street.affine_inverse() * game.truck.transform
	var gap = local.origin.z
	if _state.cart == 0:
		if not game.driving or gap > 48. or absf(local.origin.x) > 2.8 or local.basis.z.z < .88: return false
		if gap < 27. or not game.city.clear_at(street.origin, 5.48, .73, street.basis.get_euler().y, true):
			_clear_vendor()
			return false
		_state.cart = destination
	if gap < -12. or gap > 65.:
		_clear_vendor()
		return false
	_prepare_vendor(game)
	# The vendor waits by the curb and then steps out while still well
	# within view. Never start a crossing directly in front of the cab.
	var pace = 0.
	if _state.walked > 0. or (gap <= 34. and game.speed > 0.):
		if _state.walked == 0. and (gap < 26. or not game.strapped or local.basis.z.z < .82):
			_clear_vendor()
			return false
		pace = minf(1.69, (CROSS_LENGTH - _state.walked) / maxf(.001, dt))
		_state.walked = minf(CROSS_LENGTH, _state.walked + pace * dt)
	var x = -4.92 + _state.walked
	_vendor.global_transform = street.translated_local(Vector3(x, .045, 0.)).rotated_local(Vector3.UP, -PI / 2.)
	_vendor.show()
	_vendor.cross_street(_state.walked, dt, pace, game.truck.position + Vector3.UP * 1.68)
	# 8.8 m/s² is a conservative loaded deceleration. Leave an extra
	# truck length of visibility and latch the brake until the lane clears.
	if _state.walked >= CROSS_LENGTH or x > maxf(2.5, local.origin.x + 2.1):
		_state.hold = false
	elif gap > 0. and _state.walked > 0. and gap <= 12.5 + pow(maxf(game.speed, 0.), 2.) / 17.6:
		_state.hold = true
	return _state.hold


func offer(game) -> bool:
	if _state.quiet or not outcome().is_empty() or not _safe(game): return false
	if pending(): return game.arrived == _state.visited.back()
	if game.arrived in _state.visited or _state.visited.size() >= 2: return false
	_state.visited.append(game.arrived)
	for id in _state.deck:
		if _eligible(game, id):
			_state.event = id
			return true
	return false

func resolve(game, idx: int) -> bool:
	if not pending() or not _safe(game) or game.arrived != _state.visited.back(): return false
	var choices = RESULTS[_state.event]
	if idx < 0 or idx >= choices.size() or not _eligible(game, _state.event): return false
	_state.outcome = choices[idx]
	match outcome():
		"checked": game.book.advance(5)
		"copy": game.book.advance(10)
		"four":
			# Revise the planned handoff only. The physical crates and the
			# clock still wait for manual or assisted signatures.
			game.plan[0] -= 1
			game.plan[2] += 1
	game.book.record.append(callback())
	return true

# Leave the receiving team in view. Each button carries its own cost.
func draw(ui) -> void:
	if not pending(): return
	var game = ui.game
	var title = ""
	var speaker = ""
	var line = ""
	var buttons = []
	match _state.event:
		"seat":
			title = "THE LAST CREW SEAT"
			speaker = "ADEL"
			line = "“Dima cleared both. Room for one.”"
			buttons = ["Give the runner a lift", "Give the cook a lift", "Leave the seat free"]
		"slips":
			title = "TWO SKETCHES"
			speaker = "PARTNER RUNNER"
			line = "“Look at those stripes. Same shop?”"
			var now = kitchen_limit(game.book, 0)
			buttons = ["Check   ·   +5 min   /   %d signed by noon" % kitchen_limit(game.book, 5),
				"Sign first   /   %d signed by noon" % now]
		"parcel":
			title = "A FOURTH CRATE"
			speaker = "DIMA"
			line = "“Both teams agreed Hala can take four.”"
			var n = game.plan[0] - game.book.sites[0].received
			buttons = ["Plan 4 for Hala   /   %d for Rana   ·   20 min to sign" % (n - 1),
				"Keep 3 for Hala   /   %d for Rana   ·   15 min to sign" % n]
		"book":
			title = "A BORROWED SKETCH"
			speaker = "HALA"
			line = "“Can I keep the sketch? I can copy it.”"
			buttons = ["Wait for a copy   ·   +10 min", "Lend the sketch   /   Call Rana later"]
	var top = 450 - (292 + 69 * buttons.size()) / 2
	ui.rect(810, top, 574, 900 - top * 2, ui.PLATE)
	ui.rect(810, top, 84, 5, ui.pop)
	ui.txt(speaker + "     /     " + game.book.clock(), 846, top + 50, 20, ui.pop, ui.bold)
	ui.txt(title, 844, top + 108, 48, ui.paper, ui.title)
	ui.txt(line, 846, top + 151, 24, ui.paper)
	for i in buttons.size():
		ui.btn("incident" + str(i), buttons[i], 846, top + 183 + i * 69, 502, 58, i == 0)
	ui.btn("incident_save", "Saved" if game.campaign.saved_flash > 0. else "Save here", 846, top + 201 + buttons.size() * 69, 230, 52)
