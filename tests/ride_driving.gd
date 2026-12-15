extends SceneTree

# Use the actual cab controls on both morning routes. The passenger pickup
# is a round trip, so the second leg starts with the same truck and city.
const Kitchen=preload("res://kitchen_roads.gd")
const Roads=preload("res://ride_roads.gd")
var file="user://ride-drive-%d.cfg"%OS.get_process_id()
var checks=0
var failures=0
var held={}

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
	return ok

func key(code,pressed):
	if held.get(code,false)==pressed: return
	var e=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	held[code]=pressed

func press(code):
	key(code,true)
	key(code,false)

func walk(c,t,remount):
	press(KEY_F)
	if not check(not c.mounted,"Step down on the pavement"): return false
	key(KEY_W,true)
	for i in 168:
		await physics_frame
		if t.can_interact(c) and c.point(c.player.position).distance_to(t.target)<1.9: break
	key(KEY_W,false)
	if not check(t.can_interact(c) and c.point(c.player.position).distance_to(t.target)<2.,
			"Reach the destination on foot"): return false
	if not remount: return true
	key(KEY_S,true)
	for i in 140:
		await physics_frame
		if c.truck.position.distance_to(c.player.position)<4.: break
	key(KEY_S,false)
	press(KEY_F)
	return check(c.mounted and t.can_interact(c),"Return to the parked cab")

func drive(game,pickup,returning=false):
	var c=game.city
	var j=game.journal
	var cue=j.trip.cue
	var stage="ride_return" if returning else "ride_drive"
	var step="return" if returning else "drive"
	var expected=Roads.route(pickup)
	if returning: expected.reverse()
	if not check(cue.path==expected and c.mounted and j.stage==stage,"Mount at the correct departure"): return false
	var start=cue.path[0]
	var target=cue.path[-1]
	check(c.point(c.truck.position).distance_to(start)<.1,"Leave from the designated bay")
	check((target if returning else start)==Kitchen.PARK,"Use the kitchen bay from day three")
	check(cue.meters[-1]>150. and cue.bends.size()==(0 if pickup else 1),"Guide the breakfast turn only")
	var pose=Kitchen.pose() if returning else Roads.pose(pickup)
	var parked=pose.affine_inverse()*c.pos(target)
	check(absf(parked.x)<.1 and parked.z>5. and parked.z<9.,"Face the stop toward the parked truck")
	var ride=j.trip.ride
	var kind="return" if returning else ("pickup" if pickup else "batch")
	check(ride.cargo.kind==kind and ride.cargo.is_visible_in_tree(),"See the correct flatbed load at departure")
	if returning:
		check(is_instance_valid(ride.cargo.passenger) and ride.cargo.passenger.visible
			and ride.cargo.bag.visible,"The cook and bag travel with the truck")
	key(KEY_W,true)
	await physics_frame
	check(not ride.showing_load and c.mode=="","Take the wheel without waiting for the camera")
	press(KEY_E)
	check(j.stage==stage and j.record.ride==step,"No handoff at departure")
	var peak=0.
	var seconds=0.
	var tested_brakes=false
	for frame in 3000:
		var here=c.point(c.truck.position)
		cue.locate(here)
		peak=maxf(peak,cue.away)
		if not tested_brakes and here.distance_to(target)<5. and c.velocity>.5:
			press(KEY_E)
			if not check(j.stage==stage and j.record.ride==step,"No handoff while rolling through the bay"): return false
			tested_brakes=true
		if here.distance_to(target)<2.6: break
		var turning=false
		for i in cue.bends:
			var ahead=cue.meters[i]-cue.along
			if ahead>=-9. and ahead<14.: turning=true
		var aim=cue.at(cue.along+(2.6 if turning else 4.5))
		var angle=Vector2.UP.rotated(-c.drive_yaw).angle_to(aim-here)
		var limit=3.3 if turning else 10.
		key(KEY_W,c.velocity<limit)
		key(KEY_A,angle<-.023)
		key(KEY_D,angle>.023)
		key(KEY_SPACE,c.velocity>limit+.5)
		await physics_frame
		seconds+=c.get_physics_process_delta_time()
	for code in [KEY_W,KEY_A,KEY_D]: key(code,false)
	key(KEY_SPACE,true)
	for i in 40: await physics_frame
	key(KEY_SPACE,false)
	var stop="Kitchen return" if returning else ("Bus stop" if pickup else "Breakfast")
	print(stop," / ",roundi(cue.meters[-1])," m in ",snappedf(seconds,.1)," s / peak drift ",snappedf(peak,.01)," m")
	check(tested_brakes and peak<2.,"Reach the bay on the road")
	if not check(c.point(c.truck.position).distance_to(target)<3. and c.mounted and absf(c.velocity)<.45,
			"Stop in the bay and stay in the cab"): return false
	if not await walk(c,j.trip,not pickup or returning): return false
	press(KEY_E)
	await process_frame
	if not check(j.stage==("ride_home" if returning else "ride_exchange") and game.city==c,
			"Meet the resident in the same city"): return false
	check(j.record.kitchen==("pots" if pickup else "cooks"),"Keep the original dispatch")
	for i in 130: await physics_frame
	return check(c.camera.current and not root.disable_3d,"Show the encounter")

func visit(game,pickup):
	var j=game.journal
	j.record={"format":1,"run":"4".repeat(32),"signed":[5,3,0],"promised":[2,3,3],
		"north":"Closed","meals":true,"verified":false,"held":{"R":0,"D":0},
		"choice":"verify" if pickup else "visit","outcome":"","callback":"","recent":[],
		"visited":true,"appointment":"done","kitchen":"pots" if pickup else "cooks","ride":"drive"}
	game.action("tickets")
	await process_frame
	await process_frame
	if not check(j.stage=="ride_drive" and game.city and j.trip.ride,"Resume the next drive"): return
	j.trip.performance.file_path=file+".json"
	var c=game.city
	if not await drive(game,pickup): return
	if pickup:
		press(KEY_ENTER)
		await process_frame
		if not check(j.stage=="ride_return" and game.city==c and j.record.ride=="return",
				"Start the trip back with the cook"): return
		if not await drive(game,true,true): return
		check(not c.truck.visible and j.trip.ride.yard.visible,"Reveal the cook at the kitchen")
	else:
		press(KEY_ENTER)
		await process_frame
		check(j.stage=="ride_home" and j.trip.ride.cargo.kind=="empty","Hand over the batch and leave an empty rack")
	check(j.record.ride=="done","Finish the morning job")
	press(KEY_ESCAPE)
	await process_frame
	check(game.page=="title" and not game.city,"Release the city on leaving the encounter")

func run():
	var game=load("res://mission.tscn").instantiate()
	game.journal_path=file
	root.add_child(game)
	current_scene=game
	await process_frame
	for pickup in [false,true]:
		await visit(game,pickup)
		if failures: break
	game.queue_free()
	for i in 8: await process_frame
	for suffix in ["",".campaign",".campaign.tmp",".json"]:
		if FileAccess.file_exists(file+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(file+suffix))
	print("Ride driving checks ",checks," failures ",failures)
	quit(1 if failures>0 else 0)
