extends RefCounted

# A single mixer for free driving, partner deliveries and dispatch. The
# vehicle is authoritative even when braking or recovering off the route.
const BANK=preload("res://data/driving.res")
const SILENCE=-65.
const ROAD=["diesel","intake","fan","reverse","paved","rough","damaged","rattle"]
const BEDS=["market","fabric","night"]
const SHORT=["horn","brake","shift"]
const SPOTS={"market":"crates","cart":"crates","mend":"crates","tea":"cups","sack":"crates"}
var streams={}
var players={}
var street=AudioStreamPlayer3D.new()
var rng=RandomNumberGenerator.new()
var horn_delay=0.
var next_event=2.
var last_position=Vector2.INF
var pressure=false
var gear=0
var duck=0.
var sudden=true
var quiet=false
var previous_speed=0.

func setup(c):
	var config=ConfigFile.new()
	config.load("user://settings.cfg")
	sudden=config.get_value("effects","Sudden sounds",true)
	quiet=config.get_value("effects","Quiet drive",false)
	rng.seed=6157
	for i in BANK.clip_count:
		streams[BANK.get_clip_name(i)]=BANK.get_clip_stream(i)
	for key in ROAD+BEDS+SHORT:
		var player=c.engine if key=="diesel" else AudioStreamPlayer.new()
		if player!=c.engine: c.add_child(player)
		players[key]=player
		player.stream=streams[key]
		player.volume_db=SILENCE
	street.max_distance=39.
	street.unit_size=8.
	street.max_db=-17.
	c.add_child(street)

func preferences(c):
	if c.shift_game:
		sudden=c.shift_game.options["Sudden sounds"]
		quiet=c.shift_game.options["Quiet drive"]

func speaking(c):
	if c.speech.playing: return true
	if c.shift_game and (c.shift_game.speech.playing or c.shift_game.street_story.time_left>0.): return true
	return c.street.voice.time_left>0.

func horn(c)->bool:
	preferences(c)
	if not c.mounted or not sudden or horn_delay>0. or c.mode not in ["","shift"]: return false
	if c.mode=="shift" and c.shift_game.page!="": return false
	if speaking(c): return false
	players.horn.volume_db=-18. if quiet else -11.
	players.horn.play()
	horn_delay=.88
	return true

func layer(key,dt,db,pitch=1.):
	var player=players[key]
	var target=maxf(SILENCE,db)
	if target==SILENCE and not player.playing: return
	if not player.playing:
		player.volume_db=maxf(SILENCE,target-19.)
		player.pitch_scale=pitch
		player.play()
	else:
		player.pitch_scale=lerpf(player.pitch_scale,pitch,1.-exp(-dt*36.))
	player.volume_db=move_toward(player.volume_db,target,dt*138.)
	if player.volume_db<=SILENCE: player.stop()

func silence(keys):
	for key in keys:
		var player=players[key]
		if player.playing: player.stop()
		player.volume_db=SILENCE

func stop():
	if players.is_empty(): return
	silence(players)
	street.stop()
	reset_truck()
	last_position=Vector2.INF
	duck=0.

func reset_truck():
	gear=0
	pressure=false
	previous_speed=0.

func truck(c,dt,talking):
	var v=c.vehicle
	var speed=absf(v.speed)
	var freight=clampf(v.load_kg/165.,0.,1.)
	var effort=absf(v.throttle) if not v.shifting and not v.braking else 0.
	var pace=clampf(speed/15.,0.,1.)
	# Both recordings share the firing order of a 1,800 rpm diesel. Never
	# fake the gear change with a second lookup based on road speed.
	var pitch=clampf(v.rpm/1800.,.4,1.96)
	var loss=duck+(5. if quiet else 0.)
	var power=effort*(4.+freight*3.5)
	layer("diesel",dt,-17.+power*.63+pace*1.6-loss,pitch)
	layer("intake",dt,-32.+power*1.73+pace*2.-loss,pitch)
	layer("fan",dt,-36.+effort*6.+pace*6.-loss,.71+pitch*.29)
	var tire=.61+pace*.77
	var moving=linear_to_db(maxf(.001,smoothstep(.04,4.,speed)))
	var road=-25.+pace*6.+absf(v.steer)*pace*3.+moving-loss
	layer("paved",dt,road-(5. if v.surface=="rough" else 0.),tire)
	layer("rough",dt,road+3. if v.surface=="rough" else SILENCE,tire)
	layer("damaged",dt,road+5. if v.surface=="damaged" else SILENCE,tire)
	var loose=freight*11.+(8. if v.surface!="paved" else 0.)
	layer("rattle",dt,road-19.+loose if freight>.02 else SILENCE,tire)
	layer("reverse",dt,-28.+moving-loss if v.gear<0 else SILENCE,.48+minf(speed,6.)*.159)
	# A brief air release when a moving vehicle finishes braking. Pressing
	# the pedal while parked or holding it down cannot repeat the sound.
	if v.braking and maxf(speed,previous_speed)>1.1: pressure=true
	var release=pressure and (speed<.34 or not v.braking)
	if release: pressure=false
	if sudden and not talking and not quiet:
		if release:
			players.brake.volume_db=-21.
			players.brake.play()
		if v.shifting and v.gear!=gear and gear>0 and not players.shift.playing:
			players.shift.volume_db=-23.
			players.shift.play()
	gear=v.gear
	previous_speed=speed

# Only use corners that really streamed in. The tea stall, cart and
# crates stay fixed in space when the listener turns away or drives past.
func neighbourhood(c,p,coast,dt,talking):
	var night=c.daylight==3
	var crowd=0.
	var source=Vector2.INF
	var kind=""
	var radius=27.*27.
	if not night:
		for id in c.district_life.active:
			var spot=c.district_life.spots[id]
			var d=p.distance_squared_to(spot.center)
			crowd+=1.-smoothstep(20.,50.,sqrt(d))
			if d<radius and SPOTS.has(spot.kind):
				source=spot.center
				radius=d
				kind=SPOTS[spot.kind]
	var cover=duck+(6. if c.mounted else 0.)+(4. if quiet else 0.)
	layer("market",dt,-22.+linear_to_db(clampf(crowd/2.5,.001,1.))-cover)
	layer("fabric",dt,-32.+sin(c.time*.51)-cover if crowd>.2 else SILENCE,.98)
	layer("night",dt,-28.-cover if night else SILENCE)
	if last_position.distance_squared_to(p)>60.*60.:
		street.stop()
		next_event=2.
	last_position=p
	if night or talking or not sudden or quiet:
		street.stop()
		return
	next_event-=dt
	if next_event>0.: return
	if kind=="":
		if coast<44.:
			kind="rigging"
		elif crowd>.5:
			kind="dove"
		else:
			next_event=1.
			return
		source=p+Vector2.from_angle(rng.randf_range(-PI,PI))*10.
	next_event=rng.randf_range(6.,12.)
	street.position=c.pos(source,1.15 if kind!="dove" else 4.7)
	street.stream=streams[kind]
	street.volume_db=-17.-cover
	street.pitch_scale=rng.randf_range(.89,1.09)
	street.play()

func update(c,p,coast,dt,paused,talking):
	horn_delay=maxf(0.,horn_delay-dt)
	if paused or c.room!=null:
		if last_position.is_finite() or players.horn.playing: stop()
		return
	preferences(c)
	duck=move_toward(duck,12. if talking else 0.,dt*(185. if talking else 23.))
	if not sudden or talking: silence(SHORT)
	if c.mounted:
		truck(c,dt,talking)
	elif players.diesel.playing or players.horn.playing:
		silence(ROAD)
		silence(SHORT)
		reset_truck()
	neighbourhood(c,p,coast,dt,talking)
