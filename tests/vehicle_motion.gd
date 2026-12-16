extends SceneTree

# The road tests drive the whole route using real keyboard input. This one
# exercises fixed physics timesteps directly, including a slow 10 Hz tick.
const Motion=preload("res://vehicle_motion.gd")
var checks=0
var failures=0

class Street:
	var world=preload("res://yard.gd").new()
	var truck
	var nearby_roads={}
	func point(p): return Vector2(p.x,p.z)
	func tile_distance(_k,_p): return 0.

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
	return ok

func start(rate,kg,surface):
	var m=Motion.new()
	m.surface=surface
	for i in rate:
		m.advance(1./rate,m.speed,1.,false,0.,kg,Motion.STORY)
	return m.speed

func stop(rate,kg,surface):
	var m=Motion.new()
	m.speed=14.5
	m.surface=surface
	var distance=0.
	for i in rate*3:
		m.advance(1./rate,m.speed,1.,true,0.,kg,Motion.STORY)
		distance+=m.speed/rate
		if m.speed==0.: break
	check(m.braking and m.speed==0. and m.gear==0,"Brake holds against throttle")
	return distance

func dynamics(rate):
	var dt=1./rate
	var empty=start(rate,0.,"paved")
	var loaded=start(rate,152.,"paved")
	var damaged=start(rate,152.,"damaged")
	var grit=start(rate,152.,"rough")
	check(empty>loaded and loaded>grit and grit>damaged,"Load, grit and damage affect traction")
	var short_stop=stop(rate,0.,"paved")
	var long_stop=stop(rate,152.,"paved")
	var crossing=stop(rate,176.,"damaged")
	check(short_stop<long_stop and long_stop<crossing,"A loaded truck needs more braking distance")
	check(crossing<12.,"Even the heaviest load fits the crossing assist budget")
	var m=Motion.new()
	var gears=[]
	var torque_cut=false
	var peak=0.
	var roll=0.
	var forward=true
	for i in rate*7:
		var turn=m.advance(dt,m.speed,1.,false,1.,152.,Motion.STORY)
		if m.gear not in gears: gears.append(m.gear)
		torque_cut=torque_cut or m.shifting
		peak=maxf(peak,m.rpm)
		roll=maxf(roll,absf(m.roll))
		if turn<=0.: forward=false
	check(forward,"Steer left while driving forward")
	check(gears==[1,2,3,4] and torque_cut and not m.shifting,"Automatic shifts under power")
	check(m.speed==14.5 and peak>2300. and peak<=3450.,"Bounded revs at cruise")
	check(roll>.01 and roll<.06 and m.camera_roll()<0.,"Cornering rolls the cab outwards")
	var passed_zero=false
	var backward=true
	for i in rate*5:
		var yaw=m.advance(dt,m.speed,-1.,false,1.,152.,Motion.STORY)
		if m.speed==0.: passed_zero=true
		if m.speed<0. and yaw>=0.: backward=false
	check(backward,"Steering reverses when backing up")
	check(passed_zero and m.gear==-1 and is_equal_approx(m.speed,-4.8),"Brake through neutral into low reverse")
	for i in rate*5:
		m.advance(dt,m.speed,0.,false,0.,152.,Motion.STORY)
	check(m.speed==0. and m.gear==0 and m.steer==0. and m.camera_offset().length()<.0001,"Truck settles at rest")

func street():
	var c=Street.new()
	root.add_child(c.world)
	c.truck=c.world.truck()
	var archive=ZIPReader.new()
	if not check(archive.open("res://data/city.zip")==OK,"Load city roads"): return
	# A marked section of the grocery approach is present in both eras.
	var data=JSON.parse_string(archive.read_file("1_3").get_string_from_utf8())
	archive.close()
	c.nearby_roads[Vector2i(1,3)]=data[0]
	var m=Motion.new()
	c.truck.position=Vector3(204.,0.,496.)
	m.sample(c,true)
	check(m.surface=="paved","Original asphalt at the market")
	c.world.wartime=true
	m.sample(c,true)
	check(m.surface=="damaged","Apply the mapped damage when changing eras in place")
	c.truck.position=Vector3(77.,0.,77.)
	m.sample(c,true)
	check(m.surface=="rough","Off-road ground has rolling resistance")
	var pane
	var shape
	for child in c.truck.get_children():
		if child is MeshInstance3D and child.position.is_equal_approx(Vector3(0,2.38,-2.62)): pane=child
		if child is CollisionShape3D: shape=child
	if not check(pane and shape,"Find a real cab window and collision"): return
	var original=pane.transform
	var pose=c.truck.transform
	var collision=shape.transform
	for i in 60:
		m.advance(1./60.,m.speed,1.,false,1.,56.,Motion.CITY)
		m.present(c,m.speed)
	check(not original.is_equal_approx(pane.transform) and not m.camera_offset().is_zero_approx(),"Cab and camera react to the road")
	check(c.truck.transform==pose and shape.transform==collision,"Suspension leaves the truck's physics and saved pose untouched")
	m.sample(c,false)
	check(m.camera_offset()==Vector3.ZERO and m.camera_roll()==0.,"Reduced motion suppresses both camera channels")
	m.advance(1./60.,m.speed,0.,true,0.,56.,Motion.CITY)
	m.present(c,0.)
	check(m.speed==0. and m.gear==0 and c.world.brake_lenses.emission_enabled,"Physical stop overrides the simulation")
	m.park()
	check(pane.transform==original and m.rpm==Motion.IDLE and m.pitch==0. and m.roll==0. and m.heave==0.,"Reset cab and glass before the next scene")
	check(not m.active and not c.world.brake_lenses.emission_enabled and m.load_kg==0.,"Parked truck releases brake lights and transient payload")
	c.world.free()

func loads():
	var partner=load("res://partner_drive.gd").new()
	var bread=load("res://bread_load.gd").new()
	partner.cargo=bread
	for i in 2:
		var pallet=Node3D.new()
		bread.add_child(pallet)
		bread.pallets.append(pallet)
	var full=partner.payload_kg()
	bread.pallets[0].hide()
	check(full>0. and partner.payload_kg()==full*.5,"Second leg carries just the remaining bread")
	bread.pallets[1].hide()
	check(partner.payload_kg()==0.,"No bread remains after both handoffs")
	bread.free()
	var ride=load("res://ride_load.gd").new()
	partner.cargo=ride
	ride.kind="pickup"
	var departing=partner.payload_kg()
	ride.kind="return"
	check(partner.payload_kg()>departing,"The cook and work bag add weight on the return trip")
	ride.free()

func run():
	for rate in [10,30,60]: dynamics(rate)
	street()
	loads()
	print("Vehicle motion checks ",checks," failures ",failures)
	quit(1 if failures else 0)
