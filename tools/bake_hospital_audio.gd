extends SceneTree
# Run with Godot 4.6 --headless --script tools/bake_hospital_audio.gd.
# Bake once so starting a visit never has to synthesize thousands of samples.
const RATE=16000
const TARGET="res://hospital/audio/foley.res"
const CLIPS={
	"motor":.59, "sparrow":.579, "water":1.58, "air":2.73, "vent":1.67,
	"street":2.48, "sweep":.42, "paper":.48, "vials":.302,
	"grit":.34, "tile":.29, "road":.28, "shutter":.19
}
var rng=RandomNumberGenerator.new()

func _initialize():
	rng.seed=1882
	var bank=AudioStreamInteractive.new()
	bank.clip_count=CLIPS.size()
	var temporary="user://vignette-%d.wav"%OS.get_process_id()
	var index=0
	for kind in CLIPS:
		var pcm=sample_bank(kind,CLIPS[kind])
		if pcm.save_to_wav(temporary)!=OK:
			push_error("Cannot save temporary WAV")
			quit(1)
			return
		var clip=AudioStreamWAV.load_from_file(temporary,{"compress/mode":2})
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		if not clip or clip.format!=AudioStreamWAV.FORMAT_QOA:
			push_error("QOA compression failed for "+kind)
			quit(1)
			return
		if kind in ["air","vent","water"]:
			clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
			clip.loop_end=pcm.data.size()/2
		clip.resource_scene_unique_id=kind
		bank.set_clip_name(index,kind)
		bank.set_clip_stream(index,clip)
		index+=1
	if ResourceSaver.save(bank,TARGET)!=OK:
		push_error("Failed to save "+TARGET)
		quit(1)
		return
	print("Baked ",index," clips in ",TARGET)
	quit()

func sample_bank(kind:String,length:float):
	var pcm=PackedByteArray()
	var n=int(length*RATE)
	pcm.resize(n*2)
	var slow=0.
	var fast=0.
	var phase=0.
	var band=0.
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
			"vent":
				# The ceiling fans and the low harmonics of a 50 Hz supply.
				var rotor=.079*sin(t*TAU*100.)+.042*sin(t*TAU*150.)
				a=(.8*slow+rotor+.065*fast)*(.9+.08*cos(u*TAU*2.))
			"street":
				# A distant engine accelerates, shifts and fades down the lane.
				var rpm=58.+u*65.-smoothstep(.41,.46,u)*25.
				phase+=TAU*rpm/RATE
				a=(.18*sin(phase)+.068*sin(phase*2.)+.066*sin(phase*3.)+.96*slow+.038*fast)*pow(sin(u*PI),1.6)
			"water":
				# Little air pockets break the continuous splash into drips.
				if rng.randf()<.003:
					band=rng.randf_range(.27,.97)
					phase=0.
				a=.1*(noise-fast)+.32*fast+.13*sin(phase)*exp(-phase*.008)
				phase+=band
			"sparrow":
				var f=fmod(t,.193)
				phase+=TAU*(2750.+620.*sin(25.*f)+240.*cos(t*51.))/RATE
				a=sin(phase)*.24*pow(sin(f*PI/.193),6.)*(.54+.46*cos(9.*t))
			"motor":
				a=(.093*sin(t*1350.-t*t*430.)+.41*fast+.36*slow)*sin(u*PI)+.37*fast*exp(-absf(u-.94)*84.)
			"shutter":
				a=fast*(exp(-t*79.)+.67*exp(-absf(t-.079)*139.))
			"sweep":
				a=(.7*fast-.15*noise)*pow(sin(u*PI),2.)*(.65+.16*slow+.12*sin(56.*u))
			"paper":
				a=(.8*fast+.16*noise)*(.79*exp(-absf(u-.21)*14.)+.58*exp(-absf(u-.57)*18.)+.31*exp(-absf(u-.81)*31.))
			"vials":
				var f=fmod(t,.151)
				a=(.18*sin(6715.*f)+.23*sin(9482.*f)+.43*fast)*exp(-65.*f)*(1.-u)
			_:
				var thud=sin((693.-t*1320.)*t)*.39
				a=(thud+fast*.45)*exp(-t*32.)+.32*fast*exp(-absf(t-.103)*43.)
				if kind=="grit": a+=noise*.23*exp(-absf(t-.115)*13.)
				if kind=="tile":
					# Short early reflection on a hard floor.
					a+=.31*fast*exp(-absf(t-.057)*109.)+.13*thud*exp(-absf(t-.147)*32.)
				if kind=="road": a=(a+slow*exp(-t*13.))*.76
		var envelope=smoothstep(0.,.002,t)*smoothstep(0.,.01,length-t)
		pcm.encode_s16(i*2,int(clampf(a*envelope,-1.,1.)*32400))
	var wave=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=RATE
	wave.data=pcm
	return wave
