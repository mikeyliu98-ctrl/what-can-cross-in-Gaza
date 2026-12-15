extends "res://hospital/palette.gd"

# Recessed fixed sidelights and two independently collidable sliding leaves.
const ENAMEL=Color("15534d")
const ALLOY=Color("a7a89c")
const SEAL=Color("252f30")
var sliders=[]
var travel=0.
var hold=0.
var opening=false
var servo=AudioStreamPlayer3D.new()

func build(sound):
	add_child(servo)
	servo.position.y=2.8
	servo.stream=sound
	servo.volume_db=-17.
	servo.max_distance=9.
	var glass=ShaderMaterial.new()
	glass.shader=preload("res://hospital/glass.gdshader")
	glass.set_shader_parameter("mottling",preload("res://textures/worn_cracked_plaster.jpg"))
	begin()
	box(Y*3.108,4.,.285,.28,ENAMEL)
	box(Y*2.965,4.,.045,.305,ALLOY,BRASS)
	box(Y*.014,4.,.028,.32,IRON,BRASS)
	for side in [-1,1]:
		box(Vector3(0,3.015,side*.145),4.,.014,.016,GOLD,BRASS)
		box(Vector3(0,3.092,side*.157),.29,.109,.064,SEAL,PANE)
		box(Vector3(0,3.092,side*.192),.075,.018,.01,Color("65efb9"),LIGHT)
		box(X*1.961*side+Y*1.5,.078,3.,.24,ALLOY,BRASS)
	bake()
	for side in [-1,1]:
		for moving in [false,true]:
			var panel=preload("res://hospital/palette.gd").new()
			var pivot=AnimatableBody3D.new() if moving else self
			if moving:
				add_child(pivot)
				pivot.sync_to_physics=false
				sliders.append(pivot)
				pivot.position=Vector3(side*.509,0,.057)
			pivot.add_child(panel)
			if not moving: panel.position=Vector3(side*1.469,0,-.057)
			var width=1.018 if moving else .966
			var block=CollisionShape3D.new()
			block.shape=BoxShape3D.new()
			block.shape.size=Vector3(width,2.95,.064)
			block.position=panel.position+Y*1.475
			pivot.add_child(block)
			panel.begin()
			for signum in [-1,1]:
				var edge=X*(width*.5-.024)*signum
				panel.box(edge+Y*1.48,.048,2.94,.075,ALLOY,BRASS)
				panel.box(edge*.93+Y*1.48,.012,2.89,.044,SEAL)
			panel.box(Y*.103,width,.165,.075,ALLOY,BRASS)
			panel.box(Y*2.914,width,.08,.075,ALLOY,BRASS)
			panel.box(Y*1.093,width-.09,.092,.03,ENAMEL)
			panel.box(Y*1.17,width-.09,.013,.03,GOLD,BRASS)
			for i in 10:
				panel.box(Vector3((i-4.5)*.084,1.015,0),.058,.012,.02,TRIM)
			if moving:
				panel.box(Vector3(-side*.494,1.48,0),.026,2.9,.079,SEAL)
				for s in [-1,1]:
					panel.beam(Y*1.53+Z*s*.013,Y*1.61+Z*s*.013+X*(side*.09),.022,TRIM)
					panel.beam(Y*1.53+Z*s*.013,Y*1.45+Z*s*.013+X*(side*.09),.022,TRIM)
			panel.bake()
			var pane=MeshInstance3D.new()
			pane.mesh=QuadMesh.new()
			pane.mesh.size=Vector2(width-.07,2.78)
			pane.position=Y*1.5
			pane.material_override=glass
			pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			panel.add_child(pane)

func advance(point,dt):
	var delta=point-position
	if absf(delta.x)<1.76 and absf(delta.z)<3.15: hold=1.35
	else: hold=maxf(0.,hold-dt)
	if opening!=(hold>0.):
		opening=hold>0.
		servo.pitch_scale=1.05 if opening else .85
		servo.play()
	var next=move_toward(travel,1. if opening else 0.,dt*(1.67 if opening else 1.15))
	if travel==next: return false
	travel=next
	for i in 2:
		sliders[i].position.x=(i*2-1)*(.509+.935*smoothstep(0.,1.,travel))
	return true
