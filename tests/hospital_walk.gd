extends SceneTree
# Press forward from the actual spawn, through both pairs of doors.
# No waypoints or manual steering compensate for an incorrect entry angle.
func _initialize(): call_deferred("run")

func key(code,pressed):
	var event=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)

func run():
	var visit=load("res://hospital/visit.tscn").instantiate()
	root.add_child(visit)
	while not visit.ready_to_walk: await process_frame
	key(KEY_SHIFT,true)
	key(KEY_W,true)
	var arrived=false
	var passed=[false,false]
	for i in 900:
		await physics_frame
		for j in 2:
			if visit.gates[j].travel>.95: passed[j]=true
		if visit.player.position.z< -26.:
			arrived=true
			print("Garden reached in ",i," physics ticks")
			break
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	var ok=arrived and passed[0] and passed[1] and visit.mode=="walk"
	print("Forward walk ",visit.player.position," gates ",passed)
	if not ok: push_error("Could not run from the spawn point to the garden")
	visit.queue_free()
	for i in 8:
		await process_frame
		OS.delay_msec(14)
	quit(0 if ok else 1)
