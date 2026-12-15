extends RefCounted

# Day two uses a single city instance from the market to the chosen gate.
# Streets, collision, controls and adaptive rendering belong to city.gd.
const Nav=preload("res://campaign_navigation.gd")
const START=Vector2(190.,482.)
const PARK=Vector2(325.,614.)
const SHOP=Vector2(329.33,610.30)
const SAVE=["mode","mounted","heading","drive_yaw","look","pin","velocity","autosave_in","show_hud","nearest","first_person","destination"]
var cue=Nav.Directions.new()
var target=SHOP
var gate
var red=false
var hood_view=false
var arrival=0.
var from_title=false
var prior={}
var prior_environment
var store
var grocer
var alert=""
var alert_for=0.

func start(g):
	from_title=g.city==null
	if from_title:
		# Temporarily disconnect the depot backdrop's lighting.
		g.world.hide()
		g.world.process_mode=Node.PROCESS_MODE_DISABLED
		for child in g.world.get_children():
			if child is WorldEnvironment:
				prior_environment=child.environment
				child.environment=null
		g.city=load(g.CITY_SCENE).instantiate()
		g.city.shift_game=g
		g.city.journal_path=g.journal_path
		g.add_child(g.city)
		g.city.world.set_wartime(true)
		g.city.world.set_daylight(0)
	else:
		var old=g.city
		for prop in SAVE: prior[prop]=old.get(prop)
		prior.truck=old.truck.transform
		prior.player=old.player.transform
		prior.shown=old.player.visible
		prior.layer=old.player.collision_layer
		prior.marker=old.marker.position
		prior.active=old.guide.active
		g.sites_root.hide()
		g.straps.hide()
		g.cart.hide()
		g.engine.stop()
	var c=g.city
	c.ui.hide()
	c.places.hide()
	c.set_process_input(false)
	c.world.set_process_unhandled_input(false)
	c.camera.current=true
	c.mode=""
	c.pin=SHOP
	c.guide.active=-1
	c.first_person=false
	c.show_hud=false
	c.autosave_in=INF
	c.destination=-1
	c.social_cell=Vector2i.MAX
	c.speech.cue("")
	g.speech.cue("")
	if not g.journal.record.choice:
		cue.set_leg(PackedVector2Array([START,PARK]))
		_spawn(c)
	_shop(c)

func _spawn(c):
	var a=cue.path[0]
	var road=a-cue.path[1]
	c.heading=atan2(road.x,road.y)
	c.look=-.20
	c.drive_yaw=c.heading
	c.velocity=0.
	c.mounted=true
	c.truck.position=c.pos(a)
	c.truck.rotation.y=c.heading
	c.truck.show()
	c.player.position=c.truck.position
	c.player.velocity=Vector3.ZERO
	c.player.collision_layer=0
	c.player.hide()
	c.alert_time=0.
	alert_for=0.
	c.stream(a,true)
	c.mode=""
	c.pin=target
	cue.locate(a)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func pause(c):
	c.mode="map"
	c.velocity=0.
	c.engine.stop()
	c.foot.stop()
	c.marker.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func depart(c,visit:bool,helped:bool):
	red=visit
	gate=preload("res://ticket_gate.gd").new()
	c.world.add_child(gate)
	if red:
		cue.set_leg(PackedVector2Array([PARK,Vector2(278,567),Vector2(225.1,515.4)]))
		gate.position=c.pos(Vector2(221.27,520.091))
		gate.rotation.y=2.45859
	else:
		cue.set_leg(PackedVector2Array([PARK,Vector2(390,676),Vector2(451,741),
			Vector2(454,742.3),Vector2(456.5,741),Vector2(465.7,723),
			Vector2(478,709),Vector2(487,704),Vector2(501.21,690.50)]))
		gate.position=c.pos(Vector2(505.585,694.881))
		gate.rotation.y=-2.35683
	gate.build(c,red,helped)
	target=c.point(gate.to_global(Vector3(0.,0.,.52)))
	_spawn(c)
	gate.update_view(c.truck.position)

func skip_drive(c):
	# A ride gets the player to the pavement. The interaction still belongs
	# to the player. Keep the parked truck clear of the doorway and camera.
	var last=cue.path.size()-1
	var back=cue.path[last-1]-cue.path[last]
	c.drive_yaw=atan2(back.x,back.y)
	c.truck.rotation.y=c.drive_yaw
	c.truck.position=c.pos(cue.path[last])
	c.velocity=0.
	c.mounted=false
	c.player.position=gate.to_global(Vector3(0.,.04,2.38))
	c.player.velocity=Vector3.ZERO
	c.player.collision_layer=4
	c.player.show()
	c.heading=gate.rotation.y
	c.player.rotation.y=c.heading
	c.look=-.047
	alert_for=0.
	c.stream(c.point(c.player.position),true)
	gate.update_view(c.player.position)

func resolve(game):
	var c=game.city
	pause(c)
	# Map mode disables 3D entirely. Use the city's stationary close-up
	# mode to keep lighting and animation running without moving the player.
	c.mode="note"
	c.player.hide()
	gate.update_view(c.player.position)
	gate.resolve()
	if game.options["Sudden sounds"]:
		c.latch.stream=preload("res://threshold.gd").sound(true)
		c.latch.play()
	if not game.options["Camera shake"]:
		arrival=2.
		gate.advance(2.)
	_shot(c)

func _shot(c):
	var t=smoothstep(0.,1.8,arrival)
	var side=1. if red else -1.
	c.camera.position=gate.to_global(Vector3(side*(.33-.27*t),1.46,3.98-.40*t))
	c.camera.look_at(gate.to_global(Vector3(0.,1.35,.4)))
	c.camera.fov=57.

func finish(g):
	var c=g.city
	store.queue_free()
	if gate: gate.queue_free()
	c.latch.stop()
	c.engine.stop()
	c.foot.stop()
	c.velocity=0.
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if from_title:
		c.soundscape.stop()
		g.remove_child(c)
		c.queue_free()
		g.city=null
		g.world.process_mode=Node.PROCESS_MODE_INHERIT
		for child in g.world.get_children():
			if child is WorldEnvironment: child.environment=prior_environment
		g.world.show()
		g.cam.current=true
		RenderingServer.global_shader_parameter_set("war",0.)
	else:
		for prop in SAVE: c.set(prop,prior[prop])
		c.truck.transform=prior.truck
		c.player.transform=prior.player
		c.player.visible=prior.shown
		c.player.collision_layer=prior.layer
		c.player.velocity=Vector3.ZERO
		c.marker.position=prior.marker
		c.marker.hide()
		c.guide.active=prior.active
		c.guide.target=Vector2.INF
		c.social_cell=Vector2i.MAX
		c.set_process_input(true)
		c.stream(c.point(c.truck.position if c.mounted else c.player.position),true)
		g.straps.visible=g.strapped
		g.cart.visible=g.dolly
		g.sites_root.show()
		g.camera_pose()

func warn(message:String):
	alert=message
	alert_for=3.

func can_interact(c):
	if c.mounted or c.point(c.player.position).distance_to(target)>=3.2: return false
	if gate:
		var local=gate.to_local(c.player.position)
		return local.z>.32 and absf(local.x)<2.5
	return true

func key(game,k)->bool:
	var c=game.city
	match k:
		KEY_F:
			if not c.mounted and c.player.position.distance_to(c.truck.position)>=5.:
				warn("Move closer to the truck.")
				return false
			c.alert_time=0.
			c.toggle_truck()
			if c.alert_time>0:
				warn(c.message)
			elif not c.mounted:
				# Prefer the pavement facing the objective over crossing the truck.
				var sidewalk=c.truck.to_global(Vector3(-2.2,.04,0.))
				if c.point(sidewalk).distance_to(target)<c.point(c.player.position).distance_to(target) and c.clear_at(sidewalk,.38,.38,c.drive_yaw,true):
					c.player.position=sidewalk
				var v=target-c.point(c.player.position)
				c.heading=atan2(-v.x,-v.y)
				c.player.rotation.y=c.heading
				c.look=-.063
				alert_for=0.
		KEY_ENTER,KEY_KP_ENTER,KEY_E:
			return can_interact(c)
		KEY_V:
			if c.mounted: hood_view=not hood_view
		KEY_R: _spawn(c)
		KEY_F3: c.graphics.cycle(c)
	return false

func tick(game,dt):
	var c=game.city
	if gate:
		gate.advance(dt)
		if game.journal.stage=="arrival":
			arrival+=dt
			_shot(c)
			return
	var viewer=c.truck if c.mounted else c.player
	if gate: gate.update_view(viewer.position)
	var d2=viewer.position.distance_squared_to(store.position)
	store.visible=d2<120.*120.
	grocer.visible=d2<45.*45.
	grocer.attention=viewer.position+Vector3.UP*1.5 if d2<100. else null
	alert_for=maxf(0.,alert_for-dt)
	# Brake smoothly near the destination. Leave reverse available.
	if c.mounted and c.velocity>0:
		var here=c.point(c.truck.position)
		cue.locate(here)
		var dist=here.distance_to(cue.path[-1])
		if dist<10.: c.velocity=minf(c.velocity,maxf(0.,(dist-2.)*1.25))
		# Ease into tight corners. Steering remains under the player's control.
		for bend in cue.bends:
			var ahead=cue.meters[bend]-cue.along
			if ahead < -6. or ahead>25. or cue.away>6.: continue
			var limit=3.4+maxf(0.,ahead-5.)*.59
			if c.velocity>limit: c.velocity=move_toward(c.velocity,limit,dt*13.)

func _arrival_hud(ui):
	var cost="Second address tomorrow" if red else "First delivery at 18:00"
	var result="Parcel delivered" if red else "Two households confirmed"
	var line="“Leave it here. I’ll take it upstairs.”" if red else "“See the two plates? My sister lives next door.”"
	ui.rect(0,0,1440,60,ui.PLATE)
	ui.txt(result.to_upper()+"    /    "+cost,51,39,22,ui.pop,ui.bold)
	ui.rect(0,792,1440,108,ui.PLATE)
	ui.txt(line,51,855,30,ui.paper,ui.bold)
	ui.txt("Enter    Continue",1177,854,23,ui.pop,ui.bold)

# Show the same number as the paper ticket over the doorway, short of
# the last few steps where the fanlight and the household take over.
func _mark(ui,c,here):
	var distance=here.distance_to(target)
	if distance<5. or distance>54.: return
	var top=c.pos(target,3.54)
	if c.camera.is_position_behind(top): return
	var p=c.camera.unproject_position(top)
	if not Rect2(46,156,1348,566).has_point(p): return
	var tone=ui.pop if not gate else (Color("ff976b") if red else Color("8edcb8"))
	var text="01" if red else "02"
	ui.draw_colored_polygon(PackedVector2Array([p+Vector2(-10,-10),p+Vector2(10,-10),p+Vector2(0,4)]),tone)
	p.y-=31.
	ui.draw_circle(p,24.,ui.PLATE,true,-1,true)
	ui.draw_arc(p,23.,0.,TAU,32,tone,2.,true)
	ui.draw_string(ui.bold,p+Vector2(-22,8),text if gate else "E",HORIZONTAL_ALIGNMENT_CENTER,44,21,ui.paper)

func draw(ui):
	if ui.game.journal.stage=="arrival":
		_arrival_hud(ui)
		return
	var c=ui.game.city
	var driving=c.mounted
	var here=c.point(c.truck.position if driving else c.player.position)
	var aim=target
	var dist=here.distance_to(target)
	var close=can_interact(c)
	var rear=driving and Input.is_physical_key_pressed(KEY_Q)
	if not rear: _mark(ui,c,here)
	var prompt=""
	if driving:
		cue.locate(here)
		if not rear: Nav.draw_road(ui,cue,c.camera)
		dist=cue.remaining()+cue.away
		aim=cue.at(cue.along+14.)
		close=here.distance_to(cue.path[-1])<12.
		if rear:
			prompt="Rear view"
		elif close:
			prompt="Space    Brake" if absf(c.velocity)>.45 else "F    Park and get out"
		elif cue.away>Nav.OFF_ROUTE:
			aim=cue.foot
			prompt="Return to the marked street"
		elif absf(Vector2.UP.rotated(-c.drive_yaw).angle_to(aim-here))>2.25:
			prompt="Turn around when clear"
		elif cue.next_bend!=-1:
			var d=cue.meters[cue.next_bend]-cue.along
			prompt="Turn right" if cue.turn(cue.next_bend)>0. else "Turn left"
			prompt+=" now" if d<10. else " in %d m"%roundi(d)
		else:
			prompt="WASD    Drive      Space    Brake      F    Park"
	elif close:
		prompt=("E    Deliver the parcel" if red else "E    Check the household plates") if gate else "E    Compare the bus tickets"
	else:
		prompt="WASD    Walk to the gate" if gate else "WASD    Walk to the striped awning"
	var pos=Vector2(84,84)
	var yaw=c.drive_yaw if driving and (rear or hood_view) else c.heading
	var direction=(aim-here).rotated(yaw+(PI if rear else 0.)).normalized()
	var name="Corner grocery"
	if gate: name="01    Red gate" if red else "02    Green gate"
	ui.rect(32,32,465,104,ui.PLATE)
	ui.draw_circle(pos,34.,Color("a7422b") if gate and red else ui.teal,true,-1,true)
	if close:
		ui.txt("F" if driving else "E",75,94,30,ui.paper,ui.bold)
	else:
		var normal=direction.orthogonal()
		ui.draw_colored_polygon(PackedVector2Array([pos+direction*22,pos-direction*15+normal*14,pos-direction*7,pos-direction*15-normal*14]),ui.paper)
	ui.txt("DAY  02     /     OLD CITY",139,70,19,ui.pop,ui.bold)
	ui.txt(name+"    ·    %d m"%ceili(dist),139,111,26,ui.paper,ui.bold)
	if driving:
		ui.rect(1220,32,185,69,ui.PLATE)
		ui.txt("%d km/h"%roundi(absf(c.velocity)*3.6),1256,77,30,ui.paper,ui.bold)
	ui.rect(66,794,1308,66,ui.PLATE)
	ui.txt(alert if alert_for>0. else prompt,96,836,24,ui.paper,ui.bold)
	var shortcut="Tab   Skip drive" if gate else "Tab   Sketch"
	var options="V   Camera      Hold Q   Rear      " if driving else ""
	var keys=options+shortcut+"      R   Restart      Esc   Return"
	ui.draw_string(ui.bold,Vector2(728,835),keys,HORIZONTAL_ALIGNMENT_RIGHT,615,19,ui.pop)

# Dress the existing grocery (2827798379 in the game's historic catalogue).
# The two coloured gates and the central green stripe repeat the drawing.
func _shop(c):
	var normal=Vector2(sin(-.7283),cos(-.7283))
	store=preload("res://dispatch_sites.gd").new()
	store.prepare(c)
	c.world.add_child(store)
	store.position=c.pos(SHOP-normal*1.72)
	store.rotation.y=-.7283
	var fruit=preload("res://souq.gd").new()
	for n in range(-5,6):
		var colour="197462" if n==0 else ("f2cf89" if n%2 else "b15932")
		store.box(n*.49,2.60,.91,.49,.038,1.76,colour,.25)
		store.box(n*.49,2.29,1.756,.49,.19,.04,colour)
		store.box(n*.49,2.21,1.78,.49,.027,.02,"eed395")
	for side in [-1,1]:
		var color="23796c" if side>0 else "aa5034"
		store.box(side*2.50,2.10,.88,.05,.05,1.95,"705443",-.33)
		store.box(side*2.48,1.29,.21,.53,1.85,.075,color)
		for n in 9:
			store.box(side*2.48,.46+n*.20,.263,.50,.045,.052,"714432")
		# Two produce trays, with a second layer on the far side.
		for j in 2:
			var x=side*(1.12+j*.78)
			store.box(x,.45,.69,.74,.72,.68,"ab7951")
			store.box(x,.80,.69,.76,.07,.70,"dfb97c")
			for stripe in 4:
				store.box(x,.205+stripe*.15,1.05,.64,.073,.042,"79422a")
			for k in j+1:
				var p=Vector3(x,.861+k*.166,.90-k*.45)
				if k: store.box(x,.92,.44,.74,.19,.44,"764f32")
				var shade=["ff9941","bccc48","e3a238","c85624"][j+(2 if side>0 else 0)]
				fruit.place(fruit.FRUIT,p,Vector3.BACK,Color(shade),Vector3(1.,1.,.8))
				store.box(x,p.y,p.z+.22,.70,.09,.04,"bc8756")
		fruit.place(fruit.CLAY_POT,Vector3(side*2.68,.04,.64),Vector3.BACK)
		fruit.place(fruit.JASMINE,Vector3(side*2.41,2.54,.34),Vector3.BACK)
	store.box(0,1.92,.17,1.46,.40,.065,"184838")
	var label=c.world.sign_text(store,"بقالة",Vector3(0,1.965,.217),.28,"fff2da")
	label.font=preload("res://fonts/NotoSansArabic-Regular.ttf")
	store.flush(store)
	fruit.build(store)
	for side in [-1,1]:
		var display=StaticBody3D.new()
		store.add_child(display)
		c.world.collider(display,Vector3(side*1.51,.49,.7),Vector3(1.48,.92,.77))
	grocer=store.attendant(store,Vector3(.1,.04,.75),PI,3,1,0,false)
	var fill=OmniLight3D.new()
	fill.omni_range=4.4
	fill.light_color=Color("ffddb5")
	fill.light_energy=1.8
	fill.light_specular=.22
	fill.position=Vector3(-.2,1.85,2.)
	store.add_child(fill)
