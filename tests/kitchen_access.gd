extends SceneTree

# The counter is playable without audio, camera animation or a keyboard
# selection. Check the same clue and the spoken version on a second visit.
var game
var checks=0
var failures=0
var file="user://bowl-%d.cfg"%OS.get_process_id()

func _initialize(): call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
	return ok

func key(code,pressed):
	var e=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func press(code):
	key(code,true)
	key(code,false)

func click(p):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	e.position=p
	game._input(e)

func settle():
	await process_frame
	await process_frame

func play(mute):
	var j=game.journal
	for option in ["Sudden sounds","Sound captions","Camera shake","Arabic voices"]:
		game.options[option]=not mute
	game.journal.sample_kitchen(game)
	await settle()
	var c=game.city
	var t=j.trip
	var k=t.kitchen
	check(t.performance.route=="From red gate","Recognise the practice drive")
	press(KEY_I)
	check(t.performance.visible,"Show frame report")
	press(KEY_TAB)
	await settle()
	press(KEY_E)
	await settle()
	check(j.stage=="kitchen_room" and t.performance.route=="Kitchen","Measure the walk in the kitchen")
	check(k.room.is_visible_in_tree() and c.camera.current,"The working room is visible")
	press(KEY_R)
	check(k.rattle.stream!=null and absf(k.rattle.stream.get_length()-.6)<.02,"Load the two-tap sample")
	check(k.rattle.playing!=mute,"Respect the sudden sounds option")
	press(KEY_TAB)
	press(KEY_E)
	await settle()
	if not check(j.stage=="lids" and k.reply.line.ar and k.reply.line.en,"Bilingual clue"): return
	press(KEY_R)
	check(not k.reply.voice if mute else k.reply.voice.playing,"Replay respects voice settings")
	click(Vector2(30,40))
	check(j.stage=="lids","Click away from the pots")
	for i in 3:
		if i==k.lid: continue
		var point=c.camera.unproject_position(k.room.to_global(k.room.LIDS[i]))
		click(point)
		check(j.stage=="lids" and k.last_ring<.01,"Wrong lid prompts another visual cue")
	click(c.camera.unproject_position(k.room.to_global(k.room.LIDS[k.lid])))
	if not check(j.stage=="van_choice" and j.record.kitchen=="choose","Select the matching pot once"): return
	check(k.reply.line.ar and k.reply.line.en and "pots" in k.reply.line.en and "cooks" in k.reply.line.en,"Caption both choices")
	if mute: check(k.room._open==1.,"Reduced motion opens the lid immediately")
	var choice="cooks" if mute else "pots"
	click(k._button(1 if mute else 0).get_center())
	if not check(j.stage=="dispatch" and j.record.kitchen==choice,"Click one destination"): return
	check(k.yard.van.is_visible_in_tree(),"See the cargo")
	press(KEY_ENTER)
	await settle()
	if not check(j.stage=="courtyard" and t.performance.route=="Courtyard","Measure the new shift"): return
	check(k.reply.line.ar and k.reply.line.en,"The outcome has both captions")
	var line=k.reply.line.en
	check("hands" in line if mute else "bowls" in line,"Hear the right consequence")
	press(KEY_V)
	await settle()
	var origin=c.camera.position
	key(KEY_W,true)
	for i in 45: await physics_frame
	key(KEY_W,false)
	check(k.walking and c.camera.position.distance_to(origin)>1.,"Walk around the courtyard")
	click(Vector2(600,415))
	check(j.stage=="courtyard","Captured mouse click cannot exit the walk")
	press(KEY_V)
	check(not k.walking and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED,"Return to the courtyard view")
	press(KEY_ENTER)
	await settle()
	check(game.page=="title" and not game.city and not j.practice and not j.record,"Leave the practice route")
	check(not FileAccess.file_exists(file+".campaign"),"No campaign save from practice")
	for n in 5: await process_frame

func run():
	var lines=JSON.parse_string(FileAccess.get_file_as_string("res://data/kitchen_audio.json"))
	for stem in ["lid","van","cooks","pots"]:
		var clip=load("res://voices/kitchen/"+stem+".ogg")
		check(clip is AudioStreamOggVorbis and not clip.loop and absf(clip.get_length()*25.-lines[stem].levels.length())<1.1,"Mouth data follows "+stem)
	game=load("res://mission.tscn").instantiate()
	game.journal_path=file
	root.add_child(game)
	current_scene=game
	await settle()
	for mute in [true,false]:
		await play(mute)
		if failures: break
	game.queue_free()
	for n in 6:
		await process_frame
		OS.delay_msec(15)
	print("Kitchen access checks ",checks," failures ",failures)
	quit(1 if failures>0 else 0)
