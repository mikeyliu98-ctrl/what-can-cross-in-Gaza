extends RefCounted

# A single fictional moment on a full drive. The event only observes the
# truck and navigation. It cannot change a choice, cargo, control or time.
const Plume=preload("res://skyline_plume.gd")
const Roll=preload("res://distant_rumble.gd")
const Guide=preload("res://campaign_navigation.gd")
const DELAY=.48
var reaction=preload("res://street_reaction.gd").new()
var plume
var sound
var elapsed=-.65
var running=false
var seed_value=0
var next_try=0.
var heard=false
var caption=false
var side=1.

func prepare(g):
	if g.campaign.witnessed: return
	seed_value=g.events.snapshot().seed
	next_try=124.+float(seed_value%176)
	side=-1. if seed_value%2 else 1.
	plume=Plume.new()
	plume.setup(seed_value,false,(seed_value&2)==0)
	g.sites_root.add_child(plume)
	sound=AudioStreamPlayer.new()
	g.sites_root.add_child(sound)
	sound.volume_db=-11.
	sound.stream=Roll.make()

func stop():
	if is_instance_valid(sound):
		sound.stop()
		sound.queue_free()
		sound=null
	if is_instance_valid(plume):
		plume.queue_free()
		plume=null
	reaction.clear()
	running=false
	caption=false

func attempt(g):
	var c=g.campaign
	if c.to_stop==1 or c.assist_used or c.stage>=3 or c.once_parked or c.yielding: return
	if g.speed<3. or Input.is_physical_key_pressed(KEY_Q): return
	var cue=Guide.trace(g)
	if cue.away>9. or cue.remaining()<360. or cue.along<next_try: return
	if cue.next_bend!=-1 and cue.meters[cue.next_bend]-cue.along<65.: return
	if absf(cue.steering(g))>.27: return
	# Frame a distant skyline through an opening. Nearby façades and trees
	# still occlude the whole effect. Never move it to follow the camera.
	next_try=cue.along+28.
	var space=g.get_world_3d().direct_space_state
	for offset in [45.,-45.,66.,-66.]:
		var place=g.truck.to_global(Vector3(offset*side,0.,-127.))
		var eye=g.truck.to_global(Vector3(0.,3.2,-4.))
		var ray=PhysicsRayQueryParameters3D.create(eye,place+Vector3.UP*18.,1,[g.truck.get_rid()])
		if not space.intersect_ray(ray).is_empty(): continue
		place.y=0.
		plume.global_position=place
		c.witnessed=true
		running=true
		return

func tick(g,dt):
	if not is_instance_valid(plume): return
	if g.options["Quiet drive"] or not g.options["Distant airstrikes"]:
		if running: stop()
		return
	if running and (g.page=="passage" or g.campaign.once_parked or g.page in ["tickets","letters","closing"]):
		stop()
		return
	if g.city.mode!="shift" or g.page!="":
		if running:
			reaction.clear()
			sound.stream_paused=true
			if not g.options["Sudden sounds"]: sound.stop()
			if not g.options["Impact flash"]: plume.show_time(elapsed,false)
		return
	if not running:
		if not g.driving: return
		attempt(g)
		if not running: return
	if sound.stream_paused: sound.stream_paused=false
	elapsed+=dt
	if elapsed>=40.:
		stop()
		return
	plume.show_time(elapsed,g.options["Impact flash"])
	if not heard and elapsed>=DELAY:
		heard=true
		if g.options["Sudden sounds"]: sound.play()
		reaction.start(g,plume.global_position+Vector3.UP*14.)
	caption=g.options["Sound captions"] and heard and elapsed<DELAY+2.25
	reaction.tick(g,dt)

func camera(g):
	if not running or not g.driving or not g.options["Camera shake"] or g.page!="": return
	var t=elapsed-DELAY
	if t<0. or t>.72: return
	# Very small damped motion of the cab. The truck stays on its line.
	var pulse=.015*smoothstep(0.,.04,t)*exp(-6.*t)
	g.cam.position+=g.cam.basis*Vector3(sin(68.*t),sin(51.*t),0.)*pulse
