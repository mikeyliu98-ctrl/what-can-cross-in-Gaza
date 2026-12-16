extends RefCounted

# One More Bowl. Keep the truck, street and entrance in the same world.
# Only the inside of this one storefront is furnished as the driver nears it.
const Roads=preload("res://kitchen_roads.gd")
const Reply=preload("res://ticket_reply.gd")
const AUDIO="res://data/kitchen_audio.json"
const KNOCK="res://voices/kitchen/knock.ogg"
const RESULTS=["pots","cooks"]
const SAVE_FAILURE="Couldn’t save. Check disk space and try again."
var room
var yard
var lid=0
var reply=Reply.new()
var speaker
var rattle
var elapsed=0.
var ring_in=0.
var last_ring=5.
var focus=0
var day=0
var final_choice=""
var stock=0
var meals=false
var reduced=false
var failed_door=false
var walking=false

func start(game,step):
	var j=game.journal
	var t=j.trip
	var c=game.city
	var record=j.record
	var from_red=record.choice=="verify"
	stock=record.signed[1]
	meals=record.get("meals",false)
	reduced=not game.options["Camera shake"]
	# Stable across a restart, with different pots in different campaigns.
	lid=(record.run+record.choice).hash()%3
	if record.get("kitchen","") in RESULTS: final_choice=record.kitchen
	day=0 if from_red else 1
	_light(c,0 if step in RESULTS else day)
	t.target=c.point(Roads.pose()*Vector3(0.,0.,.68))
	t.cue.set_leg(Roads.route(from_red))
	if step=="drive":
		j.stage="kitchen_drive"
		t.previous_gate=t._gate(c,from_red,record.outcome=="runner",true)
		t.previous_gate.resolve()
		t.previous_gate.advance(2.)
		t._spawn(c)
		t.previous_gate.update_view(c.truck.position)
		_build_yard(c,"")
		t.performance.begin(c,t.performance.KITCHEN_RED if from_red else t.performance.KITCHEN_GREEN)
		return
	_park(c)
	if step in RESULTS:
		_courtyard(game)
		return
	_build_yard(c,"")
	_enter(game)
	if step=="choose": _choice(game)

func _light(c,index):
	if c.daylight!=index or c.world.daylight_index!=index:
		c.daylight=index
		c.world.set_daylight(index)

func _build_yard(c,outcome):
	if yard:
		yard.hide()
		yard.queue_free()
	yard=load("res://kitchen_yard.gd").new()
	c.world.add_child(yard)
	yard.transform=Roads.pose()
	yard.build(c,outcome,Roads.van_pose(),meals)
	yard.update_view(c.truck.position if c.mounted else c.player.position)

func _furnish(c):
	if room: return
	room=load("res://kitchen_room.gd").new()
	c.world.add_child(room)
	room.transform=Roads.pose()
	room.build(c,stock,meals,lid)
	var tea=c.shift_game.journal.record.get("tea","")
	if tea: preload("res://tea_service.gd").tray(room,Vector3(2.94,.837,-2.14),tea=="kitchen",tea=="kitchen")
	rattle=AudioStreamPlayer3D.new()
	room.add_child(rattle)
	rattle.position=room.LIDS[lid]
	rattle.unit_size=2.
	rattle.max_distance=14.
	rattle.volume_db=-3.
	if ResourceLoader.exists(KNOCK): rattle.stream=load(KNOCK)

func _park(c):
	var t=c.shift_game.journal.trip
	var end=t.cue.path[-1]
	var back=t.cue.path[-2]-end
	c.truck.position=c.pos(end)
	c.drive_yaw=atan2(back.x,back.y)
	c.truck.rotation.y=c.drive_yaw
	c.truck.show()
	c.velocity=0.
	c.mounted=false
	c.player.collision_layer=4
	c.player.show()
	c.player.velocity=Vector3.ZERO
	c.player.position=Roads.pose()*Vector3(0.,.04,2.38)
	c.heading=Roads.pose().basis.get_euler().y
	c.player.rotation.y=c.heading
	c.look=-.044
	c.stream(end,true)
	if t.previous_gate: t.previous_gate.update_view(c.player.position)
	t.alert_for=0.

func near_door(c):
	if c.mounted: return false
	var p=yard.to_local(c.player.position)
	return p.z>-1.9 and p.z<3.12 and absf(p.x)<1.86

func near_counter(c):
	var p=room.to_local(c.player.position)
	return p.z < -1.78 and absf(p.x)<1.76

func _save(game,value):
	var j=game.journal
	# A replay can only show the original trip. A practice drive has
	# a separate, temporary notebook, even when a real save exists.
	if final_choice or j.record.kitchen==value: return true
	var next=j.record.duplicate(true)
	next.kitchen=value
	if j.practice:
		j.record=next
		return true
	if j._write(next): return true
	j.trip.warn(SAVE_FAILURE)
	return false

func _say(game,where,who,stem):
	_quiet()
	speaker=who
	reply.start(game,where,stem,AUDIO,"kitchen")
	reply.delay=.15

func _quiet():
	reply.stop(speaker)
	reply.line={}
	speaker=null

func _ring(game):
	last_ring=0.
	ring_in=3.35
	if not reduced: room.knock()
	if game.options["Sudden sounds"] and rattle.stream:
		rattle.play()

func _enter(game):
	if game.journal.record.kitchen=="drive" and not _save(game,"inside"):
		failed_door=true
		return
	var c=game.city
	var j=game.journal
	_furnish(c)
	j.trip.pause(c)
	c.mode="note"
	c.mounted=false
	c.player.collision_layer=4
	c.player.position=room.to_global(room.ENTRY)
	c.player.velocity=Vector3.ZERO
	c.player.hide()
	c.heading=room.rotation.y
	c.look=-.116
	c.truck.show()
	c.foot.stop()
	j.stage="kitchen_room"
	j.trip.alert_for=0.
	j.trip.performance.begin(c,j.trip.performance.COOKING)
	elapsed=0.
	ring_in=.36
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	_walk(c,0.)

func _walk(c,dt):
	# A first-person walk avoids pushing the chase camera through the wall.
	c.heading+=c.axis(KEY_LEFT,KEY_RIGHT)*dt*1.94
	c.look=clampf(c.look+c.axis(KEY_UP,KEY_DOWN)*dt,-1.15,.85)
	if dt>0.:
		var step=Vector3(c.axis(KEY_D,KEY_A),0.,c.axis(KEY_S,KEY_W)).normalized().rotated(Vector3.UP,c.heading)
		c.player.velocity=step*1.95
		c.player.move_and_slide()
		var p=room.to_local(c.player.position)
		p.z=clampf(p.z,-2.61,6.45 if walking else -.54)
		var bound=3.58 if walking and p.z>.42 else 2.85
		p.x=clampf(p.x,-bound,bound)
		p.y=.04
		c.player.position=room.to_global(p)
		if step.length_squared()>.1: c.step_sound(1.95)
	c.camera.position=c.player.position+Vector3.UP*1.54
	c.camera.basis=Basis(Vector3.UP,c.heading)*Basis(Vector3.RIGHT,c.look)
	c.camera.fov=73.

func _camera(c,node,eye,target,fov):
	c.camera.position=node.to_global(eye)
	c.camera.look_at(node.to_global(target))
	c.camera.fov=fov

func _inspect(game):
	var j=game.journal
	var c=game.city
	j.stage="lids"
	j.trip.alert_for=0.
	c.player.velocity=Vector3.ZERO
	c.foot.stop()
	elapsed=0.
	last_ring=5.
	ring_in=.44
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	_camera(c,room,Vector3(0.,1.62,-1.47),Vector3(0.,1.1,-3.67),48.)
	_say(game,room,room.cook,"lid")

func _answer(game,index):
	var t=game.journal.trip
	if lid!=index:
		t.warn("That lid sits flat. Watch for two taps.")
		_ring(game)
		return
	if final_choice:
		_dispatch(game,final_choice)
	elif _save(game,"choose"):
		_choice(game)

func _choice(game):
	var j=game.journal
	j.stage="van_choice"
	j.trip.alert_for=0.
	elapsed=0.
	room.resolve()
	if reduced: room.tick(2.)
	rattle.stop()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	_say(game,room,room.cook,"van")
	_choice_camera(game.city)

func _choice_camera(c):
	var t=1. if reduced else smoothstep(0.,1.45,elapsed)
	_camera(c,room,Vector3(-.14+.43*t,1.56,-1.45-.25*t),Vector3(.58+.33*t,1.4,-4.1),48.)

func _dispatch(game,choice):
	if not _save(game,choice): return
	var j=game.journal
	var c=game.city
	final_choice=choice
	j.stage="dispatch"
	j.trip.alert_for=0.
	elapsed=0.
	_quiet()
	if rattle: rattle.stop()
	c.truck.hide()
	yard.dispatch(choice)
	if reduced: yard.tick(2.)
	_van_camera(c)

func _van_camera(c):
	var t=1. if reduced else smoothstep(0.,2.8,elapsed)
	c.camera.position=yard.van.to_global(Vector3(1.15-.70*t,1.66,6.11-.35*t))
	c.camera.look_at(yard.delivery_face())
	c.camera.fov=39.

func _courtyard(game):
	var j=game.journal
	var c=game.city
	j.stage="courtyard"
	elapsed=0.
	j.trip.pause(c)
	c.mode="note"
	c.player.hide()
	c.truck.hide()
	_light(c,0)
	_furnish(c)
	# Recreate the same counter after a cold start or a direct cut.
	room.resolve()
	room.tick(2.)
	_build_yard(c,final_choice)
	_say(game,yard,yard.speaker,final_choice)
	j.trip.performance.begin(c,j.trip.performance.YARD)
	_yard_camera(c)

func _tour(c):
	walking=not walking
	c.player.velocity=Vector3.ZERO
	if walking:
		c.player.position=yard.to_global(Vector3(.58,.04,5.75))
		c.mounted=false
		c.player.collision_layer=4
		c.heading=yard.rotation.y
		c.look=-.083
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		_walk(c,0.)
	else:
		c.foot.stop()
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		_yard_camera(c)

func _yard_camera(c):
	var t=1. if reduced else smoothstep(.1,3.8,elapsed)
	_camera(c,yard,Vector3(.58+.72*t,1.64+.05*t,6.31-.36*t),Vector3(0.,1.25,.82),52.)

func cleanup(c):
	_quiet()
	if rattle: rattle.stop()
	for obj in [room,yard]:
		if is_instance_valid(obj):
			obj.hide()
			obj.queue_free()
	c.foot.stop()
	c.truck.show()

func _finish(game):
	var j=game.journal
	if j.practice:
		j.action(game,"ticket_back")
		return
	var t=j.trip
	cleanup(game.city)
	t.performance.finish()
	t.pause(game.city)
	t.kitchen=null
	j.stage="receipt"
	game.ui.focus=0
	game.ui.queue_redraw()

func tick(game,dt):
	var c=game.city
	var j=game.journal
	var t=j.trip
	elapsed+=dt
	last_ring+=dt
	if j.stage=="kitchen_drive":
		t.tick(game,dt)
		var viewer=c.truck if c.mounted else c.player
		yard.update_view(viewer.position)
		var d=viewer.position.distance_squared_to(yard.position)
		if d<48.*48.: _furnish(c)
		if room: room.visible=d<54.*54.
		if not c.mounted and not failed_door:
			var p=yard.to_local(c.player.position)
			if absf(p.x)<.99 and p.z<-.12 and p.z>-.92:
				_enter(game)
	else:
		t.alert_for=maxf(0.,t.alert_for-dt)
		reply.tick(speaker,dt)
		if j.stage=="kitchen_room": _walk(c,dt)
		elif j.stage=="van_choice": _choice_camera(c)
		elif j.stage=="dispatch": _van_camera(c)
		elif j.stage=="courtyard":
			if walking:
				_walk(c,dt)
				yard.update_view(c.player.position)
			else: _yard_camera(c)
	if yard.visible: yard.tick(dt)
	if room and room.visible:
		room.tick(dt)
		var approaching=j.stage=="kitchen_drive" and not c.mounted and c.player.position.distance_squared_to(room.position)<72.
		if approaching or j.stage in ["kitchen_room","lids"]:
			ring_in-=dt
			if ring_in<=0.: _ring(game)

func _lid_point(c,index):
	return c.camera.unproject_position(room.to_global(room.LIDS[index]))

func _button(i):
	return Rect2(70+i*664,744,636,119)

func _click(game,p):
	var j=game.journal
	match j.stage:
		"lids":
			for i in 3:
				var pos=_lid_point(game.city,i)
				if Rect2(pos-Vector2(103,79),Vector2(206,197)).has_point(p):
					_answer(game,i)
					return
		"van_choice":
			for i in 2:
				if _button(i).has_point(p):
					_dispatch(game,RESULTS[i])
					return
		"dispatch": _courtyard(game)
		"courtyard":
			if DRIVE_BUTTON.has_point(p): j.action(game,"ticket_ride")
			elif p.y>=816 and j.practice: _finish(game)

func input(game,e):
	var j=game.journal
	var t=j.trip
	var c=game.city
	if e is InputEventMouseMotion:
		if walking or j.stage in ["kitchen_drive","kitchen_room"]: t.look(game,e.relative)
		elif j.stage=="van_choice":
			for i in 2:
				if _button(i).has_point(e.position): focus=i
		return true
	if not walking and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		_click(game,e.position)
		return true
	if not e is InputEventKey or not e.pressed or e.echo: return true
	var k=e.physical_keycode
	var confirm=k in [KEY_E,KEY_ENTER,KEY_KP_ENTER]
	var number=[KEY_1,KEY_2,KEY_3].find(k)
	if number<0: number=[KEY_KP_1,KEY_KP_2,KEY_KP_3].find(k)
	if k==KEY_ESCAPE: j.action(game,"ticket_back")
	elif k==KEY_I: t.performance.toggle(c)
	elif k==KEY_F3: c.graphics.cycle(c)
	elif j.stage=="kitchen_drive":
		if k==KEY_TAB:
			_park(c)
			yard.update_view(c.player.position)
			_furnish(c)
		elif t.key(game,k): _enter(game)
	elif j.stage=="kitchen_room":
		if k==KEY_TAB:
			c.player.position=room.to_global(room.COUNTER)
			c.heading=room.rotation.y
			c.look=-.24
			_walk(c,0.)
		elif k==KEY_R: _ring(game)
		elif confirm and near_counter(c): _inspect(game)
	elif j.stage=="courtyard" and k==KEY_J:
		j.action(game,"ticket_ride")
	elif k==KEY_R:
		reply.replay()
		if j.stage=="lids": _ring(game)
	elif j.stage=="lids":
		if number!=-1: _answer(game,number)
		elif k==KEY_H: _answer(game,lid)
	elif j.stage=="van_choice":
		if k in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]: focus=1-focus
		elif number in [0,1]: _dispatch(game,RESULTS[number])
		elif confirm: _dispatch(game,RESULTS[focus])
	elif j.stage=="courtyard" and (k==KEY_V or (not walking and k in [KEY_W,KEY_A,KEY_S,KEY_D])):
		_tour(c)
	elif confirm or k==KEY_SPACE:
		if j.stage=="dispatch": _courtyard(game)
		elif j.stage=="courtyard":
			if j.practice: _finish(game)
			else: j.action(game,"ticket_ride")
	return true

const DRIVE_BUTTON=Rect2(889,749,502,66)

func draw(ui):
	var j=ui.game.journal
	var c=ui.game.city
	var t=j.trip
	if j.stage=="kitchen_drive":
		t.draw(ui)
		return
	var title="DAY 03    /    ONE MORE BOWL"
	var action=""
	var keys="I    Stats      Esc    Exit"
	var clue=last_ring<.70 and ui.game.options["Sound captions"]
	match j.stage:
		"kitchen_room":
			var stock_label="1 crate" if stock==1 else "%d crates"%stock
			title+="     ·     "+(stock_label+" signed in" if stock else "Using the kitchen’s own stock")
			action="E    Inspect the lids" if near_counter(c) else "WASD    Walk up to the pots"
			if clue: action+="     [Two metal taps]"
			keys="R    Listen       Tab    To counter       "+keys
		"lids":
			title+="     ·     Find the rattling lid"
			_draw_lids(ui,c)
			action="1   /   2   /   3     Choose a lid          H    Assist"
			if clue: action+="     [Two metal taps]"
			keys="R    Replay       "+keys
		"van_choice":
			title+="     ·     The cooks need a lift. One trip left."
		"dispatch":
			title+="     ·     "+("Meals on the way" if final_choice=="pots" else "Picking up the cooks")
			action="Tomorrow’s crew will be short." if final_choice=="pots" else "The hot meals will have to wait."
			keys="Enter    Next morning"
		"courtyard":
			title="DAY 04    /    KITCHEN COURTYARD"
			title+="     ·     "+("Bowls returned" if final_choice=="pots" else "Two more cooks")
			action="The second stove is cold." if final_choice=="pots" else "Yesterday’s pots missed their ride."
			keys=("V    Wide view" if walking else "WASD    Walk")+"        R    Replay       Enter    "+("Exit" if j.practice else "Drive")
	ui.rect(0,0,1440,60,ui.PLATE)
	ui.txt(title,46,39,22,ui.pop,ui.bold)
	if j.practice: ui.txt("PRACTICE  /  NO SAVE",1197,39,18,ui.paper,ui.bold)
	if j.stage=="van_choice":
		_draw_choice(ui)
		return
	var spoken=j.stage=="courtyard" or (not reply.line.is_empty() and (not walking or reply.voice and reply.voice.playing))
	var y=741 if spoken else 816
	ui.rect(0,y,1440,900-y,ui.PLATE)
	if spoken: _caption(ui,y)
	if j.stage=="courtyard":
		var job="Pick up the cook" if final_choice=="pots" else "Deliver the first batch"
		if j.record.get("ride","")=="done": job="Replay the drive"
		ui.draw_rect(DRIVE_BUTTON,ui.pop)
		ui.txt("J" if j.practice else "Enter",903 if not j.practice else 918,790,20,ui.ink,ui.bold)
		ui.rect(969,761,2,42,Color("946432"))
		ui.txt(job,991,790,25,ui.ink,ui.bold)
		ui.draw_polyline(PackedVector2Array([Vector2(1347,772),Vector2(1358,782),Vector2(1347,792)]),ui.ink,3.,true)
	ui.txt(t.alert if t.alert_for>0. else action,48,867,24,ui.paper,ui.bold)
	ui.draw_string(ui.bold,Vector2(789,866),keys,HORIZONTAL_ALIGNMENT_RIGHT,603,21,ui.pop)

func _caption(ui,y):
	ui.draw_string(ui.game.speech.arabic_font,Vector2(48,y+47),reply.line.get("ar",""),HORIZONTAL_ALIGNMENT_LEFT,1340,26,ui.paper)
	ui.txt(reply.line.get("en",""),48,y+85,23,ui.paper,ui.bold)

func _draw_lids(ui,c):
	for i in 3:
		var pos=_lid_point(c,i)
		var pulse=(last_ring<.14 or (last_ring>.26 and last_ring<.44)) and i==lid
		var point=pos+Vector2(0,93)
		ui.draw_line(pos+Vector2(0,28),point,ui.PLATE,5.,true)
		ui.draw_line(pos+Vector2(0,28),point,ui.pop,2.,true)
		ui.draw_circle(point,25.,ui.pop if pulse else ui.PLATE,true,-1,true)
		ui.draw_arc(point,25.,0.,TAU,32,ui.pop,2.,true)
		ui.draw_string(ui.bold,point+Vector2(-20,8),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,40,23,ui.ink if pulse else ui.paper)
		if i==lid and last_ring<1.46:
			for side in [-1,1]:
				for r in [13.,21.]:
					var angle=0. if side==1 else PI
					ui.draw_arc(pos+Vector2(side*22,-36),r,angle-.68,angle+.68,11,ui.pop,3.,true)

func _draw_choice(ui):
	var t=ui.game.journal.trip
	ui.rect(0,627,1440,273,ui.PLATE)
	_caption(ui,626)
	var keys="←  /  →    Choose     Enter    Send      R    Replay"
	ui.draw_string(ui.bold,Vector2(746,709),keys,HORIZONTAL_ALIGNMENT_RIGHT,640,20,ui.pop)
	for i in 2:
		var box=_button(i)
		var selected=focus==i
		var ink=ui.ink if selected else ui.paper
		ui.draw_rect(box,ui.paper if selected else Color("194444"))
		ui.draw_rect(Rect2(box.position,Vector2(6,119)),ui.pop if selected else ui.teal)
		var x=box.position.x+29
		ui.txt("1    Send hot meals" if i==0 else "2    Collect two cooks",x,793,32,ink,ui.bold)
		ui.txt("Tomorrow’s second stove stays cold." if i==0 else "Today’s pots miss their ride.",x,834,23,ink)
	if t.alert_for>0.: ui.txt(t.alert,70,890,20,ui.pop,ui.bold)
