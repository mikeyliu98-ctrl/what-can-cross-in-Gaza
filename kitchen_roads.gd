extends RefCounted

# A borrowed kitchen in the vacant frontage opposite the T-junction.
# The truck stops on the road, 8.6 metres out from the threshold.
const Tickets=preload("res://ticket_roads.gd")
const PARK=Vector2(372.43,659.24)

static func route(from_red:bool)->PackedVector2Array:
	# Keep the approach to each gate shared with the appointment drive,
	# including its wider turn around the neighbours on the east street.
	var road=Tickets.route(not from_red,true)
	var nearest=INF
	var end=1
	for i in range(1,road.size()):
		var foot=Geometry2D.get_closest_point_to_segment(PARK,road[i-1],road[i])
		var distance=foot.distance_squared_to(PARK)
		if distance<nearest:
			end=i
			nearest=distance
	road.resize(end)
	road.append(PARK)
	return road

static func pose()->Transform3D:
	return Transform3D(Basis(Vector3.UP,-.7602),Vector3(378.356,0,653.008))

# The van is parallel to the street, rear doors toward the kitchen.
static func van_pose()->Transform3D:
	return Transform3D(Basis(Vector3.UP,-PI/2.),Vector3(6.4,0,2.))
