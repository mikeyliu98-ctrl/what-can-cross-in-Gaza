extends RefCounted

# Fictional game locations on the streets used by both modes. The distances
# below are chainage along this polyline, never coordinates on a world axis.
const START=Vector2(1725.1,-172.6)
const DISTANCES=[0.,90.,177.,246.,335.,400.]
const STOPS=["Staging yard","Cargo entry","Cedar shelter","Olive kitchen","Inland checkpoint","North gardens"]
const SITES=[2,3,5]
const HANDOVER=107.
var path=PackedVector2Array([START,Vector2(1538.1,-37.),Vector2(1385.3,98.2)])

func frame(meters):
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
