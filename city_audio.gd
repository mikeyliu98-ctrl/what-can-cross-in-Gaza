extends RefCounted

# The city and hospital share the offline Foley bank. Only audio players
# belong to a visit. The coastline and streets are the game's existing data.
const FOLEY=preload("res://hospital/audio/foley.res")
const SURF=preload("res://data/surf.res")
const QUIET=-62.
var clips={}
var drive=preload("res://driving_audio.gd").new()
var surf=AudioStreamPlayer.new()
var room_tone=AudioStreamPlayer.new()
var birds=AudioStreamPlayer3D.new()
var traffic=AudioStreamPlayer3D.new()
var rng=RandomNumberGenerator.new()
var surface_rng=RandomNumberGenerator.new()
var coast_range=INF
var lane=Vector2.INF
var direction=Vector2.ZERO
var pass_along=Vector2.ZERO
var next_car=8.
var next_bird=4.
var sampled=Vector2.INF
var check_in=0.
var step_position=Vector2.INF
var heel=false
var metres=0.
var last_step_time=-1.

func horn(city)->bool:
	return drive.horn(city)

func setup(city):
	drive.setup(city)
	rng.seed=1841
	for i in FOLEY.clip_count:
		clips[FOLEY.get_clip_name(i)]=FOLEY.get_clip_stream(i)
	city.wind.stream=clips.air
	city.wind.volume_db=QUIET
	city.foot.stream=clips.road
	city.foot.volume_db=-17.
	surf.stream=SURF
	room_tone.stream=clips.vent
	for source in [surf,room_tone,birds,traffic]:
		source.volume_db=QUIET
		city.add_child(source)
	birds.stream=clips.sparrow
	birds.unit_size=8.
	birds.max_distance=38.
	birds.max_db=-19.
	traffic.stream=clips.street
	traffic.unit_size=18.
	traffic.max_distance=67.
	traffic.max_db=-21.

# The last vertex closes the sea polygon offshore. Only the shoreline can
# be heard. Refresh after movement, never scan the whole map for a sound.
func sample(city,p):
	if sampled.distance_squared_to(p)>60.*60.:
		traffic.stop()
		birds.stop()
		next_car=rng.randf_range(4.,12.)
		next_bird=rng.randf_range(3.,7.)
	sampled=p
	var nearest=INF
	for i in range(1,city.water.size()-1):
		var q=Geometry2D.get_closest_point_to_segment(p,city.water[i-1],city.water[i])
		nearest=minf(nearest,p.distance_squared_to(q))
	coast_range=sqrt(nearest)
	# Keep occasional traffic on a distant road. Never stage a car sound
	# passing through the player on their own stretch of pavement.
	lane=Vector2.INF
	var best=47.*47.
	for tile in city.nearby_roads:
		if city.tile_distance(tile,p)>48.: continue
		for row in city.nearby_roads[tile]:
			if row[0]<8: continue
			var a=Vector2(row[1],row[2])
			var b=Vector2(row[3],row[4])
			var q=Geometry2D.get_closest_point_to_segment(p,a,b)
			var d=p.distance_squared_to(q)
			if d>22.*22. and d<best and a.distance_squared_to(b)>22.*22.:
				best=d
				lane=q
				direction=a.direction_to(b)

func surface(city,p):
	# The highest road quad wins at intersections. Use Block.street's
	# deterministic sand/asphalt roll without perturbing scenery or events.
	var winner=[]
	var width=0.
	for tile in city.nearby_roads:
		if city.tile_distance(tile,p)>10.: continue
		for row in city.nearby_roads[tile]:
			if row[0]<=width: continue
			var a=Vector2(row[1],row[2])
			var b=Vector2(row[3],row[4])
			if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,a,b))<row[0]*row[0]*.25:
				width=row[0]
				winner=row
	if width>=8.: return "road"
	if city.Block.old_city(p): return "tile"
	if width<=4.: return "grit"
	surface_rng.seed=hash(winner)+11
	if width>=6. and surface_rng.randf()<.7: return "road"
	return "road" if surface_rng.randf()<.5 else "grit"

func step(city,pace):
	# Use distance travelled so pushing against a wall doesn't make footsteps.
	var p=city.point(city.player.position)
	var walked=step_position.distance_to(p)
	step_position=p
	if walked>1.5 or city.time-last_step_time>.25: metres=0.
	else: metres+=walked
	last_step_time=city.time
	var running=pace>4.
	var stride=1.38 if running else clampf(.54+pace*.11,.69,.97)
	if metres<stride: return
	metres=fmod(metres,stride)
	heel=not heel
	var clip=clips[surface(city,p)]
	if city.foot.stream!=clip: city.foot.stream=clip
	city.foot.pitch_scale=rng.randf_range(.92,1.02)+(.06 if heel else 0.)
	city.foot.volume_db=rng.randf_range(-18.,-16.5)+(2. if running else 0.)
	city.foot.play()

func enter(city):
	metres=0.
	step_position=Vector2.INF
	city.foot.stream=clips.tile
	var indoors=clips.water if city.room.kind=="bath" else clips.vent
	if room_tone.stream!=indoors:
		room_tone.stream=indoors
		room_tone.volume_db=QUIET
	city.foot.volume_db=-24. if city.room.kind in ["hashim","omari"] else -18.
	traffic.stop()
	birds.stop()

func fade(source,db,dt):
	var goal=maxf(QUIET,db)
	if source.volume_db!=goal:
		source.volume_db=move_toward(source.volume_db,goal,dt*(70. if goal>=source.volume_db else 92.))
	if source.volume_db<=QUIET:
		if source.playing: source.stop()
	elif not source.playing:
		source.play()

func update(city,dt):
	var indoors=city.room!=null
	var paused=city.mode in ["map","brief","memory","note"] or (city.mode=="shift" and city.shift_game.page!="")
	var talking=drive.speaking(city) or city.mode=="talk" or (indoors and city.room.speaking>=0)
	var avatar=city.truck if city.mounted else city.player
	var p=city.point(avatar.position)
	if not paused:
		check_in-=dt
		if sampled.distance_squared_to(p)>60.*60. or (check_in<=0 and sampled.distance_squared_to(p)>4.):
			check_in=.36
			sample(city,p)
	drive.update(city,p,coast_range,dt,paused,talking)
	var loss=7. if talking else 0.
	if paused: loss=56.
	elif city.mounted: loss+=5.
	var cover=0.
	var room_db=QUIET
	if indoors:
		match city.room.kind:
			"hashim": cover=3.
			"market": cover=8.
			"bath":
				cover=19.
				# Water in the central basin carries through the domed room.
				room_db=-26.-smoothstep(2.,6.,city.point(city.room.eye).length())*11.
			_:
				cover=10. if city.room.hole!=null else 19.
				if not city.world.wartime and city.room.kind in ["home","shop","lobby","hall"]: room_db=-28.
	var night=city.daylight==3
	# Slow variations keep the short air bed out of sync with the surf.
	var breeze=sin(city.time*.46)+.45*sin(city.time*.79)
	fade(city.wind,(-23. if night else -20.)+breeze-cover-loss,dt)
	fade(room_tone,room_db-loss,dt)
	var swell=1.-smoothstep(6.,175.,coast_range)
	fade(surf,-18.+linear_to_db(maxf(.001,swell))-cover-loss,dt)
	if indoors or paused or talking:
		if traffic.playing: traffic.stop()
		if birds.playing: birds.stop()
		return
	if night:
		if birds.playing: birds.stop()
	else:
		next_bird-=dt
		if next_bird<=0.:
			next_bird=rng.randf_range(9.,19.)*(1.55 if city.daylight==2 else 1.)
			var offset=Vector2.from_angle(rng.randf_range(-PI,PI))*rng.randf_range(6.,12.)
			birds.position=city.pos(p+offset,5.6)
			birds.volume_db=-21.-loss
			birds.pitch_scale=rng.randf_range(.75,1.11)
			birds.play()
	if city.world.wartime or city.mounted:
		if traffic.playing: traffic.stop()
		return
	next_car-=dt
	if next_car<=0. and lane.is_finite():
		next_car=rng.randf_range(17.,31.)*(1.8 if night else 1.)
		pass_along=direction
		traffic.position=city.pos(lane-pass_along*10.,1.)
		traffic.volume_db=-27. if night else -23.
		traffic.pitch_scale=rng.randf_range(.83,1.06)
		traffic.play()
	if traffic.playing:
		traffic.position+=city.pos(pass_along)*dt*8.

func stop():
	drive.stop()
	for source in [surf,room_tone,birds,traffic]:
		source.stop()
