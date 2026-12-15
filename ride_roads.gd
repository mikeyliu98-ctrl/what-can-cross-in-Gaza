extends RefCounted

const Kitchen=preload("res://kitchen_roads.gd")
const Tickets=preload("res://ticket_roads.gd")

static func route(pickup:bool)->PackedVector2Array:
	# Keep a clear line through the junction and past the parked
	# cars. Reverse the same path for the drive back with the cook.
	if pickup:
		return PackedVector2Array([Kitchen.PARK,Vector2(485.,773.)])
	# Pass the grocer and round the corner before the red gate.
	return PackedVector2Array([Kitchen.PARK,Tickets.PARK,Vector2(281.,570.),
		Vector2(278.5,567.),Vector2(280.5,565.),Vector2(304.77,543.01)])

static func pose(pickup:bool)->Transform3D:
	if pickup:
		return Transform3D(Basis(Vector3.UP,-.79066),Vector3(489.51,0,768.53))
	return Transform3D(Basis(Vector3.UP,.7404),Vector3(300.73,0,538.59))
