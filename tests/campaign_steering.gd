extends SceneTree

# Exercise every long drive on the same road, body, cargo and steering
# model as the player. Step at 30 Hz and stream the collision envelope
# every 12 m. No position overrides between transfer and parking.
const Nav=preload("res://campaign_navigation.gd")
const STEP=1./30.
var g
var held={}
var failures=0
var metres=0.
var steering_changes=0

func _initialize():
	call_deferred("run")

func key(k,down):
	if held.get(k,false)==down: return
	var e=InputEventKey.new()
	e.physical_keycode=k
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	held[k]=down
	if k in [KEY_A,KEY_D] and down: steering_changes+=1

func release():
	for k in held: key(k,false)

func drive(i):
	var fetched=Vector2.INF
	var stopped=0
	var peak=0.
	for frame in 26000:
		var here=g.city.point(g.truck.position)
		if here.distance_squared_to(fetched)>144.:
			g.city.stream(here,true)
			fetched=here
			await physics_frame
		var cue=Nav.trace(g)
		var remaining=cue.remaining()
		var look=clampf(2.4+absf(g.speed)*.40,2.4,8.)
		var target=cue.at(cue.along+look)
		var forward=Vector2.UP.rotated(-g.truck.rotation.y)
		var angle=forward.angle_to(target-here)
		var curve=absf((cue.at(cue.along+5.)-cue.foot).angle_to(cue.at(cue.along+15.)-cue.at(cue.along+5.)))
		var top=10. if curve<.12 else (5.8 if curve<.45 else 2.95)
		if absf(angle)>.23: top=minf(top,3.8)
		if remaining<10.: top=3.0
		var magnitude=angle+g.campaign.steer*.061
		key(KEY_A,magnitude<-.016)
		key(KEY_D,magnitude>.016)
		key(KEY_W,g.speed<top and remaining>3.5)
		key(KEY_SPACE,remaining<=3.5 or g.speed>top+1.)
		g.drive(STEP)
		metres+=here.distance_to(g.city.point(g.truck.position))
		peak=maxf(peak,cue.away)
		if g.speed<=.02:
			if g.route.parked(i,g.truck.position):
				release()
				g.drive_toggle()
				print("Parked ",i," at ",g.book.clock()," in ",roundi(frame*STEP)," s, peak lateral deviation ",snappedf(peak,.01)," m")
				if not g.driving: return true
			stopped+=1
		else: stopped=0
		if stopped>20 or cue.away>9.:
			print("Stuck ",i," after ",cue.along," / ",cue.meters[-1]," at ",here," angle ",angle," nearest ",cue.foot," delta ",cue.away)
			break
	release()
	failures+=1
	return false

func branch(north):
	g=load("res://mission.tscn").instantiate()
	g.journal_path="user://road-%d.cfg"%Time.get_ticks_usec()
	root.add_child(g)
	current_scene=g
	g.action("chapter")
	g.events.setup(1,true)
	g.set_physics_process(false)
	g.city.set_physics_process(false)
	g.action("load_plan")
	g.action("skip_film")
	if not await drive(1): return
	g.action("present")
	g.action("call_hala" if north else "leave_now")
	g.action("drive_on")
	if not await drive(g.target_stop()): return
	g.action("send_load")
	if g.page!="signed":
		failures+=1
		return
	g.action("next_leg")
	g.action("drive_on")
	if not await drive(2): return
	if g.arrived!=0 or g.book.minutes!=(815 if north else 707): failures+=1

func run():
	for north in [false,true]:
		await branch(north)
		var journal=g.journal_path
		g.queue_free()
		for f in 6: await process_frame
		for path in [journal,journal+".shift"]:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Steering checks over ",roundi(metres)," metres, ",steering_changes," steering inputs, failures ",failures)
	quit(1 if failures>0 else 0)
