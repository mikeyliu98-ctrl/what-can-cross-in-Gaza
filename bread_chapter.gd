extends "res://partner_drive.gd"

# A self-contained memory of the February 2025 ceasefire. Both allocations
# belong to the partner. The only decision is which team can use the first trip.
const Roads=preload("res://ride_roads.gd")
const Delivery=preload("res://bread_delivery.gd")
const Load=preload("res://bread_load.gd")
const AUDIO="res://data/bread_audio.json"
# The prefix ALWAYS names the first stop. Restoring a second leg must never
# reload the first batch. No stock or clock in Before Noon is changed.
const STEPS=["choose","bus","kitchen","bus_handoff","kitchen_handoff",
	"bus_second","kitchen_second","bus_done","kitchen_done"]
const LEFT=Rect2(51,732,655,124)
const RIGHT=Rect2(734,732,655,124)
var bus_first=false
var second=false
var points=[]
var target_bus=false
var radio=false
var called=false
var shop_at=0.
var grocer

func start(game,step):
	var c=game.city
	reduced=not game.options["Camera shake"]
	cargo=Load.new()
	c.truck.add_child(cargo)
	cargo.build(c)
	for bus in [false,true]:
		var place=Delivery.new()
		c.world.add_child(place)
		place.transform=Roads.pose(bus)
		place.build(c,bus)
		points.append(place)
	if step=="choose":
		var t=game.journal.trip
		game.journal.stage="bread_choose"
		t.cue.set_leg(Roads.route(true))
		t._spawn(c)
		_pause(game)
		cargo.batches(2)
		_view(c,0.)
		cargo.shot(c,2. if reduced else 0.)
	else:
		bus_first=step.begins_with("bus")
		second=step.ends_with("_second") or step.ends_with("_done")
		called=game.journal.record.get("called",false)
		_depart(game,step.ends_with("_handoff") or step.ends_with("_done"))

func _prefix():
	return "bus" if bus_first else "kitchen"

func _choose(game,bus):
	if not _checkpoint(game.journal,"bread","bus" if bus else "kitchen"): return
	bus_first=bus
	_depart(game)

func _depart(game,restoring_drop=false):
	var c=game.city
	var j=game.journal
	var t=j.trip
	target_bus=bus_first!=second
	stop=points[int(target_bus)]
	var road=Roads.route(bus_first)
	if second:
		points[int(bus_first)].receive(1.)
		road.reverse()
		road.append_array(Roads.route(target_bus).slice(1))
		if called:
			# The grocer is a checkpoint. Do not send the truck back to
			# the first handoff or play the same call on cold resume.
			road=road.slice(road.find(t.PARK))
	t.cue.set_leg(road)
	if second and not called: shop_at=t.cue.meters[road.find(t.PARK)]
	t.target=c.point(stop.to_global(Vector3(0.,0.,1.24)))
	if restoring_drop:
		_park(c)
		_exchange(game)
		return
	j.stage="bread_drive"
	cargo.batches(1 if second else 2)
	t._spawn(c)
	c.look=-.29
	_view(c,0.)
	t.performance.begin(c,Report.BREAD_BUS if target_bus else Report.BREAD_KITCHEN)

func destination():
	return "Shelter pickup" if target_bus else "Lunch kitchen"

func stamp():
	return "BREAD    /    2 OF 2" if second else "BREAD    /    1 OF 2"

func interact_label():
	return "E    Hand over the shelter’s bread" if target_bus else "E    Hand over the kitchen’s bread"

func near_stop(c):
	if not stop or c.mode!="": return false
	var t=c.shift_game.journal.trip
	if absf(c.velocity)>=.45 or c.point(c.truck.position).distance_to(t.cue.path[-1])>=6.: return false
	if c.mounted: return true
	var local=stop.to_local(c.player.position)
	return absf(local.x)<2.64 and local.z>.29 and local.z<3.96

func _exchange(game):
	var c=game.city
	var j=game.journal
	_pause(game)
	j.stage="bread_exchange"
	j.trip.performance.finish()
	cargo.batches(0 if second else 1)
	var line=("bus" if target_bus else "kitchen")+("_called" if called else ("_later" if second else "_first"))
	reply.start(game,stop,line,AUDIO,"bread")
	reply.delay=.19
	_handoff(c)

func _handoff(c):
	var time=4. if reduced else minf(elapsed,4.)
	stop.receive(time*.25)
	stop.shot(c,time)

func _advance(game):
	if second:
		if game.journal.practice: _finish_job(game)
		else: game.journal.finish_story(game)
		return
	if not _checkpoint(game.journal,"bread",_prefix()+"_second"): return
	reply.stop(stop.speaker)
	second=true
	_depart(game)

func _by_shop(c,t):
	if absf(c.velocity)>=.45 or c.point(c.truck.position).distance_to(t.PARK)>=7.: return false
	return c.mounted or c.point(c.player.position).distance_to(t.SHOP)<3.5

func _grocer(game,assist):
	var c=game.city
	var j=game.journal
	var t=j.trip
	if not second or called: return
	if assist:
		# Same option as passing the shop under manual steering. The
		# message itself still needs an explicit choice while stopped.
		t.cue.set_leg(t.cue.path.slice(t.cue.path.find(t.PARK)))
		shop_at=0.
		t._spawn(c)
		c.look=-.29
		return
	if not _by_shop(c,t):
		t.warn("Stop by the striped awning to ask the grocer.")
		return
	if not _checkpoint(j,"called",true): return
	called=true
	_pause(game)
	j.stage="bread_call"
	grocer=t.grocer
	t.store.show()
	grocer.show()
	reply.start(game,t.store,"grocer",AUDIO,"bread")
	reply.delay=.08
	_shop_shot(c,t)

func _shop_shot(c,t):
	var u=1. if reduced else smoothstep(0.,2.8,elapsed)
	c.camera.position=t.store.to_global(Vector3(-.84+.4*u,1.58,3.54-.37*u))
	c.camera.look_at(t.store.to_global(Vector3(.08,1.34,.81)))
	c.camera.fov=39.
	grocer.attention=c.camera.position

func _resume(game):
	var t=game.journal.trip
	reply.stop(grocer)
	grocer=null
	t.cue.set_leg(t.cue.path.slice(t.cue.path.find(t.PARK)))
	t._spawn(game.city)
	game.city.look=-.29
	game.journal.stage="bread_drive"

func input(game,e):
	var j=game.journal
	var c=game.city
	var t=j.trip
	var driving=j.stage=="bread_drive"
	if e is InputEventMouseMotion:
		if driving: t.look(game,e.relative)
		return true
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		if j.stage=="bread_choose":
			if LEFT.has_point(e.position): _choose(game,true)
			elif RIGHT.has_point(e.position): _choose(game,false)
		elif j.stage=="bread_exchange" and CONTINUE.has_point(e.position): _advance(game)
		elif j.stage=="bread_call" and CONTINUE.has_point(e.position): _resume(game)
		return true
	if not e is InputEventKey or not e.pressed or e.echo: return true
	var k=e.physical_keycode
	if k==KEY_ESCAPE: j.action(game,"ticket_back")
	elif k==KEY_F3: c.graphics.cycle(c)
	elif j.stage=="bread_choose":
		if k in [KEY_1,KEY_KP_1,KEY_LEFT,KEY_A]: _choose(game,true)
		elif k in [KEY_2,KEY_KP_2,KEY_RIGHT,KEY_D]: _choose(game,false)
	elif driving:
		if k==KEY_I: t.performance.toggle(c)
		elif k==KEY_TAB: _park(c)
		elif k in [KEY_C,KEY_H]: _grocer(game,k==KEY_H)
		elif t.key(game,k):
			if _checkpoint(j,"bread",_prefix()+("_done" if second else "_handoff")):
				_park(c)
				_exchange(game)
		elif k in [KEY_E,KEY_ENTER,KEY_KP_ENTER]:
			t.warn("Stop the truck in the marked bay.")
	elif k==KEY_R: reply.replay()
	elif j.stage=="bread_call":
		if k in [KEY_ENTER,KEY_KP_ENTER,KEY_W,KEY_E,KEY_SPACE]: _resume(game)
	elif k in [KEY_ENTER,KEY_KP_ENTER,KEY_E,KEY_SPACE]: _advance(game)
	return true

func _view(c,_dt):
	var viewer=c.truck.position if c.mounted else c.player.position
	for place in points: place.update_view(viewer)

func tick(game,dt):
	var c=game.city
	var j=game.journal
	var t=j.trip
	elapsed+=dt
	_view(c,dt)
	if j.stage=="bread_drive":
		t.tick(game,dt)
		# Radio the result of the FIRST handover when passing the original
		# dispatch point. Never interrupt a turn, parking prompt or warning.
		if second and not radio and c.mounted and t.alert_for<=0. and t.cue.away<6.:
			if t.cue.remaining()>108. and t.cue.remaining()<165.:
				radio=true
				t.warn("Shelter   /   The volunteers are on their rounds." if bus_first else "Kitchen   /   Bread is going out with lunch.")
		return
	t.alert_for=maxf(0.,t.alert_for-dt)
	if j.stage=="bread_choose":
		cargo.shot(c,2. if reduced else minf(4.,elapsed))
	elif j.stage=="bread_call":
		_shop_shot(c,t)
		reply.tick(grocer,dt)
	else:
		_handoff(c)
		reply.tick(stop.speaker,dt)

func cleanup(c):
	reply.stop(grocer if grocer else (stop.speaker if stop else null))
	for node in points+[cargo]:
		node.hide()
		node.queue_free()
	c.truck.show()
	c.latch.stop()

func _option(ui,r,bus):
	var q=r.position
	var hot=r.has_point(ui.mouse)
	var ink=ui.ink if hot else ui.paper
	var accent=ui.ink if hot else ui.pop
	ui.draw_rect(r,ui.pop if hot else ui.PLATE)
	ui.draw_rect(Rect2(q.x,q.y,r.size.x,4),accent)
	# A small water can and cooking pot. Both carry a handle for collection.
	var p=q+Vector2(62,68)
	if bus:
		ui.draw_rect(Rect2(p+Vector2(-24,-21),Vector2(48,50)),accent,false,4.)
		ui.draw_rect(Rect2(p+Vector2(-7,-31),Vector2(27,10)),accent,false,4.)
		ui.draw_line(p+Vector2(-22,-29),p+Vector2(-14,-29),accent,5.)
		for s in [-1,1]:
			ui.draw_line(p+Vector2(14*s,-10),p+Vector2(-14*s,18),accent,3.,true)
	else:
		ui.draw_rect(Rect2(p+Vector2(-24,-6),Vector2(48,34)),accent,false,4.)
		ui.draw_line(p+Vector2(-33,-9),p+Vector2(33,-9),accent,4.)
		for x in [-12,0,12]:
			ui.draw_arc(p+Vector2(x,-25),6.,-1.6,1.6,9,accent,2.5,true)
	ui.txt("1    Shelter first" if bus else "2    Kitchen first",q.x+117,q.y+54,32,ink,ui.bold)
	ui.txt("Volunteers can deliver before collecting water." if bus else "Families can take bread and lunch in one trip.",q.x+117,q.y+94,22,ink)

func _relay_prompt(ui,t):
	if not second or called: return
	var c=ui.game.city
	var here=c.point(c.truck.position)
	var dist=here.distance_to(t.PARK)
	if dist>7. and t.cue.along>shop_at+8.: return
	var near=_by_shop(c,t)
	var msg="Optional    /    Grocer    ·    %d m"%ceili(dist)
	var help="Stop to call ahead      H   Assist"
	if near:
		msg="C    Ask the grocer to call ahead"
		help="Or keep driving to the next stop"
	elif dist<27.:
		help="Space    Stop by the striped awning" if c.mounted else "Walk up to the striped awning"
	ui.rect(32,151,465,82,ui.PLATE)
	ui.txt(msg,54,184,22,ui.pop,ui.bold)
	ui.txt(help,54,215,19,ui.paper)
	if dist<58. and not Input.is_physical_key_pressed(KEY_Q):
		var aim=c.pos(t.SHOP,3.35)
		if c.camera.is_position_behind(aim): return
		var p=c.camera.unproject_position(aim)
		if not Rect2(76,240,1288,483).has_point(p): return
		ui.draw_circle(p,24.,ui.PLATE,true,-1,true)
		ui.draw_arc(p,23.,0.,TAU,32,ui.pop,2.,true)
		ui.draw_string(ui.bold,p+Vector2(-22,8),"C",HORIZONTAL_ALIGNMENT_CENTER,44,21,ui.paper)

func draw(ui):
	var j=ui.game.journal
	var t=j.trip
	if j.stage=="bread_drive":
		t.draw(ui)
		_relay_prompt(ui,t)
		return
	ui.rect(0,0,1440,64,ui.PLATE)
	ui.txt("THE BREAD RUN     /     GAZA CITY     ·     FEB 2025",50,42,22,ui.pop,ui.bold)
	var hint="PRACTICE    /    NO SAVE" if j.practice else "STORY"
	ui.draw_string(ui.bold,Vector2(930,42),hint+"       Esc    Exit",HORIZONTAL_ALIGNMENT_RIGHT,458,19,ui.paper)
	if j.stage=="bread_choose":
		ui.rect(51,100,620,113,ui.PLATE)
		ui.txt("WFP-supported bakery    /    Local partner",78,140,21,ui.pop,ui.bold)
		ui.txt("Free bread for both. Which stop first?",78,185,29,ui.paper,ui.bold)
		_option(ui,LEFT,true)
		_option(ui,RIGHT,false)
		if t.alert_for>0.:
			ui.rect(51,654,655,66,ui.PLATE)
			ui.txt(t.alert,78,694,23,ui.pop,ui.bold)
		return
	ui.rect(0,734,1440,166,ui.PLATE)
	var place="Shelter volunteers" if target_bus else "Lunch kitchen"
	var status=place+"    /    "+("Both loads handed over" if second else "One load left on board")
	if j.stage=="bread_call": status="Corner grocery    /    Calling the "+("shelter" if target_bus else "kitchen")
	ui.txt(status,52,768,20,ui.pop,ui.bold)
	ui.draw_string(ui.game.speech.arabic_font,Vector2(52,815),reply.line.get("ar",""),HORIZONTAL_ALIGNMENT_LEFT,830,28,ui.paper)
	ui.txt("R    Replay",772,814,20,ui.pop,ui.bold)
	ui.txt(t.alert if t.alert_for>0. else reply.line.get("en",""),52,860,25,ui.paper,ui.bold,866)
	var action="Drive to the kitchen" if bus_first else "Drive to the shelter"
	if second and j.stage!="bread_call": action="Exit practice" if j.practice else "Coffee with Dima"
	ui.draw_rect(CONTINUE,ui.pop)
	ui.draw_string(ui.bold,Vector2(953,834),"Enter    "+action,HORIZONTAL_ALIGNMENT_CENTER,420,24,ui.ink)
