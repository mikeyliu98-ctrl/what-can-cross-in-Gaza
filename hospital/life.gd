extends Node3D

# Fictional staff and visitors in the January 2023 interpretation.
# The scene owns input and story state. This node owns the daily routines,
# keeping all staff at their station so they can be found again.
const Staff=preload("res://hospital/staff.gd")
const Walker=preload("res://walker.gd")
const VOICES="res://hospital/audio/"
var actors={}
var visitors=[]
var routes=[]
var player:Node3D
var speaker=""
var sounds
var voice=AudioStreamPlayer.new()
var clips=JSON.parse_string(FileAccess.get_file_as_string("res://data/hospital_audio.json"))
var voices_enabled=true
var subtitle=""
var levels=""
var output_latency=0.
var timer=0.

func build(avatar:Node3D,soundscape=null):
	player=avatar
	sounds=soundscape
	var settings=ConfigFile.new()
	settings.load("user://settings.cfg")
	voices_enabled=settings.get_value("effects","Arabic voices",true)
	output_latency=AudioServer.get_output_latency()
	add_child(voice)
	worker("receptionist",Vector3(-5,0,-9.25),PI,0,1,1,1)
	worker("pharmacist",Vector3(13,0,-16.3),PI,1,2,0,7)
	worker("nurse",Vector3(-12,0,-18),PI,0,1,2,4)
	worker("gardener",Vector3(4,0,-32),PI,1,0,1,3)
	worker("driver",Vector3(4.6,0,8),PI*.5,1,2,1,8)
	# Outpatient seating, then the garden bench under the trees.
	var reader=visitor(Vector3(4.14,0,-8.025),PI*.5,1,1,11,"read")
	var aunt=visitor(Vector3(-10,0,-36.23),PI,0,1,5,"sit")
	# Each stop describes a position, a person or landmark to turn towards,
	# and the length of the visit. Keep the centre of all public walks clear.
	walk(.98,0,1,2,[
		[Vector3(1.46,0,-4.41),Vector3(-5,1.53,-9.25),3.7],
		[Vector3(1.71,0,-7.42),reader,4.2],
		[Vector3(2.07,0,-10.07),null,0.],
		[Vector3(5.36,0,-10.12),Vector3(7.79,2.25,-7.72),5.5],
		[Vector3(2.28,0,-10.62),null,0.]])
	walk(.9,1,2,6,[
		[Vector3(-3.82,0,-32.43),Vector3(0,.87,-35),6.4],
		[Vector3(-6.19,0,-29.53),null,0.],
		[Vector3(-8.1,0,-30.37),null,0.],
		[Vector3(-8.87,0,-34.69),aunt,8.2],
		[Vector3(-7.21,0,-34.09),null,0.]])
	# A visitor walks through the open gate and checks both directions
	# before crossing back to the flower stand opposite the hospital.
	walk(1.21,0,2,7,[
		[Vector3(-1.48,0,18.05),Vector3(-7.12,1.72,15.5),2.3],
		[Vector3(-1.52,0,10.06),null,0.],
		[Vector3(-8.04,0,9.87),Vector3(-8.,1.,7.),6.2],
		[Vector3(-1.51,0,10.31),null,0.],
		[Vector3(-1.48,0,18.32),Vector3(-16.5,1.1,20.18),1.9],
		[Vector3(-1.41,0,27.61),null,0.],
		[Vector3(-4.53,0,30.77),Vector3(-4.37,.91,32.61),8.4],
		[Vector3(-1.42,0,27.67),Vector3(13.,1.,25.86),1.7]])

func worker(id,at,facing,gender,style,tone,variant):
	var actor=Staff.new()
	actor.name=id
	actor.role=id
	actor.indoor=true
	if id=="gardener": actor.activity="sweep"
	dress(actor,at,facing,gender,style,tone,variant)
	actors[id]=actor

func visitor(at,facing,gender,style,variant,task=""):
	var body=Walker.new()
	body.activity=task
	body.seated=task!=""
	body.seat=.46
	dress(body,at,facing,gender,style,variant%3,variant)
	visitors.append(body)
	return body

func dress(body,at,facing,gender,style,tone,variant):
	body.npc=true
	body.crew=false
	body.carries=false
	body.variant=variant
	body.identity.gender=gender
	body.identity.style=style
	body.identity.tone=tone
	body.position=at
	body.rotation.y=facing
	body.base_yaw=facing
	add_child(body)
	body.collision_layer=0
	body.collision_mask=0

func walk(speed,gender,style,variant,path):
	var direction=path[1][0]-path[0][0]
	var body=visitor(path[0][0],atan2(-direction.x,-direction.z),gender,style,variant)
	routes.append({"body":body,"path":path,"speed":speed,"index":0,"wait":variant*.21,"stride":0., "yield_time":0., "aside":null})

func get_actor(id:String) -> Node3D:
	return actors.get(id)

func _unhandled_input(event):
	if speaker!="" and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_R:
		set_speaker(speaker,subtitle)

func set_speaker(id:String,line:String=""):
	voice.stop()
	levels=""
	if speaker!="": actors[speaker].end_line()
	speaker=id if actors.has(id) else ""
	subtitle=line
	if sounds: sounds.conversation=speaker!=""
	if speaker=="": return
	var person=actors[speaker]
	person.begin_line(line)
	if not voices_enabled or not clips.has(line): return
	# Load only the active 3–5 second clip. Subtitles remain usable if
	# a newly written line does not have a recording yet.
	var path=VOICES+clips[line][0]+".ogg"
	if not ResourceLoader.exists(path): return
	voice.stream=load(path)
	levels=clips[line][1]
	voice.play()
	person.speech_level=0.
	person.reply_left=voice.stream.get_length()

func sync_mouth(dt):
	if speaker=="" or levels=="": return
	var person=actors[speaker]
	if not voice.playing:
		person.end_line()
		levels=""
		return
	# Match the 40 ms RMS envelope to what has reached the speakers.
	var t=maxf(0.,voice.get_playback_position()+AudioServer.get_time_since_last_mix()-output_latency)*25.
	var target=0.
	if int(t)+1<levels.length():
		target=lerpf(float(levels[int(t)]),float(levels[int(t)+1]),t-floorf(t))*.069
	person.speech_level=lerpf(person.speech_level,target,1.-exp(-dt*31.))

func _process(dt):
	if not is_visible_in_tree() or not is_instance_valid(player): return
	timer+=dt
	sync_mouth(dt)
	var eye=player.global_position+Vector3.UP*1.52
	var here=to_local(player.global_position)
	for id in actors:
		var actor=actors[id]
		var to=here-actor.position
		var distance=to.length_squared()
		var angle=atan2(-to.x,-to.z)
		var offset=angle_difference(actor.base_yaw,angle)
		var engaged=id==speaker or (distance<13. and absf(offset)<1.9)
		actor.attention=eye if engaged else null
		# Let the head lead the shoulders as someone comes to the desk.
		var turn=offset if id==speaker else clampf(offset,-.79,.79)*.68
		var target=actor.base_yaw+(turn if engaged else 0.)
		actor.rotation.y=lerp_angle(actor.rotation.y,target,1.-exp(-dt*3.4))
	for guest in visitors:
		if not guest.seated: continue
		var to=here-guest.position
		guest.attention=eye if to.length_squared()<5. and to.dot(-guest.basis.z)>.1 else null
		guest.talking=false
	for route in routes:
		stroll(route,here,eye,dt)
	if sounds: sounds.staff_foley(actors,here,dt)

func stroll(route,here,eye,dt):
	var body=route.body
	var stop=route.path[route.index]
	var to=here-body.position
	to.y=0.
	body.walk_speed=0.
	body.attention=null
	body.talking=false
	if route.wait>0.:
		route.wait-=dt
		var focus=stop[1]
		if focus!=null:
			if focus is Node3D:
				# A reader looks up. At the arbour, mother and son exchange
				# a few gestures before he walks back towards the fountain.
				if focus.attention==null: focus.attention=body.global_position+Vector3.UP*1.52
				var beat=stop[2]-route.wait
				body.talking=beat>1.3 and beat<2.55
				focus.talking=beat>3.1 and beat<4.67
				focus=focus.position+Vector3.UP*1.18
			var gaze=focus-body.position
			body.attention=to_global(focus)
			body.rotation.y=lerp_angle(body.rotation.y,atan2(-gaze.x,-gaze.z),1.-exp(-dt*3.))
		return
	var goal=route.path[(route.index+1)%route.path.size()][0]
	var dest=(goal if route.aside==null else route.aside)-body.position
	var left=dest.length()
	if left<.08:
		if route.aside!=null:
			route.aside=null
			return
		route.index=(route.index+1)%route.path.size()
		route.wait=route.path[route.index][2]
		return
	var forward=dest/left
	var along=to.dot(forward)
	if to.length_squared()<3.25 and along>0. and (to-forward*along).length_squared()<.49:
		# First give way, then walk around a stationary person if the aisle
		# is wide enough. A blocked destination stays reserved for the player.
		body.attention=eye
		route.yield_time+=dt
		if route.yield_time>.52 and goal.distance_squared_to(here)>1.21:
			route.yield_time=0.
			route.aside=step_aside(body,goal,here)
		return
	route.yield_time=0.
	var angle=atan2(-forward.x,-forward.z)
	var delta=angle_difference(body.rotation.y,angle)
	body.rotation.y+=clampf(delta,-2.3*dt,2.3*dt)
	if absf(delta)>.42: return
	body.walk_speed=route.speed*clampf(left/.72,.31,1.)*(1.+.037*sin(timer*2.+body.variant))
	var step=minf(left,body.gait*minf(dt,.15))
	body.position+=forward*step
	route.stride+=step
	if route.stride>.61:
		route.stride-=.61
		if sounds and to.length_squared()<64.:
			sounds.pass_by(body.position,body.position.z<0. and body.position.z> -24.)


# Only test the two short alternatives when a visitor has actually stopped.
# Check the return leg too, to avoid turning the corner into a chair or post.
func step_aside(body,goal,here):
	var from=body.position
	var across=(goal-from).normalized().cross(Vector3.UP)
	if across.dot(here-from)>0.: across=-across
	var query=PhysicsShapeQueryParameters3D.new()
	query.shape=CapsuleShape3D.new()
	query.shape.radius=.34
	query.shape.height=1.69
	query.collision_mask=5
	query.exclude=[body.get_rid()]
	var space=get_world_3d().direct_space_state
	for side in [1.,-1.]:
		var waypoint=Vector3(here.x,0.,here.z)+across*side*1.14
		query.transform.origin=from+Vector3.UP*.89
		query.motion=waypoint-from
		if space.cast_motion(query)[0]<1.: continue
		query.transform.origin=waypoint+Vector3.UP*.89
		query.motion=goal-waypoint
		if space.cast_motion(query)[0]>=1.: return waypoint
	return null
