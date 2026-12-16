extends RefCounted

# A completed run belongs to the story, independently of the resumable shift
# and the free-roam journal. Replaying a receipt after an interrupted close
# must not erase the next day's decision.
const Events=preload("res://campaign_events.gd")
const Trip=preload("res://ticket_trip.gd")
const Sketch=preload("res://ticket_sketch.gd")
const Bread=preload("res://bread_chapter.gd")
const Finale=preload("res://story_finale.gd")
const VERSION=1
var path=""
var record={}
# Practice uses a temporary record. Restore the exact prior journal on exit.
var practice=false
var prior_record={}
var origin="title"
var stage=""
var trip
var offset=2
var hint=""

func setup(journal_path:String):
	path=journal_path+".campaign"
	record=_read(path)

func available()->bool:
	return not record.is_empty()

func recent()->Array:
	return record.get("recent",[]).duplicate()

func _digest(bytes):
	return preload("res://shift_save.gd").new().digest(bytes)

func _valid(value)->bool:
	if not value is Dictionary or value.get("format")!=VERSION: return false
	if not value.get("run") is String or value.run.is_empty(): return false
	if not value.get("callback") is String or not value.get("outcome") is String: return false
	if value.outcome!="" and value.outcome not in Events.NOTES: return false
	if value.get("choice") not in ["","visit","verify"]: return false
	# Beta 2 remembered the decision but had no playable visit.
	if not value.get("visited",false) is bool: return false
	if value.get("visited",false) and value.choice=="": return false
	# Versions through beta 3 stop at the first receipt. Their next job
	# follows from the original choice, without modifying yesterday's record.
	var appointment=value.get("appointment","")
	if appointment not in ["","driving","done"]: return false
	if appointment!="" and not value.get("visited",false): return false
	if value.has("tea"):
		if value.tea not in ["shop","kitchen"] or appointment=="": return false
		if value.tea=="kitchen" and appointment!="done": return false
	var kitchen=value.get("kitchen","")
	if kitchen not in ["","drive","inside","choose","pots","cooks"]: return false
	if kitchen!="" and appointment!="done": return false
	# Keep the original kitchen choice immutable. A missing ride is a
	# beta 5 courtyard, and only the cook pickup has a return leg.
	var ride=value.get("ride","")
	if ride not in ["","drive","exchange","return","done"]: return false
	if ride!="" and kitchen not in ["pots","cooks"]: return false
	if ride=="return" and kitchen!="pots": return false
	var bread=value.get("bread","")
	if not bread is String: return false
	if bread!="" and (ride!="done" or bread not in Bread.STEPS): return false
	if not value.get("called",false) is bool: return false
	if value.get("called",false) and bread not in ["bus_second","kitchen_second","bus_done","kitchen_done"]: return false
	if not value.get("finished",false) is bool: return false
	if value.get("finished",false) and bread not in ["bus_done","kitchen_done"]: return false
	if not value.get("coordinator","") is String: return false
	if value.get("north","Pending") not in ["Pending","Open","Closed"]: return false
	if not value.get("verified",false) is bool: return false
	if not value.get("meals",false) is bool: return false
	if not value.get("recent") is Array or value.recent.size()>2: return false
	for outcome in value.recent:
		if not outcome is String or outcome not in Events.NOTES: return false
	for key in ["promised","signed"]:
		if not value.get(key) is Array or value[key].size()!=3: return false
		for i in 3:
			var n=value[key][i]
			if not n is int or n<0 or n>[5,5,4][i]: return false
	if not value.get("held") is Dictionary: return false
	for kind in ["R","D"]:
		var n=value.held.get(kind)
		if not n is int or n<0 or n>6: return false
	return true

func _read(file_path):
	if not FileAccess.file_exists(file_path): return {}
	var file=FileAccess.open(file_path,FileAccess.READ)
	if not file or file.get_length()<=32 or file.get_length()>16384: return {}
	var expected=file.get_buffer(32)
	var bytes=file.get_buffer(file.get_length()-32)
	if _digest(bytes)!=expected: return {}
	var value=bytes_to_var(bytes)
	return value if _valid(value) else {}

func _write(value):
	if path.is_empty() or not _valid(value): return false
	var bytes=var_to_bytes(value)
	var temp=path+".tmp"
	var file=FileAccess.open(temp,FileAccess.WRITE)
	if not file: return false
	file.store_buffer(_digest(bytes))
	file.store_buffer(bytes)
	file.flush()
	var ok=file.get_error()==OK
	file.close()
	if not ok or _read(temp)!=value: return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(path))!=OK: return false
	record=value
	return true

func persist(game)->bool:
	var run=game.campaign.run_id
	if record.get("run")==run: return true
	var signed=[]
	for site in game.book.sites: signed.append(int(site.received))
	var held={}
	for kind in ["R","D"]:
		held[kind]=0
		for state in ["truck","zone","held","storage"]:
			held[kind]+=game.book.ids(state,kind).size()
	var history=recent()
	var outcome=game.events.outcome()
	if outcome:
		history.append(outcome)
		if history.size()>2: history.pop_front()
	return _write({"format":VERSION,"run":run,"coordinator":game.book.coordinator,"promised":game.plan.duplicate(),
		"verified":game.campaign.verified,"north":game.book.sites[2].access,"meals":game.book.meals,
		"signed":signed,"held":held,"outcome":outcome,"callback":game.events.callback(),
		"recent":history,"choice":"","visited":false,"appointment":""})

func day_label()->String:
	if record.get("bread","")!="": return "Feb ’25"
	if record.get("kitchen","") in ["pots","cooks"]: return "Day 4"
	if record.get("kitchen","")!="": return "Day 3"
	return "Day 3" if record.get("visited",false) and record.choice=="visit" else "Day 2"

func next_stop()->String:
	if record.get("finished",false): return "Coffee for Two"
	var bread=record.get("bread","")
	if bread=="choose": return "First drop"
	if bread!="":
		if bread.ends_with("_done"): return "Both stops"
		return "Shelter" if bread in ["bus","bus_handoff","kitchen_second"] else "Kitchen"
	match record.get("ride",""):
		"drive": return "Bus stop" if record.kitchen=="pots" else "First batch"
		"exchange": return "Pickup" if record.kitchen=="pots" else "Breakfast"
		"return": return "To the kitchen"
		"done": return "Job complete"
	match record.get("kitchen",""):
		"drive": return "Kitchen drive"
		"inside": return "Find the lid"
		"choose": return "One van"
		"pots","cooks": return "Courtyard"
	if record.get("appointment")=="done": return "Both visits"
	if record.get("visited",false):
		return "Morning check" if record.choice=="visit" else "18:00 delivery"
	match record.get("choice",""):
		"visit": return "Red gate"
		"verify": return "Green gate"
	return "Drive to the market"

func sample_kitchen(game,choice=""):
	if game.page!="title" or practice: return
	practice=true
	prior_record=record
	record={"format":VERSION,"run":"sample","signed":[2,3,0],"promised":[2,3,3],
		"held":{"R":0,"D":0},"north":"Closed","verified":true,"meals":true,
		"outcome":"","callback":"","recent":[],"choice":"verify","visited":true,
		"appointment":"done","kitchen":"drive"}
	if choice in ["pots","cooks"]: record.kitchen=choice
	if choice=="bread":
		record.kitchen="pots"
		record.ride="done"
		record.bread="choose"
	begin(game)

func begin(game):
	if not available() or game.page not in ["title","letters","debrief"]: return
	origin=game.page
	game.page="tickets"
	hint=""
	offset=1 if record.outcome in ["checked","runner","copy"] else 2
	game.ui.focus=0
	if record.get("verified",false): offset=0
	if record.get("finished",false):
		stage="finale"
	elif record.get("bread","")!="":
		_bread(game,record.bread)
	elif record.get("ride","")!="":
		_ride(game,record.ride)
	elif record.get("kitchen","")!="":
		_kitchen(game,record.kitchen)
	elif record.get("appointment")=="driving":
		_start_trip(game,true)
	elif record.get("visited",false):
		stage="receipt"
	else:
		_start_trip(game)

func _kitchen(game,step):
	if not trip:
		trip=Trip.new()
		trip.start(game)
	hint=""
	trip.start_kitchen(game,step)

func _ride(game,step):
	if not trip:
		trip=Trip.new()
		trip.start(game)
	hint=""
	trip.start_ride(game,step)

func _bread(game,step):
	if not trip:
		trip=Trip.new()
		trip.start(game)
	# Keep the truck and city but release yesterday's actors and collisions.
	if trip.ride: trip.ride.cleanup(game.city)
	trip.ride=Bread.new()
	trip.ride.start(game,step)

func _start_trip(game,follow_up=false):
	if not trip:
		trip=Trip.new()
		trip.start(game)
	if record.choice:
		stage="gate"
		var red=(record.choice=="visit")!=follow_up
		trip.depart(game.city,red,record.outcome=="runner",follow_up)
		hint=""
	else:
		stage="drive"

func _stop_trip(game):
	if trip:
		trip.finish(game)
		trip=null

func finish_story(game):
	if practice or stage!="bread_exchange" or record.bread not in ["bus_done","kitchen_done"]: return
	# Save acknowledgement separately. A quit during the final reply
	# should let the player hear it after reopening the game.
	var next=record.duplicate(true)
	next.finished=true
	if not _write(next):
		trip.warn("Couldn’t save. Check disk space and try again.")
		return
	_stop_trip(game)
	stage="finale"
	game.ui.focus=0
	game.ui.queue_redraw()

func _desk(game):
	if stage!="drive": return
	# Keep the market block resident. The next drive starts on this street.
	trip.performance.finish()
	trip.pause(game.city)
	stage="align"
	game.ui.focus=0

func _arrive(game):
	# Write the visit before playing the shot. Replaying a completed stop
	# never changes the original order or issues a second parcel.
	var next=record.duplicate(true)
	if trip.follow_up:
		next.appointment="done"
		if record.get("appointment")=="driving" and not next.has("tea"): next.tea="kitchen"
	else:
		next.visited=true
	if next!=record and not _write(next):
		trip.warn("Couldn’t save. Check disk space and try again.")
		return
	stage="arrival"
	trip.resolve(game)

func action(game,key:String):
	if game.page!="tickets": return
	match key:
		"ticket_menu","ticket_explore","ticket_sources":
			if stage!="finale": return
			if key=="ticket_sources":
				game.source_from_finale=true
				game.page="sources"
			else:
				stage=""
				game.page=origin
				if key=="ticket_explore": game.action("explore")
				elif origin!="title": game.action("restart")
		"ticket_back":
			_stop_trip(game)
			game.page=origin
			stage=""
			if practice:
				practice=false
				record=prior_record
				prior_record={}
		"ticket_bread":
			if stage!="ride_home" or record.get("ride")!="done": return
			if record.get("bread","")=="":
				var next=record.duplicate(true)
				next.bread="choose"
				if practice: record=next
				elif not _write(next):
					trip.warn("Couldn’t save. Check disk space and try again.")
					return
			_bread(game,record.bread)
		"ticket_ride":
			if stage not in ["courtyard","receipt"] or record.get("kitchen") not in ["pots","cooks"]: return
			var state=record.get("ride","")
			if state=="":
				var next=record.duplicate(true)
				next.ride="drive"
				if practice: record=next
				elif not _write(next):
					hint="Couldn’t save. Check disk space and try again."
					if trip: trip.warn(hint)
					return
			_ride(game,"drive" if state in ["","done"] else state)
		"ticket_kitchen":
			if stage!="receipt" or record.get("appointment")!="done": return
			var state=record.get("kitchen","")
			if state=="":
				var next=record.duplicate(true)
				next.kitchen="drive"
				if not _write(next):
					hint="Couldn’t save. Check disk space and try again."
					return
			_kitchen(game,"drive" if state in ["","pots","cooks"] else state)
		"ticket_drive":
			if stage=="receipt": _start_trip(game)
		"ticket_continue":
			if stage!="receipt" or not record.get("visited",false) or record.get("appointment","")!="": return
			var next=record.duplicate(true)
			next.appointment="driving"
			if _write(next): _start_trip(game,true)
			else: hint="Couldn’t save. Check disk space and try again."
		"ticket_revisit":
			if stage=="receipt" and record.get("appointment")=="done":
				_start_trip(game,true)
		"ticket_receipt":
			if stage!="arrival": return
			# Keep the city resident between drives, including the first
			# household at the starting end of the return street.
			trip.receipt(game.city)
			stage="receipt"
		"ticket_sketch":
			_desk(game)
		"ticket_guide":
			_desk(game)
			if stage=="align":
				offset=0
				hint="The grocer lined up the green stripe."
		"ticket_up","ticket_down":
			if stage=="align":
				offset=clampi(offset+(-1 if key=="ticket_up" else 1),-2,2)
				hint=""
		"ticket_find":
			if stage=="align":
				if offset==0:
					hint=""
					stage="choose"
				else: hint="Slide the right ticket "+("up." if offset>0 else "down.")
		"ticket_visit","ticket_verify":
			if stage!="choose" or record.choice: return
			var next=record.duplicate(true)
			next.choice="visit" if key=="ticket_visit" else "verify"
			if _write(next):
				_start_trip(game)
				hint=""
			else: hint="Couldn’t save. Check disk space and try again."
	game.ui.focus=0
	game.ui.queue_redraw()

func input(game,e)->bool:
	if game.page!="tickets": return false
	if trip and trip.ride: return trip.ride.input(game,e)
	if trip and trip.kitchen: return trip.kitchen.input(game,e)
	if e is InputEventKey and e.pressed and not e.echo:
		var k=e.physical_keycode
		if k==KEY_ESCAPE:
			action(game,"ticket_back")
			return true
		if k==KEY_I and stage in ["drive","gate","arrival","bells"]:
			trip.performance.toggle(game.city)
			return true
		if stage=="bells":
			if k in [KEY_1,KEY_KP_1]: trip.wrong_bell(game)
			elif k in [KEY_2,KEY_KP_2,KEY_H]: _arrive(game)
			return true
		if stage=="arrival":
			if k==KEY_R: trip.replay_voice(game)
			elif k in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
				action(game,"ticket_receipt")
			return true
		if stage=="gate":
			if k==KEY_TAB: trip.skip_drive(game.city)
			elif trip.key(game,k):
				if trip.follow_up and not trip.red:
					stage="bells"
					trip.inspect_bells(game.city)
				else: _arrive(game)
			return true
		if stage=="drive":
			if k==KEY_TAB:
				action(game,"ticket_sketch")
			elif k==KEY_H:
				action(game,"ticket_guide")
			elif trip.key(game,k):
				action(game,"ticket_sketch")
			return true
		if stage=="align":
			match k:
				KEY_UP,KEY_W: action(game,"ticket_up")
				KEY_DOWN,KEY_S: action(game,"ticket_down")
				KEY_H: action(game,"ticket_guide")
				_: return false
			return true
	if stage in ["drive","gate","arrival","bells"]:
		if stage in ["drive","gate"] and e is InputEventMouseMotion: trip.look(game,e.relative)
		if stage=="bells" and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			var hit=trip.bell_at(game.city,e.position)
			if hit==1: trip.wrong_bell(game)
			elif hit==2: _arrive(game)
		elif stage=="arrival" and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			action(game,"ticket_receipt")
		return true
	return false

func tick(game,dt)->bool:
	if not trip: return false
	if game.street_story.shot>0.:
		game.ui.queue_redraw()
		return true
	if trip.ride: trip.ride.tick(game,dt)
	elif trip.kitchen: trip.kitchen.tick(game,dt)
	elif stage in ["drive","gate","arrival","bells"]: trip.tick(game,dt)
	game.ui.queue_redraw()
	return true

func draw(ui):
	if ui.game.street_story.shot>0.: return
	if stage=="finale":
		Finale.draw(ui,self)
	elif trip and (trip.ride or trip.kitchen):
		if trip.ride: trip.ride.draw(ui)
		else: trip.kitchen.draw(ui)
		trip.performance.draw(ui)
	elif stage in ["drive","gate","arrival","bells"]:
		trip.draw(ui)
		trip.performance.draw(ui)
	else: Sketch.draw(ui,self)
