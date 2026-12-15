extends Node3D
# A small, deterministic, offline Foley bank. Direction and distance come
# from the active camera. The offline generator packs all thirteen clips into one QOA bank.
const BANK=preload("res://hospital/audio/foley.res")
const STONE=0
const TILE=1
const ROAD=2
const LIP=Vector3(-.979,.79,-33.12)
var rng=RandomNumberGenerator.new()
var conversation=false
var wind=AudioStreamPlayer.new()
var room=AudioStreamPlayer.new()
var steps=AudioStreamPlayer.new()
var shutter=AudioStreamPlayer.new()
var bird=AudioStreamPlayer3D.new()
var fountain=AudioStreamPlayer3D.new()
var lane=AudioStreamPlayer3D.new()
var visitor=AudioStreamPlayer3D.new()
var desk=AudioStreamPlayer3D.new()
var broom=AudioStreamPlayer3D.new()
var rustle
var bottles
var door
var footfalls=[]
var next_bird=2.
var next_car=1.6
var next_sweep=0.
var handling={"pharmacist":false,"receptionist":false,"nurse":false}
var step_m=0.
var heel=false
var still=0.
var answered=false
var outside=1.

func _ready():
	rng.seed=1882
	var clips={}
	for i in BANK.clip_count:
		clips[BANK.get_clip_name(i)]=BANK.get_clip_stream(i)
	for source in [wind,room,steps,shutter,bird,fountain,lane,visitor,desk,broom]:
		add_child(source)
	for source in [visitor,desk,broom]:
		source.unit_size=2.6
		source.max_distance=8.5
		source.volume_db=-16.
	door=clips.motor
	bird.stream=clips.sparrow
	bird.unit_size=7.
	bird.volume_db=-18.
	fountain.stream=clips.water
	fountain.position=Vector3(0,.82,-35)
	fountain.max_distance=17.
	fountain.unit_size=3.
	fountain.volume_db=-13.
	fountain.play()
	wind.volume_db=-20.
	wind.stream=clips.air
	wind.play()
	room.volume_db=-65.
	room.stream=clips.vent
	room.play()
	lane.stream=clips.street
	lane.unit_size=23.
	lane.max_distance=58.
	lane.volume_db=-16.
	broom.stream=clips.sweep
	broom.volume_db=-14.
	rustle=clips.paper
	bottles=clips.vials
	footfalls=[clips.grit,clips.tile,clips.road]
	shutter.volume_db=-13.
	shutter.stream=clips.shutter

func update(p,indoors,walked,dt):
	# A short crossfade measures the door threshold from the avatar, so
	# the camera can move through the doorway without changing the mix.
	outside=move_toward(outside,0. if indoors else 1.,dt*1.35)
	var duck=-7. if conversation else 0.
	wind.volume_db=move_toward(wind.volume_db,lerpf(-48.,-20.,outside)+duck,dt*38.)
	room.volume_db=move_toward(room.volume_db,lerpf(-24.,-61.,outside)+duck,dt*51.)
	fountain.volume_db=move_toward(fountain.volume_db,lerpf(-35.,-12.,outside)+duck,dt*32.)
	lane.volume_db=move_toward(lane.volume_db,lerpf(-40.,-16.,outside)+duck,dt*32.)
	next_car-=dt
	if next_car<=0. and p.z>7.:
		next_car=rng.randf_range(10.,23.)
		lane.position=Vector3(42. if p.x>0. else -42.,1.,23.)
		lane.pitch_scale=rng.randf_range(.83,1.08)
		lane.play()
	still=still+dt if walked<.001 else 0.
	next_bird-=dt
	if p.distance_squared_to(LIP)>47. or still==0.:
		answered=false
	elif still>2.8 and not answered and not conversation:
		# A little reward for following Abu Nabil's advice at the fountain.
		bird.position=LIP
		bird.pitch_scale=.88
		bird.play()
		answered=true
		next_bird=6.
	if next_bird<=0. and not indoors and not conversation:
		next_bird=rng.randf_range(4.,10.)
		bird.position=p+Vector3(rng.randf_range(-10,10),6.,rng.randf_range(-6.,6.))
		bird.pitch_scale=rng.randf_range(.74,1.08)
		bird.play()
	step_m+=walked
	var running=walked>dt*3.1
	var stride=1.07 if running else .765
	if step_m>=stride:
		step_m=fmod(step_m,stride)
		heel=not heel
		var surface=TILE if indoors else (ROAD if p.z>19. and p.z<27. else STONE)
		steps.stream=footfalls[surface]
		steps.volume_db=rng.randf_range(-16.5,-15.)+(3. if running else 0.)
		steps.pitch_scale=rng.randf_range(.925,1.04)+(.06 if heel else 0.)
		steps.play()

func pass_by(where,indoor):
	if conversation: return
	visitor.position=where+Vector3.UP*.1
	visitor.stream=footfalls[TILE if indoor else STONE]
	visitor.pitch_scale=rng.randf_range(.89,1.14)
	visitor.play()

func staff_foley(actors,here,dt):
	# Play only when a hand actually reaches for a packet or folder. Reaching
	# across a counter is interrupted when its worker turns to a visitor.
	for id in handling:
		var worker=actors[id]
		var active=worker.task_blend>.61
		if active and not handling[id] and not conversation and worker.position.distance_squared_to(here)<48.:
			desk.position=worker.position+Vector3(0,1.07,.67)
			desk.pitch_scale=rng.randf_range(.87,1.16)
			desk.stream=bottles if id=="pharmacist" else rustle
			desk.play()
		handling[id]=active
	next_sweep-=dt
	var gardener=actors.gardener
	if next_sweep<=0. and not conversation and gardener.sweeping>.64 and gardener.position.distance_squared_to(here)<49.:
		next_sweep=rng.randf_range(.85,1.28)
		broom.position=to_local(gardener.brush.global_position)
		broom.pitch_scale=rng.randf_range(.89,1.05)
		broom.play()
