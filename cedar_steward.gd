extends "res://walker.gd"

# A standing writer. Resolve the elbow in skeleton space after the normal
# breathing and head animation. The wrist keeps its original grip orientation.
const Marks=preload("res://architecture.gd")
const NIB=Vector3(-.25,.84,-.48)
const POINT=Vector3(8.842,.944,.103)
const STEP=.049
var pencil
var grip
var pen_basis
var writing_time=0.
var lines=0
var starting_line=0
var writing=false
var right=[]
var work_near=false
var tip_position=Vector3.ZERO

func _ready():
	super()
	for b in figure.bone:
		if b.ends_with("_r") and "_0" in b: right.append(b)
	# Capture the hand pose of the spoon grip just once. The thumb and
	# index finger are used for registration across body sizes.
	figure.blend("cook",.5,1.)
	pen_basis=figure.global_pose(figure.bone.hand_r).basis
	grip=(figure.global_pose(figure.bone.index_02_r).origin+figure.global_pose(figure.bone.thumb_03_r).origin)*.5
	grip-=figure.global_pose(figure.bone.hand_r).origin
	pencil=Marks.new()
	add_child(pencil)
	pencil.begin()
	pencil.drum(Vector3.ZERO,.0009,.006,Color("24201a"),0,6,.0023)
	pencil.drum(Vector3(0,.006,0),.0023,.016,Color("d9b78c"),0,6,.0062)
	pencil.drum(Vector3(0,.022,0),.0062,.133,Color("ffc455"),0,6)
	pencil.drum(Vector3(0,.155,0),.0064,.014,Color("ac9681"),Marks.BRASS,12)
	pencil.drum(Vector3(0,.169,0),.0061,.011,Color("dd9275"),0,12)
	pencil.bake().visibility_range_end=13.
	animate(0.,0.)

func register(n,show_insert):
	if n>lines and show_insert:
		starting_line=lines
		writing_time=0.
		writing=true
	if not show_insert: writing=false
	lines=n

func _process(dt):
	if writing: writing_time+=dt
	super(dt)

func adjust_bone(index,source,dest):
	var parent=figure.global_rest_basis(figure.skeleton.get_bone_parent(index))
	var arc=Basis(Quaternion(source.normalized(),dest.normalized()))
	figure.rot[index]=(parent.transposed()*arc*parent*Basis(figure.rot[index])).get_rotation_quaternion().normalized()

func reach(wrist):
	var ids=figure.bone
	var shoulder=figure.global_pose(ids.upperarm_r).origin
	var elbow=figure.global_pose(ids.lowerarm_r).origin
	var hand=figure.global_pose(ids.hand_r).origin
	var upper=shoulder.distance_to(elbow)
	var lower=elbow.distance_to(hand)
	var direction=(wrist-shoulder).normalized()
	var length=clampf(wrist.distance_to(shoulder),absf(upper-lower)+.001,upper+lower-.001)
	var projection=(upper*upper-lower*lower+length*length)/(2.*length)
	var outward=Vector3(-1.,-.7,-.15).slide(direction).normalized()
	var target=shoulder+direction*projection+outward*sqrt(maxf(0.,upper*upper-projection*projection))
	adjust_bone(ids.upperarm_r,elbow-shoulder,target-shoulder)
	adjust_bone(ids.lowerarm_r,figure.global_pose(ids.hand_r).origin-target,shoulder+direction*length-target)
	figure.rot[ids.hand_r]=(figure.global_rest_basis(ids.lowerarm_r).transposed()*pen_basis).get_rotation_quaternion().normalized()

func finish_pose():
	if pencil and visible and work_near:
		var end=.3+.32*(lines-starting_line)
		var lean=smoothstep(.0,.26,writing_time)*(1.-smoothstep(end,end+.42,writing_time)) if writing else 0.
		var station=transform*figure.transform*figure.root.transform
		var goal=Vector3(8.855,1.05,.001)+Vector3(0,sin(idle_time*2.)*.01,0)
		if lean>0.:
			# One short downstroke per signature, lifting between lines.
			var at=clampf((writing_time-.26)/.32,0.,lines-starting_line-.001)
			var line=starting_line+floori(at)
			var step=fposmod(at,1.)
			var advance=smoothstep(.6,.98,step) if line<lines-1 else 0.
			var stroke=Vector3(STEP*(line+advance),.027*sin(advance*PI),.02*(smoothstep(.0,.58,step)-advance))
			goal=goal.lerp(POINT+stroke,lean)
		# Tilt towards the page and steady the pen through the clip.
		var spine=figure.bone.spine_02
		figure.turn_bone(spine,figure.global_rest_basis(figure.skeleton.get_bone_parent(spine)),0.,-.29*lean,0.)
		figure.blend("cook",.5,1.,right)
		var pen_axis=NIB.normalized()
		reach(station.affine_inverse()*(goal+pen_axis*.065)-grip)
		var fingers=station*(figure.global_pose(figure.bone.hand_r).origin+grip)
		tip_position=fingers-pen_axis*.065
		pencil.transform=transform.affine_inverse()*Transform3D(Basis(Quaternion(Vector3.UP,pen_axis)),tip_position)
	super()
