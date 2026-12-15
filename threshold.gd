extends Node3D
# A short, interruptible first-person step through two hinged timber leaves.
# The panels live in the room so the gap reveals its actual light and people.
const Masonry=preload("res://architecture.gd")
var hinges=[]
var elapsed=0.
var delay=0.
var span=.75
var step=.0
static var sounds={}

func setup(door,eye,knock):
	delay=.33 if knock else .05
	span=clampf(door[5]*.5,.57,.97) if door.size()>5 and door[5]>0 else .97
	step=span*.87
	position=Vector3(eye.x,0,eye.z+.16)
	var paint=Color("2d514f") if door[2]=="shop" else [Color("60402d"),Color("805338"),Color("4e4338")][absi(door[3])%3]
	for side in [-1,1]:
		var leaf=Masonry.new()
		leaf.position.x=side*span
		add_child(leaf)
		hinges.append(leaf)
		leaf.begin()
		var mid=-side*span*.5
		leaf.box(Vector3(mid,1.31,0),span,2.62,.052,paint,leaf.TIMBER)
		for j in 3:
			var p=Vector3(mid,.455+j*.85,.033)
			leaf.box(p,span*.84,.74,.032,paint.lightened(.11),leaf.TIMBER)
			leaf.box(p+Vector3.BACK*.023,span*.72,.64,.027,paint.darkened(.1),leaf.TIMBER)
			leaf.box(p+Vector3.BACK*.041,span*.65,.58,.018,paint,leaf.TIMBER)
			for s in [-1,1]:
				leaf.box(p+Vector3(span*.36*s,.354,.022),.025,.025,.02,leaf.GOLD,leaf.BRASS)
		var lock=Vector3(-side*(span-.115),1.18,.071)
		leaf.box(lock,.106,.29,.02,leaf.IRON,leaf.BRASS)
		leaf.box(lock+Vector3.BACK*.036,.046,.16,.08,leaf.GOLD,leaf.BRASS)
		leaf.box(lock+Vector3.BACK*.081,.047,.22,.035,leaf.GOLD,leaf.BRASS)
		leaf.bake()

func advance(cam,dt):
	elapsed+=dt
	var t=elapsed-delay
	var angle=smoothstep(.0,.54,t)*1.58
	hinges[0].rotation.y=angle
	hinges[1].rotation.y=-angle
	cam.position.z+=step*(1.-smoothstep(.06,.68,t))
	return t>=.68

static func sound(knock):
	if sounds.has(knock): return sounds[knock]
	# Two damped taps on wood, a small latch, then a short hinge squeak.
	var pcm=PackedByteArray()
	var rng=RandomNumberGenerator.new()
	rng.seed=341
	for i in 22050:
		var t=i/22050.
		var sample=0.
		var noise=rng.randf_range(-1.,1.)
		if knock:
			for at in [.0,.154]:
				var u=t-at
				if u>=0:
					sample+=exp(-u*41.)*(sin(TAU*u*163.)+.38*sin(TAU*u*351.)+.44*noise)
		var x=t-(.33 if knock else .05)
		if x>=0:
			sample+=exp(-x*58.)*(noise+.55*sin(x*TAU*1100.))
			if x>.085: sample+=exp(-(x-.085)*87.)*(.46*noise+.35*sin(x*TAU*795.))
			if x<.49: sample+=pow(sin(x*PI/.49),2.)*(.084*noise+.044*sin(x*TAU*(228.+sin(24.*x)*5.)))
		pcm.append(0)
		pcm.append(0)
		pcm.encode_s16(i*2,clampi(int(sample*15000),-32767,32767))
	var clip=AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate=22050
	clip.data=pcm
	sounds[knock]=clip
	return clip
