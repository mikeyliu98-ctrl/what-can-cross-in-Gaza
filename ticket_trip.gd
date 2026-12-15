extends RefCounted

# A short drivable run to the existing corner grocery in the Old City.
# Streets, collision, controls and adaptive rendering belong to city.gd.
const START=Vector2(190.,482.)
const PARK=Vector2(325.,614.)
const SHOP=Vector2(329.33,610.30)
const SAVE=["mode","mounted","heading","drive_yaw","look","pin","velocity","autosave_in","show_hud","nearest","first_person","destination"]
var from_title=false
var prior={}
var prior_environment
var store
var grocer
var alert=""
var alert_for=0.

func start(g):
	from_title=g.city==null
	if from_title:
		# Temporarily disconnect the depot backdrop's lighting.
		g.world.hide()
		g.world.process_mode=Node.PROCESS_MODE_DISABLED
		for child in g.world.get_children():
			if child is WorldEnvironment:
				prior_environment=child.environment
				child.environment=null
		g.city=load(g.CITY_SCENE).instantiate()
		g.city.shift_game=g
		g.city.journal_path=g.journal_path
		g.add_child(g.city)
		g.city.world.set_wartime(true)
		g.city.world.set_daylight(0)
	else:
		var old=g.city
		for prop in SAVE: prior[prop]=old.get(prop)
		prior.truck=old.truck.transform
		prior.player=old.player.transform
		prior.shown=old.player.visible
		prior.layer=old.player.collision_layer
		prior.marker=old.marker.position
		prior.active=old.guide.active
		g.sites_root.hide()
		g.straps.hide()
		g.cart.hide()
		g.engine.stop()
	var c=g.city
	c.ui.hide()
	c.places.hide()
	c.set_process_input(false)
	c.world.set_process_unhandled_input(false)
	c.camera.current=true
	c.mode=""
	c.pin=SHOP
	c.guide.active=-1
	c.first_person=false
	c.show_hud=true
	c.autosave_in=INF
	c.destination=-1
	c.social_cell=Vector2i.MAX
	c.speech.cue("")
	g.speech.cue("")
	_spawn(c)
	_shop(c)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _spawn(c):
	var road=START-PARK
	c.heading=atan2(road.x,road.y)
	c.look=-.20
	c.drive_yaw=c.heading
	c.velocity=0.
	c.mounted=true
	c.truck.position=c.pos(START)
	c.truck.rotation.y=c.heading
	c.truck.show()
	c.player.position=c.truck.position
	c.player.collision_layer=0
	c.player.hide()
	c.stream(START,true)

func finish(g):
	var c=g.city
	store.queue_free()
	c.engine.stop()
	c.foot.stop()
	c.velocity=0.
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if from_title:
		c.soundscape.stop()
		g.remove_child(c)
		c.queue_free()
		g.city=null
		g.world.process_mode=Node.PROCESS_MODE_INHERIT
		for child in g.world.get_children():
			if child is WorldEnvironment: child.environment=prior_environment
		g.world.show()
		g.cam.current=true
		RenderingServer.global_shader_parameter_set("war",0.)
	else:
		for prop in SAVE: c.set(prop,prior[prop])
		c.truck.transform=prior.truck
		c.player.transform=prior.player
		c.player.visible=prior.shown
		c.player.collision_layer=prior.layer
		c.player.velocity=Vector3.ZERO
		c.marker.position=prior.marker
		c.marker.hide()
		c.guide.active=prior.active
		c.guide.target=Vector2.INF
		c.social_cell=Vector2i.MAX
		c.set_process_input(true)
		c.stream(c.point(c.truck.position if c.mounted else c.player.position),true)
		g.straps.visible=g.strapped
		g.cart.visible=g.dolly
		g.sites_root.show()
		g.camera_pose()

func key(game,k)->bool:
	var c=game.city
	match k:
		KEY_F:
			if not c.mounted and c.player.position.distance_to(c.truck.position)>5:
				alert="Move closer to the truck."
				alert_for=2.
			else:
				c.toggle_truck()
				if c.alert_time>0:
					alert=c.message
					alert_for=2.
				if not c.mounted:
					# Prefer the shop side when both doors have space. Spawning on
					# the far side would put the truck across the walking prompt.
					var sidewalk=c.truck.to_global(Vector3(-2.2,.04,0.))
					if c.point(sidewalk).distance_to(SHOP)<c.point(c.player.position).distance_to(SHOP) and c.clear_at(sidewalk,.38,.38,c.drive_yaw,true):
						c.player.position=sidewalk
					var v=SHOP-c.point(c.player.position)
					c.heading=atan2(-v.x,-v.y)
					c.look=-.063
		KEY_ENTER,KEY_KP_ENTER,KEY_E:
			if not c.mounted and c.point(c.player.position).distance_to(SHOP)<3.2: return true
		KEY_R: _spawn(c)
		KEY_F3: c.graphics.cycle(c)
	return false

func tick(game,dt):
	var c=game.city
	var viewer=c.truck if c.mounted else c.player
	var d2=viewer.position.distance_squared_to(store.position)
	store.visible=d2<120.*120.
	grocer.visible=d2<45.*45.
	grocer.attention=viewer.position+Vector3.UP*1.5 if d2<100. else null
	alert_for=maxf(0.,alert_for-dt)
	# Brake smoothly at the painted destination while the player is still
	# approaching. Reversing remains available to line up the truck.
	if c.mounted and c.velocity>0:
		var dist=c.point(c.truck.position).distance_to(PARK)
		if dist<10.:
			c.velocity=minf(c.velocity,maxf(0.,(dist-2.)*1.25))
	if not c.mounted and c.point(c.player.position).distance_to(SHOP)<3.2:
		c.marker.hide()

func look(g,relative):
	if not g.city.mounted:
		g.city.heading-=relative.x*.0032
		g.city.look=clampf(g.city.look-relative.y*.0028,-.81,1.18)

func draw(ui):
	var c=ui.game.city
	var driving=c.mounted
	var target=PARK if driving else SHOP
	var here=c.point(c.truck.position if driving else c.player.position)
	var dist=here.distance_to(target)
	var close=dist<(14. if driving else 3.2)
	var pos=Vector2(84,84)
	var direction=Vector2(target.x-here.x,target.y-here.y).rotated(c.heading).normalized()
	ui.rect(32,32,465,104,ui.PLATE)
	ui.draw_circle(pos,34.,ui.teal,true,-1,true)
	if close:
		ui.txt("F" if driving else "E",75,94,30,ui.paper,ui.bold)
	else:
		var normal=direction.orthogonal()
		ui.draw_colored_polygon(PackedVector2Array([pos+direction*22,pos-direction*15+normal*14,pos-direction*7,pos-direction*15-normal*14]),ui.pop)
	ui.txt("DAY  02     /     OLD CITY",139,70,19,ui.pop,ui.bold)
	ui.txt("Corner grocery    ·    %d m"%ceili(dist),139,111,26,ui.paper,ui.bold)
	var hint=""
	if driving:
		hint="Space   Brake       F   Park by the shop" if close else "WASD   Drive       Space   Brake       F   Park"
	else:
		hint="E   Compare the bus tickets" if close else "WASD   Walk to the striped awning"
	ui.rect(66,794,1308,66,ui.PLATE)
	ui.txt(alert if alert_for>0. else hint,96,836,24,ui.paper,ui.bold)
	ui.txt("Tab   Sketch      R   Restart drive      Esc   Return",904,835,19,ui.pop,ui.bold)

# Dress the existing grocery (2827798379 in the game's historic catalogue).
# The two coloured gates and the central green stripe repeat the drawing.
func _shop(c):
	var normal=Vector2(sin(-.7283),cos(-.7283))
	store=preload("res://dispatch_sites.gd").new()
	store.prepare(c)
	c.world.add_child(store)
	store.position=c.pos(SHOP-normal*1.72)
	store.rotation.y=-.7283
	var fruit=preload("res://souq.gd").new()
	for n in range(-5,6):
		var colour="197462" if n==0 else ("f2cf89" if n%2 else "b15932")
		store.box(n*.49,2.60,.91,.49,.038,1.76,colour,.25)
		store.box(n*.49,2.29,1.756,.49,.19,.04,colour)
		store.box(n*.49,2.21,1.78,.49,.027,.02,"eed395")
	for side in [-1,1]:
		var color="23796c" if side>0 else "aa5034"
		store.box(side*2.50,2.10,.88,.05,.05,1.95,"705443",-.33)
		store.box(side*2.48,1.29,.21,.53,1.85,.075,color)
		for n in 9:
			store.box(side*2.48,.46+n*.20,.263,.50,.045,.052,"714432")
		# Two produce trays, with a second layer on the far side.
		for j in 2:
			var x=side*(1.12+j*.78)
			store.box(x,.45,.69,.74,.72,.68,"ab7951")
			store.box(x,.80,.69,.76,.07,.70,"dfb97c")
			for stripe in 4:
				store.box(x,.205+stripe*.15,1.05,.64,.073,.042,"79422a")
			for k in j+1:
				var p=Vector3(x,.861+k*.166,.90-k*.45)
				if k: store.box(x,.92,.44,.74,.19,.44,"764f32")
				var shade=["ff9941","bccc48","e3a238","c85624"][j+(2 if side>0 else 0)]
				fruit.place(fruit.FRUIT,p,Vector3.BACK,Color(shade),Vector3(1.,1.,.8))
				store.box(x,p.y,p.z+.22,.70,.09,.04,"bc8756")
		fruit.place(fruit.CLAY_POT,Vector3(side*2.68,.04,.64),Vector3.BACK)
		fruit.place(fruit.JASMINE,Vector3(side*2.41,2.54,.34),Vector3.BACK)
	store.box(0,1.92,.17,1.46,.40,.065,"184838")
	var label=c.world.sign_text(store,"بقالة",Vector3(0,1.965,.217),.28,"fff2da")
	label.font=preload("res://fonts/NotoSansArabic-Regular.ttf")
	store.flush(store)
	fruit.build(store)
	for side in [-1,1]:
		var display=StaticBody3D.new()
		store.add_child(display)
		c.world.collider(display,Vector3(side*1.51,.49,.7),Vector3(1.48,.92,.77))
	grocer=store.attendant(store,Vector3(.1,.04,.75),PI,3,1,0,false)
	var fill=OmniLight3D.new()
	fill.omni_range=4.4
	fill.light_color=Color("ffddb5")
	fill.light_energy=1.8
	fill.light_specular=.22
	fill.position=Vector3(-.2,1.85,2.)
	store.add_child(fill)
