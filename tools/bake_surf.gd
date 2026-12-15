extends SceneTree
# Original procedural Foley for the city coast. No field recordings or
# third-party samples. Rebuild with Godot 4.6 --headless --script tools/bake_surf.gd.
# Bake the filters and envelope offline. The runtime just plays the QOA loop.
const RATE=16000
const LENGTH=42*5120 # Whole mono QOA frames.
const OVERLAP=8000
const TARGET="res://data/surf.res"

func _initialize():
	var rng=RandomNumberGenerator.new()
	rng.seed=1804
	var samples=PackedFloat32Array()
	samples.resize(LENGTH)
	var low=0.
	var roll=0.
	var hiss=0.
	var breeze=0.
	var energy=0.
	var peak=0.
	for i in LENGTH+OVERLAP:
		var noise=rng.randf_range(-1.,1.)
		low=lerpf(low,noise,.018)
		roll=lerpf(roll,noise,.13)
		hiss=lerpf(hiss,noise,.57)
		breeze=lerpf(breeze,noise,.0018)
		var t=float(i%LENGTH)/RATE
		# The swell arrives before the foam. Let each wash recede at a
		# different pace and keep some undertow underneath the quiet gaps.
		var swell=0.
		var foam=0.
		for crest in [Vector3(.95,1.34,.83),Vector3(5.85,1.6,1.),Vector3(8.99,1.02,.58),Vector3(11.53,.81,.42)]:
			var phase=wrapf(t-crest.x,-6.72,6.72)
			swell+=crest.z*exp(-absf(phase)*1.54/crest.y)
			foam+=crest.z*smoothstep(-.17,.48,phase)*exp(-maxf(0.,phase-.48)/crest.y)
		var sample=low*(.67+swell*1.1)+(roll-low)*(.26+swell*.39)+(hiss-roll)*(.025+foam*.28)*clampf(1.+6.*breeze,.5,1.42)
		var index=i%LENGTH
		if i>=LENGTH:
			var blend=index*PI/(2.*OVERLAP)
			sample=samples[index]*sin(blend)+sample*cos(blend)
		samples[index]=sample
		peak=maxf(peak,absf(sample))
	var pcm=PackedByteArray()
	pcm.resize(2*LENGTH)
	for i in LENGTH:
		var s=samples[i]*.80/peak
		energy+=s*s
		pcm.encode_s16(i*2,roundi(s*32767.))
	var wave=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=RATE
	wave.data=pcm
	var temporary="user://surf-%d.wav"%OS.get_process_id()
	if wave.save_to_wav(temporary)!=OK:
		push_error("Cannot save temporary WAV")
		quit(1)
		return
	var clip=AudioStreamWAV.load_from_file(temporary,{"compress/mode":2})
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
	if not clip or clip.format!=AudioStreamWAV.FORMAT_QOA:
		push_error("QOA compression failed")
		quit(1)
		return
	clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
	clip.loop_end=LENGTH
	if ResourceSaver.save(clip,TARGET)!=OK:
		push_error("Failed to save "+TARGET)
		quit(1)
		return
	print("Surf loop ",clip.get_length()," s, RMS ",linear_to_db(sqrt(energy/LENGTH))," dBFS")
	quit()
