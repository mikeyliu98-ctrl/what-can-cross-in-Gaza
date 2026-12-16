extends "res://district_actor.gd"

# Hold a glass upright during the toast. Match the grip to the animated
# hand, rather than parenting a full glass to the wrist's rotation.
var glass
var toast=0.

func _ready():
	super()
	set_process(true)

func share():
	if not glass:
		glass=preload("res://architecture.gd").new()
		add_child(glass)
		glass.begin()
		preload("res://tea_service.gd").glass(glass,Vector3.ZERO,true)
		glass.bake()
	toast=3.45

func _process(dt):
	toast=maxf(0.,toast-dt)
	super(dt)

func finish_pose():
	if glass:
		var raise=smoothstep(.15,.98,3.45-toast)*(1.-smoothstep(2.1,3.22,3.45-toast))
		_reach("r",Vector3(.228-.08*raise,1.08+.28*raise,-.30-.065*raise),1.)
		var grip=palm("r")
		glass.position=grip+Vector3(-.042,-.067,-.007)
	super()
