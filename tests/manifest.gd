extends SceneTree

# The regular driving and manual crate controls are covered by dispatch.gd.
# Move the truck between stops here, then park and use the real shift actions.
var game
var journal="user://manifest-test-%d.cfg"%OS.get_process_id()
var failures=0
var checks=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
	return ok

func title():
	game=load("res://mission.tscn").instantiate()
	game.journal_path=journal
	root.add_child(game)
	current_scene=game
	for i in 2: await physics_frame

func unload():
	game.queue_free()
	for i in 6:
		await process_frame
		OS.delay_msec(15)

func limits():
	var initial=game.book.crates.duplicate(true)
	for invalid in [[0,0,0],[5,4,0],[5,0,2]]:
		game.plan=invalid.duplicate()
		game.action("load_plan")
		check(game.page=="plan" and not game.driving and game.book.crates==initial,"Invalid plan leaves the yard intact "+str(invalid))
	game.plan=[0,0,0]
	for i in 6: game.action("add0")
	check(game.plan==[5,0,0],"A request caps its allocation")
	for i in 2: game.action("add2")
	check(game.plan==[5,0,1],"Both ready-to-eat requests share six crates")
	for i in 3: game.action("add1")
	check(game.plan==[5,2,1],"Only eight positions on the truck")
	for i in 2: game.action("less0")
	for i in 2: game.action("add2")
	check(game.plan==[3,2,3],"Freeing a slot also frees the shared stock")
	check(game.book.crates==initial,"Planning alone never moves cargo")

func manual_load():
	game.action("play")
	game.grab("D6")
	game.action("board")
	game.action("plan")
	game.action("load_plan")
	check(game.page=="plan" and game.carried==["D6"] and game.book.ids("truck").is_empty(),"Reject packing while the player is still carrying a crate")
	game.action("play")
	game.interact()
	check(game.book.ids("truck")==["D6"],"Manual loading is still available")
	game.action("board")
	game.action("plan")

func load_truck(variant,skip=true):
	game.shift=variant
	game.action("start")
	if not check(game.page=="board","Start at dispatch"): return false
	game.action("plan")
	if not check(game.page=="plan","Open the manifest"): return false
	if variant==6:
		limits()
		manual_load()
	else:
		for i in 5: game.action("add0")
	var expected=game.plan.duplicate()
	var fuel=game.fuel
	game.action("load_plan")
	if not check(game.page=="loading_film","Confirm a valid plan"): return false
	if skip: game.action("skip_film")
	else:
		for i in 480:
			await physics_frame
			if game.page!="loading_film": break
	if not check(game.page=="" and game.driving and game.city.mounted,"Hand control to the driver"): return false
	check(game.plan==expected and game.fuel==fuel,"Loading keeps the chosen split and consumes no fuel")
	check(game.carried.is_empty() and not game.player.visible and not game.player.collision_layer,"No manual cargo or avatar in the cab")
	check(game.strapped and game.straps.visible,"The team secured the load")
	check(game.book.ids("truck","R").size()==expected[0]+expected[2] and game.book.ids("truck","D").size()==expected[1],"Truck matches the plan")
	var slots=[]
	for id in game.book.ids("truck"):
		var slot=game.book.crates[id].slot
		check(slot>=0 and slot<game.book.CAPACITY and slot not in slots,"Unique slot for "+id)
		slots.append(slot)
		var body=game.bodies[id]
		check(body.visible and body.freeze and body.position.distance_to(game.slot(id))<.025,"Physical crate at slot "+id)
	check(slots.size()+game.book.ids("yard").size()==game.bodies.size(),"Reserve stock remains at the yard")
	return true

func park(stop):
	if not game.driving: game.drive_toggle()
	if not check(game.driving,"Board truck to approach stop "+str(stop)): return false
	game.truck.transform=game.route.frame(game.route.DISTANCES[stop])
	game.city.stream(game.city.point(game.truck.position),true)
	for id in game.book.ids("truck"): game.reset_crate(id)
	game.drive_toggle()
	return check(not game.driving and game.route.parked(stop,game.truck.position),"Park at "+game.route.STOPS[stop])

func cross():
	if not park(1): return false
	if not check(game.page=="border","Load still requires entry"): return false
	for action in ["present","skip","transfer","play"]: game.action(action)
	return check(game.book.entry=="Cleared" and game.book.ids("storage").is_empty(),"All cleared cargo transferred")

func offer(i,count):
	if not park(game.route.SITES[i]): return false
	if not check(game.page=="arrival" and game.arrived==i,"Correct receiving team"): return false
	game.action("handoff")
	if not check(game.page=="handoff","Open delivery amount selector"): return false
	if game.shift==6 and i==0:
		check(game.give_count==3 and game.Manifest.reserved_short(game)==0,"Default delivery preserves the north allocation")
		for n in 3: game.action("give_more")
		check(game.give_count==5 and game.Manifest.reserved_short(game)==2,"Warn exactly how many reserved crates would be used")
		var before=game.book.crates.duplicate(true)
		for n in [0,6]:
			game.give_count=n
			game.action("send_load")
			check(game.page=="handoff" and game.book.crates==before,"Invalid delivery preserves the load")
	game.give_count=count
	game.action("send_load")
	return true

func mixed():
	if not await load_truck(6): return
	if not cross(): return
	var start=game.book.minutes
	if not offer(0,2): return
	var delivered=game.book.ids("received")
	check(delivered.size()==2 and game.book.sites[0].received==2,"A partial batch issues two receipts")
	check(game.book.ids("truck","R").size()==4 and game.book.ids("truck","D").size()==2,"Only requested cargo leaves the truck")
	check(game.book.minutes==start+10,"Two receipts cost ten minutes")
	for id in delivered:
		check(game.book.crates[id].site==0 and not game.bodies[id].visible and not game.bodies[id].collision_layer,"Remove signed cargo "+id)
	game.action("send_load")
	check(game.book.ids("received")==delivered,"A stale confirmation never signs twice")
	game.action("board")
	game.action("save_shift")
	if not check(game.page=="saved_shift","Save after a partial handoff"): return
	await unload()
	await title()
	game.action("continue_shift")
	if not check(game.page=="board" and game.city!=null,"Resume an assisted shift"): return
	check(game.plan==[3,2,3] and game.book.ids("received")==delivered and game.book.sites[0].received==2,"Allocations and receipts survive a cold restart")
	game.action("play")
	game.book.advance(715-game.book.minutes)
	if not offer(1,2): return
	check(game.book.sites[1].received==1 and game.book.sites[1].access=="Closed" and game.book.meals,"Stop when the kitchen closes after the first receipt")
	check(game.book.minutes==720 and game.book.ids("truck","D").size()==1 and game.book.ids("zone").is_empty(),"The second dry crate stays on board at noon")
	game.finish()

func interruption(variant,limit):
	if not await load_truck(variant,variant!=0): return
	if not cross(): return
	var start=game.book.minutes
	if not offer(0,5): return
	check(game.book.sites[0].received==limit and game.book.ids("received").size()==limit,"Interrupt after receipt "+str(limit))
	check(game.book.minutes==start+limit*5 and game.book.ids("truck").size()==5-limit,"Only signed cargo consumed time and left the bed")
	if variant==0:
		check(game.page=="evac" and game.book.incident=="evacuation" and game.book.affected==0,"Evacuation pauses the correct site")
		game.action("check")
		game.action("skip")
		check(game.book.sites[0].access=="Closed" and game.book.sites[2].need==5,"Verification still updates the other request")
	else:
		check(game.page=="impact","The disruption starts immediately")
		for i in 90: await physics_frame
		check(game.book.disabled and game.book.ids("destroyed").size()==4 and game.book.ids("received").size()==1,"Debrief counts only the first receipt")

func run():
	await title()
	await mixed()
	await unload()
	if not failures:
		for variant in [0,1]:
			await title()
			await interruption(variant,3 if variant==0 else 1)
			await unload()
	for path in [journal,journal+".shift"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Manifest checks ",checks," failures ",failures)
	quit(1 if failures else 0)
