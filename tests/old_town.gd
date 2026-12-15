extends SceneTree
# Integration check for the packaged Old City shortcut, graphics, thresholds
# and saved replies. Set WCC_CAPTURES to a folder for a visual walkthrough.
var city
var failures=0
var journal="user://old-town-test-%s.cfg"%OS.get_process_id()
var captures=OS.get_environment("WCC_CAPTURES")

func _initialize():
	call_deferred("run")

func check(ok,label):
	if not ok:
		push_error(label)
		failures+=1
	else: print("PASS ",label)

func snap(label):
	if captures=="" or DisplayServer.get_name()=="headless": return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(captures+"/"+label+".png")
	print("Saved ",label)

func press(key):
	var event=InputEventKey.new()
	event.physical_keycode=key
	event.pressed=true
	city._input(event)

func open():
	city=load("res://city.tscn").instantiate()
	city.journal_path=journal
	root.add_child(city)
	city.set_physics_process(false)
	city.shake=true

func drain():
	var ticks=0
	while not city.queue.is_empty() and ticks<3000:
		city.stream(city.point(city.player.position))
		ticks+=1
	check(city.queue.is_empty(),"Streaming completed, no abandoned geometry")
	await physics_frame
	await physics_frame

func face_visitor():
	var room=city.room
	var body=room.occupants[0].body
	room.eye=body.position-body.basis.z*1.35
	room.eye.y=1.58
	room.yaw=body.rotation.y+PI
	room.pitch=-.1
	city._physics_process(.016)
	check(room.near==0,"Resident in reach")
	press(KEY_E)

func run():
	open()
	await snap("atlas")
	check(city.graphics.tier==1 and not city.world.sky_environment.sdfgi_enabled,"Balanced default")
	press(KEY_G)
	check(city.graphics.tier==2,"Cinematic")
	press(KEY_G)
	check(city.graphics.tier==0 and not city.world.sky_environment.ssao_enabled,"Air")
	city.graphics.delay=0.
	var old=city.graphics.factor
	for i in 60: city.graphics.sample(root,.033)
	check(city.graphics.factor<old,"Sustained low frame rate lowers 3D scale")
	press(KEY_G)
	press(KEY_O)
	await drain()
	city._physics_process(.016)
	check(city.doorway.size()>2 and city.doorway[2]=="market","O opens at the Old City market")
	if ResourceLoader.exists(city.StreetCache.path("2_4",false)):
		check(city.bake_hits>0,"Prebuilt geometry loaded")
		if DisplayServer.get_name()!="headless":
			var batches=0
			for child in city.live[Vector2i(2,4)].get_children():
				if child is MultiMeshInstance3D and child.multimesh.get_instance_transform(0).origin!=Vector3.ZERO: batches+=1
			check(batches>10,"Market props retained their instance transforms")
	await snap("market-entrance")
	press(KEY_H)
	await snap("market-exterior")
	press(KEY_B)
	check(city.gate!=null and city.room!=null,"Market door starts opening")
	if city.gate==null:
		quit(1)
		return
	city._physics_process(.28)
	check(city.gate.hinges[0].rotation.y>.2,"Hinged leaves open")
	await snap("threshold")
	for i in 40: city._physics_process(.016)
	check(city.gate==null,"Door releases interior controls")
	await snap("market-interior")
	press(KEY_H)
	face_visitor()
	press(KEY_P)
	for i in 360: city._physics_process(1./60)
	var r=city.room
	check(r.speaking==0 and not r.choosing,"Manual mode holds the opening")
	await snap("conversation")
	press(KEY_E)
	check(r.choosing and r.replies().size()==4,"Four selectable replies")
	if DisplayServer.get_name()!="headless":
		check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"Pointer released")
	await snap("choices")
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=Vector2(350,city.ui.REPLY_TOP+city.ui.ROOM_ROW+12)
	city._input(click)
	var role=r.occupants[0].role
	var reply=r.talk_data(role).choices[1]
	check(r.memory.get(role)==1 and not r.choosing,"Click selects second reply")
	press(KEY_ESCAPE)
	if DisplayServer.get_name()!="headless":
		check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"Pointer recaptured")
	press(KEY_B)
	city.speech.enabled=false
	city.speaking_to=1
	city.listen()
	for i in 60: city._physics_process(1./60)
	check(not city.choosing and city.reply_delay>=2.6,"Muted opening has reading time")
	press(KEY_P)
	press(KEY_E)
	press(KEY_1)
	for i in 60: city._physics_process(1./60)
	check(city.line==1,"Muted reply remains readable")
	press(KEY_ESCAPE)
	press(KEY_G)
	city.wind.stop()
	city.queue_free()
	await process_frame
	open()
	check(city.graphics.tier==2,"Restore selected graphics")
	press(KEY_O)
	await drain()
	city.shake=false
	press(KEY_B)
	check(city.gate==null,"Reduced motion opens immediately")
	face_visitor()
	check(city.room.lines[0][1]==reply.again,"Visitor recalls subject after reloading")
	press(KEY_E)
	press(KEY_1)
	press(KEY_ESCAPE)
	r=city.room
	check(r.memory.get("link")==1,"Volunteer to look for the jeweller’s missing link")
	r.eye=Vector3(1.,1.58,12.58)
	r.yaw=-PI*.5
	r.pitch=-.45
	city._physics_process(.016)
	check(r.can_search,"Focus the glass beside the ledger")
	press(KEY_E)
	for i in 30: city._physics_process(.016)
	check(r.inspecting and r.lift==1. and r.link.visible,"The tea glass lifts to reveal a gold link")
	await snap("link")
	press(KEY_E)
	check(r.memory.get("link")==2 and not r.link.visible,"Take the link")
	press(KEY_B)
	press(KEY_B)
	face_visitor()
	check(city.room.memory.get("link")==3 and city.room.lines.size()==2,"Return the link after leaving and reentering")
	city.wind.stop()
	city.queue_free()
	await process_frame
	OS.delay_msec(300)
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	print("Failures: ",failures)
	quit(failures)
