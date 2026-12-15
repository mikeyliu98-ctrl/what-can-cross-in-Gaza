extends RefCounted

# Fictional game locations on the shared street map. DISTANCES indexes
# the original route, in metres along its polyline.
const START=Vector2(1725.1,-172.6)
const DISTANCES=[0.,90.,177.,246.,335.,400.]
const STOPS=["Staging yard","Cargo entry","Cedar shelter","Olive kitchen","Inland checkpoint","North gardens"]
const SITES=[2,3,5]
const HANDOVER=107.
var path=PackedVector2Array([START,Vector2(1538.1,-37.),Vector2(1385.3,98.2)])

var campaign=false
var _bays={}
var _roads={}

# Preserve the original six-stop route for standalone shifts and old saves.
# In the city campaign only the three receiving bays move. Frame references
# to their old stop markers resolve to independent poses, not road distances.
# Bays are [east, south, forward.x, forward.z]. Each two-digit road key
# names its origin and destination. Endpoint positions come from the bays.
# Map derivative © OpenStreetMap contributors, ODbL 1.0, see data/README.md.
func enable_campaign():
	if campaign: return
	var data=JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign_routes.json"))
	for i in SITES:
		var b=data.bays[str(i)]
		_bays[DISTANCES[i]]=Transform3D(Basis(Vector3.UP,atan2(-b[2],-b[3])),Vector3(b[0],0.,b[1]))
	for key in ["13","15","32","52"]:
		var points=PackedVector2Array()
		for q in data[key]: points.append(Vector2(q[0],q[1]))
		_roads[key]=points
	campaign=true

func leg(from_stop:int,to_stop:int) -> PackedVector2Array:
	var key=str(from_stop)+str(to_stop)
	if key not in ["01","12"] and not _roads.has(key): return PackedVector2Array()
	var p=frame(HANDOVER if from_stop==1 else DISTANCES[from_stop]).origin
	var result=PackedVector2Array([Vector2(p.x,p.z)])
	if campaign and from_stop==1 and to_stop==2:
		# The through road to Cedar passes the kitchen without a delivery.
		result.append_array(_roads["13"])
		result.append(stop(3))
		result.append_array(_roads["32"])
	elif _roads.has(key):
		result.append_array(_roads[key])
	result.append(stop(to_stop))
	return result

func frame(meters):
	if campaign and _bays.has(float(meters)): return _bays[float(meters)]
	for n in range(1,path.size()):
		var section=path[n]-path[n-1]
		var length_m=section.length()
		if meters<=length_m or n==path.size()-1:
			var p=path[n-1]+section*(meters/length_m)
			return Transform3D(Basis(Vector3.UP,atan2(-section.x,-section.y)),Vector3(p.x,0.,p.y))
		meters-=length_m
	return Transform3D.IDENTITY

func stop(index):
	var p=frame(DISTANCES[index]).origin
	return Vector2(p.x,p.z)

func offset(index,world_position):
	return frame(DISTANCES[index]).affine_inverse()*world_position

func parked(index,world_position):
	var local=offset(index,world_position)
	return absf(local.z)<=8. and absf(local.x)<=4.8

func zone(i):
	return frame(DISTANCES[SITES[i]])*Vector3(7,0,0)
