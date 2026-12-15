extends SceneTree

# Studio screenshots of the rigged residents:
#   WCC_CAPTURES=/tmp/shots godot --path . --script tests/people_capture.gd
# WCC_WAR=1 shows wartime dust; WCC_SHOT=line|faces|life picks the view.

const Walker=preload("res://walker.gd")
var people=[]

func _initialize():
	call_deferred("run")

func person(p,yaw,gender,style,variant,crew=false,activity="",seat=.45,speed=0.):
	var w=Walker.new()
	w.npc=true
	w.crew=crew
	w.variant=variant
	w.identity.gender=gender
	w.identity.style=style
	w.identity.tone=variant%3
	w.activity=activity
	w.seat=seat
	w.seated=activity in ["sit","read","hug"]
	w.carries=activity==""
	w.position=p
	w.rotation.y=yaw
	w.walk_speed=speed
	root.add_child(w)
	people.append(w)
	return w

func snap(label):
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var path=OS.get_environment("WCC_CAPTURES")
	if path!="":
		root.get_texture().get_image().save_png(path+"/"+label+".png")
		print("saved ",label)

func run():
	var war=OS.get_environment("WCC_WAR")=="1"
	RenderingServer.global_shader_parameter_set("war",1. if war else 0.)
	preload("res://block.gd").wartime=war
	var env=WorldEnvironment.new()
	var e=Environment.new()
	var sky=Sky.new()
	sky.sky_material=ProceduralSkyMaterial.new()
	e.sky=sky
	e.background_mode=Environment.BG_SKY
	e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled=true
	env.environment=e
	root.add_child(env)
	var sun=DirectionalLight3D.new()
	sun.rotation=Vector3(-.7,.6,0)
	sun.light_energy=1.6
	sun.shadow_enabled=true
	root.add_child(sun)
	var ground=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new()
	ground.mesh.size=Vector2(30,30)
	var gm=StandardMaterial3D.new()
	gm.albedo_color=Color("a39883")
	ground.material_override=gm
	root.add_child(ground)
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.fov=40
	var shot=OS.get_environment("WCC_SHOT")
	if shot=="": shot="line"
	# Facing the camera (+Z): yaw PI turns a walker (facing -Z) round.
	person(Vector3(-2.5,0,0),PI,0,1,1,true)
	person(Vector3(-1.5,0,0),PI,1,0,2,true)
	person(Vector3(-.5,0,0),PI,0,1,3)
	person(Vector3(.5,0,0),PI,0,1,2)
	person(Vector3(1.5,0,0),PI,1,1,3)
	person(Vector3(2.5,0,0),PI,1,2,4)
	person(Vector3(3.5,0,0),PI,2,2,6)
	if shot=="life":
		people[2].walk_speed=1.1
		people[3].talking=true
		person(Vector3(-1,0,2),PI*.8,0,1,4,false,"hug",.0)
		person(Vector3(1,0,2.3),PI*1.2,1,2,5,false,"read",.45)
		person(Vector3(0,0,-1.2),PI,1,2,8,false,"sweep")
	for i in 40:
		await process_frame
	if OS.get_environment("WCC_NOBODY")=="1":
		for w in people: w.figure.parts.body.visible=false
	match shot:
		"legs":
			cam.position=Vector3(-1.5,.7,1.6)
			cam.look_at(Vector3(-1.5,.6,0))
		"faces":
			cam.position=Vector3(-1,1.55,1.6)
			cam.look_at(Vector3(-1,1.5,0))
			cam.fov=36
		"life":
			cam.position=Vector3(0,1.7,7.5)
			cam.look_at(Vector3(0,.9,0))
		_:
			cam.position=Vector3(.5,1.15,7.2)
			cam.look_at(Vector3(.5,.95,0))
	await snap("people_%s%s"%[shot,"_war" if war else ""])
	quit()
