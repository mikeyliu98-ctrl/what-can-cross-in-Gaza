extends "res://walker.gd"

# A local actor uses the same rig and clothing as the other people walking
# through the city. The pavement routine schedules the pose and its props.
var junior=false
var stripe="295566"
var kick=0.
var windup=0.
var lift=0.
var waving=0.

func _ready():
	super()
	set_process(false)
	collision_layer=0
	collision_mask=0
	if junior:
		figure.skeleton.set_bone_pose_scale(figure.bone.head,Vector3.ONE*1.065)

func outfit():
	var clothes=super()
	if junior:
		clothes[1].erase("beard")
		clothes[2].sweater=stripe
		clothes[2].jacket=stripe
		clothes[2].trousers="21353a"
		clothes[2].shoes="c8ba99"
	return clothes

func _turn(which,yaw,pitch,roll):
	var idx=figure.bone[which]
	var frame=figure.global_rest_basis(figure.skeleton.get_bone_parent(idx))
	figure.turn_bone(idx,frame,yaw,pitch,roll)

func finish_pose():
	if junior:
		# Swing from the hip, bend the knee on the backswing, then let
		# the lower leg follow through. The planted foot stays in place.
		_turn("thigh_l",.035*kick,.48*kick-.14*windup,-.045*kick)
		_turn("calf_l",0.,-.59*windup-.10*lift,0.)
		_turn("foot_l",-.18*kick,-.2*kick-.07*lift,0.)
		_turn("spine_02",-.15*kick,.035*kick,.065*lift)
		_turn("upperarm_r",0.,-.12*kick,.28*lift)
	if activity=="sweep":
		_turn("spine_01",0.,-.56,0.)
		var grip=Vector3(-.12+.05*sin(act_time*3.),1.187,-.295)
		var bristles=Vector3(.1+.54*sin(act_time*3.),.04,-.597-.086*cos(act_time*3.))
		_reach("l",grip,-1.)
		_reach("r",grip.lerp(bristles,.228),1.)
	if waving>.01:
		_turn("upperarm_r",0.,.26*waving,1.15*waving)
		_turn("lowerarm_r",0.,.25*waving,1.27*waving)
		_turn("hand_r",0.,0.,.25*waving*sin(talk_time*11.))
	super()

# Two-bone reach, as for the cart vendor. The wrist follows the sweep
# while the elbow folds towards the corresponding side of the body.
func _aim(bone,original,target):
	var base=figure.global_rest_basis(figure.skeleton.get_bone_parent(bone))
	var turn=Basis(Quaternion(original.normalized(),target.normalized()))
	figure.rot[bone]=(base.transposed()*turn*base*Basis(figure.rot[bone])).get_rotation_quaternion().normalized()

func _reach(side,grip,sign_x):
	var upper=figure.bone["upperarm_"+side]
	var lower=figure.bone["lowerarm_"+side]
	var hand=figure.bone["hand_"+side]
	var a=figure.global_pose(upper).origin
	var b=figure.global_pose(lower).origin
	var c=figure.global_pose(hand).origin
	var target=figure.root.transform.affine_inverse()*(grip+Vector3(0.,.009,.039))
	var u=a.distance_to(b)
	var v=b.distance_to(c)
	var d=clampf(a.distance_to(target),absf(u-v)+.001,u+v-.001)
	var axis=a.direction_to(target)
	var depth=(u*u-v*v+d*d)/(2.*d)
	var hinge=Vector3(-sign_x,-1.,-.24).slide(axis).normalized()
	var mid=a+axis*depth+hinge*sqrt(maxf(0.,u*u-depth*depth))
	_aim(upper,b-a,mid-a)
	_aim(lower,figure.global_pose(hand).origin-mid,a+axis*d-mid)
	_aim(hand,figure.global_pose(figure.bone["middle_01_"+side]).origin-figure.global_pose(hand).origin,Vector3(0.,-.19,1.))

func hold_broom():
	super()
	broom.scale.y=maxf(.1,broom.position.y-.043)/maxf(.32,broom.basis.y.y*1.2)
