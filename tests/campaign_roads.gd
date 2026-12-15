extends SceneTree

# The physical street layer can change independently of the campaign. Exercise
# streamed obstacles and entrances, not just distances between story sites.
const Route=preload("res://dispatch_route.gd")
var route=Route.new()
var city
var failures=0
var checks=0
var samples=0
var length_m=0.

func _initialize():
	call_deferred("run")

func check(value,message):
	checks+=1
	if value: return
	failures+=1
	print("FAIL ",message)

func load_at(point):
	city.stream(point,true)
	await physics_frame
	await physics_frame

func bay(i):
	var p=route.stop(i)
	var pose=route.frame(route.DISTANCES[i])
	await load_at(p)
	check(route.parked(i,pose.origin),"parking bay "+str(i))
	check(not route.parked(i,pose*Vector3(0,0,10)),"early parking "+str(i))
	for side in [-1,1]:
		var dismount=pose*Vector3(2.2*side,.04,0)
		check(city.clear_at(dismount,.38,.38,pose.basis.get_euler().y,true),"dismount "+str(i)+" / "+str(side))
	if i not in route.SITES: return
	var yaw=pose.basis.get_euler().y
	check(city.clear_at(pose*Vector3(7,.04,0),3.,3.,yaw),"space at the desk "+str(i))
	check(city.clear_at(pose*Vector3(4.5,.04,0),3.1,.55,yaw),"walk from truck "+str(i))
	check(route.zone(route.SITES.find(i)).distance_to(pose*Vector3(7,0,0))<.01,"receiving zone "+str(i))
	for j in 81:
		var at=pose*Vector3(0,0,j)
		if j%20==0: await load_at(city.point(at))
		check(city.clear_at(at,1.28,3.62,yaw),"assisted approach "+str(i)+" / "+str(j))

func road(a,b):
	var path=route.leg(a,b)
	var origin=route.stop(0) if a==0 else city.point(route.frame(route.HANDOVER if a==1 else route.DISTANCES[a]).origin)
	var key=str(a)+" to "+str(b)
	check(path[0].distance_to(origin)<.02 and path[-1].distance_to(route.stop(b))<.02,"ends "+key)
	var last=path[-2].direction_to(path[-1])
	var facing=-route.frame(route.DISTANCES[b]).basis.z
	check(last.dot(Vector2(facing.x,facing.z))>.999 and path[-2].distance_to(path[-1])>=80.,"straight arrival "+key)
	var loaded=Vector2.INF
	var blocked=0
	var metres=0.
	var previous=route.frame(route.HANDOVER if a==1 else route.DISTANCES[a]).basis.get_euler().y
	for i in range(1,path.size()):
		var p=path[i-1]
		var q=path[i]
		var length=p.distance_to(q)
		check(length>.05,"duplicate vertices "+key)
		var heading=atan2(p.x-q.x,p.y-q.y)
		var count=ceili(length/.5)
		for j in count+1:
			var at=p.lerp(q,float(j)/count)
			if loaded.distance_squared_to(at)>24.*24.:
				await load_at(at)
				loaded=at
			# Check the entire yaw sweep at a corner as well as both straight
			# segments. A corner of the cab can swing into a wall mid-turn.
			if j==0:
				var steps=ceili(absf(angle_difference(previous,heading))/deg_to_rad(3.))
				for k in range(1,steps):
					var yaw=lerp_angle(previous,heading,float(k)/steps)
					samples+=1
					if not city.clear_at(Vector3(at.x,0,at.y),1.28,3.62,yaw):
						if blocked<20: print("Obstructed turn ",key," / ",i," / ",at)
						blocked+=1
				previous=heading
			samples+=1
			if not city.allowed(at) or not city.clear_at(Vector3(at.x,0,at.y),1.28,3.62,heading):
				if blocked<20: print("Obstruction ",key," / ",i," / ",at)
				blocked+=1
		metres+=length
	length_m+=metres
	print("Leg ",key," / ",path.size()," vertices / ",roundi(metres)," metres / ",blocked," blocked samples")
	check(blocked==0,"drivable route "+key)

func run():
	city=load("res://city.tscn").instantiate()
	city.journal_path="user://campaign-roads-%d.cfg"%OS.get_process_id()
	root.add_child(city)
	city.wind.stop()
	city.set_physics_process(false)
	city.world.set_wartime(true)
	city.mounted=true
	var old=route.stop(2)
	route.enable_campaign()
	route.enable_campaign()
	check(old.distance_to(route.stop(2))>1000. and Route.new().stop(2)==old,"classic and campaign routes remain separate")
	for i in [0,1,2,3,5]: await bay(i)
	check(route.leg(1,2).size()==route.leg(1,3).size()+route.leg(3,2).size()-1,"through road to Cedar")
	for pair in [[0,1],[1,3],[1,5],[3,2],[5,2]]:
		await road(pair[0],pair[1])
	var journal=city.journal_path
	city.queue_free()
	for i in 6: await process_frame
	if FileAccess.file_exists(journal):DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	print("Campaign roads checked ",roundi(length_m)," m, ",samples," collision samples, ",checks," checks, failures ",failures)
	quit(1 if failures else 0)
