extends SceneTree

const LOOPS=["diesel","intake","fan","reverse","paved","rough","damaged","rattle","market","fabric","night"]
const ONCE=["horn","brake","shift","cups","crates","rigging","dove"]

func _initialize():
	var directory=OS.get_cmdline_user_args()[0]
	var bank=AudioStreamInteractive.new()
	var names=LOOPS+ONCE
	bank.clip_count=names.size()
	for i in names.size():
		var key=names[i]
		var clip=AudioStreamWAV.load_from_file(directory.path_join(key+".wav"),{"compress/mode":2})
		if not clip or clip.format!=AudioStreamWAV.FORMAT_QOA:
			quit(1)
			return
		if key in LOOPS:
			clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
			clip.loop_end=roundi(clip.get_length()*clip.mix_rate)
		clip.resource_scene_unique_id=key
		bank.set_clip_name(i,key)
		bank.set_clip_stream(i,clip)
	quit(ResourceSaver.save(bank,"res://data/driving.res"))
