extends Node3D
const Ledger = preload("res://ledger.gd")
const Yard = preload("res://yard.gd")
const PanelUI = preload("res://interface.gd")
const DONATE = "https://donate.wfp.org/1243/donation/regular?campaign=5392"
const FALLBACK = "https://www.wfp.org/support-us/stories/palestine-food-parcel"
var shift = 0
var book = Ledger.new()
var world = Yard.new()
var ui = PanelUI.new()
var cam = Camera3D.new()
var truck
var player
var preview_turn=0.0
var fill=OmniLight3D.new()
var overhead=false
var yaw=0.0
var pitch=-.34
var cart
var straps
var bodies = {}
var carried = []
var plan = [0,0,0]
var planning_note = ""
var arrived = -1

func goal(kind):
	var total=0
	for i in book.sites.size():
		if book.sites[i].kind==kind:
			total+=plan[i]
	return total

func adjust(i, amount):
	var s=book.sites[i]
	planning_note=""
	if amount<0:
		plan[i]=maxi(plan[i]-1,0)
	elif plan[i]>=s.need:
		planning_note="That request is covered."
	elif goal(s.kind)>=book.cargo[s.kind].count:
		planning_note="No more "+book.cargo[s.kind].name.to_lower()+" crates at the yard."
	elif goal("R")+goal("D")>=8:
		planning_note="All eight positions assigned. Reduce one allocation first."
	else:
		plan[i]+=1

var strapped = false
var dolly = false
var driving = false
var speed = 0.0
var fuel = 30.0
var page = "title"
var back = "title"
var options = {"Camera shake":true,"Impact flash":true,"Sudden sounds":true,"Sound captions":true,"Arabic voices":true}
var speech=preload("res://dialogue.gd").new()
var note_site=0
var notice = ""
var fade = 0.0
var wait = 0.0
var pending = ""
var elapsed = 0.0
var strike = -1.0
var effect
var origin
var site_at_impact = -1
var subtitle = ""
var next_clock = 0.0
var motion = 0.0
var links = Callable(OS,"shell_open")
var sources = JSON.parse_string(FileAccess.get_file_as_string("res://data/sources.json"))
var audio = AudioStreamPlayer.new()
var engine = AudioStreamPlayer.new()
var cfg = ConfigFile.new()
const CITY_SCENE="res://city.tscn"
const HOSPITAL_SCENE="res://hospital/visit.tscn"
var loading_scene=CITY_SCENE
var city_progress=0.


func _ready():
	DisplayServer.window_set_title("What Can Cross?")
	cfg.load("user://settings.cfg")
	for k in options:
		options[k] = cfg.get_value("effects",k,options[k])
	add_child(world)
	add_child(cam)
	add_child(fill)
	fill.omni_range=3.0
	fill.light_color=Color("ffede0")
	fill.light_energy=.75
	add_child(speech)
	add_child(audio)
	add_child(engine)
	engine.stream = sound(56,0.5,true)
	engine.volume_db = -25
	world.build(book.sites)
	truck = world.truck()
	player = preload("res://walker.gd").new()
	world.add_child(player)
	player.position=Vector3(-3,0,2)
	cart = world.cart(player)
	straps = world.belts(truck)
	for id in book.crates:
		bodies[id] = world.crate(world,id,book.cargo[id[0]])
		reset_crate(id)
	cam.fov = 43
	camera_pose()
	add_child(ui)
	ui.game = self

func sound(hz, seconds, loop=false):
	var wave = AudioStreamWAV.new()
	var bytes = PackedByteArray()
	var n = int(seconds*22050)
	bytes.resize(n*2)
	var random = RandomNumberGenerator.new()
	random.seed = 13
	for i in n:
		var t = float(i)/22050.0
		var amp = 1.0 if loop else exp(-5*t/seconds)
		var v = sin(TAU*hz*t)*0.45 + sin(TAU*hz*2*t)*0.2
		if hz < 100:
			v += random.randf_range(-0.2,0.2)
		bytes.encode_s16(i*2,int(amp*v*32000))
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	wave.data = bytes
	if loop:
		wave.loop_end = n
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return wave

func tell(msg, caption="Radio tone"):
	notice = msg
	fade = 6.0
	subtitle = caption
	audio.volume_db = -20
	audio.stream = sound(610 if caption=="Radio tone" else 85,0.21)
	audio.play()

func yard_spot(id):
	var n = int(id.substr(1))-1
	return Vector3((-1 if id[0]=="R" else 1)*(5.4+floor(n/3.0)*1.25),0.38,1.9-(n%3)*1.5)

func slot(id):
	var n = book.crates[id].slot
	return truck.position + Vector3(-0.56 if n%2==0 else 0.56,1.28,-1.03+floor(n/2.0)*1.06)

func place(id,p,frozen=false):
	var b = bodies[id]
	b.freeze = frozen
	b.rotation = Vector3.ZERO
	b.position = p
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	b.sleeping = false

func reset_crate(id):
	var c = book.crates[id]
	if c.state == "truck":
		place(id,slot(id),strapped)
	elif c.state == "yard":
		place(id,yard_spot(id))
	elif c.state == "held":
		var n = book.crates.keys().find(id)
		place(id,truck.position+Vector3(-3.5-floor(n/4.0),0.4,n%4-1.5))

func site_here():
	for i in book.sites.size():
		if abs(truck.position.z + book.sites[i].km) <= 8:
			return i
	return -1

func zone(i):
	return Vector3(7,0,-book.sites[i].km)

func in_zone(i):
	return i>=0 and absf(player.position.x-7)<2.55 and absf(player.position.z-zone(i).z)<2.55

func nearby():
	var best = ""
	var dist = 2.35
	for id in bodies:
		var state = book.crates[id].state
		if id in carried or state not in ["yard","held","truck","zone"] or (state=="truck" and strapped):
			continue
		var d = (player.position+Vector3.UP*0.9).distance_to(bodies[id].position)
		if d < dist:
			best = id
			dist = d
	return best

func near_bed():
	var offset = player.position-truck.position
	return abs(offset.x)<3.2 and offset.z > -2.6 and offset.z < 4.65

func grab(id):
	var mass = book.cargo[id[0]].mass
	for other in carried:
		mass += book.cargo[other[0]].mass
	if carried.size()>=2 or (carried.size()>0 and not dolly) or mass>40:
		tell("Dolly limit reached  /  40 kg")
		return
	book.crates[id].state = "held"
	carried.append(id)
	bodies[id].freeze = true
	bodies[id].collision_layer = 0
	tell(id + "   /   " + book.cargo[id[0]].name,"Crate lifted")

func release(id):
	carried.erase(id)
	bodies[id].collision_layer = 2

func interact(extra=false):
	var i = site_here()
	var id = nearby()
	if extra and not dolly:
		return
	if carried.is_empty() or extra:
		if id != "":
			grab(id)
		else:
			tell("Move closer to a crate. Release straps with T before unloading.")
		return
	id = carried[0]
	if in_zone(i):
		if not book.can_receive(i,id):
			tell(book.sites[i].lead+"  /  We can’t accept that. Check need and access on the board.")
			return
		var s = book.crates[id]
		s.state = "zone"
		s.site = i
		release(id)
		var index = 0
		var used = []
		for other in book.ids("zone"):
			if other!=id:
				used.append(book.crates[other].slot)
		while index in used:
			index+=1
		s.slot=index
		place(id,zone(i)+Vector3((index%3)-1,0.35,floor(index/3.0)-1),true)
		tell("Awaiting receipt   /   H to confirm with "+book.sites[i].lead,"Crate set down")
	elif near_bed():
		if strapped or not book.load_crate(id):
			tell("Release straps with T and check for a free position.")
			return
		release(id)
		reset_crate(id)
		tell("Loaded "+id+"    /    "+str(book.ids("truck").size())+" of 8 positions","Crate set down")
	else:
		drop()

func drop():
	if carried.is_empty():
		return
	var id = carried.front()
	release(id)
	var b = bodies[id]
	var target = player.position-player.basis.z*1.1
	target.y = 0.39
	for other in bodies:
		var p = bodies[other].position
		if other != id and not other in carried and Vector2(p.x-target.x,p.z-target.z).length()<0.8:
			target.y = max(target.y,p.y+0.71)
	if abs(target.x-truck.position.x)<1.9 and abs(target.z-truck.position.z)<4.2:
		target.x = truck.position.x+2.35
	b.position = target
	b.freeze = false
	b.sleeping = false
	if book.entry=="Pending":
		book.crates[id].state="yard"
	tell("Set down "+id+"   /   Z recovers loose cargo","Crate set down")

func receipt():
	var i = site_here()
	if not in_zone(i):
		tell("Stand inside the marked receiving square.")
		return
	for id in book.ids("zone"):
		if bodies[id].position.distance_to(zone(i))<3.35 and book.confirm(i,id):
			hide_crate(id)
			var s = book.sites[i]
			tell(s.lead+"  /  Received "+id+". "+("The first pot is on." if i==1 else "I’ve signed the receipt."))
			if book.incident_due():
				if book.variant.event=="evacuation":
					book.disrupt(i)
					page="evac"
				else:
					begin_strike(i)
			elif s.received>=s.need:
				page="complete"
			return
	tell("No suitable food here awaiting receipt. Check access and cargo type.")

func hide_crate(id):
	bodies[id].visible=false
	bodies[id].freeze=true
	bodies[id].collision_layer=0

func toggle_straps():
	if not near_bed():
		tell("Move beside the truck bed.")
		return
	strapped = not strapped
	straps.visible = strapped
	for id in book.ids("truck"):
		reset_crate(id)
	tell("Load secured" if strapped else "Straps released","Buckle clicks")

func drive_toggle():
	if driving:
		if abs(speed)>0.6:
			tell("Hold Space to brake before parking.")
			return
		speed=0
		driving=false
		player.visible=true
		player.position=truck.position+Vector3(2.2,0,0)
		if book.entry=="Pending" and -truck.position.z>=82:
			page="border"
		elif -truck.position.z>=327 and book.sites[2].access=="Pending":
			page="checkpoint"
		elif site_here()>=0:
			arrived=site_here()
			page="arrival"
		return
	if not carried.is_empty() or player.position.distance_to(truck.position)>5:
		tell("Set down cargo and stand beside the truck.")
		return
	if book.entry=="Pending" and book.ids("truck").is_empty():
		tell("Load at least one crate before departing.")
		return
	if not book.ids("zone").is_empty() or not book.ids("held").is_empty():
		tell("Confirm waiting receipts or reload loose food before leaving. Z recovers dropped crates.")
		return
	driving=true
	dolly=false
	player.visible=false
	tell("W / S   Forward or reverse     A / D   Steer     Space   Brake     F   Park","Engine starts")

func axis(a,b):
	return float(Input.is_physical_key_pressed(a))-float(Input.is_physical_key_pressed(b))

func drive(dt):
	var weight = 0
	for id in book.ids("truck"):
		weight += book.cargo[id[0]].mass
	var drag = 1.0+weight/200.0
	var input = axis(KEY_W,KEY_S)
	var brake = Input.is_physical_key_pressed(KEY_SPACE)
	var old = speed
	var accel = 14.0 if brake else (3.4 if not input else 4.5)
	speed = move_toward(speed,0 if brake else input*9.5,dt*accel/drag)
	var p = truck.position
	var limit = 90 if book.entry=="Pending" else (421 if book.sites[2].access=="Open" else 335)
	var start = 107 if book.entry=="Cleared" else 0
	var dist = clampf(-p.z+speed*dt,start,limit)
	if dist==start or dist==limit:
		speed=0
	truck.position=Vector3(clampf(p.x+axis(KEY_D,KEY_A)*abs(speed)*dt*0.52,-3.6,3.6),0,-dist)
	var delta = truck.position.distance_to(p)
	fuel = maxf(0,fuel-delta*0.047)
	next_clock += delta*0.22
	if next_clock>=1:
		book.advance(int(next_clock))
		next_clock -= int(next_clock)
	if fuel<=0:
		speed=0
		book.record.append("Fuel exhausted. Dispatch stopped the movement.")
		finish()
	for w in world.tires:
		w.rotation.x-=speed*dt/0.55
	for id in book.ids("truck"):
		var b = bodies[id]
		if strapped:
			b.position=slot(id)
		else:
			if abs(speed-old)>0.105:
				b.apply_central_impulse(Vector3(0,0,(speed-old)*b.mass*0.45))
			if b.position.distance_to(truck.position)>4.4 or b.position.y<0.7:
				book.crates[id].state="held" if book.entry=="Cleared" else "yard"
				speed=0
				drive_toggle()
				tell("Loose cargo fell. Recover with Z and reload before moving.")
				break

func walk(dt):
	if not overhead:
		yaw+=axis(KEY_LEFT,KEY_RIGHT)*dt*2
		pitch=clampf(pitch+axis(KEY_UP,KEY_DOWN)*dt,-.95,.32)
	var v = Vector3(axis(KEY_D,KEY_A),0,axis(KEY_S,KEY_W)).normalized().rotated(Vector3.UP,0 if overhead else yaw)
	if v.length()>0:
		player.rotation.y=atan2(-v.x,-v.z)
	player.animate(dt,v.length()*3.4,not carried.is_empty() or dolly)
	player.velocity=v*(2.45 if dolly else (3.4 if carried.is_empty() else 1.8))
	player.velocity.y=-2
	player.move_and_slide()
	var p = player.position
	p.x=clampf(p.x,-10,10)
	p.z=clampf(p.z,truck.position.z-13,truck.position.z+13)
	player.position=p
	cart.visible=dolly
	for j in carried.size():
		var offset = Vector3(0,0.65+j*0.72,-1.02) if dolly else Vector3(0,1.14,-0.83)
		bodies[carried[j]].position=player.to_global(offset)

func begin_strike(i):
	site_at_impact=i
	strike=0
	fade=0
	origin=truck.position+Vector3(-6,0,-13)
	effect=world.impact(origin)
	page="impact"

func animate_strike(dt):
	strike+=dt
	world.animate_impact(effect,strike,options["Impact flash"])
	if strike>=0.88 and not book.disabled:
		for id in book.ids("truck")+book.ids("zone")+book.ids("held"):
			var b = bodies[id]
			if not b.freeze or book.crates[id].state=="zone":
				b.freeze=false
				b.apply_central_impulse(Vector3(1.7,2.4,1)*b.mass)
		book.disrupt(site_at_impact)
		if options["Sudden sounds"]:
			audio.volume_db=-9
			audio.stream=sound(43,1.7)
			audio.play()
	if strike>=1.32 and truck.visible:
		for id in book.ids("destroyed"):
			hide_crate(id)
		truck.visible=false
		world.wreck(truck.position)
	if strike>4.4 and page=="impact":
		page="black" if book.incident in ["player","colleague"] else "loss"
	if strike>5.85 and page=="black":
		page="dispatch"

func camera_pose():
	cam.fov=43
	fill.visible=page=="profile"
	if page=="profile":
		fill.position=player.position+Vector3(-.65,1.9,1.35)
		player.rotation.y=PI+.43+preview_turn
		cam.position=player.position+Vector3(-.09,1.47,1.79)
		cam.look_at(player.position+Vector3(-.38,1.23,0))
	elif page=="title" or (page=="settings" and back=="title"):
		cam.position=Vector3(-8.6+sin(elapsed*.13)*.25,2.1,-10.7)
		cam.look_at(Vector3(2.4,1.75,-2.3))
	elif strike>=0:
		var j = Vector3.ZERO
		if options["Camera shake"] and strike>0.88 and strike<1.6:
			j=Vector3(sin(strike*79),cos(strike*97),0)*0.11
		cam.position=truck.position+Vector3(10,5.5,12)+j
		cam.look_at(truck.position+Vector3(-2,3.5,-5))
	elif driving:
		cam.position=truck.position+Vector3(0,6.6,12.4)
		cam.look_at(truck.position+Vector3(0,1,-6))
	elif not overhead:
		cam.fov=62
		var pivot=player.position+Vector3.UP*1.52
		var aim=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
		var eye=pivot+aim.z*3.65+aim.x*.68+Vector3.UP*.43
		var ray=PhysicsRayQueryParameters3D.create(pivot,eye,1)
		var hit=get_world_3d().direct_space_state.intersect_ray(ray)
		cam.position=eye if hit.is_empty() else hit.position.move_toward(pivot,.16)
		cam.basis=aim
	else:
		var target = player.position*0.78+truck.position*0.22
		cam.position=target+Vector3(0,10,9.3)
		cam.look_at(target+Vector3(0,0,-0.85))

func voice_for_page():
	match page:
		"note": return book.sites[note_site].voice
		"arrival": return book.sites[arrived].voice
		"evac": return book.sites[book.affected].voice
		"inland_result": return book.sites[2].voice
		"dispatch": return book.incident
		"border","denied","storage","choice","checkpoint","complete","loss": return page
	return ""

func sync_speech():
	speech.enabled=options["Arabic voices"]
	var id=voice_for_page()
	if speech.clip!=id:
		speech.cue(id)

func _physics_process(dt):
	if page=="city_load":
		var fraction=[]
		var state=ResourceLoader.load_threaded_get_status(loading_scene,fraction)
		if not fraction.is_empty(): city_progress=maxf(city_progress,fraction[0])
		ui.queue_redraw()
		if state==ResourceLoader.THREAD_LOAD_LOADED:
			var scene=ResourceLoader.load_threaded_get(loading_scene)
			if get_tree().change_scene_to_packed(scene)!=OK: page="title"
		elif state!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			page="title"
			push_error("Could not load "+loading_scene)
		return
	elapsed+=dt
	if page=="profile" or page=="title": player.animate(dt,0)
	fade=maxf(0,fade-dt)
	if strike>=0:
		animate_strike(dt)
	if page=="wait":
		wait-=dt
		if wait<=0:
			action("skip")
	if page=="":
		if driving:
			drive(dt)
		else:
			walk(dt)
	if driving and page=="":
		engine.pitch_scale=1+abs(speed)*0.08
		if not engine.playing:
			engine.play()
	else:
		engine.stop()
	var capture=page=="" and not driving and not overhead
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
	sync_speech()
	world.tick(elapsed,book)
	camera_pose()
	ui.queue_redraw()

func finish():
	book.close()
	page="debrief"

func action(key):
	match key:
		"profile":
			page="profile"
			preview_turn=0
		"gender","style","tone":
			var id=player.identity
			id.set(key,(id.get(key)+1)%3)
			player.rebuild()
		"turn":
			preview_turn+=PI/2
		"saved":
			player.identity.save()
			player.rotation.y=0
			page="title"
		"explore","hospital":
			loading_scene=HOSPITAL_SCENE if key=="hospital" else CITY_SCENE
			city_progress=0.
			if ResourceLoader.load_threaded_request(loading_scene)==OK:
				page="city_load"
				ui.queue_redraw()
			else: get_tree().change_scene_to_file(loading_scene)
			return
		"start":
			book=Ledger.new(shift)
			book.coordinator=player.identity.first_name()
			page="board"
		"shift":
			shift=(shift+1)%book.data.variants.size()
		"notes":
			note_site=0
			page="note"
		"next_note":
			note_site=(note_site+1)%3
		"settings":
			back=page
			page="settings"
		"back":
			page=back
		"play":
			page=""
			fade=0
		"board","debrief","credits","sources","closing","plan":
			page=key
		"present","inland","check":
			pending=key
			wait=3.0
			page="wait"
		"skip":
			if page!="wait":
				return
			match pending:
				"present":
					page="storage" if book.present() else "denied"
					if page=="denied":
						straps.visible=false
						for id in book.ids("yard"):
							reset_crate(id)
					if page=="storage":
						for id in book.ids("storage"):
							hide_crate(id)
				"inland":
					book.inland()
					page="inland_result"
				"check":
					book.verify()
					page="board"
		"transfer":
			if book.entry!="Cleared":
				return
			book.transfer()
			truck.position=Vector3(0,0,-107)
			player.position=truck.position+Vector3(2.2,0,0)
			for id in book.ids("truck"):
				bodies[id].visible=true
				bodies[id].collision_layer=2
				reset_crate(id)
			page="choice"
		"hold":
			book.record.append("Dispatch held the load in the designated yard.")
			finish()
		"assist":
			book.record.append("Crew evacuated with dispatch support.")
			finish()
		"salvage":
			for id in book.ids("zone"):
				if book.confirm(book.affected,id):
					hide_crate(id)
					book.record.append("Site lead signed for one crate already off the truck.")
					break
			finish()
		"finish":
			finish()
		"restart":
			get_tree().reload_current_scene()
		"exit":
			get_tree().quit()
		"donate":
			if page=="closing" and links.call(DONATE)!=OK:
				links.call(FALLBACK)
		"fallback":
			if page=="closing":
				links.call(FALLBACK)
		_:
			if key.begins_with("add") or key.begins_with("less"):
				adjust(int(key.right(1)),1 if key.begins_with("add") else -1)
			elif key in options:
				options[key]=not options[key]
				cfg.set_value("effects",key,options[key])
				cfg.save("user://settings.cfg")
			elif key.begins_with("source") and page=="sources":
				links.call(sources[int(key.right(1))][4])
	ui.queue_redraw()

func _input(e):
	if e is InputEventMouseMotion and page=="" and not driving and not overhead:
		yaw-=e.relative.x*.0032
		pitch=clampf(pitch-e.relative.y*.0028,-.95,.32)
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		ui.click(e.position)
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	var k=e.physical_keycode
	if page!="":
		if page in ["board","note"] and k in [KEY_1,KEY_2,KEY_3]:
			note_site=k-KEY_1
			page="note"
		elif k==KEY_ESCAPE and page=="note":
			page="board"
		elif k==KEY_R:
			speech.replay()
		elif k==KEY_ESCAPE and page=="profile":
			action("saved")
		elif k==KEY_ESCAPE and page=="plan":
			action("board")
		elif k==KEY_ESCAPE and page in ["settings","board","sources","credits"]:
			action({"settings":"back","board":"play","sources":"closing","credits":"closing"}[page])
		else:
			ui.keypress(k)
		return
	match k:
		KEY_V:
			overhead=not overhead
		KEY_M,KEY_ESCAPE,KEY_TAB:
			page="board"
		KEY_F:
			drive_toggle()
		KEY_E:
			if not driving: interact()
		KEY_T:
			if not driving: toggle_straps()
		KEY_G:
			if not driving and carried.is_empty(): dolly=not dolly
		KEY_B:
			if dolly and not driving: interact(true)
		KEY_Q:
			drop()
		KEY_R:
			for id in carried:
				bodies[id].rotate_y(PI/2)
		KEY_H:
			if not driving: receipt()
		KEY_Z:
			if not driving:
				for id in bodies:
					if id not in carried:
						reset_crate(id)
				tell("Loose crates recovered. Manifest unchanged.")
