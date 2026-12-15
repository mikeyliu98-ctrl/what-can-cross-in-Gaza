extends Node3D

# Fictional staff and visitors in the January 2023 interpretation.
# The scene owns player input and dialogue. This node owns the daily
# routines, keeping all staff at their station so they can be found again.
const Staff=preload("res://hospital/staff.gd")
const Walker=preload("res://walker.gd")
var actors={}
var visitors=[]
var routes=[]
var player:Node3D
var speaker=""

func build(avatar:Node3D):
	player=avatar
	worker("receptionist",Vector3(-5,0,-9.25),PI,0,1,1,1)
	worker("pharmacist",Vector3(13,0,-16.3),PI,1,2,0,7)
	worker("nurse",Vector3(-12,0,-18),PI,0,1,2,4)
	worker("gardener",Vector3(4,0,-32),PI,1,0,1,3)
	worker("driver",Vector3(4.6,0,8),PI*.5,1,2,1,8)
	# Outpatient seating, then the garden bench under the trees.
	visitor(Vector3(3.95,0,-8.025),PI*.5,1,1,11,"read")
	visitor(Vector3(-10,0,-36.23),PI,0,1,5,"sit")
	# Walking paths follow the unoccupied aisle, garden walk and forecourt.
	walk(Vector3(1,0,-19.7),Vector3(1,0,-5),.94,0,1,2)
	walk(Vector3(-14,0,-28),Vector3(14,0,-28),.87,1,2,6)
	walk(Vector3(-11.5,0,10.4),Vector3(-2.3,0,10.4),1.08,0,2,7)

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

func walk(a,b,speed,gender,style,variant):
	var direction=b-a
	var body=visitor(a,atan2(-direction.x,-direction.z),gender,style,variant)
	routes.append({"body":body,"path":[a,b],"speed":speed,"wait":variant*.21})

func get_actor(id:String) -> Node3D:
	return actors.get(id)

func set_speaker(id:String,subtitle:String=""):
	speaker=id if actors.has(id) else ""
	for key in actors:
		if key==speaker:
			actors[key].begin_line(subtitle)
		else:
			actors[key].end_line()

func _process(dt):
	if not is_visible_in_tree() or not is_instance_valid(player): return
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
	for route in routes:
		stroll(route,here,eye,dt)
	for guest in visitors:
		if guest.activity!="sit": continue
		var to=here-guest.position
		guest.attention=eye if to.length_squared()<5. and to.dot(-guest.basis.z)>.1 else null

func stroll(route,here,eye,dt):
	var body=route.body
	var path=route.path
	var to=here-body.position
	var dest=path[1]-body.position
	var left=dest.length()
	body.walk_speed=0.
	body.attention=null
	if route.wait>0.:
		route.wait-=dt
		return
	if left<.08:
		path.reverse()
		route.wait=randf_range(2.1,5.4)
		return
	var angle=atan2(-dest.x,-dest.z)
	var delta=angle_difference(body.rotation.y,angle)
	body.rotation.y+=clampf(delta,-2.3*dt,2.3*dt)
	if absf(delta)>.42: return
	var forward=dest/left
	# Allow the player to pass without walking through them.
	if to.length_squared()<1.45 and to.dot(forward)>.0:
		body.attention=eye
		return
	body.walk_speed=route.speed*clampf(left/.9,.28,1.)
	body.position+=forward*minf(left,body.gait*minf(dt,.15))
