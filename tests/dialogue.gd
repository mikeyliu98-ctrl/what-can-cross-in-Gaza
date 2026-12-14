extends SceneTree

var failures=0
var count=0
var game
var levels
var clips={}

func _initialize():
	call_deferred("run")

func check(ok,label):
	if not ok:
		failures+=1
		push_error(label)
	else:
		count+=1

func press(key):
	var event=InputEventKey.new()
	event.physical_keycode=key
	event.pressed=true
	game._input(event)
	game.sync_speech()

func validate(id,resident):
	if clips.has(id): return
	clips[id]=true
	var audio=load("res://voices/"+id+".ogg")
	check(audio is AudioStreamOggVorbis and audio.get_length()>.5 and not audio.loop,id+" audio")
	if resident and audio:
		check(abs(levels.get(id,"").length()-audio.get_length()*25)<2,id+" mouth timing")

func run():
	game=load("res://mission.tscn").instantiate()
	root.add_child(game)
	game.options["Arabic voices"]=true
	game.action("start")
	var speech=game.speech
	var data=speech.script_data
	var who=preload("res://profile.gd").new()
	levels=JSON.parse_string(FileAccess.get_file_as_string("res://data/speech_levels.json"))
	for scene in data.residents:
		var lines=data.residents[scene]
		check(lines.size()==3,scene+" turn count")
		for i in lines.size():
			var line=lines[i]
			check(speech.arabic_font.get_string_size(line[0],HORIZONTAL_ALIGNMENT_LEFT,-1,33).x<1218,scene+" Arabic width")
			check(game.ui.regular.get_string_size(line[1],HORIZONTAL_ALIGNMENT_LEFT,-1,27).x<2250,scene+" English width")
			for gender in 3:
				who.gender=gender
				validate(speech.line_id(scene,i,who),true)
	for id in data.radio:
		var line=data.radio[id]
		validate(id,false)
		check(speech.arabic_font.get_string_size(line[1],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<662,id+" Arabic width")
		check(game.ui.regular.get_string_size(line[2],HORIZONTAL_ALIGNMENT_LEFT,-1,21).x<1200,id+" English width")
	for i in 3:
		press(KEY_1+i)
		check(speech.playing and speech.clip==["rana","sami","hala"][i],"Direct voice note "+str(i))
		speech.stop()
		press(KEY_R)
		check(speech.playing,"Replay "+str(i))
	press(KEY_ESCAPE)
	check(game.page=="board" and not speech.playing,"Esc ends voice note")
	game.options["Arabic voices"]=false
	press(KEY_1)
	press(KEY_R)
	check(not speech.playing and speech.radio_text()[0]=="Rana","Muted subtitles")
	game.book.advance(240)
	press(KEY_2)
	check(speech.clip=="noon","No stale kitchen message")
	for i in 3:
		game.book=preload("res://ledger.gd").new(0)
		game.book.crates.R1.state="received"
		game.book.crates.R2.state="received"
		game.book.crates.R3.state="received"
		game.book.disrupt(i)
		press(KEY_1+i)
		check(speech.clip=="evac_"+game.book.sites[i].lead.to_lower(),"Evacuation speaker")
		game.book.verify()
		press(KEY_1+i)
		check(speech.clip=="suspended","Suspension update")
		press(KEY_3 if i==0 else KEY_1)
		check(speech.clip==("moved_hala" if i==0 else "moved_rana"),"Updated destination")
	for index in [0,2]:
		game.book=preload("res://ledger.gd").new(index)
		game.book.entry="Cleared"
		game.book.inland()
		game.page="inland_result"
		game.sync_speech()
		check(speech.clip==("north_yes" if index==0 else "north_no"),"North decision")
	print("Checked ",clips.size()," clips, ",count," assertions passed. Failures: ",failures)
	game.free()
	await process_frame
	OS.delay_msec(150)
	await process_frame
	quit(1 if failures else 0)
