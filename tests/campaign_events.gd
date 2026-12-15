extends SceneTree

const Events = preload("res://campaign_events.gd")
const Ledger = preload("res://ledger.gd")
const Morning = preload("res://before_noon.gd")
var checks = 0
var failures = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 10: push_error(label)

func fixture(plan: Array, arrived: int, minute: int) -> Dictionary:
	var b = Ledger.new(Morning.VARIANT)
	for i in 3:
		for n in plan[i]:
			b.load_crate(b.ids("yard", b.sites[i].kind).front())
	b.present()
	b.transfer()
	b.sites[2].access = "Open" if arrived == 2 else "Closed"
	b.advance(minute - b.minutes)
	return {"book": b, "arrived": arrived, "plan": plan.duplicate(), "driving": false, "carried": []}

func _initialize():
	for test in [
		[1, 665, 2, ["runner", "cook", "solo"]],
		[1, 705, 2, ["checked", "deferred"]],
		[2, 764, 2, ["four", "split"]],
		[2, 764, 3, ["copy", "lend"]]
	]:
		for i in test[3].size():
			saved_choice(test[0], test[1], test[2], i, test[3][i])
	clock_edges()
	quiet_and_replay()
	invalid_saves()
	parked_saves()
	cart_saves()
	sweep()
	print("Campaign incident checks ", checks, " failures ", failures)
	quit(1 if failures else 0)

func saved_choice(site: int, minutes: int, run_seed: int, index: int, expected: String):
	var g = fixture([2, 3, 3], site, minutes)
	var e = Events.new()
	e.setup(run_seed, false)
	var crates = g.book.crates.duplicate(true)
	check(e.offer(g), "Offer at the chosen partner")
	check(e.pending() and e.callback().is_empty(), "Answers are private until committed")
	var copy = Events.new()
	var save = e.snapshot()
	check(copy.restore(bytes_to_var(var_to_bytes(save))), "Reload a pending offer")
	save.deck.clear()
	check(e.snapshot() == copy.snapshot() and copy.offer(g), "The offer is stable and independent of the save buffer")
	check(not copy.resolve(g, -1) and not copy.resolve(g, 9) and copy.pending(), "Reject an invalid answer")
	g.driving = true
	check(not copy.resolve(g, index), "Do not apply a stale click while driving")
	g.driving = false
	check(copy.resolve(g, index) and copy.outcome() == expected, "Select " + expected)
	check(not copy.pending() and not copy.callback().is_empty() and g.book.record.back() == copy.callback(), "Log the selected consequence")
	check(g.plan == ([1, 3, 4] if expected == "four" else [2, 3, 3]), "Only a fourth parcel changes the planned quantities")
	check(g.book.crates == crates, "Decisions never create or sign cargo")
	var after = minutes + {"checked": 5, "copy": 10}.get(expected, 0)
	check(g.book.minutes == after, "Apply only the quoted cost")
	var record = g.book.record.duplicate()
	check(e.restore(copy.snapshot()) and e.outcome() == expected, "Preserve the outcome across a second load")
	g.arrived = 0
	check(not e.offer(g) and not e.resolve(g, index), "Never repeat or reroll a resolved encounter")
	check(g.book.minutes == after and g.book.record == record, "No repeated cost or entry")

func clock_edges():
	for sample in [[665, 3, 3], [705, 3, 2], [715, 1, 0], [719, 1, 0], [720, 0, 0]]:
		var g = fixture([2, 3, 3], 1, sample[0])
		check(Events.kitchen_limit(g.book, 0) == sample[1] and Events.kitchen_limit(g.book, 5) == sample[2], "Noon preview matches signature rules")
		var e = Events.new()
		e.setup(2, false)
		check(e.offer(g) == (sample[0] < 720), "No interruption at a closed kitchen")
		if e.pending():
			check(e.snapshot().event == ("slips" if sample[1] > sample[2] else "seat"), "Ask about the address only when time is tight")
			e.resolve(g, 0)
		var count = 0
		for id in g.book.ids("truck", "D"):
			if not g.book.can_receive(1, id): break
			g.book.crates[id].state = "zone"
			g.book.crates[id].site = 1
			if g.book.confirm(1, id): count += 1
		check(count == sample[2] and g.book.ids("truck", "D").size() == 3 - count, "Respect the last legal signature")

func quiet_and_replay():
	var g = fixture([2, 3, 3], 2, 764)
	var e = Events.new()
	e.setup(1, false)
	check(not e.offer(g), "Seeded quiet morning")
	e.setup(2, true)
	check(not e.offer(g), "A player can opt out")
	e.setup(2, false, ["four", "lend"])
	check(not e.offer(g), "Suppress the last two encounters")
	e.setup(2, false, ["parcel"])
	check(e.offer(g) and e.snapshot().event == "book", "Use the next eligible card")
	e.setup(2, false)
	g.carried.append("R1")
	check(not e.offer(g) and e.snapshot().visited.is_empty(), "No interruption while carrying")
	g.carried.clear()
	g.book.sites[2].access = "Closed"
	check(not e.offer(g), "No delivery invitation on a closed route")
	g.book.sites[2].access = "Open"
	check(not e.offer(g), "A U-turn cannot reopen the first window")
	g.arrived = 0
	check(e.offer(g) and e.snapshot().event == "seat", "One later window at Cedar")

func invalid_saves():
	var e = Events.new()
	e.setup(2, false)
	e.offer(fixture([2, 3, 3], 1, 665))
	for patch in [{"revision": 0}, {"seed": "1"}, {"quiet": true}, {"deck": ["seat", "seat"]},
			{"event": "unknown"}, {"outcome": "lend"}, {"visited": [2]}, {"visited": [1, 1]}]:
		var data = e.snapshot()
		data.merge(patch, true)
		check(not Events.valid(data) and not e.restore(data) and e.pending(), "Reject invalid state without dropping the pending event")

func parked_saves():
	var e = Events.new()
	for site in [1, 2]:
		var g = fixture([2, 3, 3], site, 705 if site == 1 else 764)
		e.setup(2, false)
		check(e.offer(g), "Offer before parking save")
		var data = {"campaign": {"events": e.snapshot()}, "book": {}, "driving": false,
			"arrived": site, "carried": [], "plan": g.plan}
		for key in ["entry", "crates", "incident", "sites", "minutes"]:
			data.book[key] = g.book.get(key)
		check(Events.valid_pending(data), "Resume an eligible question")
		data.driving = true
		check(not Events.valid_pending(data), "Reject a question while driving")
		data.driving = false
		if site == 1:
			data.book.minutes = 720
			check(not Events.valid_pending(data), "Reject an expired address question")
		else:
			g.book.crates[g.book.ids("truck", "R").front()].state = "yard"
			check(not Events.valid_pending(data), "Reject a fourth parcel with missing stock")

func cart_saves():
	var e = Events.new()
	e.setup(1, true)
	check(e.snapshot().cart == -1, "Quiet mode also opts out of crossings")
	e.setup(1, false)
	var crossing = e.snapshot()
	check(crossing.cart == 0, "A seeded drive can have a crossing")
	crossing.merge({"cart": 3, "walked": 4.33, "hold": true}, true)
	check(e.restore(bytes_to_var(var_to_bytes(crossing))) and e.snapshot() == crossing, "Resume mid-crossing")
	for patch in [{"cart": 0}, {"cart": 4}, {"hold": "yes"}, {"walked": INF},
			{"walked": -1.}, {"walked": 20.}, {"quiet": false}]:
		var invalid = e.snapshot()
		invalid.merge(patch, true)
		check(not e.restore(invalid) and e.snapshot() == crossing, "Reject a corrupt crossing without releasing the brake")

# Exercise every nonempty load split on both calls. For each draw compare
# a direct offer with one restored just before arrival. Actual vehicle
# travel and service are integration-tested separately.
func sweep():
	var runs = 0
	var first = Events.new()
	var restored = Events.new()
	for r in 6:
		for d in 6:
			for h in 5:
				if r + h > 6 or r + h + d > 8 or r + h + d == 0: continue
				for site in [1, 2]:
					var g = fixture([r, d, h], site, 665 if site == 1 else 764)
					for run_seed in 100:
						first.setup(run_seed, false)
						restored.restore(first.snapshot())
						var shown = first.offer(g)
						check(shown == restored.offer(g) and first.snapshot() == restored.snapshot(), "A reload preserves the draw")
						if shown:
							check((d > 0 if site == 1 else r + h > 0), "Never offer for unusable cargo")
							if first.snapshot().event == "parcel":
								check(h == 3 and r > 0, "A fourth parcel costs a real crate reserved for Rana")
						runs += 1
	check(runs == 23200, "Sweep 116 loads, two branches and 100 seeds")
