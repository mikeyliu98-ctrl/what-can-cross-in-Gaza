extends RefCounted

# A separate channel keeps each reply independent of the city conversations.
# Only the active door loads a voice clip. The caption remains if audio is off.
const SCRIPT="res://data/gate_audio.json"
var line={}
var voice:AudioStreamPlayer
var delay=-1.

func start(game,gate,stem:String,script_path=SCRIPT,folder="gates"):
	line={}
	if FileAccess.file_exists(script_path):
		line=JSON.parse_string(FileAccess.get_file_as_string(script_path))[stem]
	if not game.options["Arabic voices"]: return
	var path="res://voices/"+folder+"/"+stem+".ogg"
	if not ResourceLoader.exists(path): return
	voice=AudioStreamPlayer.new()
	gate.add_child(voice)
	voice.stream=load(path)
	voice.volume_db=-1.5
	delay=.52

func _pose(person,amount:float):
	if not is_instance_valid(person): return
	person.talking=amount>0.
	if person.face: person.face.set_shader_parameter("speech_open",amount)

func tick(person,dt):
	if not is_instance_valid(voice): return
	if delay>=0.:
		delay-=dt
		if delay<=0.:
			delay=-1.
			voice.play()
	var levels=line.get("levels","")
	var i=int(voice.get_playback_position()*25.)
	var speaking=voice.playing and i<levels.length()
	_pose(person,float(levels[i])/9. if speaking else 0.)

func replay():
	if is_instance_valid(voice):
		delay=-1.
		voice.play()

func stop(person):
	delay=-1.
	_pose(person,0.)
	if is_instance_valid(voice):
		voice.stop()
		voice.queue_free()
		voice=null

# Two distinct pitches repeat the two dots beside the lower bell.
static func chime(c,count:int):
	if not c.shift_game.options["Sudden sounds"]: return
	var wav=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=22050
	var samples=PackedByteArray()
	samples.resize(int(wav.mix_rate*(.6+.21*(count-1)))*2)
	for i in samples.size()/2:
		var s=0.
		for k in count:
			var t=float(i)/wav.mix_rate-.21*k
			if t<0.: break
			var phase=TAU*t*(660. if k==0 else 880.)
			s+=smoothstep(0.,.006,t)*exp(-9.*t)*(sin(phase)+.23*sin(phase*2.013))
		samples.encode_s16(i*2,roundi(s*5600.))
	wav.data=samples
	c.latch.stream=wav
	c.latch.play()
