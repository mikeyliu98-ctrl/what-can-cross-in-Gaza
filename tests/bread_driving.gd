extends SceneTree

# Drive both orders with the real truck, road collisions and input. The
# journal test separately covers Tab assistance and each saved handoff.
const Roads=preload("res://ride_roads.gd")
var file="user://bread-drive-%d.cfg"%OS.get_process_id()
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

func key(code,down):
	if held.get(code,false)==down: return
	var event=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	held[code]=down

func press(code):
	key(code,true)
	key(code,false)

func approach(c,t):
	press(KEY_F)
	if not check(not c.mounted,"Step down at the second stop"): return false
	key(KEY_W,true)
	for i in 168:
		await physics_frame
		if t.can_interact(c) and c.point(c.player.position).distance_to(t.target)<1.9: break
	key(KEY_W,false)
	return check(t.can_interact(c) and c.point(c.player.position).distance_to(t.target)<2.,
		"Walk to the receiving team")

func brake():
	for code in [KEY_W,KEY_A,KEY_D]: key(code,false)
	key(KEY_SPACE,true)
	for i in 60: await physics_frame
	key(KEY_SPACE,false)

func call_grocer(game,state,road,resume):
	var j=game.journal
	var t=j.trip
	var c=game.city
	if not check(c.velocity>.5,"Approach the striped awning under power"): return false
	press(KEY_C)
	if not check(j.stage=="bread_drive" and not t.ride.called,"No call from a moving cab"): return false
	await brake()
	if not check(absf(c.velocity)<.45 and c.point(c.truck.position).distance_to(t.PARK)<7.,
			"Brake at the grocer without assistance"): return false
	press(KEY_C)
	await process_frame
	if not check(j.stage=="bread_call" and j.record.bread==state and j.record.get("called",false)
			and t.grocer.is_visible_in_tree(),"Speak to the grocer without unloading"): return false
	for i in 60: await physics_frame
	press(resume)
	await process_frame
	return check(game.city==c and j.trip==t and j.stage=="bread_drive" and c.mounted
		and c.point(c.truck.position).distance_to(t.PARK)<.1 and t.cue.path==road.slice(road.find(t.PARK)),
		"Continue driving from the shop to the original destination")

func drive(game,bus_first,second,call_ahead):
	var j=game.journal
	var t=j.trip
	var c=game.city
	var cue=t.cue
	var first="bus" if bus_first else "kitchen"
	var state=first+("_second" if second else "")
	var road=Roads.route(bus_first)
	if second:
		road.reverse()
		road.append_array(Roads.route(not bus_first).slice(1))
	if not check(j.stage=="bread_drive" and j.record.bread==state and cue.path==road,
			"Guide the full route for "+state): return false
	check(t.ride.bus_first==bus_first and t.ride.second==second,"Keep the chosen order")
	check(c.mounted and c.point(c.truck.position).distance_to(road[0])<.1,"Leave from the right bay")
	check(t.ride.cargo.is_visible_in_tree() and c.truck.is_ancestor_of(t.ride.cargo),
		"Carry bread on the truck on both legs")
	var target=road[-1]
	var length=cue.meters[-1]
	var depot=Roads.route(bus_first)[0]
	var peak=0.
	var seconds=0.
	var passed_depot=false
	var tried_rolling=false
	var radio=""
	key(KEY_W,true)
	await physics_frame
	press(KEY_E)
	if not check(j.stage=="bread_drive" and j.record.bread==state,"No handoff at departure"): return false
	for frame in 4200:
		var here=c.point(c.truck.position)
		cue.locate(here)
		peak=maxf(peak,cue.away)
		if t.ride.radio and radio=="" and t.alert_for>0.: radio=t.alert
		if call_ahead and not t.ride.called and here.distance_to(t.PARK)<6.:
			if not await call_grocer(game,state,road,KEY_W if bus_first else KEY_ENTER): return false
			continue
		if second and not passed_depot and here.distance_to(depot)<3.:
			passed_depot=true
			press(KEY_ENTER)
			if not check(j.stage=="bread_drive" and j.record.bread==state,"Pass the depot without credit"): return false
		if not tried_rolling and here.distance_to(target)<5. and c.velocity>.5:
			tried_rolling=true
			press(KEY_E)
			if not check(j.stage=="bread_drive" and j.record.bread==state,"Stop before unloading"): return false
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
	await brake()
	print("Bread ",state," via grocer" if call_ahead else ""," / ",roundi(length)," m in ",snappedf(seconds,.1),
		" s / peak drift ",snappedf(peak,.01)," m")
	check(t.ride.called==call_ahead and j.record.get("called",false)==call_ahead,"Call only when requested")
	check(tried_rolling and passed_depot==second and peak<2.,"Follow the street to "+state)
	if second:
		check(radio.begins_with("Shelter" if bus_first else "Kitchen"),
			"Receive the first partner's update while driving to the second stop")
	else: check(radio=="","No partner reports delivery before the first handoff")
	if not check(c.mounted and absf(c.velocity)<.45 and c.point(c.truck.position).distance_to(target)<3.
			and t.can_interact(c),"Stop inside the marked bay for "+state): return false
	if second and not await approach(c,t): return false
	press(KEY_ENTER if second else KEY_E)
	await process_frame
	if not check(game.city==c and j.trip==t and j.stage=="bread_exchange"
			and j.record.bread==first+("_done" if second else "_handoff"),"Receive only this stop's bread"): return false
	for i in 90: await physics_frame
	return check(c.camera.current and not root.disable_3d and t.ride.stop.basket.is_visible_in_tree(),
		"Keep this stop visible for its reply")

func visit(game,bus_first,call_ahead):
	game.journal.sample_kitchen(game,"bread")
	await process_frame
	var j=game.journal
	if not check(j.practice and j.stage=="bread_choose" and j.record.bread=="choose",
			"Start the isolated bread delivery fixture"): return
	var t=j.trip
	t.performance.file_path=file+".json"
	var c=game.city
	var truck=c.truck
	press(KEY_1 if bus_first else KEY_2)
	await process_frame
	for second in [false,true]:
		if not check(j.trip==t and game.city==c and c.truck==truck,"Reuse the same city and truck"): return
		# The first trip was already driven in full in the direct run.
		if call_ahead and not second:
			press(KEY_TAB)
			press(KEY_E)
			if not check(j.stage=="bread_exchange","Start the optional run from the first partner"): return
		elif not await drive(game,bus_first,second,call_ahead): return
		press(KEY_ENTER)
		await process_frame
	check(game.page=="title" and not game.city and not j.practice and j.record.is_empty(),
		"Finish practice without leaving a campaign")
	check(not FileAccess.file_exists(file+".campaign") and not FileAccess.file_exists(file+".campaign.tmp"),
		"Practice never creates a journal")

func run():
	var game=load("res://mission.tscn").instantiate()
	game.journal_path=file
	root.add_child(game)
	current_scene=game
	await process_frame
	for bus_first in [true,false]:
		await visit(game,bus_first,false)
		if not failures: await visit(game,bus_first,true)
		if failures: break
	for code in held.keys(): key(code,false)
	game.queue_free()
	for i in 8: await process_frame
	for suffix in ["",".campaign",".campaign.tmp",".json"]:
		if FileAccess.file_exists(file+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(file+suffix))
	print("Bread driving checks ",checks," failures ",failures)
	quit(1 if failures else 0)
