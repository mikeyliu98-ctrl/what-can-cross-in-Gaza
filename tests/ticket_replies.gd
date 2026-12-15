extends SceneTree

# Check one uninterrupted trip to both gates in each order. The first
# household stays in the city, with its voice silenced at the receipt.
const GateReply=preload("res://ticket_reply.gd")
var checks=0
var failures=0
var game
var file="user://gate-lines-%d.cfg"%OS.get_process_id()

func _initialize(): call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		push_error(label)
		failures+=1
	return ok

func press(k):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.pressed=down
		e.physical_keycode=k
		Input.parse_input_event(e)
		Input.flush_buffered_events()

func ring(c,gate,index):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	e.position=c.camera.unproject_position(gate.to_global(gate.BELLS[index]))
	game.journal.input(game,e)

func leg(c,stem,muted):
	var j=game.journal
	var t=j.trip
	game.options["Arabic voices"]=not muted
	game.options["Sudden sounds"]=not muted
	game.options["Camera shake"]=not muted
	press(KEY_TAB)
	await process_frame
	press(KEY_E)
	if stem=="morning":
		check(j.stage=="bells" and not c.latch.playing,"Open the bells on mute")
		check(t.bell_at(c,Vector2.ZERO)==0,"Clicking elsewhere does nothing")
		ring(c,t.gate,0)
		check(j.stage=="bells" and not c.latch.playing,"The upper bell leaves a silent visual hint")
		ring(c,t.gate,1)
	if not check(j.stage=="arrival","Interact at "+stem): return
	var expected=JSON.parse_string(FileAccess.get_file_as_string(GateReply.SCRIPT))[stem]
	if not check(t.reply.line==expected and expected.ar and expected.en,"Bilingual reply at "+stem): return
	var stream=load("res://voices/gates/"+stem+".ogg")
	check(stream is AudioStreamOggVorbis and not stream.loop and absf(stream.get_length()*25-expected.levels.length())<1.1,"Mouth timing and one-shot clip")
	press(KEY_R)
	if muted:
		check(not t.reply.voice and not c.latch.playing,"Mute includes replay")
		check(t.arrival>=2. and t.gate.recipient.handoff==2.,"Reduced motion reaches the settled pose")
	else:
		check(t.reply.voice.stream==stream and t.reply.voice.playing,"Replay the right line")
	var gate=t.gate
	press(KEY_ENTER)
	await process_frame
	await process_frame
	check(j.stage=="receipt" and game.city==c,"Retain the city until the next drive")
	check(not t.reply.voice and not gate.recipient.talking and not c.latch.playing,"No speech leaks onto the receipt")

func run():
	game=load("res://mission.tscn").instantiate()
	game.journal_path=file
	root.add_child(game)
	current_scene=game
	await process_frame
	var j=game.journal
	for red in [true,false]:
		j.record={"format":1,"run":"4".repeat(32),"signed":[5,3,0],"promised":[2,3,3],
			"north":"Closed","meals":true,"verified":false,"held":{"R":0,"D":0},
			"choice":"visit" if red else "verify","outcome":"","callback":"","recent":[]}
		game.action("tickets")
		await process_frame
		await process_frame
		var c=game.city
		var first=j.trip.gate
		await leg(c,"red" if red else "green",false)
		if failures: break
		press(KEY_ENTER)
		await process_frame
		check(j.trip.previous_gate==first and c==game.city,"No reload between drives")
		check(j.day_label()==("Day 3" if red else "Day 2"),"Resume at the right time")
		await leg(c,"morning" if red else "evening",red)
		if failures: break
		press(KEY_ESCAPE)
		await process_frame
		check(game.page=="title" and not game.city and not root.disable_3d,"The depot renders again")
		for i in 6: await process_frame
	game.queue_free()
	for i in 7:
		await process_frame
		OS.delay_msec(15)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file+".campaign"))
	print("Ticket reply checks ",checks," failures ",failures)
	quit(1 if failures else 0)
