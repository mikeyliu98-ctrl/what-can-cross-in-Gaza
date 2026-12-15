extends SceneTree
# Exercise the atlas through ordinary input, then move the actual collision
# body along the route. No fast travel between the three pages of a walk.
var city
var guide
var journal="user://walks-test-%d.cfg"%OS.get_process_id()
var failures=0
var checks=0
var distance=0.
var detours=0

func _initialize(): call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		print("FAIL ",label)
		failures+=1
	return ok

func press(k,unicode=0):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.pressed=down
		e.physical_keycode=k
		e.unicode=unicode if down else 0
		root.push_input(e,true)

func settle():
	await physics_frame
	await physics_frame

func launch():
	city=load("res://city.tscn").instantiate()
	city.journal_path=journal
	root.add_child(city)
	city.set_physics_process(false)
	guide=city.guide
	guide.ready()
	await settle()

func unload():
	city.wind.stop()
	city.queue_free()
	for n in 6:
		await process_frame
		OS.delay_msec(15)

func directory():
	var ui=city.ui
	press(KEY_P)
	check(ui.directory and ui.order.size()==25,"City directory")
	var seen={}
	for i in 25:
		press(KEY_DOWN)
		seen[city.places.selected]=true
		check(ui.directory_page==i/ui.PAGE_SIZE,"Follow directory selection")
	check(seen.size()==25 and not seen.has(-1),"All city places selectable")
	press(KEY_RIGHT)
	check(ui.directory_page==0,"Page wraps")
	ui.click(ui.SEARCH.get_center())
	for c in "port":
		press(c.to_upper().unicode_at(0),c.unicode_at(0))
	check(ui.order.size()==1 and ui.query=="port","Type a name without triggering game shortcuts")
	press(KEY_ENTER)
	check(city.places.marks[city.places.selected].kind=="port" and city.mode=="map","Select first match")
	press(KEY_SLASH)
	ui.filter_places("مستشفى")
	check(ui.order.size()>1,"Arabic names")
	ui.filter_places("zzzz")
	press(KEY_ESCAPE)
	check(ui.order.size()==25 and not ui.searching,"Clear search")
	ui.click(ui.BROWSE.get_center())
	check(not ui.directory,"Return to journal")

func here():
	return city.point(city.player.position)

func move_to(goal):
	# A parked vehicle or wartime rubble may require stepping to one side.
	# Accept only a continuous path with the player's full collision shape.
	var delta=goal-here()
	var side=delta.normalized().orthogonal()
	for offset in [0.,.55,-.55,1.1,-1.1,1.65,-1.65,2.2,-2.2,2.75,-2.75]:
		var point=goal+side*offset
		if not city.allowed(point): continue
		var motion=city.pos(point-here())
		if city.player.test_move(city.player.global_transform,motion): continue
		if city.player.move_and_collide(motion): return false
		distance+=motion.length()
		if offset!=0: detours+=1
		return true
	return false

func follow(i,j):
	guide.update(here(),city.pin)
	var tag="%s / %d / %s"%[city.walks[i][0],j+1,city.world.wartime]
	if not check(guide.path.size()>0 and guide.path[-1].is_equal_approx(guide.walks[i][j]),tag+" map route"): return false
	var route=guide.path.slice(guide.index)
	for end in route:
		var start=here()
		var steps=ceili(start.distance_to(end)/.65)
		for n in steps:
			if city.stream_anchor.distance_to(here())>12.:
				city.stream(here(),true)
				await settle()
			var goal=start.lerp(end,(n+1.)/steps)
			if not move_to(goal):
				check(false,tag+" blocked at "+str(goal))
				return false
			guide.update(here(),city.pin)
	if not check(guide.at_stop(here()),tag+" reached marker"): return false
	press(KEY_E)
	check(city.mode=="memory" and guide.page==j,tag+" opens illustrated page")
	check(guide.counts.get(i,0)>=j+1,tag+" progress recorded")
	press(KEY_ENTER)
	return check(city.mode=="" and guide.active==(-1 if j==2 else i),tag+" returns to street")

func run():
	await launch()
	directory()
	check(guide.walks.size()==10 and guide.graph.get_point_count()>43000,"Street database")
	for war in [false,true]:
		city.world.set_wartime(war)
		for i in 10:
			city.ui.click(Vector2(1020,203+41*i))
			check(city.destination==i,"Journal row "+str(i))
			press(KEY_R)
			await settle()
			check(guide.active==i and guide.step==0 and city.mode=="","Walk or replay "+str(i))
			for j in 3:
				if not await follow(i,j):
					guide.pause()
					break
				if i==0 and j==0 and not war:
					var last=here()
					await unload()
					await launch()
					check(city.restored and guide.active==0 and guide.step==1 and here().distance_to(last)<.5,"Reopen at next stop")
					press(KEY_R)
					check(guide.active<0 and guide.counts.get(0)==1,"Pause preserves page")
					press(KEY_R)
					check(guide.step==1 and here().distance_to(last)<.5,"Continue in place")
			city.atlas()
			check(guide.completed()>=i+1,"Keepsake "+str(i))
	await unload()
	await launch()
	check(guide.completed()==10 and guide.active<0 and city.seen.size()==10,"Saved journal and completed walks")
	press(KEY_M)
	city.travel()
	city.update_nearest(here())
	press(KEY_E)
	check(city.mode=="note","Journal on foot")
	press(KEY_R)
	check(guide.active>=0 and guide.step==0 and guide.completed()==10,"Replay from note")
	await unload()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	print("Walked %.1f m, %d sidesteps, %d checks. Failures: %d"%[distance,detours,checks,failures])
	quit(1 if failures else 0)
