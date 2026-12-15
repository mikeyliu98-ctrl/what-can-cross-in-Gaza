extends SceneTree

# The player must be able to finish either leg without the Tab shortcut.
# Use the shipped road geometry, steering, brakes, dismount and walking.
var game
var failed=0
var checks=0
var keys={}

func _initialize(): call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failed+=1
		push_error(label)
	return ok

func key(code,down):
	if keys.get(code,false)==down: return
	keys[code]=down
	var e=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func press(code):
	key(code,true)
	key(code,false)

func drive(choice):
	var j=game.journal
	j.record={"format":1,"run":"4".repeat(32),"signed":[5,3,0],"promised":[2,3,3],
		"north":"Closed","meals":true,"verified":false,"held":{"R":0,"D":0},
		"choice":choice,"outcome":"","callback":"","recent":[]}
	game.action("tickets")
	await process_frame
	await process_frame
	var trip=j.trip
	var c=game.city
	var cue=trip.cue
	var park=cue.path[-1]
	press(KEY_V)
	await process_frame
	await process_frame
	check(c.camera.fov==71. and trip.hood_view,"Switch to the forward camera")
	key(KEY_Q,true)
	await process_frame
	await process_frame
	check(c.camera.fov==78.,"Look back without leaving the cab")
	key(KEY_Q,false)
	await process_frame
	await process_frame
	check(c.camera.fov==71.,"Release Q back into forward view")
	press(KEY_V)
	check(cue.meters[-1]>120. and ((choice=="visit")==(park.x<trip.PARK.x)),"Drive to the correct side of the grocery")
	check(choice=="visit" or cue.bends.size()>=1,"Give a real turn cue on the longer leg")
	var drift=0.
	var seconds=0.
	for frame in 3600:
		var here=c.point(c.truck.position)
		cue.locate(here)
		drift=maxf(drift,cue.away)
		if here.distance_to(park)<2.6: break
		var distance_to_turn=INF
		for i in cue.bends:
			var d=cue.meters[i]-cue.along
			if d>=-9.: distance_to_turn=minf(d,distance_to_turn)
		var turning=distance_to_turn<14.
		var target=cue.at(cue.along+(2.6 if turning else 4.5))
		var direction=Vector2.UP.rotated(-c.drive_yaw)
		var angle=direction.angle_to(target-here)
		var limit=3.3 if turning else 10.
		key(KEY_W,c.velocity<limit)
		key(KEY_A,angle<-.023)
		key(KEY_D,angle>.023)
		key(KEY_SPACE,c.velocity>limit+.5)
		await physics_frame
		seconds+=game.get_physics_process_delta_time()
	for code in [KEY_W,KEY_A,KEY_D]: key(code,false)
	key(KEY_SPACE,true)
	for n in 40: await physics_frame
	key(KEY_SPACE,false)
	print(choice," ",roundi(cue.meters[-1])," m, peak drift ",snappedf(drift,.01)," m in ",snappedf(seconds,.1)," s")
	if not check(c.point(c.truck.position).distance_to(park)<3. and drift<2.,"Reach the bay on the road"): return
	press(KEY_F)
	if not check(not c.mounted,"Step down on the pavement"): return
	key(KEY_W,true)
	for i in 200:
		await physics_frame
		if trip.can_interact(c): break
	key(KEY_W,false)
	if not check(trip.can_interact(c),"Reach the door on foot without crossing the truck"): return
	press(KEY_E)
	if not check(j.stage=="arrival" and j.record.visited,"Open the selected gate"): return
	for i in 130: await physics_frame
	check(c.camera.current and not root.disable_3d and trip.gate.visible and trip.gate.recipient.visible,"Show the household at the door")
	press(KEY_ENTER)
	check(j.stage=="receipt" and not game.city,"The depot returns after the visit")
	press(KEY_ESCAPE)
	await process_frame
	check(game.page=="title","Leave the receipt")

func run():
	var file="user://gate-drive-%d.cfg"%OS.get_process_id()
	game=load("res://mission.tscn").instantiate()
	game.journal_path=file
	root.add_child(game)
	current_scene=game
	await process_frame
	for choice in ["visit","verify"]:
		await drive(choice)
		if failed: break
	game.queue_free()
	for n in 8:
		await process_frame
		OS.delay_msec(15)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file+".campaign"))
	print("Gate driving checks ",checks," failures ",failed)
	quit(1 if failed else 0)
