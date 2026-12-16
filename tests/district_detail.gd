extends SceneTree

const Detail=preload("res://district_detail.gd")
const Tickets=preload("res://ticket_roads.gd")
const Ride=preload("res://ride_roads.gd")
var failures=0
var checks=0

func check(ok,message):
	checks+=1
	if not ok:
		push_error(message)
		failures+=1

func _initialize():
	call_deferred("_run")

# Reconstruct the standing wall baseline using block.building's setback.
# A changed map or a newly ruined building must not leave a floating shop.
func _walls():
	var zip=ZIPReader.new()
	zip.open("res://data/city.zip")
	var damage=JSON.parse_string(FileAccess.get_file_as_string("res://data/damage.json"))
	var infill=JSON.parse_string(FileAccess.get_file_as_string("res://data/infill.json"))
	var walls=[]
	for key in ["1_3","2_3","2_4","3_4"]:
		var originals=JSON.parse_string(zip.read_file(key).get_string_from_utf8())[1]
		var rows=originals+infill.get(key,[])
		for i in rows.size():
			var row=rows[i]
			var level=int(damage.get(key,{}).get("b",{}).get(str(i),0))
			if i>=originals.size():
				level=int(row[1])
				row=[row[0]]+row.slice(2)
			if level>=3: continue
			var floors=int(row[0])
			if floors==0:
				var roll=RandomNumberGenerator.new()
				roll.seed=hash(row)
				floors=1+roll.randi_range(0,4)
				if roll.randf()<.045: floors+=4
			var center=Vector2.ZERO
			var ring=PackedVector2Array()
			for k in range(1,row.size(),2):
				ring.append(Vector2(row[k],row[k+1]))
				center+=ring[-1]
			center/=ring.size()
			for j in ring.size():
				var a=ring[j-1].move_toward(center,.22)
				var b=ring[j].move_toward(center,.22)
				var n=a.direction_to(b).orthogonal()
				if n.dot(a-center)<0.: n=-n
				walls.append([(a+b)*.5,n,a.distance_to(b),floors])
	zip.close()
	return walls

func _anchored(a,walls):
	var center=Vector2(a[0],a[1])
	var facing=Vector2(sin(a[2]),cos(a[2]))
	for wall in walls:
		if center.distance_squared_to(wall[0])>.01*.01: continue
		if facing.dot(wall[1])<.99999 or wall[3]<a[4]: continue
		if absf(wall[2]-a[3])>.051: continue
		if a.size()>7 and a[7]>=wall[2]: continue
		return true
	return false

# The chase camera follows the truck higher than the pedestrian camera.
# Keep the approach clear even when a sign is high enough to walk under.
func _check_street(a):
	var center=Vector2(a[0],a[1])
	var facing=Vector2(sin(a[2]),cos(a[2]))
	var side=facing.orthogonal()
	var points=[]
	if a.size()>6: points.append(center+side*(a[3]*.5-.85)*a[6]+facing*3.1)
	if a.size()>7:
		for s in [-1,1]:
			points.append(center+side*a[7]*.5*s+facing*2.35)
	for p in points:
		var nearest=INF
		for road in [Tickets.route(false,true),Tickets.route(true,true),Ride.route(false),Ride.route(true)]:
			for i in range(1,road.size()):
				var q=Geometry2D.get_closest_point_to_segment(p,road[i-1],road[i])
				nearest=minf(nearest,p.distance_to(q))
		check(nearest>2.,"Projecting hardware over a driving route near "+str(a[0]))

func _run():
	var walls=_walls()
	var detail=Detail.new()
	root.add_child(detail)
	detail.update_view(null,Vector2.ZERO)
	check(detail.get_child_count()==0 and not detail.visible,"No city work at startup outside this district")
	var ids=[]
	for sweep in 2:
		for a in Detail.FRONTS:
			if sweep==0: check(_anchored(a,walls),"Check standing facade near "+str(a[0]))
			var p=Vector2(a[0],a[1])
			for frame in Detail.FRONTS.size()+Detail.VERGES.size():
				var count=detail.get_child_count()
				detail.update_view(null,p)
				check(detail.get_child_count()<=count+1,"One new group per frame")
				if detail._to_build.is_empty(): break
		var children=detail.get_children()
		check(children.size()==Detail.FRONTS.size()+Detail.VERGES.size(),"Complete route furnished")
		if sweep==0: ids=children
		else: check(ids==children,"Repeated visits reuse the same meshes")
		detail.update_view(null,Vector2.ZERO)
		check(not detail.visible,"District hidden after teleport")
	for i in Detail.FRONTS.size():
		_check_street(Detail.FRONTS[i])
		var front=detail._made[i]
		var labels=front.find_children("*","Label3D",true,false)
		check(labels.size()==(2 if Detail.FRONTS[i].size()>6 else 0),"Signs readable from both approaches")
		for view in front.find_children("*","MeshInstance3D",true,false):
			var base=view.transform*view.mesh.get_aabb()
			check(base.position.y>2.32,"Headroom at "+str(i))
			check(view.visibility_range_end>0. and view.visibility_range_end<90.,"Bounded draw range")
	check(detail.find_children("*","CollisionObject3D",true,false).is_empty(),"Keep existing entrances and physics")
	detail.free()
	print("District detail ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
