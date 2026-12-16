extends SceneTree

# Use the same split and drive from the same yard twice. The single choice
# at transfer should change access, viable deliveries and the replies.
var journal="user://before-noon-%d.cfg"%OS.get_process_id()
var game
var failures=0
var checks=0
var replies=[]

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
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

# Let the UI draw its current buttons before testing keyboard focus.
func choose(action,arrow=0):
	for i in 2: await process_frame
	if arrow: press(arrow)
	var ui=game.ui
	if not check(ui.focus<ui.actions.size() and ui.actions[ui.focus][0]==action,"Focused button is "+action+" on "+game.page): return false
	press(KEY_ENTER)
	return true

func title():
	game=load("res://mission.tscn").instantiate()
	game.journal_path=journal
	root.add_child(game)
	current_scene=game
	for i in 3: await process_frame

func unload():
	game.queue_free()
	for i in 6:
		await process_frame
		OS.delay_msec(15)

func drive(stop):
	var route=game.route
	var truck=game.truck
	var turn=0
	if not check(game.driving and game.page=="","Driver has control"): return false
	key(KEY_W,true)
	for i in 2700:
		await physics_frame
		var distance=route.offset(stop,truck.position).z
		if distance<(.05 if stop==1 else 4.): break
		var ahead=route.frame(route.DISTANCES[stop]-distance+10.).origin
		var aim=truck.to_local(ahead)
		var steer=0 if absf(aim.x)<.11 else (KEY_A if aim.x<0 else KEY_D)
		if steer!=turn:
			if turn: key(turn,false)
			if steer: key(steer,true)
			turn=steer
	if turn: key(turn,false)
	key(KEY_W,false)
	key(KEY_SPACE,true)
	for i in 100:
		if absf(game.speed)<.01: break
		await physics_frame
	key(KEY_SPACE,false)
	press(KEY_F)
	print("Stopped at ",route.STOPS[stop]," at ",game.book.clock())
	return check(not game.driving and route.parked(stop,truck.position),"Reached "+route.STOPS[stop])

func resume():
	press(KEY_M)
	press(KEY_S)
	if not check(game.page=="saved_shift","Save in the cab"): return false
	var minutes=game.book.minutes
	var reports=game.book.record.duplicate()
	var access=game.book.sites[2].access
	await unload()
	await title()
	if not await choose("story"): return false
	if not await choose("continue_shift"): return false
	if not check(game.page=="board" and game.chapter and game.driving,"Restore the chapter and the driver's seat"): return false
	check(game.book.minutes==minutes and game.book.record==reports,"Clock and access decision survive the restart")
	check(game.book.sites[2].access==access and game.plan==[0,4,4],"Access and manifest survive the restart")
	return await choose("play")

func dry_only():
	# Keep the original plan but remove the ready stock from this truck.
	# A stale click must not start a clearance request for unusable cargo.
	var ready=game.book.ids("truck","R")
	for id in ready: game.book.crates[id].state="storage"
	var before=game.book.minutes
	for i in 2: await process_frame
	check(game.ui.actions.size()==1 and game.ui.actions[0][0]=="leave_now","Only a usable route can take focus on the short route")
	check(not game.Morning.can_wait(game.book),"A requested split cannot substitute for the transferred cargo")
	game.action("call_hala")
	check(game.page=="choice" and game.book.minutes==before and game.book.sites[2].access=="Pending","A dry-only call cannot start the wait")
	game.book.transfer()
	check(game.Morning.can_wait(game.book),"The call becomes available with ready food aboard")

func kitchen_only():
	if not await choose("story"): return
	game.events.setup(1,true)
	for i in 2: press(KEY_LEFT)
	press(KEY_DOWN)
	for i in 2: press(KEY_RIGHT)
	press(KEY_DOWN)
	for i in 3: press(KEY_LEFT)
	if not check(game.plan==[0,5,0],"Select only ingredients on the city route"): return
	if not await choose("load_plan"): return
	press(KEY_SPACE)
	if not await drive(1): return
	if not await choose("present"): return
	for i in 2: await process_frame
	check(game.page=="choice" and game.ui.actions.size()==1,"No dry-only north button on the city route")
	if not await choose("leave_now",KEY_RIGHT): return
	var c=game.campaign
	check(game.page=="leg" and c.to_stop==3 and c.eta()=="11:05","Keyboard focus wraps to the useful stop")
	check(game.events.kitchen_limit(game.book,c.minutes())==5,"The kitchen can accept the full load")
	game.action("detour")
	check(c.eta()=="11:45" and game.events.kitchen_limit(game.book,c.minutes())==3,"The call leaves time for three of five receipts")
	game.action("detour")
	check(game.book.clock()=="10:34" and c.eta()=="11:05","Reconsidering a call costs no time")

func branch(wait_for_reply):
	# Old short-route saves still resume through the story book.
	game.action("classic_chapter")
	if not check(game.page=="plan" and game.book.minutes==590,"Open Before Noon at 09:50"): return
	for i in 2:
		press(KEY_DOWN)
		for n in 4: press(KEY_RIGHT)
	if not check(game.plan==[0,4,4],"Pick four dry and four ready crates by keyboard"): return
	press(KEY_3)
	if not check(game.page=="note" and game.note_site==2,"Hala's voice note opens in planning"): return
	if not await choose("plan",KEY_DOWN): return
	if not check(game.page=="plan" and game.plan==[0,4,4],"Return from voice note without losing the plan"): return
	if not await choose("load_plan"): return
	press(KEY_SPACE)
	if not await drive(1): return
	if not check(game.page=="border","Entry decision required"): return
	for action in ["present","skip","transfer"]:
		if not await choose(action): return
		if action=="skip":
			check(game.book.entry=="Cleared" and not game.Morning.can_wait(game.book),"Entry clearance alone does not transfer the cargo")
	if not check(game.page=="choice" and game.book.sites[2].access=="Pending","Both branches reach the same dilemma"): return
	await dry_only()
	var minutes=game.book.minutes
	if wait_for_reply:
		if not await choose("call_hala",KEY_DOWN): return
		check(game.page=="wait","The call takes time")
		if not await choose("skip"): return
		check(game.page=="inland_result" and game.book.minutes==minutes+65,"Skipping the screen still costs 65 minutes")
		check(game.book.sites[2].access=="Open" and game.target_stop()==5,"Hala is available")
		if not await choose("drive_on"): return
	else:
		if not await choose("leave_now"): return
		check(game.book.minutes==minutes and game.book.sites[2].access=="Closed","Leaving preserves time and closes the northern request")
		check(game.target_stop()==3,"Follow the kitchen marker")
	if not await resume(): return
	var i=2 if wait_for_reply else 1
	if not await drive(game.route.SITES[i]): return
	if not check(game.page=="arrival" and game.site_here()==i,"Park at the chosen partner"): return
	if not await choose("handoff"): return
	if not check(game.page=="handoff" and game.give_count==4,"Offer the intended split"): return
	press(KEY_LEFT)
	check(game.give_count==3,"Can reconsider a delivery")
	press(KEY_RIGHT)
	if not await choose("send_load"): return
	check(game.page=="signed" and game.book.sites[i].received==4 and game.book.ids("received").size()==4,"Sign exactly four receipts")
	check(game.book.meals!=wait_for_reply,"Only the early departure enables cooking")
	if wait_for_reply:
		check(game.book.minutes>=720 and game.book.sites[1].access=="Closed","The water runs out on the way north")
		if not await choose("finish",KEY_UP): return
	else:
		check(game.book.minutes<720,"All four dry crates arrive before noon")
		if not await choose("drive_on"): return
		check(game.driving and game.page=="","Return to the cab from the signed receipt")
		press(KEY_M)
		if not await choose("finish",KEY_UP): return
	check(game.page=="letters" and not FileAccess.file_exists(journal+".shift"),"The chapter ends in letters and clears its checkpoint")
	if not check(game.journal_saved and game.journal.record.signed[i]==4 and FileAccess.file_exists(journal+".campaign"),
			"Old chapter receipts become the next story day"): return
	var letters=[]
	for site in 3: letters.append(game.Morning.message(game,site))
	check(letters[0]!=letters[1] and letters[1]!=letters[2] and letters[0]!=letters[2] and not letters.has(""),"Three distinct replies")
	replies.append(letters)
	if not await choose("notebook",KEY_DOWN): return
	if not await choose("debrief",KEY_DOWN): return
	check(game.page=="debrief","Review the ledger after the letters")

func run():
	for wait_for_reply in [false,true]:
		await title()
		await branch(wait_for_reply)
		await unload()
		if failures: break
		DirAccess.remove_absolute(ProjectSettings.globalize_path(journal+".campaign"))
	if check(replies.size()==2,"Both branches completed"):
		check(replies[0][0]==replies[1][0],"Same unfilled request gives the same reply")
		check(replies[0][1]!=replies[1][1] and replies[0][2]!=replies[1][2],"Sami and Hala each respond to changed circumstances")
		await title()
		await kitchen_only()
		await unload()
	for path in [journal,journal+".shift",journal+".campaign"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Before Noon checks ",checks," failures ",failures)
	quit(1 if failures else 0)
