extends SceneTree

# The hospital belongs to Explore. A visit must not discard a truck, the
# original map location or the local journal, or create a Story checkpoint.
var city
var journal="user://explore-visit-%d.cfg"%OS.get_process_id()
var failures=0
var checks=0
var captures=OS.get_environment("WCC_CAPTURES")

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
	return ok

func press(key):
	for down in [true,false]:
		var event=InputEventKey.new()
		event.physical_keycode=key
		event.pressed=down
		root.push_input(event,true)

func click(p):
	for down in [true,false]:
		var event=InputEventMouseButton.new()
		event.position=p
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		root.push_input(event,true)

func settle(label=""):
	for i in 4: await process_frame
	if label and captures and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(captures.path_join(label+".png"))

func explore():
	city=load("res://city.tscn").instantiate()
	city.journal_path=journal
	root.add_child(city)
	current_scene=city
	await settle()

func wait_for_visit():
	for i in 600:
		if city.hospital and city.hospital.ready_to_walk: break
		await process_frame
		OS.delay_msec(3)
	if not check(city.mode=="hospital" and city.hospital and city.hospital.ready_to_walk,"Enter the hospital from Explore"): return false
	check(not city.world.is_inside_tree() and not city.player.is_inside_tree(),"Street collision and processing suspended")
	check(not city.ui.visible and city.hospital.camera.current and not root.disable_3d,"Only the hospital camera and UI render")
	check(not city.lighting.probe,"No pending street reflections in the hospital")
	check(city.hospital.progress==city.progress and not city.hospital.world.wartime,"Historic walk shares the journal only")
	await settle("explore-hospital")
	return true

func exercise():
	var cfg=ConfigFile.new()
	cfg.set_value("exploration","lighting",2)
	cfg.set_value("exploration","wartime",true)
	cfg.set_value("exploration","graphics",0)
	cfg.set_value("journal","read",{2:true})
	cfg.save(journal)
	await explore()
	var world=city.world
	var player=city.player
	var start=city.player.position
	var goal=city.pin
	var ui=city.ui
	var block_keys=city.live.keys()
	check(city.mode=="map" and city.world.wartime and city.daylight==2,"Explore resumes in the saved era")
	check("Hospital" in ui.map_hint(ui.VISIT.get_center()) and "local work" in ui.map_hint(ui.START_SHIFT.get_center()),"Atlas explains the two optional visits")
	await settle("explore-atlas")
	press(KEY_P)
	press(KEY_SLASH)
	check(ui.searching,"Place search is active")
	press(KEY_U)
	check(city.mode=="map" and not city.hospital,"Typing U in a search cannot open the visit")
	press(KEY_ESCAPE)
	press(KEY_P)
	press(KEY_U)
	if not await wait_for_visit(): return
	var v=city.hospital
	check(not v.story.asked,"New visit starts with an open invitation")
	press(KEY_G)
	check(v.graphics.tier==1,"Change the shared graphics preset")
	v.player.position=Vector3(-5,.045,-6.8)
	v.nearby()
	if not check(v.near_actor=="receptionist","Find Rania"): return
	press(KEY_E)
	for i in 3: press(KEY_E)
	check(v.story.asked and v.mode=="walk","Finish the first conversation")
	press(KEY_M)
	await settle("explore-return")
	if not check(city.mode=="map" and not city.hospital and root.disable_3d,"Back in the city atlas"): return
	check(world==city.world and player==city.player and player.is_inside_tree() and world.is_inside_tree(),"Restore the original city instance")
	check(city.player.position.is_equal_approx(start) and city.pin==goal and city.live.keys()==block_keys,"Position, route and street cache retained")
	check(city.graphics.tier==1 and city.world.wartime and city.world.daylight_index==2 and city.Block.wartime,"Preserve the date and restore global shading")
	check(city.ui.visible and city.places.visible and city.camera.current,"Resume the city camera and atlas")
	press(KEY_S)
	click(ui.VISIT.get_center())
	if not await wait_for_visit(): return
	v=city.hospital
	check(v.story.asked and v.story.visited.get("receptionist")==true,"Returning remembers Rania’s request")
	# Exercise the in-game Keep action even on the headless renderer.
	var sample=Image.create(832,520,false,Image.FORMAT_RGBA8)
	sample.fill(Color("378f67"))
	v.photo=ImageTexture.create_from_image(sample)
	v.card_subject="fountain"
	v.set_mode("review")
	press(KEY_E)
	check(v.mode=="walk" and v.story.subject=="fountain" and v.story.picture.get_width()==832,"Keep the original photo during this visit")
	press(KEY_ESCAPE)
	await settle("explore-pause")
	press(KEY_M)
	await settle()
	check(city.mode=="map" and ui.shopping,"The original atlas tab stays active")
	check("Take the picture" in ui.map_hint(ui.VISIT.get_center()),"Atlas reflects the next step for Salma")
	press(KEY_S)
	var index=city.places.marks.find_custom(func(mark): return mark.name=="Al-Ahli Arab Hospital")
	if not check(index>=0,"The atlas lists the hospital"): return
	city.places.choose(index)
	press(KEY_ENTER)
	await settle("explore-entrance")
	if not check(city.mode=="" and city.places.near==index,"Travel to the signed entrance"): return
	var street=city.player.position
	press(KEY_U)
	if not await wait_for_visit(): return
	press(KEY_M)
	await settle("explore-street-return")
	check(city.mode=="" and city.player.position.distance_to(street)<.15 and not root.disable_3d,"Visiting from the street returns to the same doorway")
	check(city.camera.current and city.world.is_inside_tree() and city.lighting.probe,"Street camera and reflections resume at the doorway")
	# A truck on the street nearby can still be driven after returning.
	city.truck.position=street+Vector3.RIGHT*3
	city.truck.visible=true
	press(KEY_F)
	if not check(city.mounted,"Truck available after the visit"): return
	press(KEY_M)
	await settle()
	var truck=city.truck
	var parked=truck.transform
	var view=city.ui.zoom
	click(city.ui.VISIT.get_center())
	if not await wait_for_visit(): return
	press(KEY_M)
	await settle()
	check(city.mode=="map" and city.truck==truck and city.mounted and truck.transform.is_equal_approx(parked) and city.ui.zoom==view,"Keep the original truck and map zoom")
	press(KEY_U)
	if not await wait_for_visit(): return
	press(KEY_ESCAPE)
	press(KEY_Q)
	await settle()
	if not check(current_scene!=null and current_scene.name=="Mission" and current_scene.page=="title","Pause menu returns to the title"): return
	check(not root.disable_3d,"Title restores rendering")
	current_scene.queue_free()
	await settle()
	await explore()
	press(KEY_U)
	if not await wait_for_visit(): return
	v=city.hospital
	check(v.story.asked and v.story.visited.has("receptionist"),"Restore the postcard request after relaunch")
	check(v.story.picture and v.story.picture.get_width()==416 and v.story.subject=="fountain","Restore a small copy for the handover")
	v.player.position=Vector3(-5,.045,-6.8)
	v.nearby()
	for i in 4: press(KEY_E)
	check(v.story.delivered and not city.progress.get_value("exploration","postcard").has("thumbnail"),"Delivery retires the saved picture")
	check(city.seen.has(2) and city.graphics.tier==1,"Existing journal and graphics preference retain their values")
	for suffix in [".shift",".campaign",".story.shift",".depot.shift"]:
		check(not FileAccess.file_exists(journal+suffix),"No checkpoint written at "+suffix)

func run():
	await exercise()
	if current_scene: current_scene.queue_free()
	for i in 8:
		await process_frame
		OS.delay_msec(12)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	print("Explore visit checks ",checks," failures ",failures)
	quit(1 if failures else 0)
