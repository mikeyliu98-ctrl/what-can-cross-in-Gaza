extends SceneTree

var city
var failures = 0

func _initialize():
	call_deferred("run")

func check(ok, label):
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error(label)

func press(k):
	var e = InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	city._input(e)

func load_queued_blocks():
	var ticks=0
	while not city.queue.is_empty() and ticks<2000:
		city.stream(city.point(city.player.position))
		ticks+=1
	check(city.queue.is_empty() and city.pending == null, "City block queue drains")
	var correct=true
	for k in city.live:
		var offset=(k-city.cell).abs()
		var d=city.tile_distance(k,city.stream_anchor)
		if maxi(offset.x,offset.y)>2 or d>city.graphics.horizon()+16.01 or city.live[k].distant!=city.desired[k]:
			correct=false
		if d<=city.graphics.detail_distance() and city.live[k].distant:
			correct=false
	check(correct and city.live.has(city.cell) and city.desired.size()==city.live.size(), "Full geometry near player, distant shells outside")

func run():
	city = load("res://city.tscn").instantiate()
	var journal = "user://test-journal-%d.cfg" % OS.get_process_id()
	city.journal_path = journal
	var old_save = ConfigFile.new()
	old_save.set_value("journal", "read", {0: true})
	old_save.save(journal)
	root.add_child(city)
	await physics_frame
	check(city.mode == "map", "Exploration opens on atlas")
	load_queued_blocks()
	var initial=city.player.position
	city.player.position.x+=city.CELL
	city.stream(city.point(city.player.position))
	load_queued_blocks()
	city.player.position=initial
	city.stream(city.point(city.player.position))
	load_queued_blocks()
	check(city.seen.has(0) and not city.restored, "Legacy journal loads without a saved position")
	press(KEY_N)
	check(city.destination == 1, "Next unread skips discovered stop")
	press(KEY_J)
	check(city.mode == "map", "Unread notes stay locked")
	var anchor = city.ui.project(Vector2.ZERO)
	city.ui.zoom_at(anchor, 3.0)
	check(city.ui.unproject(anchor).length() < .01, "Zoom holds the cursor's street")
	city.ui.click(anchor)
	check(city.destination == -1 and city.allowed(city.pin), "Custom pin lands on a street")
	press(KEY_0)
	check(city.ui.zoom == 1 and city.ui.pan == Vector2.ZERO, "Reset atlas zoom and pan")
	press(KEY_LEFT)
	check(city.destination == city.pins.size() - 1, "Previous from custom pin selects last journal stop")
	press(KEY_M)
	press(KEY_H)
	check(not city.show_hud, "Toggle clean view")
	press(KEY_H)
	await physics_frame
	await physics_frame
	check(city.people[1].visible and not city.strolls.is_empty(), "Pedestrians populate clear pavement")
	var body = city.people[1]
	city.player.position = body.position + body.basis.x * 1.72
	await physics_frame
	await physics_frame
	press(KEY_E)
	check(city.mode == "talk" and city.speaker == 1, "Nearest resident speaks")
	press(KEY_P)
	city.speech.stop()
	city.reply_delay=0.0
	city._physics_process(.016)
	check(city.line == 0, "Manual reading holds subtitles")
	press(KEY_P)
	city.reply_delay=0.0
	city._physics_process(.016)
	check(city.line == 0 and city.choosing and city.replies.size() == 3, "Reply choices follow the opening line")
	press(KEY_1)
	check(city.line == 1, "Auto-advance waits for speech and pause")
	check(city.mode == "talk" and city.line == 1 and city.player.talking and not body.talking, "Player responds")
	check(city.speech.clip.ends_with(city.player.identity.first_name().to_lower()), "Reply matches character")
	press(KEY_R)
	check(city.speech.playing and city.line == 1, "Replay keeps the same turn")
	press(KEY_E)
	check(city.line == 2 and body.talking and not city.player.talking, "Resident follow-up")
	press(KEY_ESCAPE)
	check(city.mode == "" and not body.talking and not city.speech.playing, "Resume after conversation")
	# Wartime conversations are separate and branch on the player's reply.
	city.world.wartime = true
	city.player.position = body.position + body.basis.x * 1.72
	await physics_frame
	await physics_frame
	press(KEY_E)
	var war = city.talks[city.scene_id].war
	check(city.mode == "talk" and city.conversation[0] == war.open, "Wartime opening line")
	city.reply_delay = 0.0
	city._physics_process(.016)
	check(city.choosing and city.replies == war.choices, "Wartime reply choices")
	press(KEY_2)
	check(city.line == 1 and city.conversation[1] == war.choices[1].say and not city.speech.playing, "Chosen reply, subtitled")
	city.reply_delay = 0.0
	city._physics_process(.016)
	check(city.line == 2 and city.conversation[2] == war.choices[1].reply[0], "Resident answers the chosen reply")
	press(KEY_ESCAPE)
	city.world.wartime = false
	press(KEY_M)
	for i in city.pins.size():
		check(city.speech.script_data.districts.has(city.walks[i][0]), "District story matches journal")
		city.select(i)
		press(KEY_ENTER)
		press(KEY_E)
		check(city.mode == "note" and city.nearest == i, "Immediate journal entry at " + city.walks[i][0])
		if city.mode == "note":
			press(KEY_E)
		await physics_frame
		await physics_frame
		check(city.allowed(city.point(city.player.position)), "Arrival within play area")
		press(KEY_M)
	var saved = ConfigFile.new()
	check(saved.load(city.journal_path) == OK and saved.get_value("journal", "read", {}).size() == city.pins.size(), "All journal entries saved")
	var last_pos = city.player.position
	city.select(0)
	press(KEY_J)
	check(city.mode == "note" and city.note_index == 0, "Reread a distant entry")
	press(KEY_ESCAPE)
	check(city.mode == "map" and city.player.position == last_pos, "Rereading preserves position")
	city.select(5)
	press(KEY_ENTER)
	await physics_frame
	await physics_frame
	press(KEY_F)
	check(city.mounted, "Call truck on open street")
	if city.mounted:
		await physics_frame
		await physics_frame
		check(city.engine.playing, "Driving enables engine audio")
		city.velocity = 4
		press(KEY_F)
		check(city.mounted, "Cannot leave moving truck")
		city.velocity = 0
		press(KEY_F)
		check(not city.mounted, "Exit stopped truck")
		var parked = city.truck.transform
		city.player.position += Vector3.RIGHT * 10
		var obstacle = StaticBody3D.new()
		city.add_child(obstacle)
		obstacle.position = city.player.position
		city.world.box(obstacle, 0, 1, 0, 2, 2, 2, "988b73", true)
		await physics_frame
		press(KEY_F)
		check(not city.mounted and city.truck.visible and city.truck.transform == parked, "Blocked call preserves parked truck")
	city.select(4)
	city.travel()
	city.select(6)
	press(KEY_L)
	press(KEY_L)
	check(city.daylight == 2, "Cycle light to sunset")
	var here = city.point(city.player.position)
	var places_layer=null
	for child in city.ui.get_children():
		if child.get_script()==preload("res://places_ui.gd"): places_layer=child
	check(places_layer!=null and places_layer.marks.size()==25, "Atlas lists 25 more places across the city")
	var reachable=0
	for i in places_layer.marks.size():
		if city.allowed(places_layer.entrance(i)): reachable+=1
	check(reachable>=20, "Most place entrances sit on open ground")
	var kept_pin=city.pin
	var kept_destination=city.destination
	places_layer.choose(11)
	check(city.pin.distance_to(places_layer.entrance(11))<60, "Choosing a place sets the destination at its door")
	city.pin=kept_pin
	city.destination=kept_destination
	city.wind.stop()
	city.queue_free()
	await process_frame
	city = load("res://city.tscn").instantiate()
	city.journal_path = journal
	root.add_child(city)
	await physics_frame
	check(city.restored and city.point(city.player.position).distance_to(here) < .02, "Restore last walk")
	check(city.destination == 6 and city.daylight == 2 and city.seen.size() == city.pins.size(), "Restore pin, light and memories")
	press(KEY_L)
	check(city.daylight == 3, "Sunset turns to night")
	press(KEY_L)
	check(city.daylight == 0, "Light wraps back to morning")
	city.world.set_wartime(true)
	check(city.live.has(city.cell) and city.get_tree().get_nodes_in_group("war_detail").size() > 0, "Wartime streets rebuild with damage")
	city.world.set_wartime(false)
	await process_frame
	check(city.live.has(city.cell) and city.get_tree().get_nodes_in_group("war_detail").is_empty(), "January 2023 streets restore")
	city.wind.stop()
	city.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	OS.delay_msec(300)
	await process_frame
	print("Failures: ", failures)
	quit(failures)
