extends SceneTree

# Finish both first visits and both appointments without the Tab shortcut.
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

func look(delta:Vector2):
	var motion=InputEventMouseMotion.new()
	motion.relative=delta
	Input.parse_input_event(motion)
	Input.flush_buffered_events()

func drive(choice,follow_up:bool):
	var j=game.journal
	var red=(choice=="visit")!=follow_up
	j.record={"format":1,"run":"4".repeat(32),"signed":[5,3,0],"promised":[2,3,3],
		"north":"Closed","meals":true,"verified":false,"held":{"R":0,"D":0},
		"choice":choice,"outcome":"","callback":"","recent":[],"visited":follow_up,
		"appointment":"driving" if follow_up else ""}
	game.action("tickets")
	await process_frame
	await process_frame
	var trip=j.trip
	var c=game.city
	var cue=trip.cue
	var park=cue.path[-1]
	check(j.stage=="gate" and trip.red==red and trip.follow_up==follow_up,"Resume the correct trip")
	if follow_up:
		check(cue.path[0].distance_to(trip.PARK)>120. and ((cue.path[0].x>trip.PARK.x)==red),"Start at the other gate")
		check(cue.path.count(trip.PARK)==1 and cue.meters[-1]>380.,"Pass the grocery on the way to the appointment")
		check(trip.previous_gate.visible and not trip.gate.visible,"Show the household we just left")
	else:
		check(cue.path[0]==trip.PARK,"Leave the grocery for the first visit")
	check(c.point(c.truck.position).distance_to(cue.path[0])<.1,"Spawn in the starting bay")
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
	check(cue.meters[-1]>120. and red==(park.x<trip.PARK.x),"Drive to the correct side of the grocery")
	if follow_up or not red: check(cue.bends.size()>=1,"Give a turn cue at the eastern junction")
	var drift=0.
	var seconds=0.
	var tested_brakes=false
	for frame in 3600:
		var here=c.point(c.truck.position)
		cue.locate(here)
		drift=maxf(drift,cue.away)
		if follow_up and red and not tested_brakes and here.distance_to(park)<6. and absf(c.velocity)>.45:
			press(KEY_E)
			if not check(j.stage=="gate" and j.record.appointment=="driving","Wait for the truck to stop before handing over the parcel"): return
			tested_brakes=true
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
	print("Appointment" if follow_up else "First visit"," / ","red" if red else "green"," / ",roundi(cue.meters[-1])," m, peak drift ",snappedf(drift,.01)," m in ",snappedf(seconds,.1)," s")
	if not check(c.point(c.truck.position).distance_to(park)<3. and drift<2.,"Reach the bay on the road"): return
	if follow_up and red:
		if not check(tested_brakes and c.mounted and absf(c.velocity)<.45 and trip.can_interact(c),"Make the evening delivery from the stopped truck"): return
	else:
		press(KEY_F)
		if not check(not c.mounted,"Step down on the pavement"): return
		var before=Vector2(c.heading,c.look)
		look(Vector2(17,-9))
		check(absf(c.heading-before.x)>.01 and absf(c.look-before.y)>.005,"Look around on foot with the mouse")
		look(Vector2(-17,9))
		key(KEY_W,true)
		for i in 200:
			await physics_frame
			if trip.can_interact(c): break
		key(KEY_W,false)
		if not check(trip.can_interact(c),"Reach the door on foot without crossing the truck"): return
	press(KEY_E)
	if follow_up and not red:
		if not check(j.stage=="bells" and j.record.appointment=="driving","Inspect the household bells before completing the check"): return
		press(KEY_2)
	if not check(j.stage=="arrival" and j.record.visited,"Open the selected gate"): return
	check(j.record.appointment==("done" if follow_up else ""),"Keep the appointment separate from the first visit")
	for i in 130: await physics_frame
	check(c.camera.current and not root.disable_3d and trip.gate.visible and trip.gate.recipient.visible,"Show the household at the door")
	press(KEY_ENTER)
	check(j.stage=="receipt" and game.city==c and c.mode=="map","Keep the same city paused at the receipt")
	press(KEY_ESCAPE)
	await process_frame
	check(game.page=="title" and not game.city,"Release the city on leaving the receipt")

func run():
	var file="user://gate-drive-%d.cfg"%OS.get_process_id()
	game=load("res://mission.tscn").instantiate()
	game.journal_path=file
	root.add_child(game)
	current_scene=game
	await process_frame
	for follow_up in [false,true]:
		for choice in ["visit","verify"]:
			await drive(choice,follow_up)
			if failed: break
		if failed: break
	game.queue_free()
	for n in 8:
		await process_frame
		OS.delay_msec(15)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file+".campaign"))
	print("Gate driving checks ",checks," failures ",failed)
	quit(1 if failed else 0)
