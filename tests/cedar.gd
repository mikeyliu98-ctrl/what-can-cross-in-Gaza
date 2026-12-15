extends SceneTree

# Use a real body and the streamed site. A passing camera alone cannot
# verify that the entry and the staging spots are clear.
var checks=0
var failures=0
var game
var sites
var frame

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func advance(n):
	for i in n:
		sites.update(game.player.position,game.book,1./60.)
		await physics_frame

func walk(direction):
	var delta=frame.basis.x*direction*.074
	for i in 74:
		var hit=game.player.move_and_collide(delta)
		if hit:
			print("Obstacle ",hit.get_collider()," at ",frame.affine_inverse()*game.player.position)
			return false
		await advance(1)
	return true

func run():
	game=load("res://mission.tscn").instantiate()
	game.journal_path="user://cedar-%d.cfg"%OS.get_process_id()
	root.add_child(game)
	await process_frame
	game.route.enable_campaign()
	game.shift=6
	game.start_dispatch()
	game.page="board"
	game.set_physics_process(false)
	game.ui.hide()
	game.book.entry="Cleared"
	sites=game.sites_root
	frame=game.route.frame(game.route.DISTANCES[2])
	game.truck.transform=frame
	game.player.position=frame*Vector3(0.,.04,4.2)
	game.city.stream(game.route.stop(2),true)
	sites.presentation("",-1,false)
	await advance(3)
	check(sites.arms.size()==1,"campaign removes the obsolete gate")
	check(sites.entry.travel==0.,"closed doorway on approach")
	var yaw=frame.basis.get_euler().y
	var pos=frame*Vector3(4.66,.04,0)
	check(not game.city.clear_at(pos,.3,.3,yaw),"unopened leaves have collision")
	game.player.position=frame*Vector3(2.2,.04,0)
	check(await walk(1.),"can enter from a parked truck")
	check(sites.entry.travel==1. and sites.entry.folds[1].scale.z<.1,"leaves open and curtains gather")
	check(game.in_zone(0),"walk reaches the receiving zone")
	check(game.city.clear_at(pos,.35,.75,yaw),"open threshold has physical clearance")
	for n in 8:
		var slot=frame*Vector3(6.+n%3,.47,floor(n/3.)-1.)
		check(game.city.clear_at(slot,.44,.44,yaw),"staging spot "+str(n))
	check(await walk(-1.),"can return to truck")
	check(not sites.entry.latch.playing,"effects muted")
	# Replay stepping past a receipt, then restore a previously signed stack.
	sites.presentation("signed",0,false)
	game.book.sites[0].received=5
	await advance(2)
	sites.rana.set_process(false)
	for i in 5:
		sites.rana.writing_time=.35+i*.32
		sites.rana.animate(.01,0.)
		await advance(1)
		var target=sites.rana.POINT+Vector3(i*sites.rana.STEP,0,.01)
		check(sites.rana.tip_position.distance_to(target)<.004,"pen reaches mark "+str(i+1))
		check(sites.strokes.visible_instance_count==i+1,"ink appears on contact "+str(i+1))
	check(not sites.scribble.playing,"pencil muted")
	sites.presentation("",-1,false)
	await advance(1)
	check(not sites.rana.writing and sites.strokes.visible_instance_count==5,"full marks remain after dismissal")
	game.player.position=frame*Vector3(0.,.04,205.)
	await advance(2)
	check(not sites.sections[2].visible and not sites.rana.visible,"distant site culled")
	game.player.position=frame*Vector3(3.,.04,0.)
	await advance(1)
	check(sites.sections[2].visible and sites.rana.visible and sites.strokes.visible_instance_count==5,"revisit preserves the register")
	game.queue_free()
	for i in 5: await process_frame
	print("Cedar checks ",checks," failures ",failures)
	quit(1 if failures else 0)
