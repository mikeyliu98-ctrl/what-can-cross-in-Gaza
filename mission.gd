extends Node3D
const Ledger = preload("res://ledger.gd")
const Yard = preload("res://yard.gd")
const PanelUI = preload("res://interface.gd")
const DONATE = "https://donate.wfp.org/1243/donation/regular?campaign=5392"
const FALLBACK = "https://www.wfp.org/support-us/stories/palestine-food-parcel"
var shift = 0
var book = Ledger.new()
var world
var city
var route=preload("res://dispatch_route.gd").new()
var sites_root
var chosen_stop=2
var journal_path="user://journal.cfg"
var checkpoint=preload("res://shift_save.gd").new()
var prior_profile=[]
var wreckage
var ui = PanelUI.new()
var cam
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
var held_angles={}
const Manifest=preload("res://dispatch_manifest.gd")
const RoadGuide=preload("res://campaign_navigation.gd")
const Morning=preload("res://before_noon.gd")
var film=preload("res://dispatch_film.gd").new()
var chapter=false
var skyline=preload("res://skyline_event.gd").new()
var campaign=preload("res://campaign_drive.gd").new()
var events=preload("res://campaign_events.gd").new()
var journal=preload("res://campaign_journal.gd").new()
var journal_saved=false
const Story=preload("res://story_flow.gd")
var depot_finished=false
var replacing_story=false
var superseded_run=""
var source_from_finale=false
var saving_event=false
var give_count=0
var just_signed=0
var plan_row=0
var note_back="board"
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
var options = {"Camera shake":true,"Impact flash":true,"Sudden sounds":true,"Sound captions":true,"Arabic voices":true,"Quiet drive":false,"Distant airstrikes":true}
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
var loading_scene=CITY_SCENE
var city_progress=0.


func _ready():
	DisplayServer.window_set_title("What Can Cross?")
	checkpoint.setup(journal_path)
	journal.setup(journal_path)
	cfg.load("user://settings.cfg")
	for k in options:
		options[k] = cfg.get_value("effects",k,options[k])
	add_child(speech)
	add_child(audio)
	add_child(engine)
	engine.stream = sound(56,0.5,true)
	engine.volume_db = -25
	add_child(ui)
	ui.game=self
	if city:
		Story.depot(self)
		adopt_city()
		fill.free()
		return
	if FileAccess.file_exists(journal_path+".story.shift"): Story.story_slot(self)
	# A compact title backdrop. The playable shift is built on city.tscn.
	world=Yard.new()
	add_child(world)
	world.preview()
	truck=world.truck()
	player=preload("res://walker.gd").new()
	world.add_child(player)
	player.position=Vector3(-3,0,2)
	cam=Camera3D.new()
	world.add_child(cam)
	world.add_child(fill)
	fill.omni_range=3.
	fill.light_color=Color("ffede0")
	fill.light_energy=.75
	cargo()
	camera_pose()

func adopt_city():
	world=city.world
	truck=city.truck
	player=city.player
	cam=city.camera

func cargo():
	cart=world.cart(player)
	straps=world.belts(truck)
	for id in book.crates:
		var spawn=Transform3D(truck.basis,yard_spot(id))
		bodies[id]=world.crate(world,id,book.cargo[id[0]],spawn)

func start_dispatch(resuming=false):
	if resuming: shift=checkpoint.saved.shift
	if not city:
		world.free()
		bodies.clear()
		city=load(CITY_SCENE).instantiate()
		city.journal_path=journal_path
		city.shift_game=self
		add_child(city)
		adopt_city()
	book=Ledger.new(shift)
	if chapter: book.minutes=Morning.START
	book.coordinator=player.identity.first_name()
	truck.transform=route.frame(0.)
	truck.visible=true
	truck.collision_layer=1
	player.position=truck.to_global(Vector3(-3,.045,2))
	player.velocity=Vector3.ZERO
	player.collision_layer=4
	player.visible=true
	yaw=truck.rotation.y
	player.rotation.y=yaw
	if resuming:
		prior_profile=[player.identity.gender,player.identity.style,player.identity.tone]
		checkpoint.restore_manifest(self)
	city.begin_shift(self)
	sites_root=load("res://dispatch_sites.gd").new()
	world.add_child(sites_root)
	sites_root.build(city,route,book)
	if campaign.active: skyline.prepare(self)
	elif options["Sudden sounds"]: preload("res://distant_rumble.gd").make()
	cargo()
	if resuming:
		checkpoint.restore_cargo(self)
		if campaign.active and events.pending():
			page="incident"
		elif campaign.active and campaign.once_parked and arrived>=0 and not driving and site_here()==arrived:
			campaign.prepare_offer(self)
			page="arrival"
	cam.current=true
	camera_pose()
	if not resuming: tell("Load crates beside the truck    /    Tab   City map")

func leave_dispatch(cancelled=false):
	audio.stop()
	engine.stop()
	speech.cue("")
	if not cancelled:
		for item in bodies.values(): item.queue_free()
		for item in [cart,straps,sites_root,effect,wreckage]:
			if is_instance_valid(item): item.queue_free()
		bodies.clear()
		skyline.stop()
		# The truck disappears when the shift ends. Its centre has
		# already been checked for clearance during the drive.
		if driving: player.position=truck.position+Vector3.UP*.06
		city.heading=yaw
	if prior_profile:
		player.identity.gender=prior_profile[0]
		player.identity.style=prior_profile[1]
		player.identity.tone=prior_profile[2]
		player.rebuild()
	city.release_shift(cancelled)
	if get_parent()==city:
		queue_free()
	else:
		# The original title node remains the owner of the city. Hand all
		# input and simulation to it when the player goes off duty.
		ui.hide()
		set_process_input(false)
		set_physics_process(false)

func target_stop():
	if campaign.active: return campaign.to_stop
	if book.entry!="Cleared": return 0 if chosen_stop==0 else 1
	if chosen_stop==5 and book.sites[2].access=="Pending": return 4
	return chosen_stop

func select_stop(index):
	if campaign.active: return
	if index<0 or index>=route.DISTANCES.size(): return
	chosen_stop=index
	ui.queue_redraw()

func next_request(skip=-1):
	if campaign.active:
		chosen_stop=campaign.to_stop
		return
	var order=[0,1,2]
	if skip>=0:
		order.erase(skip)
		order.append(skip)
	for i in order:
		var site=book.sites[i]
		if site.received<site.need and site.access in ["Open","Pending"] and book.ids("truck",site.kind):
			chosen_stop=route.SITES[i]
			return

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
	var local=Vector3((-1 if id[0]=="R" else 1)*(5.4+floor(n/3.0)*1.25),0.38,1.9-(n%3)*1.5)
	return route.frame(0.)*local if city else local

func slot(id):
	var n = book.crates[id].slot
	return truck.to_global(Vector3(-.56 if n%2==0 else .56,1.28,-1.03+floor(n/2.)*1.06))

func place(id,p,frozen=false):
	var b = bodies[id]
	b.freeze = frozen
	b.rotation = truck.rotation
	b.position = p
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	b.sleeping = false

func reset_crate(id):
	var c = book.crates[id]
	if c.state == "truck":
		place(id,slot(id),strapped)
	elif c.state == "yard" and book.entry!="Cleared":
		place(id,yard_spot(id))
		if city: bodies[id].basis=route.frame(0.).basis
	elif c.state == "held":
		var n = book.crates.keys().find(id)
		place(id,truck.to_global(Vector3(-3.5-floor(n/4.0),.4,n%4-1.5)))

func site_here():
	if book.entry!="Cleared": return -1
	for i in book.sites.size():
		if campaign.active and route.SITES[i]!=campaign.to_stop: continue
		if route.parked(route.SITES[i],truck.position): return i
	return -1

func zone(i):
	return route.zone(i)

func in_zone(i):
	if i<0: return false
	var p=route.offset(route.SITES[i],player.position)
	return absf(p.x-7.)<2.55 and absf(p.z)<2.55

func nearby():
	var best = ""
	var dist = 2.35
	for id in bodies:
		var state = book.crates[id].state
		if not bodies[id].visible or id in carried or state not in ["yard","held","truck","zone"] or (state=="truck" and strapped):
			continue
		var d = (player.position+Vector3.UP*0.9).distance_to(bodies[id].position)
		if d < dist:
			best = id
			dist = d
	return best

func near_bed():
	var offset = truck.to_local(player.position)
	return abs(offset.x)<3.2 and offset.z > -2.6 and offset.z < 4.65

func grab(id):
	if not bodies[id].visible or id in carried: return
	var mass = book.cargo[id[0]].mass
	for other in carried:
		mass += book.cargo[other[0]].mass
	if carried.size()>=2 or (carried.size()>0 and not dolly) or mass>40:
		tell("Dolly limit reached  /  40 kg")
		return
	book.crates[id].state = "held"
	carried.append(id)
	held_angles[id]=0.
	bodies[id].freeze = true
	bodies[id].collision_layer = 0
	tell(id + "   /   " + book.cargo[id[0]].name,"Crate lifted")

func release(id):
	carried.erase(id)
	held_angles.erase(id)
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
		var bay=route.frame(route.DISTANCES[route.SITES[i]])
		place(id,zone(i)+bay.basis*Vector3((index%3)-1,.47,floor(index/3.)-1),true)
		bodies[id].basis=bay.basis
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
	var local=truck.to_local(target)
	if abs(local.x)<1.9 and abs(local.z)<4.2:
		local.x=2.35 if local.x>=0. else -2.35
		target=truck.to_global(local)
	b.position = target
	b.freeze = false
	b.sleeping = false
	if book.entry=="Pending" and route.parked(0,truck.position):
		book.crates[id].state="yard"
	tell("Set down "+id+"   /   Z recovers loose cargo","Crate set down")

func receipt():
	var i = site_here()
	if not in_zone(i):
		tell("Stand inside the marked receiving square.")
		return
	for id in book.ids("zone"):
		if bodies[id].position.distance_to(zone(i))<3.35 and confirm_crate(i,id): return
	tell("No suitable food here awaiting receipt. Check access and cargo type.")

func confirm_crate(i,id):
	if not book.confirm(i,id): return false
	hide_crate(id)
	var s=book.sites[i]
	if page!="handoff":
		tell(s.lead+"  /  Received "+id+". "+("The first pot is on." if i==1 else "I’ve signed the receipt."))
	if s.received>=s.need or not book.ids("truck",s.kind): next_request()
	if book.incident_due():
		if book.variant.event=="evacuation":
			book.disrupt(i)
			page="evac"
		else:
			begin_strike(i)
	elif campaign.active and page!="handoff" and not book.ids("zone"):
		arrived=i
		just_signed=1
		give_count=1
		page="signed"
	elif s.received>=s.need:
		page="complete"
	return true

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
		if abs(speed)>.6:
			tell("Hold Space to brake before parking.")
			return
		var exit_point=Vector3.INF
		for delta in [Vector3(2.2,0,0),Vector3(-2.2,0,0),Vector3(0,0,4.35)]:
			var p=truck.to_global(delta)
			if city.allowed(city.point(p)) and city.clear_at(p,.38,.38,truck.rotation.y,true):
				exit_point=p
				break
		if not exit_point.is_finite():
			tell("Find more room to park.")
			return
		speed=0.
		driving=false
		city.mounted=false
		player.visible=true
		player.collision_layer=4
		player.position=exit_point+Vector3.UP*.04
		player.rotation.y=truck.rotation.y
		yaw=truck.rotation.y
		pitch=-.29
		if campaign.active and route.parked(campaign.to_stop,truck.position):
			campaign.arrive(self)
		elif campaign.active:
			tell("F    Return to the cab")
		elif book.entry=="Pending" and route.parked(1,truck.position):
			page="border"
		elif book.entry=="Cleared" and book.sites[2].access=="Pending" and route.parked(4,truck.position):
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
	if book.ids("zone") or book.ids("held"):
		tell("Confirm waiting receipts or reload loose food before leaving. Z recovers dropped crates.")
		return
	if campaign.active:
		chosen_stop=campaign.to_stop
		campaign.steer=0.
	driving=true
	city.mounted=true
	city.drive_yaw=truck.rotation.y
	yaw=truck.rotation.y
	dolly=false
	cart.hide()
	player.visible=false
	player.collision_layer=0
	if campaign.active:
		fade=0.
		if campaign.to_stop==1: campaign.pay(self,1)
	else: tell("Follow the amber marker. Press M to select another stop.","Engine starts")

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
	var limit=9.5
	if campaign.active:
		# A lower reverse gear and progressive steering for the keyboard.
		limit=4.8 if input<0 else 14.5
		accel=17. if brake else (3.1 if not input else 5.2)
		if campaign.yielding and (input>0 or speed>0.):
			brake=true
			accel=17.
		elif not brake and input*speed<0: accel=12.
	speed = move_toward(speed,0 if brake else input*limit,dt*accel/drag)
	var p=truck.position
	var turn=axis(KEY_A,KEY_D)*minf(1.,absf(speed)/3.)*signf(speed)*dt*1.14
	if campaign.active:
		var wheel=axis(KEY_A,KEY_D)
		campaign.steer=move_toward(campaign.steer,wheel,dt*(6.4 if wheel else 9.))
		var rate=lerpf(1.16,.60,clampf((absf(speed)-5.)/9.,0.,1.))
		turn=campaign.steer*minf(1.,absf(speed)/3.)*signf(speed)*dt*rate
	var proposed=truck.rotation.y+turn
	if turn and city.clear_at(p,1.28,3.62,proposed,true):
		truck.rotation.y=proposed
	var step=-truck.basis.z*speed*dt
	var stop_index=1 if book.entry=="Pending" else (4 if book.sites[2].access!="Open" else -1)
	if campaign.active: stop_index=campaign.to_stop
	if stop_index>=0:
		# Assist a stop only inside the painted bay on approach. Elsewhere
		# the player can turn around and drive the entire street network.
		var old_local=route.offset(stop_index,p)
		var dest=route.offset(stop_index,p+step)
		if absf(dest.x)<5. and old_local.z>=-.03 and dest.z<0. and dest.z<old_local.z:
			step*=clampf(old_local.z/maxf(.0001,old_local.z-dest.z),0.,1.)
			speed=0.
	if not city.allowed(city.point(p+step)) or truck.move_and_collide(step):
		speed=0.
	city.drive_yaw=truck.rotation.y
	yaw=lerp_angle(yaw,truck.rotation.y,minf(1.,dt*5.))
	player.position=truck.position
	var delta = truck.position.distance_to(p)
	if campaign.active:
		world.brake_lenses.emission_enabled=brake or input*old<0.
		campaign.tick(self,city.point(truck.position),RoadGuide.trace(self))
	else:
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
			b.basis=truck.basis
		else:
			if abs(speed-old)>.105 and speed!=0.:
				b.apply_central_impulse(truck.basis.z*(speed-old)*b.mass*.45)
			if b.position.distance_to(truck.position)>4.4 or b.position.y<0.7:
				book.crates[id].state="held"
				speed=0
				drive_toggle()
				tell("Loose cargo fell. Recover with Z and reload before moving.")
				break

func walk(dt):
	if overhead: yaw=truck.rotation.y
	else:
		yaw+=axis(KEY_LEFT,KEY_RIGHT)*dt*2
		pitch=clampf(pitch+axis(KEY_UP,KEY_DOWN)*dt,-.95,.32)
	var v = Vector3(axis(KEY_D,KEY_A),0,axis(KEY_S,KEY_W)).normalized().rotated(Vector3.UP,yaw)
	if v.length()>0:
		player.rotation.y=atan2(-v.x,-v.z)
	var pace=6.1 if Input.is_physical_key_pressed(KEY_SHIFT) else 3.4
	if dolly: pace=2.45
	elif carried: pace=1.8
	player.animate(dt,v.length()*pace,not carried.is_empty() or dolly)
	player.velocity=v*pace
	if v.length()>.1: city.step_sound(pace)
	player.velocity.y=-2
	var old=player.position
	player.move_and_slide()
	if not city.allowed(city.point(player.position)):
		player.position=old
		tell("Edge of the walking map    /    Tab   City map")
	city.heading=yaw
	city.look=pitch
	cart.visible=dolly
	for j in carried.size():
		var offset = Vector3(0,0.65+j*0.72,-1.02) if dolly else Vector3(0,1.14,-0.83)
		var id=carried[j]
		bodies[id].transform=Transform3D(player.basis.rotated(Vector3.UP,held_angles[id]),player.to_global(offset))

func begin_strike(i):
	site_at_impact=i
	strike=0
	fade=0
	origin=truck.to_global(Vector3(-6,0,-13))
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
			audio.volume_db=-7
			audio.stream=preload("res://distant_rumble.gd").make()
			audio.play()
	if strike>=1.32 and truck.visible:
		for id in book.ids("destroyed"):
			hide_crate(id)
		truck.visible=false
		wreckage=world.wreck(truck.position)
		wreckage.rotation.y=truck.rotation.y
	if strike>4.4 and page=="impact":
		page="black" if book.incident in ["player","colleague"] else "loss"
	if strike>5.85 and page=="black":
		page="dispatch"

# The physical bed is open above its rails. Keep the shoulder camera
# on the player's side when a tall load crosses the line of sight.
const LOADED_BED=AABB(Vector3(-1.32,.7,-1.69),Vector3(2.64,1.58,4.62))

func camera_pose():
	cam.fov=43
	if is_instance_valid(fill): fill.visible=page=="profile"
	if page=="profile":
		fill.position=player.position+Vector3(-.65,1.9,1.35)
		player.rotation.y=PI+.43+preview_turn
		cam.position=player.position+Vector3(-.09,1.47,1.79)
		cam.look_at(player.position+Vector3(-.38,1.23,0))
	elif page in ["title","story_book","replace_story","continue_old"] or (page=="settings" and back=="title"):
		cam.position=Vector3(-8.6+sin(elapsed*.13)*.25,2.1,-10.7)
		cam.look_at(Vector3(2.4,1.75,-2.3))
	elif page in ["arrival","incident","handoff","signed"] and arrived>=0 and sites_root:
		# Keep the receiving crew and the table visible beside the choice.
		var station=route.frame(route.DISTANCES[route.SITES[arrived]])
		if page=="signed":
			# Cut on the signature to the marked register, the pot, or the
			# table of parcels. Menu time never advances the shift clock.
			var eyes=[Vector3(8.08,1.54,.60),Vector3(7.67,1.38,.26),Vector3(5.83,1.48,-1.24)]
			var targets=[Vector3(8.94,.97,.45),Vector3(9.,.94,.52),Vector3(9.,1.25,-.27)]
			cam.position=station*eyes[arrived]
			cam.look_at(station*targets[arrived])
		else:
			cam.position=station*Vector3(4.27,1.66,-.16)
			cam.look_at(station*Vector3(9.,1.,.96))
	elif strike>=0:
		var j = Vector3.ZERO
		if options["Camera shake"] and strike>0.88 and strike<1.6:
			j=Vector3(sin(strike*79),cos(strike*97),0)*0.11
		cam.position=truck.to_global(Vector3(7,5.5,11))+j
		cam.look_at(truck.to_global(Vector3(-2,3.5,-5)))
	elif driving:
		cam.fov=61.+(4.*smoothstep(4.,14.,absf(speed)) if campaign.active else 0.)
		if campaign.active and campaign.cab_view(cam,truck,
				campaign.hood_view and page!="passage",page=="" and Input.is_physical_key_pressed(KEY_Q)):
			return
		var pivot=truck.position+Vector3.UP*2.7
		var lift=events.chase_lift() if campaign.active else 0.
		var eye=pivot+Basis(Vector3.UP,yaw)*Vector3(0,2.4+lift,9.3)
		var query=PhysicsRayQueryParameters3D.create(pivot,eye,1,[truck.get_rid()])
		var hit=get_world_3d().direct_space_state.intersect_ray(query)
		cam.position=eye if hit.is_empty() else hit.position.move_toward(pivot,.18)
		cam.look_at(truck.to_global(Vector3(0,1.12,-6)))
	elif not overhead:
		cam.fov=62
		var pivot=player.position+Vector3.UP*1.52
		var aim=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
		var eye=pivot+aim.z*3.65+aim.x*.68+Vector3.UP*.43
		eye.y=maxf(.53,eye.y)
		if player.position.distance_squared_to(truck.position)<64. and book.ids("truck"):
			var obstruction=LOADED_BED.intersects_segment(truck.to_local(pivot),truck.to_local(eye))
			if obstruction!=null:
				eye=truck.to_global(obstruction).move_toward(pivot,.14)
		var ray=PhysicsRayQueryParameters3D.create(pivot,eye,1)
		var hit=get_world_3d().direct_space_state.intersect_ray(ray)
		cam.position=eye if hit.is_empty() else hit.position.move_toward(pivot,.16)
		cam.basis=aim
	else:
		var target=player.position
		cam.position=target+truck.basis*Vector3(0,10,9.3)
		cam.look_at(target-truck.basis.z*.85)

func voice_for_page():
	if chapter and page=="choice": return ""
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

var cargo_paused=false
func update_cargo_pause():
	# A menu stops the truck and the clock. Remove the rigid bodies from
	# physics while it is open so loose loads cannot roll off a parked bed.
	# This preserves the freeze state of strapped, staged and carried cargo.
	# The scripted interruption still animates physical cargo.
	var paused=city.mode!="shift" or (page!="" and strike<0.)
	if paused==cargo_paused: return
	cargo_paused=paused
	for crate in bodies.values():
		crate.process_mode=Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT

func _physics_process(dt):
	if campaign.active and city: skyline.tick(self,dt)
	if page=="tickets" and journal.tick(self,dt): return
	if campaign.active:
		campaign.saved_flash=maxf(0.,campaign.saved_flash-dt)
		if page=="passage":
			campaign.remaining_cut-=dt
			if campaign.remaining_cut<=0.: campaign.complete_cut(self)
	if city and not bodies.is_empty(): update_cargo_pause()
	if city and city.mode not in ["shift","brief"]: return
	if campaign.active: campaign.yielding=events.tick(self,dt)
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
		if campaign.active:
			# The motor climbs and drops through three gears. Smooth the
			# transition so letting go of a key never snaps to idle.
			var v=absf(speed)
			var rpm=1.+v*.16 if v<5. else (1.22+(v-5.)*.122 if v<10. else 1.36+(v-10.)*.10)
			if Input.is_physical_key_pressed(KEY_W): rpm+=.075
			engine.pitch_scale=lerpf(engine.pitch_scale,rpm,1.-exp(-dt*7.))
			engine.volume_db=lerpf(-28.,-23.,minf(1.,v/14.5))
		else:
			engine.pitch_scale=1+abs(speed)*0.08
			engine.volume_db=-25.
		if not engine.playing:
			engine.play()
	else:
		if campaign.active: world.brake_lenses.emission_enabled=false
		engine.stop()
	var capture=page=="" and (driving or not overhead)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
	sync_speech()
	if sites_root:
		sites_root.presentation(page,arrived,options["Sudden sounds"])
		sites_root.update(truck.position if driving else player.position,book,dt)
	if page=="loading_film":
		if film.tick(self,dt): action("skip_film")
	elif page!="brief" and not (city and city.mode=="brief"):
		camera_pose()
		skyline.camera(self)
	ui.queue_redraw()

func save_story_milestone():
	if not campaign.active: return
	# Authorize replacement only for a new story confirmed by the player.
	# The old file survives cancellation and a failed atomic write.
	if replacing_story:
		if checkpoint.write(self): replacing_story=false
		else: tell("Couldn’t save. Open dispatch and press S to retry.")
	elif not campaign.autosave(self):
		tell("Checkpoint unchanged. Open dispatch and press S to save.")

func finish():
	book.close()
	# Old short-route saves can carry their receipts into the same story.
	var legacy=chapter and not campaign.active and not checkpoint.run_id.is_empty()
	if legacy: campaign.run_id=checkpoint.run_id
	if (legacy or (campaign.active and campaign.to_stop!=1)) and book.entry=="Cleared":
		journal_saved=journal.persist(self)
		if not journal_saved:
			page="journal_error"
			return
	checkpoint.clear_finished()
	Story.complete_job(self)
	page="letters" if chapter else "debrief"

func action(key):
	if key.begins_with("ticket"):
		if key=="tickets" and page in ["letters","title","story_book"] and journal.available():
			if page=="story_book": page="title"
			journal.begin(self)
		elif page=="tickets": journal.action(self,key)
		ui.queue_redraw()
		return
	match key:
		"incident0","incident1","incident2":
			campaign.resolve(self,int(key.right(1)))
		"incident_save":
			if page!="incident": return
			saving_event=true
			action("save_shift")
		"next_leg":
			campaign.next(self)
		"ride":
			if page=="leg":
				campaign.launch(self,true)
				save_story_milestone()
			elif page=="board" and driving: campaign.ride_with_adel(self)
		"skip_ride":
			campaign.complete_cut(self)
		"detour":
			if page=="leg" and campaign.to_stop==3:
				campaign.detour=not campaign.detour
		"journal_skip":
			if page=="journal_error": page="letters"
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
		"explore":
			loading_scene=CITY_SCENE
			city_progress=0.
			if ResourceLoader.load_threaded_request(loading_scene)==OK:
				page="city_load"
				ui.queue_redraw()
			else: get_tree().change_scene_to_file(loading_scene)
			return
		"story":
			Story.open(self)
		"story_cancel":
			page="story_book"
		"continue_original":
			if page!="continue_old": return
			superseded_run=journal.record.get("run","")
			Story.resume(self)
		"begin_story":
			if page!="replace_story": return
			replacing_story=true
			superseded_run=journal.record.get("run","")
			page="title"
			action("chapter")
		"chapter","classic_chapter":
			if page=="story_book":
				page="replace_story"
				ui.queue_redraw()
				return
			if page!="title": return
			Story.story_slot(self)
			if key=="chapter":
				campaign.begin(self)
				plan=[2,3,3]
			shift=Morning.VARIANT
			chapter=true
			start_dispatch()
			action("plan")
		"start":
			start_dispatch()
		"load_plan":
			if page=="plan" and Manifest.pack(self):
				page="loading_film"
				fade=0.
				film.begin(self)
		"skip_film":
			if page=="loading_film":
				film.finish(self)
				page=""
				save_story_milestone()
				camera_pose()
		"handoff":
			if page in ["","arrival","signed","board"]: Manifest.offer(self)
		"give_more","give_less":
			if page=="handoff" or (campaign.active and page=="arrival" and give_count>0):
				give_count=clampi(give_count+(1 if key=="give_more" else -1),1,Manifest.available(self,arrived))
		"send_load":
			if campaign.active and page=="arrival" and give_count>0:
				if give_count>Manifest.available(self,arrived): return
				page="handoff"
			Manifest.sign(self)
			if page=="signed": save_story_milestone()
		"drive_on":
			if campaign.active and page=="leg":
				campaign.launch(self,false)
				save_story_milestone()
				return
			page=""
			if not driving: drive_toggle()
		"call_hala","leave_now":
			if campaign.active: campaign.choose(self,key=="call_hala")
			else: Morning.choose(self,key=="call_hala")
		"continue_shift":
			if page not in ["title","brief","story_book"]: return
			Story.resume(self)
		"return_to_start":
			page="brief" if city else "title"
		"save_shift","replace_shift":
			if page not in ["board","replace_shift","incident"] or not city: return
			if key=="save_shift": checkpoint.refresh()
			if key=="save_shift" and (checkpoint.unreadable or (checkpoint.saved and not checkpoint.owned())):
				page="replace_shift"
			else:
				if not checkpoint.write(self): page="save_error"
				elif saving_event:
					campaign.saved_flash=2.
					saving_event=false
					page="incident"
				else: page="saved_shift"
		"cancel_shift":
			leave_dispatch(true)
			return
		"roam":
			leave_dispatch()
			return
		"target2","target3","target5":
			select_stop(int(key.right(1)))
		"shift":
			shift=(shift+1)%book.data.variants.size()
		"voice0","voice1","voice2":
			note_site=int(key.right(1))
			note_back=page
			page="note"
		"notes":
			note_back=page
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
		"plan":
			if book.entry=="Pending" and (page=="board" or (page=="note" and note_back=="plan")):
				planning_note=""
				page="plan"
		"story_return":
			if page=="sources" and source_from_finale:
				source_from_finale=false
				page="tickets"
		"board","debrief","credits","sources","closing","letters","notebook":
			if key=="board" and saving_event:
				page="incident"
				saving_event=false
			else: page=key
		"present","inland","check":
			if campaign.active and (key!="present" or page!="border"): return
			pending=key
			wait=3.0
			page="wait"
			if campaign.active: action("skip")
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
						for id in book.ids("storage")+book.ids("yard"):
							hide_crate(id)
						if campaign.active: action("transfer")
				"inland":
					book.inland()
					if chosen_stop in [4,5]:
						if book.sites[2].access=="Open": chosen_stop=5
						else:
							chosen_stop=4
							next_request()
					page="inland_result"
				"check":
					book.verify()
					page="board"
		"transfer":
			if book.entry!="Cleared" or page!="storage":
				return
			book.transfer()
			truck.transform=route.frame(route.HANDOVER)
			player.position=truck.to_global(Vector3(2.2,.04,0))
			yaw=truck.rotation.y
			city.stream(city.point(truck.position),true)
			if chosen_stop not in route.SITES or not book.ids("truck",book.sites[route.SITES.find(chosen_stop)].kind):
				next_request()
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
			get_tree().change_scene_to_file("res://mission.tscn")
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
				plan_row=int(key.right(1))
				adjust(plan_row,1 if key.begins_with("add") else -1)
				ui.focus=0
			elif key in options:
				options[key]=not options[key]
				cfg.set_value("effects",key,options[key])
				cfg.save("user://settings.cfg")
			elif key.begins_with("source") and page=="sources":
				links.call(sources[int(key.right(1))][4])
	ui.queue_redraw()

func _input(e):
	if page=="tickets" and journal.input(self,e):
		get_tree().root.set_input_as_handled()
		return
	if city and page!="tickets" and city.mode not in ["shift","brief"]: return
	if page=="passage" and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		action("skip_ride")
		return
	if page=="loading_film" and e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		action("skip_film")
		return
	if city and e is InputEventKey and e.pressed and not e.echo:
		if page=="brief" and e.physical_keycode==KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			action("cancel_shift")
			return
		if page in ["","board"]:
			match e.physical_keycode:
				KEY_TAB:
					get_viewport().set_input_as_handled()
					city.show_shift_atlas()
					return
				KEY_I:
					city.graphics.stats=not city.graphics.stats
					return
				KEY_F3:
					city.graphics.cycle(city)
					tell("Graphics    /    "+city.graphics.NAMES[city.graphics.tier])
					return
				KEY_ENTER,KEY_KP_ENTER:
					if page=="" and not driving and not carried and not dolly:
						get_viewport().set_input_as_handled()
						if city.speaking_to>=0: city.listen()
						elif city.doorway: city.enter_room()
						if city.mode!="shift":
							ui.hide()
							city.ui.show()
						return
	if e is InputEventMouseMotion and page=="" and not driving and not overhead:
		yaw-=e.relative.x*.0032
		pitch=clampf(pitch-e.relative.y*.0028,-.95,.32)
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		if city: get_viewport().set_input_as_handled()
		ui.click(e.position)
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	var k=e.physical_keycode
	if city: get_viewport().set_input_as_handled()
	if page!="":
		if page=="passage":
			if k in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_SPACE,KEY_W]: action("skip_ride")
		elif page=="arrival" and campaign.active and k in [KEY_F,KEY_ESCAPE]:
			action("play")
		elif page=="leg" and k==KEY_W:
			action("drive_on")
		elif page=="loading_film":
			if k in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_SPACE]: action("skip_film")
		elif page=="plan" and k in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_MINUS,KEY_EQUAL,KEY_PLUS,KEY_KP_ADD,KEY_KP_SUBTRACT]:
			ui.focus=0
			if k in [KEY_UP,KEY_DOWN]:
				plan_row=posmod(plan_row+(1 if k==KEY_DOWN else -1),3)
			else:
				adjust(plan_row,-1 if k in [KEY_LEFT,KEY_MINUS,KEY_KP_SUBTRACT] else 1)
		elif (page=="handoff" or (campaign.active and page=="arrival" and give_count>0)) and k in [KEY_LEFT,KEY_RIGHT]:
			ui.focus=0
			action("give_less" if k==KEY_LEFT else "give_more")
		elif page=="handoff" and k==KEY_ESCAPE:
			action("play")
		elif page=="board" and k==KEY_J and campaign.can_ride(self) and (strapped or not book.ids("truck")):
			action("ride")
		elif page=="board" and k==KEY_P:
			action("plan")
		elif page in ["board","plan","note"] and k in [KEY_1,KEY_2,KEY_3]:
			if page!="note": note_back=page
			note_site=k-KEY_1
			page="note"
		elif k==KEY_ESCAPE and page=="note":
			page=note_back
		elif k==KEY_R:
			speech.replay()
		elif k==KEY_ESCAPE and page in ["replace_story","continue_old"]:
			action("story_cancel")
		elif k==KEY_ESCAPE and page=="story_book":
			action("return_to_start")
		elif k==KEY_ESCAPE and page=="sources" and source_from_finale:
			action("story_return")
		elif k==KEY_ESCAPE and page=="profile":
			action("saved")
		elif k==KEY_S and page=="board":
			action("save_shift")
		elif k==KEY_ESCAPE and page in ["plan","saved_shift","save_error","replace_shift"]:
			action("board")
		elif k==KEY_ESCAPE and page in ["settings","board","sources","credits"]:
			action({"settings":"back","board":"play","sources":"closing","credits":"closing"}[page])
		else:
			ui.keypress(k)
		return
	match k:
		KEY_V:
			if campaign.active and driving: campaign.hood_view=not campaign.hood_view
			else: overhead=not overhead
		KEY_M,KEY_ESCAPE,KEY_TAB:
			page="board"
		KEY_F:
			if not driving and campaign.can_continue(self) and site_here()==arrived: action("next_leg")
			else: drive_toggle()
		KEY_J:
			if campaign.active and driving: campaign.ride_with_adel(self)
		KEY_E:
			if not driving: interact()
		KEY_T:
			if not driving: toggle_straps()
		KEY_G:
			if not driving and carried.is_empty(): dolly=not dolly
		KEY_B:
			if dolly and not driving: interact(true)
		KEY_Q:
			if not driving: drop()
		KEY_DELETE,KEY_BACKSPACE:
			campaign.recover(self)
		KEY_R:
			for id in carried:
				held_angles[id]+=PI/2
		KEY_H:
			if not driving:
				if not book.ids("zone") and Manifest.available(self,site_here())>0: action("handoff")
				else: receipt()
		KEY_Z:
			if not driving:
				for id in bodies:
					if id not in carried:
						reset_crate(id)
				tell("Loose crates recovered. Manifest unchanged.")
