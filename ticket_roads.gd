extends RefCounted

# Both drives start in the truck bay, leaving the gate and the pavement clear.
const PARK=Vector2(325.,614.)

static func route(red:bool,follow_up:bool)->PackedVector2Array:
	# Two residents gather on the inside of this turn when approaching from
	# the east. Take a wider line on the street between the two addresses.
	var corner=Vector2(479.08,710.08) if follow_up else Vector2(478,709)
	var west=PackedVector2Array([PARK,Vector2(278,567),Vector2(225.1,515.4)])
	var east=PackedVector2Array([PARK,Vector2(390,676),Vector2(451,741),
		Vector2(454,742.3),Vector2(456.5,741),Vector2(465.7,723),
		corner,Vector2(487,704),Vector2(501.21,690.50)])
	var destination=west if red else east
	if not follow_up: return destination
	# Face back toward the grocery. Join the streets at a single waypoint.
	var path=east if red else west
	path.reverse()
	path.remove_at(path.size()-1)
	path.append_array(destination)
	return path

static func gate_pose(red:bool)->Transform3D:
	if red:
		return Transform3D(Basis(Vector3.UP,2.45859),Vector3(221.27,0,520.091))
	return Transform3D(Basis(Vector3.UP,-2.35683),Vector3(505.585,0,694.881))
