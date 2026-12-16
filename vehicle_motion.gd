extends RefCounted

# One transient driveline per city. The caller owns collision, route costs
# and checkpoints. Input and assisted stops can therefore override speed at
# any tick without a second velocity being integrated behind the scenes.
enum {CITY, LOCAL, STORY}
const Block=preload("res://block.gd")
const IDLE=765.
const UPSHIFT=[0.,3.8,7.3,11.2,16.]
const TORQUE=[1.,1.09,1.04,.98,.91]
var speed=0.            # metres per second, negative in reverse
var throttle=0.
var braking=false
var steer=0.            # positive turns left, as in campaign_drive
var gear=0
var rpm=IDLE
var shifting=false
var active=false
var load_kg=0.
var surface="paved"
var pitch=0.
var roll=0.
var heave=0.
var _shift_left=0.
var _travel=0.
var _spring=Vector3.ZERO
var _rate=Vector3.ZERO
var _sample_at=Vector2.INF
var _wartime=false
var _damage_level=0.
var _rng=RandomNumberGenerator.new()
var _camera_motion=true
var _body
var _brake_lenses
var _window
var _panels=[]
var _rest=[]
var _at_rest=true

# Match Block.street's highest road quad, including the small overlap at
# junctions. Only scan resident rows, at most once per 1.25 metres. The
# damage index also works on baked blocks which skip Block.build_slice.
func sample(c,enable_motion:bool):
	_camera_motion=enable_motion
	var p=c.point(c.truck.position)
	if _wartime==c.world.wartime and _sample_at.distance_squared_to(p)<1.5625: return
	_sample_at=p
	_wartime=c.world.wartime
	var winner=[]
	var tile=Vector2i.ZERO
	var index=-1
	var width=0.
	for k in c.nearby_roads:
		# Rows are indexed by midpoint. Some long quads in city.zip
		# stretch almost 24 m beyond the edge of their home tile.
		if c.tile_distance(k,p)>24.: continue
		var rows=c.nearby_roads[k]
		for i in rows.size():
			var row=rows[i]
			if row[0]<=width: continue
			var a=Vector2(row[1],row[2])
			var b=Vector2(row[3],row[4])
			var length=a.distance_to(b)
			if length<.001: continue
			var axis=(b-a)/length
			var along=axis.dot(p-a)
			var extra=minf(row[0]*.44,1.9)
			if along < -extra or along>length+extra: continue
			if absf(axis.cross(p-a))>row[0]*.5: continue
			winner=row
			width=row[0]
			tile=k
			index=i
	surface="rough"
	_damage_level=0.
	if winner.is_empty(): return
	if _wartime:
		if Block.damage_db==null:
			Block.damage_db=JSON.parse_string(FileAccess.get_file_as_string("res://data/damage.json"))
		var damage=Block.damage_db.get("%d_%d"%[tile.x,tile.y],{}).get("r",{})
		_damage_level=damage.get(str(index),0)
		if _damage_level>0.:
			surface="damaged"
			return
	var mid=Vector2(winner[1]+winner[3],winner[2]+winner[4])*.5
	_rng.seed=hash(winner)+11
	if width>=8. or Block.old_city(mid) or (width>=6. and _rng.randf()<.7) or (width>4. and _rng.randf()<.5):
		surface="paved"

func _transmission(dt):
	var v=absf(speed)
	var prior=gear
	_shift_left=maxf(0.,_shift_left-dt)
	if v<.02:
		gear=0
	elif speed<0.:
		gear=-1
	else:
		gear=maxi(1,gear)
		# Separate up/down thresholds keep a steady key tap near a bend
		# from changing gear on every frame.
		while gear<4 and v>=UPSHIFT[gear]: gear+=1
		while gear>1 and v<UPSHIFT[gear-1]-.85: gear-=1
	if gear<=0: _shift_left=0.
	elif prior>0 and gear!=prior: _shift_left=.19
	shifting=_shift_left>0.
	var limit=6. if gear<0 else UPSHIFT[maxi(1,gear)]
	var target=maxf(IDLE,v/limit*2930.)+absf(throttle)*220.
	if shifting: target-=270.
	rpm=lerpf(rpm,clampf(target,IDLE,3450.),1.-exp(-dt*(9. if target>rpm else 6.)))

# Return the requested yaw delta. The existing swept collision and parking
# checks still decide how much of this motion is possible.
func advance(dt,previous,gas,brake,wheel,weight,mode):
	active=true
	load_kg=maxf(weight,0.)
	var city=mode==CITY
	var story=mode==STORY
	var damage=surface=="damaged"
	var rough=surface=="rough"
	var grip=.88 if damage else (.93 if rough else 1.)
	var inertia=1.+load_kg/(560. if city else 200.)
	var limit=15. if city else (14.5 if story else 9.5)
	if gas<0.: limit=6. if city else (4.8 if story else 9.5)
	var previous_speed=float(previous)
	# Opposite pedal first brakes to a real stop, then engages reverse.
	braking=brake or gas*previous_speed<0.
	throttle=0. if braking else gas
	var acceleration=4.1 if city else (5.2 if story else 4.5)
	if braking:
		acceleration=(17. if story else 14.)/inertia
		# The pedestrian crossing assist assumes at least 8.8 m/s².
		if story: acceleration=maxf(9.,acceleration*grip)
		elif city: acceleration=maxf(11.,acceleration*grip)
	elif gas==0.:
		acceleration=(4.1 if city else (3.1 if story else 3.4))/inertia
		acceleration+=.85 if rough else (.48 if damage else 0.)
	else:
		acceleration*=grip*TORQUE[maxi(gear,1)]/inertia
		if shifting: acceleration*=.64
	speed=move_toward(previous_speed,throttle*limit,dt*acceleration)
	_transmission(dt)
	var slow=clampf((absf(speed)-5.)/9.,0.,1.)
	var ratio=lerpf(1.43,.78,slow) if city else 1.14
	if story: ratio=lerpf(1.16,.60,slow)
	var response=(6.4 if wheel else 9.) if story else (20. if wheel else 26.)
	steer=move_toward(steer,wheel,dt*response)
	var yaw=steer*clampf(speed/3.,-1.,1.)*ratio
	yaw*=lerpf(1.,grip,slow)/(1.+load_kg*.0003*slow)
	_suspension(dt,(speed-previous_speed)/dt,yaw*speed)
	return yaw*dt

func _suspension(dt,acceleration,lateral):
	# A spatial road profile traversed by two axles. Stationary trucks do
	# not bob. The spring carries weight transfer through the gear change.
	_travel=fposmod(_travel+speed*dt,TAU*100.)
	var bump=.018+.0045*_damage_level if surface=="damaged" else (.017 if surface=="rough" else .003)
	bump*=minf(1.,absf(speed)*.35)
	var front=(sin(_travel*1.72)+sin(_travel*3.09)*.44)*bump
	var rear=sin((_travel-4.32)*1.72)*bump
	var target=Vector3(clampf(acceleration*.003,-.032,.024)+(front-rear)/4.32,
			clampf(-lateral*(.004+load_kg*.000009),-.048,.048),(front+rear)*.5)
	# Substeps keep the same damping on a 10 Hz frame as at 60 Hz.
	var count=maxi(1,ceili(dt*120.))
	var h=dt/count
	for i in count:
		_rate+=((target-_spring)*205.-_rate*20.)*h
		_spring+=_rate*h
	pitch=_spring.x
	roll=_spring.y
	heave=_spring.z

func camera_offset():
	if not _camera_motion: return Vector3.ZERO
	return Vector3(roll*1.6,heave*.63+pitch*.45,pitch*2.7)

func camera_roll():
	return roll*.32 if _camera_motion else 0.

func present(c,actual):
	if actual==0. and speed!=0.:
		gear=0
		_shift_left=0.
		shifting=false
	speed=actual
	c.world.brake_lenses.emission_enabled=braking
	if _body!=c.truck:
		_body=c.truck
		_brake_lenses=c.world.brake_lenses
		_window=null
		_panels.clear()
		_rest.clear()
		# Only the sprung cab, never collision shapes, tyres, loose crates
		# or the flatbed. Keep the original child layout for the passenger.
		for child in _body.get_children():
			if child is MeshInstance3D and child.position.z<=-1.6 and not child.mesh is CylinderMesh:
				_panels.append(child)
				_rest.append(child.transform)
				if child.position.is_equal_approx(Vector3(0,2.38,-2.62)): _window=child
	# The seated cook replaces the glazing with a single mesh that also
	# spans the flatbed. Keep the two aligned for this particular shot.
	if (_window and not _window.visible) or _spring.length_squared()<.00000001:
		_rest_pose()
		return
	var pivot=Vector3(0.,.94,-2.62)
	var basis=Basis(Vector3.RIGHT,pitch)*Basis(Vector3.BACK,roll)
	var pose=Transform3D(basis,pivot+Vector3.UP*heave-basis*pivot)
	for i in _panels.size(): _panels[i].transform=pose*_rest[i]
	_at_rest=false

func _rest_pose():
	if _at_rest: return
	for i in _panels.size(): _panels[i].transform=_rest[i]
	_at_rest=true

func park():
	active=false
	load_kg=0.
	if _brake_lenses: _brake_lenses.emission_enabled=false
	speed=0.
	gear=0
	rpm=IDLE
	braking=false
	throttle=0.
	steer=0.
	shifting=false
	_shift_left=0.
	_travel=0.
	_sample_at=Vector2.INF
	_spring=Vector3.ZERO
	_rate=Vector3.ZERO
	pitch=0.
	roll=0.
	heave=0.
	_rest_pose()
