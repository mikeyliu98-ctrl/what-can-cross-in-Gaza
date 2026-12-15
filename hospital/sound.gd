extends Node3D
# Small offline Foley bank. Stereo placement of birds and water follows the camera.
const RATE=16000
var rng=RandomNumberGenerator.new()
var wind=AudioStreamPlayer.new()
var steps=AudioStreamPlayer.new()
var shutter=AudioStreamPlayer.new()
var bird=AudioStreamPlayer3D.new()
var fountain=AudioStreamPlayer3D.new()
var next_bird=2.
var step_m=0.
var door
var footfalls=[]

func sample_bank(kind,length,loop=false):
	var pcm=PackedByteArray()
	var n=int(length*RATE)
	pcm.resize(n*2)
	var slow=0.
	var fast=0.
	var phase=0.
	for i in n:
		var t=float(i)/RATE
		var u=float(i)/n
		var noise=rng.randf_range(-1.,1.)
		slow=lerpf(slow,noise,.039)
		fast=lerpf(fast,noise,.54)
		var a=0.
		match kind:
			"air":
				a=(slow*.95+fast*.041)*(.71+.2*sin(TAU*u)+.09*sin(3*TAU*u))
			"water":
				a=.1*(noise-fast)+.32*fast+.035*sin(t*8100.+55.*sin(t*113.))*pow(maxf(0.,sin(t*71.)),8.)
			"finch":
				var f=fmod(t,.193)
				phase+=TAU*(2750.+620.*sin(25.*f)+240.*cos(t*51.))/RATE
				a=sin(phase)*.24*pow(sin(f*PI/.193),6.)*(.54+.46*cos(9.*t))
			"motor":
				a=(.093*sin(t*1350.-t*t*430.)+.41*fast+.36*slow)*sin(u*PI)+.37*fast*exp(-absf(u-.94)*84.)
			"shutter":
				a=fast*(exp(-t*79.)+.67*exp(-absf(t-.079)*139.))
			_:
				var heel=sin((820.-t*1800.)*t)*.32
				a=(heel+fast*.5)*exp(-t*33.)+.37*fast*exp(-absf(t-.104)*43.)
				if kind=="grit": a+=noise*.23*exp(-absf(t-.115)*13.)
		var envelope=smoothstep(0.,.002,t)*smoothstep(0.,.01,length-t)
		pcm.encode_s16(i*2,int(clampf(a*envelope,-1.,1.)*32400))
	var wave=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=RATE
	wave.data=pcm
	if loop:
		wave.loop_end=n
		wave.loop_mode=AudioStreamWAV.LOOP_FORWARD
	return wave

func _ready():
	rng.seed=1882
	for source in [wind,steps,shutter,bird,fountain]: add_child(source)
	door=sample_bank("motor",.59)
	bird.stream=sample_bank("finch",.579)
	bird.unit_size=8.
	bird.volume_db=-18.
	fountain.stream=sample_bank("water",1.58,true)
	fountain.position=Vector3(0,.82,-35)
	fountain.max_distance=17.
	fountain.unit_size=3.
	fountain.volume_db=-13.
	fountain.play()
	wind.volume_db=-20.
	wind.stream=sample_bank("air",3.3,true)
	wind.play()
	steps.volume_db=-16.
	footfalls=[sample_bank("grit",.34),sample_bank("tile",.29)]
	shutter.volume_db=-13.
	shutter.stream=sample_bank("shutter",.19)

func update(p,indoors,walked,dt):
	next_bird-=dt
	wind.volume_db=move_toward(wind.volume_db,-35. if indoors else -20.,dt*18.)
	if next_bird<0. and not indoors:
		next_bird=rng.randf_range(3.,9.)
		bird.position=p+Vector3(rng.randf_range(-10,10),6.,rng.randf_range(-6.,6.))
		bird.pitch_scale=rng.randf_range(.74,1.08)
		bird.play()
	step_m+=walked
	if step_m>.85:
		step_m=0.
		steps.stream=footfalls[int(indoors)]
		steps.pitch_scale=rng.randf_range(.87,1.13)
		steps.play()
