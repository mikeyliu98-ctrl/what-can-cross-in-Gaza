extends Node3D
# Curbside intake room. Local +X leads into the room from the truck.
# Keep the receiving grid (x 6–8, z −1 to +1) clear at all times.
const Finish=preload("res://architecture.gd")
const Cloth=preload("res://souq.gd")
const ENAMEL=Color("24625b")
const HONEY=Color("ceab6c")
var leaves=[]
var folds=[]
var latch
var travel=0.
var open=false
var thread
var sway=0.

func fit(world):
	var frame=Finish.new()
	add_child(frame)
	frame.begin()
	var wood=frame.TIMBER
	var brass=frame.BRASS
	var dark=frame.IRON
	var axe=Color("8b6242")
	var linen=Color("dbc99f")
	for side in [-1,1]:
		var z=2.04*side
		# Deep lintel, painted jambs and rubbed edges.
		frame.box(Vector3(4.53,1.31,z),.24,2.61,.14,ENAMEL,wood)
		frame.box(Vector3(4.397,1.30,z),.032,2.58,.188,ENAMEL.lightened(.18),wood)
		frame.box(Vector3(4.55,.18,z),.29,.34,.22,dark,brass)
		frame.box(Vector3(4.51,1.29,side*2.304),.13,2.44,.38,axe,wood)
		for y in [.45,1.26,2.08]:
			frame.drum(Vector3(4.66,y,z),.038,.155,dark,brass,10)
		for y in [.4,1.04,1.66,2.23]:
			frame.box(Vector3(4.427,y,side*2.304),.041,.04,.39,ENAMEL,wood)
		# Woven panels on side rails and a shadow gap at the base.
		for x in [5.06,6.14,7.22,8.30,9.37]:
			frame.box(Vector3(x,1.3,side*2.45),.061,2.55,.068,axe,wood)
		frame.box(Vector3(7.,.16,side*2.45),4.8,.24,.055,ENAMEL,wood)
		frame.box(Vector3(7.,2.52,side*2.45),4.8,.082,.08,ENAMEL,wood)
		frame.box(Vector3(7.,.92,side*2.45),4.8,.066,.074,axe,wood)
		for j in 17:
			frame.box(Vector3(5.08+j*.258,.531,side*2.45),.22,.714,.048,axe,wood)
		var cloth=Cloth.new()
		for j in 3:
			cloth.place(Cloth.CLOTH,Vector3(6.6+j*1.1,2.5,side*2.422),
				Vector3.FORWARD*side,linen if j!=1 else ENAMEL,Vector3(1.11,1.65,.85))
		cloth.build(self)
		# Panels swing inward, each with a separate physical leaf.
		var leaf=Finish.new()
		leaf.position=Vector3(4.66,0,z)
		add_child(leaf)
		leaf.begin()
		var width=1.81
		var m=-side*width*.5
		leaf.box(Vector3(0,1.29,m),.074,2.44,width,ENAMEL,wood)
		for i in 3:
			var y=.50+i*.778
			leaf.box(Vector3(0,y,m),.106,.694,width-.18,ENAMEL.lightened(.13),wood)
			leaf.box(Vector3(0,y,m),.117,.60,width-.27,ENAMEL.darkened(.16),wood)
			leaf.box(Vector3(0,y,m),.121,.548,width-.32,ENAMEL,wood)
			for k in [-1,1]:
				leaf.box(Vector3(0,y+.318,m+k*.776),.126,.032,.031,HONEY,brass)
		for k in [-1,1]:
			var plate=Vector3(.071*k,1.09,-side*(width-.108))
			leaf.box(plate,.021,.28,.086,dark,brass)
			leaf.box(plate+Vector3(.041*k,0,0),.087,.169,.031,HONEY,brass)
			leaf.box(plate+Vector3(.093*k,0,0),.035,.237,.035,HONEY,brass)
			for j in 13:
				var pos=Vector3(.039*k,.087+.019*(j%3),m-.75+j*.117)
				leaf.box(pos,.003,.022+.011*(j%4),.041+.01*sin(j*4.),axe,wood)
		leaf.bake().visibility_range_end=66.
		world.collider(leaf,Vector3(0,1.29,m),Vector3(.10,2.44,width))
		leaves.append(leaf)
		# The curtain slips along the rail after the handle moves.
		var curtain=world.group(self,Vector3(4.94,2.49,z))
		var fabric=Cloth.new()
		fabric.place(Cloth.CLOTH,Vector3(0,0,-side*.99),Vector3.LEFT,linen,Vector3(2.06,2.42,.68))
		fabric.build(curtain)
		folds.append(curtain)
		world.collider(frame,Vector3(7.,1.26,side*2.505),Vector3(5.,2.52,.092))
	# Keep the display out of the walking path and the camera ray.
	world.collider(frame,Vector3(9.12,1.21,.04),Vector3(1.05,2.42,4.90))
	frame.box(Vector3(4.5,2.565,0),.218,.18,4.24,ENAMEL,wood)
	frame.box(Vector3(4.365,2.54,0),.065,.047,4.35,HONEY,brass)
	frame.box(Vector3(4.53,.036,0),.265,.046,4.04,axe,wood)
	frame.box(Vector3(4.942,2.49,0),.046,.046,4.10,dark,brass)
	# Seamstress's station. The roll rocks on its spindle in the breeze.
	var p=Vector3(7.85,.78,2.18)
	frame.box(p,.987,.049,.4,axe,wood)
	for x in [-.416,.416]:
		for z in [-.156,.156]:
			frame.box(p+Vector3(x,-.38,z),.05,.74,.05,axe,wood)
	frame.box(p+Vector3(-.052,.072,0),.583,.082,.295,linen)
	frame.box(p+Vector3(-.052,.154,0),.598,.079,.304,Color("a35d42"))
	frame.box(p+Vector3(-.062,.214,0),.574,.052,.283,linen)
	var hub=p+Vector3(-.374,.029,-.05)
	frame.drum(hub,.013,.202,axe,wood,8)
	thread=Finish.new()
	add_child(thread)
	thread.position=hub
	thread.begin()
	thread.drum(Vector3.ZERO,.063,.013,axe,wood)
	thread.drum(Vector3(0,.013,0),.052,.145,Color("18639e"))
	thread.drum(Vector3(0,.158,0),.063,.013,axe,wood)
	thread.beam(Vector3(0,.10,.043),Vector3(.034,.12,.076),.005,Color("589cbb"))
	thread.bake().visibility_range_end=12.
	# Shade the gap at each gable. The name is readable from the street.
	for x in [4.51,9.45]:
		var apex=Vector3(x,3.151,0.)
		frame.face(Vector3(x,2.54,-2.61),Vector3(x,2.54,2.61),
			Vector3(x,2.69,2.61),Vector3(x,2.69,-2.61),ENAMEL,wood)
		frame.face(Vector3(x,2.69,-2.61),Vector3(x,2.69,2.61),
			apex,apex,ENAMEL,wood)
	# A kilim and wooden desk add tactile detail under the hands and feet.
	frame.box(Vector3(7.21,.046,-.016),3.59,.013,2.56,Color("85432f"),frame.CARPET)
	for side in [-1,1]:
		var x=7.21+1.706*side
		frame.box(Vector3(x,.054,0),.052,.007,2.56,ENAMEL)
		for j in 62:
			frame.box(Vector3(x+.117*side,.043,-1.27+j*.041),.108+.02*cos(j*2.7),.012,.025,linen)
	frame.box(Vector3(9.,.86,.84),.73,.08,1.8,Color("b8814d"),wood)
	frame.box(Vector3(8.634,.861,.84),.013,.047,1.76,Color("ba9466"),wood)
	for x in [8.72,9.28]:
		for z in [.02,1.61]:
			frame.box(Vector3(x,.43,z),.065,.86,.065,dark,brass)
	# A tea glass on its saucer between the stack and the register.
	var cup=Vector3(8.83,.901,.763)
	frame.drum(cup,.087,.011,Color("e1d3ac"),frame.MARBLE)
	frame.drum(cup+Vector3.UP*.009,.046,.006,ENAMEL,brass)
	frame.drum(cup+Vector3.UP*.015,.028,.081,Color("a24e16"),brass,16,.037)
	frame.drum(cup+Vector3.UP*.096,.037,.018,Color("b3dacd"),frame.PANE)
	frame.drum(cup+Vector3.UP*.115,.033,.002,Color("813610"),brass)
	frame.beam(cup+Vector3.UP*.106,cup+Vector3(.034,.191,-.024),.006,frame.TRIM,brass)
	frame.bake().visibility_range_end=68.
	# Front sign also reads from a parked truck.
	var ar=world.sign_text(self,"مركز إيواء الأرز",Vector3(4.469,2.793,0),.265,linen,-PI/2)
	ar.font=preload("res://fonts/NotoSansArabic-Regular.ttf")
	ar.visibility_range_end=45.
	latch=AudioStreamPlayer3D.new()
	latch.position=Vector3(4.53,1.05,0)
	latch.max_distance=11.
	latch.volume_db=-6.
	add_child(latch)

func advance(eye,insert,dt,foley):
	var local=to_local(eye)
	var near=local.x>-.68 and local.x<10.5 and absf(local.z)<3.05
	var busy=open and local.x>-.98 and local.x<12. and absf(local.z)<6.
	var asked=near or busy or insert
	if open!=asked:
		open=asked
		if foley and not insert and local.length_squared()<160.:
			if not latch.stream: latch.stream=preload("res://threshold.gd").sound(false)
			latch.pitch_scale=1.13 if open else .87
			latch.play()
	if travel!=(1. if open else 0.):
		travel=1. if insert else move_toward(travel,1. if open else 0.,dt*1.68)
		for i in 2:
			leaves[i].rotation.y=smoothstep(.04,.91,travel)*1.595*(1 if i==0 else -1)
			folds[i].scale.z=lerpf(1.,.092,smoothstep(.09+.08*i,1.,travel))
	if local.length_squared()<225.:
		sway+=dt
		thread.rotation.y=sin(sway*1.74)*.37+sin(sway*4.05)*.055

# A brief unvoiced pencil rasp, one pass for each visible mark.
static func scratch():
	var clip=AudioStreamWAV.new()
	var rate=22050
	var frames=4100
	var pcm=PackedByteArray()
	pcm.resize(frames*2)
	var rng=RandomNumberGenerator.new()
	rng.seed=1804
	var last=0.
	for i in frames:
		var t=float(i)/frames
		var n=rng.randf_range(-1.,1.)
		var envelope=sin(t*PI)*(.6+.22*sin(t*24.)+.09*sin(t*52.))
		pcm.encode_s16(2*i,int((n-last*.68)*envelope*4850.))
		last=n
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=rate
	clip.data=pcm
	return clip
