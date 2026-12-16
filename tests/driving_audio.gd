extends SceneTree

const Mix=preload("res://driving_audio.gd")
const Vehicle=preload("res://vehicle_motion.gd")
var checks=0
var failures=0
var mix=Mix.new()
var here=Vector2(325.,614.)

class Visit extends Node:
	var vehicle=Vehicle.new()
	var engine=AudioStreamPlayer.new()
	var mode=""
	var mounted=false
	var room=null
	var shift_game=null
	var speech={"playing":false}
	var street={"voice":{"time_left":0.}}
	var daylight=0
	var time=0.
	var district_life={"active":{},"spots":[]}

	func pos(p,h=0.): return Vector3(p.x,h,p.y)

var c=Visit.new()

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func tick(frames=36):
	for i in frames:
		c.time+=1./60.
		mix.update(c,here,300.,1./60.,false,mix.speaking(c))

func bank():
	check(mix.streams.size()==18,"18 independently addressable Foley clips")
	for key in mix.streams:
		var clip=mix.streams[key]
		var looped=key in mix.ROAD or key in mix.BEDS
		check(clip is AudioStreamWAV and clip.format==AudioStreamWAV.FORMAT_QOA and clip.mix_rate==22050 and not clip.stereo,key+" precomputed")
		check((clip.loop_mode==AudioStreamWAV.LOOP_FORWARD)==looped and clip.get_length()>.25,key+" loop")
		if looped:
			check(absf(clip.loop_end-clip.mix_rate*clip.get_length())<=1.,key+" loop boundary")
	var sheet=JSON.parse_string(FileAccess.get_file_as_string("res://data/street_audio.json"))
	for key in ["departure","early","north","tomorrow","grocery","tea","served","kept","empty","borrow","return","again"]:
		var clip=load("res://voices/street/"+key+".ogg")
		check(clip is AudioStreamOggVorbis and not clip.loop and sheet[key].en and sheet[key].ar,key+" voice and captions")
		# Ogg page timestamps can include encoder padding. Check actual
		# decoded frames against the 25 Hz facial animation track.
		var decoder=clip.instantiate_playback()
		decoder.start()
		var frames=0
		var rate=AudioServer.get_mix_rate()
		while decoder.is_playing() and frames<rate*4.:
			var block=decoder.mix_audio(1.,256).size()
			if block==0: break
			frames+=block
		check(frames>0 and frames<rate*4. and absf(frames*25./rate-sheet[key].levels.length())<=1.1,key+" facial timing")

func truck():
	var sound=mix.players
	var v=c.vehicle
	check(not mix.horn(c),"Walkers do not honk")
	c.mounted=true
	tick()
	check(c.engine.playing and c.engine.stream==mix.streams.diesel and not sound.paved.playing,"Truck idles without road noise")
	var idle=c.engine.pitch_scale
	v.speed=7.
	v.rpm=2650.
	v.throttle=1.
	v.gear=2
	tick()
	check(c.engine.pitch_scale>idle*2. and sound.paved.playing,"RPM tracks transmission")
	var unloaded=sound.intake.volume_db
	v.load_kg=150.
	tick()
	check(sound.intake.volume_db>unloaded+4. and sound.rattle.playing,"Cargo strain")
	v.gear=3
	v.shifting=true
	v.rpm=1500.
	tick(9)
	check(sound.shift.playing and c.engine.pitch_scale<1. and sound.intake.volume_db<unloaded,"Shift takes power off")
	v.shifting=false
	v.surface="rough"
	tick()
	check(sound.rough.playing and not sound.damaged.playing,"Gravel under tires")
	v.surface="damaged"
	tick()
	check(not sound.rough.playing and sound.damaged.playing,"Broken surface crossfade")
	v.braking=true
	v.throttle=0.
	tick(2)
	v.speed=0.
	tick()
	check(sound.brake.playing and not sound.paved.playing and not sound.rattle.playing,"Air release and tire stop")
	sound.brake.stop()
	tick()
	check(not sound.brake.playing,"No looping hiss at rest")
	v.braking=false
	v.gear=-1
	v.speed=-3.
	tick()
	check(sound.reverse.playing and sound.paved.playing,"Reverse whine above road")
	check(mix.horn(c) and not mix.horn(c) and sound.horn.playing,"Horn with cooldown")
	var before=c.engine.volume_db
	c.street.voice.time_left=2.
	tick(8)
	check(not sound.horn.playing and c.engine.volume_db<before-10.,"Market dialogue duck")
	c.street.voice.time_left=0.
	tick()
	c.mode="shift"
	c.shift_game={"page":"","options":{"Quiet drive":false,"Sudden sounds":false},"speech":{"playing":false},"street_story":{"time_left":0.}}
	tick()
	check(not mix.horn(c),"Muted transient effects")
	c.shift_game.options["Sudden sounds"]=true
	check(mix.horn(c),"Shift horn")
	c.shift_game.street_story.time_left=2.
	tick()
	check(not sound.horn.playing and mix.duck==12.,"Dispatch dialogue duck")
	c.shift_game.street_story.time_left=0.
	c.shift_game.options["Quiet drive"]=true
	tick()
	check(c.engine.volume_db<before-4.,"Quiet drive")
	mix.update(c,here,9.,.02,true,false)
	for key in sound:
		check(not sound[key].playing,key+" stops on pause")
	c.mode=""
	c.mounted=false
	c.shift_game=null
	mix.quiet=false

func area():
	c.district_life.spots=[{"kind":"tea","center":here+Vector2(2.,0.)}]
	c.district_life.active[0]=true
	tick()
	mix.next_event=0.
	tick(1)
	check(mix.players.market.playing and mix.street.stream==mix.streams.cups,"Glasses by the tea stall")
	check(mix.street.position==c.pos(c.district_life.spots[0].center,1.15),"Sound remains at stall")
	c.daylight=3
	tick()
	check(not mix.players.market.playing and mix.players.night.playing and not mix.street.playing,"Stalls go quiet at night")
	c.daylight=0
	c.district_life.active.clear()
	mix.next_event=0.
	mix.update(c,here,16.,.02,false,false)
	check(mix.street.stream==mix.streams.rigging,"Harbour rigging")
	here.x+=180.
	tick()
	check(not mix.street.playing,"Teleport leaves old sounds behind")

func run():
	root.add_child(c)
	c.add_child(c.engine)
	mix.setup(c)
	mix.sudden=true
	mix.quiet=false
	bank()
	truck()
	area()
	mix.stop()
	c.queue_free()
	await process_frame
	print("Driving audio checks ",checks," failures ",failures)
	quit(1 if failures else 0)
