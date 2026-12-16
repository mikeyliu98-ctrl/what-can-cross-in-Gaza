extends RefCounted

# A running conversation. No modal choice interrupts steering. The only
# detour is an actual stop by the awning between the two appointments.
const Reply=preload("res://ticket_reply.gd")
const Tea=preload("res://tea_service.gd")
const SCRIPT="res://data/street_audio.json"
const GOLD=Color("ffcc82")
const MILK=Color("fff6df")
const GLASS=Color(.023,.081,.084,.90)
const Arabic=preload("res://fonts/NotoSansArabic-Regular.ttf")
var reply=Reply.new()
var speaker
var last=""
var name=""
var time_left=0.
var heard={}
var shot=0.
var table
var active=false
var metres=INF
var behind=false
var idle=0.

func clear():
	reply.stop(speaker)
	reply.line={}
	speaker=null
	time_left=0.

func say(g,id,who,actor=null):
	if not FileAccess.file_exists(SCRIPT): return
	clear()
	name=who
	speaker=actor
	last=id
	reply.start(g,g.city,id,SCRIPT,"street")
	reply.delay=.06
	time_left=maxf(3.35,reply.line.get("levels","").length()*.04+.44)
	if reply.voice: time_left=maxf(time_left,reply.voice.stream.get_length()+.34)

func once(g,id,who,actor=null):
	if heard.has(id): return
	heard[id]=true
	say(g,id,who,actor)

func _by_store(g,t):
	var c=g.city
	if absf(c.velocity)>.45 or c.mode!="": return false
	if c.mounted: return c.point(c.truck.position).distance_to(t.PARK)<=8.
	return c.point(c.player.position).distance_to(t.SHOP)<3.7

func _offer(g):
	var j=g.journal
	return g.page=="tickets" and j.stage=="gate" and j.trip and j.trip.follow_up and j.record.get("appointment")=="driving" and not j.record.has("tea")

func input(g,k):
	var t=g.journal.trip
	if shot>0.:
		if k==KEY_R:
			t.grocer.share()
			say(g,"served","GROCER",t.grocer)
			shot=time_left
		elif k==KEY_ESCAPE:
			_finish(g)
			return false
		elif k in [KEY_W,KEY_C,KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_TAB]: _finish(g)
		return true
	if k!=KEY_C or not _offer(g): return false
	if not _by_store(g,t):
		t.warn("Stop by the striped awning to share the tea.")
		return true
	var next=g.journal.record.duplicate(true)
	next.tea="shop"
	if not g.journal._write(next):
		t.warn("Couldn’t save the handoff. Try again.")
		return true
	_serve(g.city,t)
	t.grocer.share()
	say(g,"served","GROCER",t.grocer)
	shot=maxf(3.4,time_left)
	g.city.mode="note"
	g.city.velocity=0.
	g.city.cab.hide()
	g.city.district_life.helped=true
	_frame(g,t)
	return true

func _serve(c,t):
	if not is_instance_valid(table):
		table=Tea.table(t.store)
	c.district_life.helped=true

func _frame(g,t):
	var cam=g.city.camera
	var u=1.-smoothstep(0.,3.65,shot) if g.options["Camera shake"] else .5
	cam.fov=45.
	cam.position=t.store.to_global(Vector3(-.54+.15*u,1.47,3.12-.29*u))
	cam.look_at(t.store.to_global(Vector3(.33,1.25+.102*u,1.07)))
	t.grocer.attention=cam.position

func _finish(g):
	clear()
	shot=0.
	g.city.mode=""
	g.journal.trip.alert_for=0.

func tick(g,dt):
	active=false
	var j=g.journal
	var t=j.trip
	if not g.city or g.page not in ["","tickets"] or (g.page=="tickets" and not t):
		if time_left>0.: clear()
		shot=0.
		idle=0.
		return
	var c=g.city
	if g.page=="" and g.campaign.active and g.driving and c.mode=="shift":
		idle+=dt
		if idle>.55 and not g.speech.playing:
			var leg=g.campaign
			if leg.to_stop==1: once(g,"departure","ADEL")
			elif leg.from_stop==1: once(g,"north" if leg.to_stop==5 else "early","ADEL")
	elif g.page=="tickets":
		if shot>0.:
			shot-=dt
			if shot<=0.: _finish(g)
			else: _frame(g,t)
		elif j.stage=="drive" and c.mode=="":
			if c.point(c.truck.position).distance_to(t.PARK)<65.: once(g,"grocery","GROCER",t.grocer)
		elif _offer(g):
			var here=c.point(c.truck.position if c.mounted else c.player.position)
			metres=here.distance_to(t.PARK)
			behind=(here-t.PARK).dot(t.cue.path[-1]-t.PARK)>0.
			active=metres<54. and (not behind or metres<12.) and t.alert_for<=0.
			if active: once(g,"tea","GROCER",t.grocer)
		elif j.stage=="gate" and t.follow_up and j.record.get("tea")=="shop":
			_serve(c,t)
		elif j.stage=="kitchen_room" and j.record.has("tea"):
			once(g,"empty" if j.record.tea=="shop" else "kept","SAMI",t.kitchen.room.cook)
		elif j.stage=="ride_home":
			once(g,"tomorrow","ADEL")
		elif time_left>0.: clear()
	elif time_left>0.: clear()
	if time_left>0.:
		time_left-=dt
		reply.tick(speaker,dt)
		if time_left<=0.: clear()

static func captions(ui,who,line,y):
	var plate=Rect2(367,y,706,90)
	ui.draw_rect(plate,GLASS)
	ui.draw_rect(Rect2(367,y,4,90),GOLD)
	ui.draw_string(ui.bold,Vector2(388,y+32),who,HORIZONTAL_ALIGNMENT_LEFT,136,18,GOLD)
	var ar=line.get("ar","")
	var size=24
	while size>16 and Arabic.get_string_size(ar,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>534: size-=1
	ui.draw_string(Arabic,Vector2(517,y+35),ar,HORIZONTAL_ALIGNMENT_RIGHT,534,size,MILK)
	var en=line.get("en","")
	size=22
	while size>16 and ui.bold.get_string_size(en,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>663: size-=1
	ui.draw_string(ui.bold,Vector2(388,y+71),en,HORIZONTAL_ALIGNMENT_LEFT,663,size,MILK)

func draw(ui):
	var g=ui.game
	if g.page not in ["","tickets"] or not g.city: return
	if shot>0.:
		ui.rect(0,0,1440,60,GLASS)
		ui.txt("THE LAST FLASK    /    OLD CITY",48,40,22,GOLD,ui.bold)
		ui.txt("W    Drive      ·      R    Replay",1120,40,20,MILK,ui.bold)
	elif active and _offer(g):
		var ready=_by_store(g,g.journal.trip)
		var message="C    Share with the packers" if ready else "Brake at the awning    ·    %d m"%roundi(metres)
		ui.rect(32,144,465,79,GLASS)
		ui.rect(32,144,5,79,GOLD)
		ui.txt(message,54,177,23,GOLD,ui.bold)
		ui.txt("Drive on to keep the tea for Sami’s kitchen",54,206,19,MILK)
	if time_left>0. and reply.line and not (g.page=="tickets" and g.journal.stage in ["align","choose","arrival","bells","receipt","lids","van_choice","dispatch","courtyard","finale"]):
		var y=663
		if shot>0.: y=770
		elif g.city.cab.visible: y=694
		elif g.journal.stage=="ride_home": y=638
		captions(ui,name,reply.line,y)
