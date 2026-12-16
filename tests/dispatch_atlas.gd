extends SceneTree

var failures=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	if ok: print("PASS ",label)
	else:
		failures+=1
		push_error(label)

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
	await process_frame
	await process_frame
	var folder=OS.get_environment("WCC_CAPTURES")
	if label!="" and folder!="" and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder+"/"+label+".png")

func run():
	var city=load("res://city.tscn").instantiate()
	var journal="user://dispatch-atlas-test-%d.cfg"%OS.get_process_id()
	city.journal_path=journal
	root.add_child(city)
	await settle("city-atlas")
	var ui=city.ui
	var original=city.player.position
	var world=city.world
	var era=world.wartime
	var destination=city.pin

	press(KEY_D)
	await settle("city-briefing")
	check(city.mode=="brief" and city.shift_game and not ui.visible,"D opens the local shift briefing from Explore")
	press(KEY_ESCAPE)
	await settle()
	check(city.mode=="map" and city.shift_game==null and ui.visible and city.places.visible,"Escape restores free roam atlas")
	check(city.player.position==original and world.wartime==era and city.pin==destination,"Cancelled shift leaves saved place and era alone")

	ui.zoom_at(ui.project(city.dispatch_yard()),10.)
	click(ui.project(city.dispatch_yard()))
	check(city.mode=="brief","Staging yard on the street map opens the same briefing")
	press(KEY_ESCAPE)
	await settle()
	var saved_view=[ui.pan,ui.zoom,ui.landmarks]
	click(ui.START_SHIFT.get_center())
	await settle()
	check(city.mode=="brief","Local shift button opens the briefing")
	var actions=city.shift_game.ui.actions
	check(not actions.is_empty() and actions[0][0]=="start" and
			not actions.any(func(a): return a[0] in ["chapter","classic_chapter","story","tickets"]),
			"Local dispatch stays within Explore")
	press(KEY_ENTER)
	await settle("city-dispatch")
	var game=city.shift_game
	if city.mode!="shift" or not game:
		push_error("Dispatch did not start")
		quit(1)
		return
	check(game.page=="board" and game.world==world and game.player==city.player and game.truck==city.truck,"Dispatch reuses the city, player and truck")
	var parked=city.truck.position
	var player=city.player.position
	press(KEY_TAB)
	await settle("city-shift-atlas")
	check(city.mode=="map" and ui.visible and not game.ui.visible and not city.places.visible,"Tab switches from board to city atlas")
	for i in 6:
		check(ui.bounds.has_point(ui.project(game.route.stop(i))),"Stop %d on fitted route"%(i+1))
		press(KEY_1+i)
		check(ui.shift_selection==i,"Select stop %d with number row"%(i+1))
	check(game.target_stop()==1,"Cargo entry stays marked while clearance is pending")
	press(KEY_RIGHT)
	check(ui.shift_selection==0,"Arrow selection wraps even with required entry")
	click(ui.project(game.route.stop(3)))
	check(game.chosen_stop==3,"Street marker chooses Olive kitchen")
	click(ui.shift_marker(game,2).label.get_center()+ui.bounds.position)
	check(game.chosen_stop==2,"Map label chooses Cedar shelter")
	click(ui.SHIFT_ROWS.position+Vector2(70,ui.SHIFT_ROW_HEIGHT*5+20))
	check(game.chosen_stop==5,"Dispatch list chooses North gardens")

	var fit=ui.zoom
	var origin=ui.pan
	var gesture=InputEventPanGesture.new()
	gesture.position=ui.bounds.get_center()
	gesture.delta=Vector2(2.,-3.)
	root.push_input(gesture,true)
	check(ui.pan!=origin and ui.zoom==fit,"Trackpad pan uses the city street map")
	press(KEY_MINUS)
	check(ui.zoom<fit,"Shared atlas zooms out")
	click(ui.FIT_ROUTE.get_center())
	check(is_equal_approx(ui.zoom,fit) and ui.pan.is_equal_approx(origin),"Fit route restores the full itinerary")
	var tier=city.graphics.tier
	press(KEY_G)
	check(city.graphics.tier==(tier+1)%city.graphics.NAMES.size(),"Graphics preset cycles on the shift atlas")
	for key in [KEY_J,KEY_Y,KEY_K,KEY_O,KEY_D,KEY_N,KEY_Q]: press(key)
	for button in [ui.TAB_MODE,ui.LAYER,ui.LIGHT,ui.MENU]: click(button.get_center())
	await settle()
	check(city.mode=="map" and city.shift_game==game and world.wartime and not ui.landmarks,"Free roam navigation stays disabled on shift")
	check(city.player.position==player and city.truck.position==parked and city.pin==destination,"Browsing the route never teleports or overwrites the journal pin")
	press(KEY_M)
	check(city.mode=="shift" and game.page=="board","M returns to dispatch board")
	press(KEY_TAB)
	click(ui.TRAVEL.get_center())
	check(city.mode=="shift" and game.page=="" and game.ui.visible,"Resume button returns to walking")
	for key in [KEY_ESCAPE,KEY_ENTER,KEY_TAB]:
		press(KEY_TAB)
		check(city.mode=="map","Tab brings up city atlas on foot")
		press(key)
		check(city.mode=="shift" and game.page=="","Resume with "+OS.get_keycode_string(key))

	# Put one crate on the truck so the real driving control is available.
	game.book.load_crate("R1")
	game.reset_crate("R1")
	press(KEY_F)
	press(KEY_TAB)
	await settle("city-truck-atlas")
	check(game.driving and city.mounted and city.mode=="map","Open city atlas while driving")
	press(KEY_ENTER)
	check(game.driving and city.mode=="shift" and city.truck.position==parked,"Return to the same truck without fast travel")
	game.action("closing")
	game.action("roam")
	await settle()
	check(city.mode=="" and city.shift_game==null and city.world==world and city.places.visible,"Off duty resumes exploration in the same city")
	check([ui.pan,ui.zoom,ui.landmarks]==saved_view and world.wartime==era,"Original atlas view and city era return")
	press(KEY_M)
	await settle()
	check(city.mode=="map" and ui.visible and ui.shift_selection==-1,"Normal atlas reopens without story controls")
	city.wind.stop()
	city.queue_free()
	for i in 6:
		await process_frame
		OS.delay_msec(15)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	print("Failures: ",failures)
	quit(failures)
