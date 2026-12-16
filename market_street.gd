extends RefCounted

# The same shop and kitchen are open while off duty. Only nearby sets
# exist, and a delivery shift can take the street back at any time.
const K=preload("res://kitchen_roads.gd")
const Trip=preload("res://ticket_trip.gd")
const Tea=preload("res://tea_service.gd")
const Story=preload("res://street_story.gd")
const SHOP_LIMIT=4.2
var voice=Story.new()
var shop
var table
var yard
var room
var carried
var tray
var tray_status=""
var status=""
var last_point=Vector2.INF
var entered=false
var prior_view=false

func setup(c):
	var saved=c.progress.get_value("market","flask","")
	if saved in ["carrying","returned"]: status=saved
	c.district_life.helped=not c.shift_game and status=="returned"

func targets_kitchen(c,p):
	return status=="carrying" and p.is_equal_approx(c.point(K.pose().origin))

func visit(c):
	if c.mode!="map" or c.shift_game: return
	c.places.selected=-1
	c.guide.pause()
	c.shops.clear()
	c.destination=-1
	c.site_index=-1
	c.pin=Trip.PARK
	c.travel()
	var facing=c.point(c.player.position)-Trip.SHOP
	c.heading=atan2(facing.x,facing.y)
	c.look=-.081
	c.player.rotation.y=c.heading
	c.alert_time=0.
	_load(c,c.point(c.player.position))
	if status=="carrying":
		c.pin=c.point(K.pose().origin)
	c.save_place()

func label(_c):
	match status:
		"carrying": return "Market    ·    Take the blue flask up the street to Sami’s kitchen"
		"returned": return "Market    ·    Revisit the grocer under the striped awning"
	return "Market    ·    Step off the truck and meet the grocer"

func _clear_shop():
	if shop:
		shop.store.queue_free()
		shop=null
		table=null

func _clear_kitchen():
	if yard: yard.queue_free()
	if room: room.queue_free()
	room=null
	yard=null
	tray=null
	tray_status=""

func _load(c,p):
	last_point=p
	var grocery=p.distance_to(Trip.SHOP)
	var kitchen=p.distance_to(c.point(K.pose().origin))
	if grocery<69. and not shop:
		shop=Trip.new()
		shop._shop(c)
		table=Tea.table(shop.store)
		table.visible=status==""
	elif grocery>85.: _clear_shop()
	if kitchen<65. and not yard:
		yard=preload("res://kitchen_yard.gd").new()
		c.world.add_child(yard)
		yard.transform=K.pose()
		yard.build(c,"",K.van_pose(),true)
	elif kitchen>86.: _clear_kitchen()
	if kitchen<26. and not room:
		room=preload("res://kitchen_room.gd").new()
		c.world.add_child(room)
		room.transform=K.pose()
		room.build(c,3,true,1)
		_service()
	elif room and kitchen>36.:
		room.queue_free()
		room=null
		tray=null
		tray_status=""

func _service():
	if not room or (tray and tray_status==status): return
	if tray: tray.queue_free()
	tray_status=status
	tray=Tea.tray(room,Vector3(2.94,.837,-2.14),status=="returned",status=="returned")

func _carry(c):
	if not is_instance_valid(carried):
		var prop=Tea.Batch.new()
		prop.begin()
		Tea.flask(prop,Vector3(-.12,-.17,0))
		prop.bake()
		carried=c.player.figure.attach("hand_r",prop,Transform3D(Basis(),c.player.palm("r")))
	carried.visible=c.player.visible and not c.mounted and not entered

func _save(c,next):
	var old=c.progress.get_value("market","flask","")
	c.progress.set_value("market","flask",next)
	if c.progress.save(c.journal_path)!=OK:
		c.progress.set_value("market","flask",old)
		c.caution("Couldn’t save the handoff. Please try again.")
		return false
	status=next
	if table: table.visible=status==""
	if status=="returned": c.district_life.helped=true
	_service()
	return true

func _counter(c):
	return room and room.to_local(c.player.position).distance_to(room.COUNTER)<2.

func _grocer(c):
	return shop and c.point(c.player.position).distance_to(Trip.SHOP)<SHOP_LIMIT

func prompt(c):
	if c.mode!="" or c.mounted: return ""
	if _counter(c):
		return "E   Give Sami the flask" if status=="carrying" else "E   Talk to Sami"
	if _grocer(c):
		if status=="carrying": return "Sami’s kitchen    ·    Follow the amber marker to the open doors"
		return "E   Talk to the grocer"
	if status=="" and shop and c.point(c.player.position).distance_to(Trip.SHOP)<11.:
		return "Walk up to the grocer under the striped awning"
	if status=="carrying" and room and c.player.position.distance_squared_to(room.position)<100.:
		return "Take the flask inside    ·    Walk to the stove"
	return ""

func interact(c):
	if c.mounted or c.mode!="": return false
	var context={"city":c,"options":{"Arabic voices":c.speech.enabled}}
	if _counter(c):
		if status=="carrying":
			if not _save(c,"returned"): return true
			if is_instance_valid(carried): carried.hide()
			voice.say(context,"return","SAMI",room.cook)
		elif status=="returned": voice.say(context,"kept","SAMI",room.cook)
		else: c.caution("Sami    /    If you’re going past the grocer, ask about my flask.")
		return true
	if not _grocer(c): return false
	if status=="":
		if not _save(c,"carrying"): return true
		shop.grocer.share()
		c.guide.pause()
		c.site_index=-1
		c.destination=-1
		c.shops.clear()
		c.places.selected=-1
		c.pin=c.point(K.pose().origin)
		c.save_place()
		voice.say(context,"borrow","GROCER",shop.grocer)
	elif status=="returned":
		shop.grocer.share()
		voice.say(context,"again","GROCER",shop.grocer)
	else: voice.say(context,"borrow","GROCER",shop.grocer)
	return true

func tick(c,dt):
	if c.shift_game:
		if shop: _clear_shop()
		if yard: _clear_kitchen()
		if is_instance_valid(carried): carried.hide()
		if voice.time_left>0.: voice.clear()
		last_point=Vector2.INF
		return
	if c.mode!="":
		if voice.time_left>0.: voice.clear()
		return
	var viewer=c.truck if c.mounted else c.player
	var p=c.point(viewer.position)
	if last_point.distance_squared_to(p)>9.: _load(c,p)
	if shop:
		var d=p.distance_squared_to(Trip.SHOP)
		shop.grocer.visible=d<44.*44.
		shop.grocer.attention=viewer.position+Vector3.UP*1.52 if d<100. else null
	if yard:
		yard.update_view(viewer.position)
		yard.tick(dt)
	if room:
		room.tick(dt)
		var point=room.to_local(viewer.position)
		var inside=not c.mounted and absf(point.x)<3.45 and point.z<.06 and point.z> -6.
		if inside and not entered:
			prior_view=c.first_person
			c.first_person=true
		if not inside and entered: c.first_person=prior_view
		entered=inside
	elif entered:
		entered=false
		c.first_person=prior_view
	if status=="carrying": _carry(c)
	if voice.time_left>0.:
		voice.time_left-=dt
		voice.reply.tick(voice.speaker,dt)
		if voice.time_left<=0.: voice.clear()
		c.ui.queue_redraw()

func draw(ui):
	var c=ui.city
	if voice.time_left>0.:
		Story.captions(ui,voice.name,voice.reply.line,696)
	elif status=="carrying":
		var d=c.player.position.distance_to(K.pose().origin)
		if d<115. and d>4. and c.guide.active<0:
			ui.box(504,739,432,47,Story.GLASS)
			ui.draw_string(ui.bold,Vector2(504,770),"THE BLUE FLASK   /   Sami’s kitchen    ·    %d m"%roundi(d),HORIZONTAL_ALIGNMENT_CENTER,432,20,Story.GOLD)
