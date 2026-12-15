extends SceneTree

# The next morning uses the same streets but does not move the player's
# saved free-roam position. Drive the whole leg, then test the guided route.
var file="user://tickets-%d.cfg"%OS.get_process_id()
var game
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

func launch():
	game=load("res://mission.tscn").instantiate()
	game.journal_path=file
	root.add_child(game)
	current_scene=game
	await settle()

func unload():
	game.queue_free()
	for n in 6:
		await process_frame
		OS.delay_msec(15)

func finish_day(id,outcome):
	game.campaign.run_id=id
	game.plan=[2,3,3]
	var event="slips" if outcome=="checked" else "seat"
	var data=game.events.snapshot()
	data.merge({"quiet":false,"deck":[event],"visited":[1],"event":event,"outcome":outcome},true)
	check(game.events.restore(data),"Set up first-day encounter")
	game.book.crates.D1.state="received"
	game.book.crates.D2.state="truck"
	game.book.crates.D3.state="truck"
	game.book.sites[1].received=1
	game.book.meals=true
	game.book.sites[2].access="Closed"
	return game.journal.persist(game)

func drive():
	game.action("tickets")
	var j=game.journal
	if not check(j.stage=="drive" and game.city and game.city.mounted,"Start day two in the cab"): return
	await settle()
	var c=game.city
	key(KEY_W,true)
	for n in 1500:
		await physics_frame
		if c.point(c.truck.position).distance_to(j.trip.PARK)<3.: break
	key(KEY_W,false)
	key(KEY_SPACE,true)
	for n in 60:
		await physics_frame
		if absf(c.velocity)<.01: break
	key(KEY_SPACE,false)
	if not check(c.point(c.truck.position).distance_to(j.trip.PARK)<4.,"Drivable street to the grocery"): return
	press(KEY_F)
	if not check(not c.mounted,"Park and exit the truck"): return
	key(KEY_W,true)
	for n in 80:
		await physics_frame
		if c.point(c.player.position).distance_to(j.trip.SHOP)<3.1: break
	key(KEY_W,false)
	press(KEY_E)
	if not check(j.stage=="align" and game.city==c and c.mode=="map","Grocery pauses without reloading the city"): return
	await settle()
	check(j.offset==1,"Yesterday’s circled awning gives an easier clue")
	press(KEY_ENTER)
	check(j.stage=="align" and j.hint,"Misaligned tickets give a direction")
	press(KEY_UP)
	check(j.offset==0,"Line up the two drawings")
	press(KEY_ENTER)
	await settle()
	if not check(j.stage=="choose","Find two gates"): return
	press(KEY_DOWN)
	press(KEY_ENTER)
	await settle()
	check(j.stage=="gate" and j.record.choice=="verify" and game.city==c and c.mounted,"Check the other address")
	check(j.persist(game) and j.record.choice=="verify","Retrying close leaves the decision intact")
	press(KEY_ESCAPE)
	check(game.page=="title","Return from chapter two")

func run():
	var old=ConfigFile.new()
	old.set_value("exploration","position",Vector2(345,633))
	old.set_value("walks","found",{4:3})
	old.save(file)
	var first=FileAccess.get_file_as_bytes(file)
	await launch()
	var j=game.journal
	check(not j.available(),"No notebook before any shift")
	check(finish_day("1".repeat(32),"checked"),"Durable first-day outcome")
	check(j.record.signed==[0,1,0] and j.record.held.D==2,"Only actual signatures are delivered")
	check(j.record.north=="Closed" and j.record.meals,"Remember the unanswered call and kitchen handoff")
	check(j.recent()==["checked"],"Remember a past outcome")
	await drive()
	await unload()
	if not failures:
		await launch()
		check(game.journal.record.choice=="verify","Reload the runner's decision")
		check(finish_day("2".repeat(32),"runner"),"Start a different run")
		check(game.journal.recent()==["checked","runner"],"Keep two recent outcomes")
		game.action("tickets")
		await settle()
		press(KEY_TAB)
		press(KEY_H)
		await settle()
		check(game.journal.stage=="align" and game.journal.offset==0,"Accessible guided alignment")
		press(KEY_ENTER)
		await settle()
		press(KEY_ENTER)
		check(game.journal.record.choice=="visit","Visit the known address")
		press(KEY_ESCAPE)
		await unload()
	check(FileAccess.get_file_as_bytes(file)==first,"The street walk left the exploration file untouched")
	var corrupt=FileAccess.open(file+".campaign",FileAccess.WRITE)
	corrupt.store_string("incomplete")
	corrupt.close()
	j.setup(file)
	check(not j.available(),"Invalid outcome data stays unavailable")
	for path in [file,file+".campaign"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Ticket journal checks ",checks," failures ",failures)
	quit(1 if failures else 0)
