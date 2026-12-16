extends RefCounted

# Local encounters belong to the same streets in Explore and Story. The
# coordinates are authored against this game's fictionalised street grid.
const Corner=preload("res://district_corner.gd")
const RANGE=56.
const RELEASE=66.
const BUDGET=5
var helped=false
var spots=[]
var active={}
var refresh=0.
var last_center=Vector2.INF

func _init():
	_lane("pass",190,482,-5.,8.,13.2,0,1,1,0.,"Cheer them on","Watch this one!","You came back! Higher this time?")
	_lane("cart",190,482,5.,-4.,4.,8,1,0,.92,"Ask about the oranges","Roll one under your palm. Smell that?","Saved you one with a leaf.")
	_lane("sweep",225.1,515.4,5.3,-5.,-5.,7,0,2,0.,"Greet the neighbour","The wind does half my work. Then it turns.","See? All the leaves are back.")
	_lane("read",225.1,515.4,-5.4,19.,19.,8,1,0,0.,"Ask about the book","My daughter writes in the margins.","Here. That little bird is her bookmark.")
	_lane("tea",278,567,4.4,-18.,-18.,3,1,2,0.,"Ask about the tea","Mint. My mother grows it in an old tin.","Still no sugar for you, right?")
	_lane("can",278,567,-6.,-21.,-5.,4,0,1,1.03,"Ask about the water","A little at a time. Both hands get a turn.","Halfway home already.")
	_lane("basket",278,567,4.4,11.,22.,1,0,2,1.24,"Ask about the herbs","Parsley for the kitchen. Keep the stalks, too.","I put the roots in a glass. Look, new shoots.")
	_lane("market",325,614,-5.6,-12.,-12.,10,1,1,0.,"Ask what’s ripe","The soft tomatoes. Best ones for a sauce.","You’ll want the ones on the left today.")
	_lane("walk",325,614,-6.,8.,20.,2,1,0,1.49,"Ask for directions","Kitchen’s down this street. Follow the smell.","Did you find it?")
	_lane("sack",372.43,659.24,-4.8,-22.,2.,5,1,2,.92,"Ask about the flour","My sister makes the dough. I watch the oven.","We took turns. My arms still ache.")
	_lane("mend",372.43,659.24,5.4,21.,21.,6,0,0,0.,"Check on the repair","One loose slat. Hand me that short piece?","There. Should hold another week.")
	_lane("fruit",426,714,-4.6,-22.,12.,6,0,1,1.19,"Ask about supper","Tomatoes, a little salt, bread if we can get it.","My neighbour just brought bread.")
	_lane("chat",426,714,5.,9.,9.,3,0,2,0.,"Join the conversation","My brother says that was a goal. You saw it?","We’ll call it a draw.")
	_lane("can",453,742,-7.,9.,20.,10,1,0,1.12,"Check on the family","We share the water with two families upstairs.","My cousin’s coming down to help.")
	_lane("cart",485,773,-7.,-5.,11.,8,1,0,.84,"Ask where he’s headed","The shelter. I promised I’d come by.","I’ll take the long way back.")
	_lane("read",485,773,5.1,14.,14.,2,0,1,0.,"Ask what she’s reading","A story for the little ones. I’m trying out voices.","They liked the fox best.")
	_lane("sweep",304.77,543.01,4.9,10.,10.,3,1,0,0.,"Check on the lane","Give me a minute. There’s glass by the curb.","All clear on this side.",true)
	_lane("basket",477,709,4.,-2.,11.,8,1,2,1.14,"Ask about the bread","My aunt’s waiting by the bakery.","She got a place in line.",true)
	_lane("tea",501.21,690.50,-7.5,0.,0.,1,0,0,0.,"Stop for a moment","We used to count the buses from here.","You remembered our corner.",true)

func _lane(kind,x,z,side,start,end,variant,gender,style,speed,action,line,again,branch=false):
	var axis=Vector2(1.,-1. if branch else 1.).normalized()
	var center=Vector2(x,z)+axis*((start+end)*.5)+axis.orthogonal()*side
	spots.append({"id":spots.size(),"center":center,"axis":axis,"side":side,"half":(end-start)*.5,
		"kind":kind,"variant":variant,"gender":gender,"style":style,"speed":speed,
		"action":action,"line":line,"again":again})

func _sync(c,here):
	for id in active.keys():
		var corner=active[id]
		if not is_instance_valid(corner) or here.distance_squared_to(spots[id].center)>RELEASE*RELEASE:
			if is_instance_valid(corner):
				corner.hide()
				corner.queue_free()
			active.erase(id)
		else:
			corner.helper=helped
	if active.size()>=BUDGET: return
	var best=null
	var limit=RANGE*RANGE
	for s in spots:
		if active.has(s.id): continue
		var d=here.distance_squared_to(s.center)
		if d<limit:
			limit=d
			best=s
	if not best: return
	# Stagger rig construction, even when arriving via the atlas.
	var next=Corner.new()
	c.world.add_child(next)
	next.build(c,best,helped)
	active[best.id]=next

func tick(c,dt):
	if c.mode!="" and not (c.mode=="shift" and c.shift_game and c.shift_game.page==""): return
	var viewer=c.truck.position if c.mounted else c.player.position
	var here=c.point(viewer)
	refresh-=dt
	if refresh<=0. or here.distance_squared_to(last_center)>64.:
		last_center=here
		refresh=.135 if here.x>142. and here.x<564. and here.y>424. and here.y<844. else .66
		_sync(c,here)
	for corner in active.values():
		corner.advance(minf(dt,.1),viewer,c.mounted,viewer.distance_to(corner.global_position))

func horn(c):
	for corner in active.values():
		if corner.global_position.distance_squared_to(c.truck.position)<25.*25.:
			corner.notice()

func _nearest(c):
	if c.mounted or c.mode!="" or c.shift_game: return null
	var found=null
	var limit=2.8*2.8
	for corner in active.values():
		for actor in corner.group:
			var d=c.player.position.distance_squared_to(actor.global_position)
			if d<limit:
				var ray=PhysicsRayQueryParameters3D.create(c.player.position+Vector3.UP*1.5,actor.global_position+Vector3.UP*1.24,1)
				if not c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): continue
				limit=d
				found=corner
	return found

func prompt(c)->String:
	var corner=_nearest(c)
	return "E   "+corner.spec.action if corner else ""

func interact(c)->bool:
	var corner=_nearest(c)
	if not corner: return false
	var s=corner.spec
	var key=s.kind+"_"+str(s.id)
	var met=c.progress.get_value("district",key,false)==true
	corner.speak()
	var reply=s.again if met else s.line
	if helped and not met:
		match s.kind:
			"tea": reply="Sami got his flask back. Have a cup with us."
			"sack": reply="I heard you took tea up to the kitchen. Thank you."
			"market": reply="Sami was asking after you. He got his flask."
	c.caution(reply)
	if not met:
		c.progress.set_value("district",key,true)
		c.save_place()
	return true
