extends SceneTree

# Exercise the same six rigged people the streamed street reuses, with
# controlled positions so the glance can be checked on the actual rig.
const Walker = preload("res://walker.gd")
const Cue = preload("res://street_reaction.gd")
var checks := 0
var failures := 0

func _initialize():
	call_deferred("run")

func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func run():
	var truck = Node3D.new()
	root.add_child(truck)
	var city = {"people": [], "social_cell": Vector2i(1, 2)}
	var game = {"city": city, "truck": truck, "driving": true, "page": ""}
	for i in 6:
		var person = Walker.new()
		person.npc = true
		person.crew = false
		person.carries = false
		person.variant = i
		person.position = Vector3(3., 0., -[6., 12., 18., 22., 2., 70.][i])
		root.add_child(person)
		city.people.append(person)
	city.people[4].hide()
	var first = city.people[0]
	var base = first.transform
	var cue = Cue.new()
	var source = Vector3(90., 15., -45.)
	var visitor = Vector3(-3., 1.5, -8.)
	first.attention = visitor
	cue.start(game, source)
	cue.tick(game, .17)
	check(first.street_focus == source and city.people[1].street_focus == null, "listeners turn in sequence")
	for i in 40:
		cue.tick(game, 1./60.)
		first.animate(1./60., 0.)
	check(first.figure.bone_frame("head").basis.z.x > .43, "head turns toward the distant cue")
	check(first.street_turn < -.12 and first.street_turn >= -.24, "shoulders follow within a small arc")
	check(first.transform == base and first.collision_layer == 4 and first.collision_mask == 1, "pose leaves the body and collision unchanged")
	check(first.attention == visitor, "visitor tracking remains intact")
	for i in 6:
		check((city.people[i].street_focus != null) == (i < 3), "only three closest visible residents turn, index %d" % i)
	cue.tick(game, 1.4)
	for i in 40: first.animate(1./60., 0.)
	check(first.figure.bone_frame("head").basis.z.x < -.35 and first.street_turn == 0., "visitor regains attention")
	cue.start(game, source)
	cue.tick(game, .5)
	city.social_cell += Vector2i.RIGHT
	cue.tick(game, .01)
	check(first.street_focus == null, "recycled resident loses the old cue")
	cue.start(game, source)
	cue.tick(game, .5)
	first.talking = true
	cue.tick(game, .01)
	check(first.street_focus == null and city.people[1].street_focus != null, "conversation takes priority")
	game.page = "board"
	cue.tick(game, .01)
	check(city.people[1].street_focus == null, "opening a menu releases the remaining listeners")
	cue.start(game, source)
	game.page = ""
	cue.tick(game, .5)
	check(city.people[1].street_focus == null, "no delayed cue after a paused start")
	cue.start(game, source)
	cue.tick(game, .5)
	for person in city.people: person.free()
	cue.clear()
	truck.free()
	print("Street reaction checks ", checks, " failures ", failures)
	quit(1 if failures else 0)
