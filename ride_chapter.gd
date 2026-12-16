extends "res://partner_drive.gd"

const BREAD=Rect2(941,666,444,62)

# Day 4. The van made yesterday's trip. Today the player drives the truck
# to do the job that was left over, without charging the first shift again.
const Roads=preload("res://ride_roads.gd")
const Kitchen=preload("res://kitchen_roads.gd")
const Actors=preload("res://ride_actors.gd")
const AUDIO="res://data/ride_audio.json"
var pickup=false
var returning=false
var yard
var room
var actors
var effect_at=-1.

func start(game,step):
	var j=game.journal
	var c=game.city
	pickup=j.record.kitchen=="pots"
	reduced=not game.options["Camera shake"]
	if c.daylight!=0 or c.world.daylight_index!=0:
		c.daylight=0
		c.world.set_daylight(0)
	if step!="done" or not pickup:
		stop=preload("res://ride_stop.gd").new()
		c.world.add_child(stop)
		stop.transform=Roads.pose(pickup)
		stop.build(c,pickup)
		if step!="return":
			actors=Actors.new()
			c.world.add_child(actors)
			actors.transform=stop.transform
			actors.build(c,pickup)
	if step!="done" and not yard: _kitchen(game,false)
	if step in ["exchange","done"]:
		_set_route(game,step=="done" and pickup)
		_park(c)
		if step=="exchange":
			_load(c,"pickup" if pickup else "batch")
			_exchange(game)
		else: _home(game)
	else: _drive(game,step=="return")

func _kitchen(game,arrived):
	var c=game.city
	var note=game.journal.record
	if yard:
		yard.hide()
		yard.queue_free()
	yard=preload("res://kitchen_yard.gd").new()
	c.world.add_child(yard)
	yard.transform=Kitchen.pose()
	yard.build(c,"returned" if arrived else note.kitchen,Kitchen.van_pose(),note.get("meals",false))
	if not room:
		room=preload("res://kitchen_room.gd").new()
		c.world.add_child(room)
		room.transform=yard.transform
		room.build(c,note.signed[1],note.get("meals",false),(note.run+note.choice).hash()%3)
		room.resolve()
		room.tick(2.)

func _load(c,kind):
	if cargo:
		cargo.cleanup()
		cargo.hide()
		cargo.queue_free()
		cargo=null
	if kind=="": return
	cargo=preload("res://ride_load.gd").new()
	c.truck.add_child(cargo)
	cargo.build(c,kind)

func _set_route(game,back):
	returning=back
	var t=game.journal.trip
	var road=Roads.route(pickup)
	if back: road.reverse()
	t.cue.set_leg(road)
	var pose=Kitchen.pose() if back else Roads.pose(pickup)
	t.target=game.city.point(pose*Vector3(0.,0.,1.24))

func _drive(game,back):
	var j=game.journal
	var c=game.city
	var t=j.trip
	if back:
		reply.stop(actors.speaker if actors else null)
		if actors:
			actors.hide()
			actors.queue_free()
			actors=null
	j.stage="ride_return" if back else "ride_drive"
	_set_route(game,back)
	t._spawn(c)
	c.look=-.29
	_load(c,"return" if back else ("pickup" if pickup else "batch"))
	_view(c,0.)
	# Take the wheel immediately with W, or let the camera show the load.
	elapsed=0.
	showing_load=true
	c.mode="note"
	cargo.shot(c,2. if reduced else 0.)
	t.performance.begin(c,Report.RETURN if back else (Report.PICKUP if pickup else Report.BATCH))

func near_stop(c):
	var t=c.shift_game.journal.trip
	if absf(c.velocity)>=.45 or c.point(c.truck.position).distance_to(t.cue.path[-1])>=6.: return false
	if c.mounted: return true
	var local=(yard if returning else stop).to_local(c.player.position)
	return absf(local.x)<2.64 and local.z>.29 and local.z<3.96

func destination():
	if returning: return "Olive Kitchen"
	return "Bus stop" if pickup else "Breakfast table"

func stamp():
	if returning: return "DAY 04    /    COOK ABOARD"
	return "DAY 04    /    ONE EMPTY SEAT" if pickup else "DAY 04    /    FIRST BATCH"

func interact_label():
	if returning: return "E    Drop the cook at the kitchen"
	return "E    Offer the cook a lift" if pickup else "E    Hand over the hot pots"

func _save(j,step):
	if j.record.ride=="done": return true
	return _checkpoint(j,"ride",step)

func _exchange(game):
	_pause(game)
	var j=game.journal
	var c=game.city
	j.stage="ride_exchange"
	actors.resolve()
	if reduced:
		elapsed=2.8
		actors.tick(elapsed)
	actors.shot(c,elapsed)
	reply.start(game,actors,"pickup" if pickup else "batch",AUDIO,"ride")
	reply.delay=.14
	effect_at=1.48 if not pickup and not reduced and game.options["Sudden sounds"] else -1.

func _home(game):
	var c=game.city
	var j=game.journal
	c.latch.stop()
	if actors: reply.stop(actors.speaker)
	_pause(game)
	j.trip.performance.finish()
	j.stage="ride_home"
	# Cut from the open passenger window to the same cook and green bag
	# beside the stove. At breakfast the rack is now empty.
	_load(c,"" if pickup else "empty")
	if pickup:
		_kitchen(game,true)
		c.truck.hide()
	else:
		actors.resolve()
		actors.tick(2.8)
	_view(c,0.)
	_end_shot(c)

func _end_shot(c):
	var u=1. if reduced else smoothstep(0.,3.2,elapsed)
	if pickup:
		c.camera.position=yard.to_global(Vector3(1.48-.90*u,1.48+.11*u,3.64+1.14*u))
		c.camera.look_at(yard.to_global(Vector3(2.04-.36*u,1.015,.84)))
		c.camera.fov=46.
	else:
		c.camera.position=stop.to_global(Vector3(-3.85-.72*u,2.52+.38*u,8.48+.38*u))
		c.camera.look_at(stop.to_global(Vector3(.22,1.22,3.59)))
		c.camera.fov=46.

func cleanup(c):
	if actors: reply.stop(actors.speaker)
	for node in [actors,stop,room,yard]:
		if is_instance_valid(node):
			node.hide()
			node.queue_free()
	_load(c,"")
	c.truck.show()
	c.latch.stop()

func _advance(game):
	var j=game.journal
	if j.stage=="ride_exchange":
		if not _save(j,"return" if pickup else "done"): return
		if pickup: _drive(game,true)
		else: _home(game)
	elif j.stage=="ride_home":
		if j.practice: _finish_job(game)
		else: j.action(game,"ticket_bread")

func input(game,e):
	var j=game.journal
	var c=game.city
	var t=j.trip
	var driving=j.stage in ["ride_drive","ride_return"]
	if e is InputEventMouseMotion:
		if driving and not showing_load: t.look(game,e.relative)
		return true
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		if j.practice and j.stage=="ride_home" and BREAD.has_point(e.position):
			j.action(game,"ticket_bread")
		elif CONTINUE.has_point(e.position):
			if not driving: _advance(game)
			elif showing_load: _take_wheel(c)
		return true
	if not e is InputEventKey or not e.pressed or e.echo: return true
	var k=e.physical_keycode
	if k==KEY_ESCAPE: j.action(game,"ticket_back")
	elif k==KEY_J and j.stage=="ride_home": j.action(game,"ticket_bread")
	elif k==KEY_I: t.performance.toggle(c)
	elif k==KEY_F3: c.graphics.cycle(c)
	elif driving:
		if showing_load: _take_wheel(c)
		if k==KEY_TAB: _park(c)
		elif t.key(game,k):
			if _save(j,"done" if returning else "exchange"):
				_park(c)
				if returning: _home(game)
				else: _exchange(game)
		elif k in [KEY_E,KEY_ENTER,KEY_KP_ENTER]:
			t.warn("Stop the truck in the marked bay.")
	elif k==KEY_R and j.stage=="ride_exchange": reply.replay()
	elif k in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: _advance(game)
	return true

func _view(c,dt):
	var viewer=c.truck.position if c.mounted else c.player.position
	if stop: stop.update_view(viewer)
	if actors:
		actors.update_view(viewer)
		actors.tick(dt)
	if yard:
		yard.update_view(viewer)
		room.visible=yard.position.distance_squared_to(viewer)<54.*54.
		if room.visible: room.tick(dt)
		if yard.visible: yard.tick(dt)

func tick(game,dt):
	var j=game.journal
	var c=game.city
	var t=j.trip
	elapsed+=dt
	_view(c,dt)
	if j.stage in ["ride_drive","ride_return"]:
		t.tick(game,dt)
		if showing_load:
			if elapsed>=2.55 or Input.is_physical_key_pressed(KEY_W): _take_wheel(c)
			else: cargo.shot(c,2. if reduced else elapsed)
		return
	t.alert_for=maxf(0.,t.alert_for-dt)
	if j.stage=="ride_exchange":
		reply.tick(actors.speaker,dt)
		actors.shot(c,elapsed)
		if effect_at>0. and elapsed>=effect_at:
			effect_at=-1.
			c.latch.stream=preload("res://voices/kitchen/knock.ogg")
			c.latch.play()
	else: _end_shot(c)

func draw(ui):
	var j=ui.game.journal
	var t=j.trip
	var driving=j.stage in ["ride_drive","ride_return"]
	if driving and not showing_load:
		t.draw(ui)
		return
	var title="DAY 04    /    WHO RIDES TOMORROW?"
	var caption=""
	var action=""
	if driving:
		caption="The cook is waiting at the bus stop." if pickup else "Two cooks. The first batch is ready early."
		if returning: caption="One cook aboard. Back to the kitchen."
		action="W    Drive     ·     Tab    Skip drive"
	elif j.stage=="ride_exchange":
		title+="      ·      "+destination()
		caption=reply.line.get("en","")
		action="Enter    Drive him back" if pickup else "Enter    Finish delivery"
	else:
		caption="His bag is by the stove. The second pot is on." if pickup else "Breakfast is served. The truck is empty."
		action="Enter    Exit practice" if j.practice else "Enter    The Bread Run"
	ui.rect(0,0,1440,60,ui.PLATE)
	ui.txt(title,46,39,22,ui.pop,ui.bold)
	var hint="I    Stats      Esc    Exit" if t.performance.active else "Esc    Exit"
	ui.draw_string(ui.bold,Vector2(1030,39),"PRACTICE  /  NO SAVE" if j.practice else hint,HORIZONTAL_ALIGNMENT_RIGHT,355,20,ui.paper)
	if j.stage=="ride_home" and j.practice:
		ui.draw_rect(BREAD,ui.pop)
		ui.draw_string(ui.bold,Vector2(953,705),"J    The Bread Run    /    Feb 2025",HORIZONTAL_ALIGNMENT_CENTER,420,23,ui.ink)
	ui.rect(0,750,1440,150,ui.PLATE)
	if j.stage=="ride_exchange":
		ui.draw_string(ui.game.speech.arabic_font,Vector2(52,808),reply.line.get("ar",""),HORIZONTAL_ALIGNMENT_LEFT,836,28,ui.paper)
		ui.txt("R    Replay",755,809,20,ui.pop,ui.bold)
	elif not driving:
		ui.txt("DAY 04    /    JOB COMPLETE" if j.practice else "DIMA    /    “Remember the bakery run? That was February.”",52,807,20,ui.pop,ui.bold)
	else: ui.txt(destination().to_upper(),52,807,20,ui.pop,ui.bold)
	ui.txt(t.alert if t.alert_for>0. else caption,52,858,26,ui.paper,ui.bold)
	ui.draw_rect(CONTINUE,ui.pop if not driving else Color("194444"))
	ui.draw_string(ui.bold,Vector2(953,834),action,HORIZONTAL_ALIGNMENT_CENTER,420,24,ui.ink if not driving else ui.paper)
