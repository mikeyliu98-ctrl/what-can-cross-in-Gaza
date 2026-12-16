extends SceneTree

# The same eight crates take three different journeys. Drive the opening and
# the final approaches with real key input, including after a cold restart.
var journal="user://pilot-test-%d.cfg"%OS.get_process_id()
var game
var failures=0
var checks=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error("%s  /  %s at %s"%[label,game.page,game.book.clock()])
	return ok

func key(code,down):
	var e=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func press(code):
	key(code,true)
	key(code,false)

func settle():
	await process_frame
	await process_frame

func title():
	game=load("res://mission.tscn").instantiate()
	game.journal_path=journal
	root.add_child(game)
	current_scene=game
	await settle()

func unload():
	game.queue_free()
	for i in 6:
		await process_frame
		OS.delay_msec(15)

# Locate the real UI command by navigating the drawn buttons. If a valid
# action exists only in mission.gd, the playthrough must fail.
func choose(action):
	await settle()
	var ui=game.ui
	for n in ui.actions.size():
		if ui.focus>=ui.actions.size() or ui.actions[ui.focus].is_empty(): return check(false,"Invalid keyboard focus")
		if ui.actions[ui.focus][0]==action:
			press(KEY_ENTER)
			return true
		press(KEY_DOWN)
	return check(false,"Cannot select "+action+" with keyboard")

func drive(stop):
	if not check(game.driving and game.page=="" and game.target_stop()==stop,"Driver controls the active route"): return false
	var route=game.route
	var truck=game.truck
	key(KEY_W,true)
	for i in 1400:
		await physics_frame
		if route.offset(stop,truck.position).z<(.05 if stop==1 else 4.): break
	key(KEY_W,false)
	key(KEY_SPACE,true)
	for i in 100:
		if absf(game.speed)<.01: break
		await physics_frame
	key(KEY_SPACE,false)
	press(KEY_F)
	print("Stopped at ",route.STOPS[stop]," at ",game.book.clock()," with ",game.fuel," L")
	if not check(not game.driving and route.parked(stop,truck.position),"Brake and park at "+route.STOPS[stop]): return false
	check(game.city.live.has(game.city.cell) and not game.city.live[game.city.cell].distant,"Detailed street present")
	for id in game.book.ids("truck"):
		check(game.bodies[id].visible and game.bodies[id].position.distance_to(game.slot(id))<.025,"Crate stayed aboard "+id)
	return true

func restart(pending,after_decision=false):
	var run_id=game.campaign.run_id
	var state=game.events.snapshot().duplicate(true)
	var target=game.target_stop()
	var clock=game.book.minutes
	var fuel=game.fuel
	var cargo=game.book.crates.duplicate(true)
	var truck=game.truck.transform
	var route=game.campaign.path.duplicate()
	if pending:
		if not await choose("incident_save"): return false
		if not check(game.page=="incident","Saving does not discard an offer"): return false
	elif not after_decision:
		press(KEY_M)
		press(KEY_S)
		if not check(game.page=="saved_shift","Save while in the cab"): return false
	if not check(FileAccess.file_exists(journal+".shift"),"Saved checkpoint to disk"): return false
	await unload()
	await title()
	if not await choose("story"): return false
	if not await choose("continue_shift"): return false
	if game.page=="continue_old" and not await choose("continue_original"): return false
	if not check(game.campaign.active and game.chapter and game.campaign.run_id==run_id,"Restored the original campaign"): return false
	check(game.route.campaign and game.target_stop()==target,"Restore the correct destination")
	check(game.campaign.path==route,"Restore the same street-by-street route")
	check(game.truck.transform.is_equal_approx(truck),"Truck returned to the same street")
	check(game.book.minutes==clock and is_equal_approx(game.fuel,fuel),"No repeat charge on resume")
	check(game.book.crates==cargo and game.plan==[2,3,3],"Original split and physical manifest")
	check(game.events.snapshot()==state,"The saved draw survives a cold restart")
	if pending: return check(game.page=="incident" and game.events.pending(),"Pending event opens before any new action")
	if after_decision: return check(game.page=="arrival" and not game.events.pending(),"A resolved offer never reopens")
	if not check(game.page=="board" and game.driving,"Continue in the cab with dispatch open"): return false
	return await choose("play")

func ride(stop,save_in_cab=false):
	if not check(game.page=="leg" and game.target_stop()==stop,"Review the next leg"): return false
	check(game.campaign.path.size()>=2,"Leg has waypoints")
	check(game.campaign.path[-1].distance_to(game.route.stop(stop))<1.,"Route ends at the correct marker")
	if save_in_cab:
		if not await choose("drive_on"): return false
		if not check(game.driving and game.page=="","Can start a full drive"): return false
		key(KEY_W,true)
		for i in 75: await physics_frame
		key(KEY_W,false)
		check(game.speed>0.,"The driver can choose Adel after setting off")
		var rolling=game.truck.transform
		press(KEY_BACKSPACE)
		check(game.truck.transform==rolling,"Cannot recover while moving")
		press(KEY_M)
		await settle()
		check(game.page=="board" and game.ui.actions.any(func(a): return a[0]=="ride"),"Dispatch offers a ride during a long leg")
		press(KEY_J)
	elif not await choose("ride"): return false
	if not check(game.page=="passage","Adel takes over for the middle distance"): return false
	if stop==5:
		for i in 200:
			await physics_frame
			if game.page!="passage": break
	else:
		press(KEY_SPACE)
	await settle()
	if not check(game.page=="" and game.driving and game.city.mounted,"Return control after the ride"): return false
	var left=game.route.offset(stop,game.truck.position).z
	check(left>25. and left<150.,"A final approach remains after the ride")
	press(KEY_V)
	check(game.campaign.hood_view,"Switch to the hood camera")
	press(KEY_V)
	check(not game.campaign.hood_view,"Restore the chase camera")
	var minutes=game.book.minutes
	var fuel=game.fuel
	key(KEY_Q,true)
	game.camera_pose()
	check(game.cam.global_basis.z.dot(game.truck.global_basis.z)<-.8,"Look back over the cargo")
	key(KEY_Q,false)
	game.camera_pose()
	check(game.cam.global_basis.z.dot(game.truck.global_basis.z)>.8,"Release Q to look ahead")
	if save_in_cab:
		var contents=game.book.ids("truck")
		var point=game.truck.position
		press(KEY_BACKSPACE)
		check(game.truck.position.distance_to(point)>4. and game.route.offset(stop,game.truck.position).z>left,"Rejoin the same road a little further back")
		check(game.fuel==fuel and game.book.minutes==minutes and game.book.ids("truck")==contents,"Recovery preserves clock, fuel and load")
		key(KEY_SPACE,true)
		for frame in 3: await physics_frame
		check(game.world.brake_lenses.emission_enabled,"Brake lights switch on")
		key(KEY_SPACE,false)
		for frame in 3: await physics_frame
		check(not game.world.brake_lenses.emission_enabled,"Brake lights switch off")
	press(KEY_J)
	check(game.page=="","No second ride on the same leg")
	press(KEY_M)
	await settle()
	check(not game.ui.actions.any(func(a): return a[0]=="ride"),"No handover button during final approach")
	press(KEY_J)
	check(game.page=="board","J stays in dispatch when handover is unavailable")
	press(KEY_ESCAPE)
	press(KEY_TAB)
	if not check(game.city.mode=="map","Open city atlas on approach"): return false
	press(KEY_1)
	press(KEY_5)
	press(KEY_ESCAPE)
	check(game.city.mode=="shift" and game.target_stop()==stop,"The atlas cannot bypass the active objective")
	check(minutes==game.book.minutes and is_equal_approx(fuel,game.fuel),"Browsing the atlas is free")
	if save_in_cab and not await restart(false): return false
	return await drive(stop)

func receive(site,amount,signed):
	if not check(game.page=="arrival" and game.site_here()==site,"Park beside the right partner"): return false
	if not check(game.give_count==amount,"Offer the intended quantity right at the desk"): return false
	if amount>1:
		press(KEY_LEFT)
		check(game.give_count==amount-1,"Can revise a handoff")
		press(KEY_RIGHT)
	var initial=game.book.minutes
	if not await choose("send_load"): return false
	if not check(game.page=="signed" and game.just_signed==signed and game.book.sites[site].received==signed,"Sign only valid receipts"): return false
	check(game.book.minutes==initial+5*signed,"Five minutes per signed crate")
	check(game.book.ids("truck").size()+game.book.ids("received").size()==8,"All eight crates accounted for")
	return true

func morning(north,detour):
	if not await choose("story"): return
	if game.page=="story_book":
		if not await choose("chapter"): return
		if not await choose("begin_story"): return
	if not check(game.page=="plan" and game.campaign.active and game.book.minutes==590,"Start the citywide chapter at 09:50"): return
	game.events.setup(2,false) # Fixed draw, different offers according to place and time.
	if not check(game.plan==[2,3,3],"Start with the suggested split"): return
	press(KEY_LEFT)
	check(game.plan==[1,3,3],"Able to adjust the first request")
	press(KEY_RIGHT)
	if not await choose("load_plan"): return
	press(KEY_SPACE)
	if not await drive(1): return
	check(game.page=="border" and game.book.minutes==609,"Cargo entry at 10:09")
	if not await choose("present"): return
	if not check(game.page=="choice" and game.book.minutes==634,"A single confirmation reaches the 10:34 call"): return
	if not await choose("call_hala" if north else "leave_now"): return
	if detour:
		if not await choose("detour"): return
	var target=5 if north else 3
	var first=2 if north else 1
	var arrival=764 if north else (705 if detour else 665)
	if not await ride(target,not north and not detour): return
	if not check(game.book.minutes==arrival,"Arrive at the quoted time"): return
	if not check(game.page=="incident" and game.events.pending(),"Arrival offers an eligible encounter"): return
	check(game.checkpoint.owned(),"Autosave the original offer")
	if north and not await restart(true): return
	if not await choose("incident0"): return
	var result="four" if north else ("checked" if detour else "runner")
	if not check(game.events.outcome()==result and not game.events.pending(),"The offer fits the partner and time"): return
	var paid=arrival+(5 if detour else 0)
	check(game.book.minutes==paid,"Apply the decision cost once")
	check(game.page=="arrival","The encounter returns control to the active partner")
	if detour and not await restart(false,true): return
	if north: check(game.plan==[1,3,4],"A fourth parcel reassigns one of Rana’s two")
	var amount=4 if north else 3
	var accepted=2 if detour else amount
	if not await receive(first,amount,accepted): return
	check(game.book.meals!=north,"Only Sami can start cooking")
	if detour:
		check(game.book.minutes==720 and game.book.ids("truck","D").size()==1,"An unsigned dry crate stays aboard at noon")
	var at_cedar=game.book.minutes+(36 if north else 27)
	if not await choose("next_leg"): return
	if not await ride(2): return
	check(game.book.minutes==at_cedar,"Charge the last leg exactly once")
	check(not game.events.pending() and game.events.outcome()==result,"No second offer on the way to Cedar")
	var rana=1 if north else 5
	if not await receive(0,rana,rana): return
	check(is_equal_approx(game.fuel,9.0 if north else 13.0),"Pay only the three leg costs")
	check(game.book.ids("truck","R").is_empty(),"All remaining ready food reaches Rana")
	var run_id=game.campaign.run_id
	if not await choose("finish"): return
	if not check(game.page=="letters" and game.journal.available(),"Replies lead to tomorrow’s ticket"): return
	check(not FileAccess.file_exists(journal+".shift"),"Closing a saved run removes its checkpoint")
	var record=game.journal.record.duplicate(true)
	check(record.run==run_id and record.outcome==result,"Record the correct run and decision")
	check(record.promised==game.plan and record.callback==game.events.callback(),"Record the revised promises and the reply")
	check(record.choice.is_empty(),"A new morning starts a new decision")
	check(record.signed==([1,0,4] if north else [5,accepted,0]),"Tomorrow remembers actual receipts")
	check(record.held.R==0 and record.held.D==(3 if north else int(detour)),"Carry unsigned stock into tomorrow")
	var original_city=game.city
	var origin=original_city.truck.transform
	var time=original_city.daylight
	if not await choose("tickets"): return
	if not check(game.page=="tickets","Open the ticket puzzle from the replies"): return
	press(KEY_TAB)
	check(game.journal.stage=="align","Tab goes straight to the sketch")
	check((game.journal.offset==0)==detour,"Calling ahead matches the tickets on day two")
	press(KEY_H)
	if not await choose("ticket_find"): return
	if not await choose("ticket_verify" if north else "ticket_visit"): return
	if "--all-chapters" in OS.get_cmdline_user_args():
		await through_bread(original_city,origin,time,north,record)
		return
	await unload()
	await title()
	if not await choose("story"): return
	if not await choose("tickets"): return
	check(game.page=="tickets" and game.journal.record.run==run_id,"Open the same book after a restart")
	check(game.journal.record.choice==("verify" if north else "visit"),"Tomorrow’s decision is durable")
	check(game.journal.record.signed==record.signed and game.journal.record.outcome==result,"Reopening the book preserves the morning")

# Extend the three opening playthroughs into the bakery story. Use assisted travel
# between stops here. The steering tests drive and walk each approach.
func through_bread(original_city,origin,time,north,record):
	for follow in [false,true]:
		await settle()
		var j=game.journal
		if not check(j.stage=="gate" and j.trip.follow_up==follow and original_city==game.city,"Use the same streets across chapters"): return
		press(KEY_TAB)
		await settle()
		press(KEY_E)
		if follow and not north:
			check(j.stage=="bells","Ring the second bell")
			press(KEY_2)
		if not check(j.stage=="arrival","Show the doorstep reply"): return
		await settle()
		press(KEY_ENTER)
		await settle()
		if not check(j.stage=="receipt" and j.record.visited and (j.record.appointment=="done")==follow,"Record each appointment once"): return
		if not follow: press(KEY_ENTER)
	if not await choose("ticket_kitchen"): return
	for k in [KEY_TAB,KEY_E,KEY_TAB,KEY_E,KEY_H]:
		press(k)
		await settle()
	if not check(game.journal.stage=="van_choice" and game.city==original_city,"Kitchen and market share the first shift streets"): return
	check(game.journal.trip.kitchen.stock==record.signed[1],"Shelves match the signed stock")
	press(KEY_1 if north else KEY_2)
	if not check(game.journal.stage=="dispatch","Van assigned"): return
	press(KEY_ENTER)
	await settle()
	if not check(game.journal.stage=="courtyard","Return after the one trip"): return
	press(KEY_ENTER)
	await settle()
	var ride=game.journal.trip.ride
	check(game.journal.stage=="ride_drive" and ride.pickup==north and original_city==game.city,"Start a fourth morning in the same truck and city")
	var road=game.journal.trip.cue.path
	check(road[0]==load("res://kitchen_roads.gd").PARK,"Parked beside kitchen")
	press(KEY_TAB)
	await settle()
	press(KEY_E)
	await settle()
	if not check(game.journal.stage=="ride_exchange" and game.journal.record.ride=="exchange","Encounter ready"): return
	press(KEY_ENTER)
	await settle()
	if north:
		check(game.journal.stage=="ride_return" and ride.cargo.passenger!=null,"The cook climbs into the truck")
		press(KEY_TAB)
		await settle()
		press(KEY_E)
		await settle()
	if not check(game.journal.stage=="ride_home" and game.journal.record.ride=="done","Day four job done"): return
	# Enter Dima’s memory from the original wartime streets, with the
	# dispatch props and free-roam data still present beneath this trip.
	var relay=record.outcome!="runner"
	var ending="bus_done" if north else "kitchen_done"
	press(KEY_ENTER)
	await settle()
	if not check(game.journal.stage=="bread_choose" and game.city==original_city,"Keep the original city for the bakery"): return
	press(KEY_1 if north else KEY_2)
	for second in [false,true]:
		await settle()
		if not check(game.journal.stage=="bread_drive" and game.journal.trip.ride.second==second,"Leave with the right load"): return
		if relay and second:
			press(KEY_H)
			press(KEY_C)
			await settle()
			if not check(game.journal.stage=="bread_call","Stop for the grocer"): return
			press(KEY_W)
		press(KEY_TAB)
		press(KEY_E)
		await settle()
		if not check(game.journal.stage=="bread_exchange","Reach the receiving partner"): return
		press(KEY_ENTER)
	await settle()
	check(game.journal.stage=="finale" and game.journal.record.finished and game.journal.record.bread==ending,"Record both allocations")
	press(KEY_ESCAPE)
	await settle()
	check(game.page=="letters" and original_city==game.city and not root.disable_3d,"Day one restored")
	check(game.city.truck.transform.is_equal_approx(origin),"original truck position restored")
	check(time==game.city.daylight and time==game.city.world.daylight_index,"light restored")
	check(game.journal.record.signed==record.signed and game.journal.record.held==record.held and game.journal.record.callback==record.callback,"stock and memory intact")
	await unload()
	await title()
	if not await choose("story"): return
	if not await choose("tickets"): return
	if not check(game.journal.stage=="finale" and not game.journal.trip and game.journal.record.bread==ending and game.journal.record.get("called",false)==relay,"Restore the final partner and phone call"): return
	if not check(game.journal.record.ride=="done" and game.journal.record.appointment=="done" and game.journal.record.kitchen==("pots" if north else "cooks"),"Restore the van decision and the Day 4 job after reopening"): return
	press(KEY_ESCAPE)
	check(game.page=="title","Exit to title")

func run():
	var cfg=ConfigFile.new()
	cfg.set_value("exploration","position",Vector2(-1516,-1216))
	cfg.set_value("walks","step",1)
	cfg.save(journal)
	var digest=FileAccess.get_sha256(journal)
	for path in [[false,false],[true,false],[false,true]]:
		await title()
		await morning(path[0],path[1])
		check(FileAccess.get_sha256(journal)==digest,"Campaign saves preserve free exploration")
		await unload()
		if failures: break
	for suffix in ["",".shift",".campaign"]:
		if FileAccess.file_exists(journal+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(journal+suffix))
	print("Campaign play checks ",checks," failures ",failures)
	quit(1 if failures else 0)
