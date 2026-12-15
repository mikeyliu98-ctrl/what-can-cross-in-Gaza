extends RefCounted

# A separate offline, historical game graph. This never loads building meshes
# to find a path. Coordinates use the same local east/south axes as the atlas.
var stories=JSON.parse_string(FileAccess.get_file_as_string("res://data/trails.json"))
var graph:AStar2D
var walks=[]
var loader=Thread.new()
var active=-1
var step=0
var counts={}
var path=PackedVector2Array()
var target=Vector2.INF
var anchor=Vector2.INF
var index=0
var page=-1
var next_replan=0
const TURN_RADIUS=.65
const READ_RADIUS=5.

func setup(progress):
	var saved=progress.get_value("walks","found",{})
	if saved is Dictionary:
		for i in stories.size():
			var n=saved.get(i,0)
			if n is int: counts[i]=clampi(n,0,3)
	# Decompress and connect in the background. Only the worker touches
	# this graph until wait_to_finish transfers it to the game thread.
	if loader.start(build)!=OK: take(build())

func build():
	var archive=ZIPReader.new()
	if archive.open("res://data/footways.zip")!=OK: return []
	var points=archive.read_file("points").to_float32_array()
	var links=archive.read_file("links").to_int32_array()
	var trails=JSON.parse_string(archive.read_file("walks").get_string_from_utf8())
	archive.close()
	var result=AStar2D.new()
	result.reserve_space(points.size()/2)
	for i in range(0,points.size(),2):
		result.add_point(i/2,Vector2(points[i],points[i+1]))
	for i in range(0,links.size(),2):
		result.connect_points(links[i],links[i+1])
	return [result,trails]

func take(data):
	if not data:
		push_error("Missing footway database")
		return
	graph=data[0]
	for row in data[1]:
		var steps=PackedVector2Array()
		for id in row: steps.append(graph.get_point_position(int(id)))
		walks.append(steps)

func ready(block=true):
	if loader.is_started():
		if not block and loader.is_alive(): return false
		take(loader.wait_to_finish())
	return graph!=null

func restore(progress,destination):
	var district=progress.get_value("walks","district",-1)
	var n=progress.get_value("walks","step",0)
	if district is int and district>=0 and district<stories.size() and district==destination and n is int and n>=0 and n<3 and n<=counts.get(district,0):
		active=district
		step=n

func save(progress):
	progress.set_value("walks","found",counts)
	progress.set_value("walks","district",-1 if page==2 else active)
	progress.set_value("walks","step",step)

func completed():
	var total=0
	for n in counts.values():
		if n==3: total+=1
	return total

func street_point(location):
	if not ready(): return Vector2.INF
	return graph.get_closest_position_in_segment(location)

func focus(pin):
	if active>=0 and ready(): return walks[active][step]
	return pin

func begin(district):
	if not ready(): return
	active=district
	step=counts.get(district,0)%3
	target=Vector2.INF

func pause():
	active=-1
	page=-1
	target=Vector2.INF
	path.clear()

func at_stop(here):
	return active>=0 and here.distance_to(focus(here))<=READ_RADIUS

func collect():
	page=step
	counts[active]=maxi(step+1,counts.get(active,0))
	if step<2: step+=1
	target=Vector2.INF

func close_page():
	if page==2: pause()
	page=-1

func plan(here,goal):
	path.clear()
	index=0
	target=goal
	anchor=here
	next_replan=Time.get_ticks_msec()+900
	if here.distance_squared_to(goal)<25.: return
	# Reading is possible a few metres before the marked junction. Keep
	# the next leg attached to it even beside a closer parallel street.
	var start=here
	if active>=0 and step>0:
		var last=walks[active][step-1]
		if here.distance_to(last)<=READ_RADIUS+.25: start=last
	var a=graph.get_closest_point(start)
	var b=graph.get_closest_point(goal)
	if a<0 or b<0: return
	if here.distance_to(graph.get_point_position(a))>50. or goal.distance_to(graph.get_point_position(b))>50.: return
	path=graph.get_point_path(a,b)
	if path.is_empty(): return
	if path[-1].distance_to(goal)>1.: path.append(goal)
	# Don't direct the player back to a node they already passed.
	if path.size()>1:
		var forward=path[0].direction_to(path[1])
		var offset=here-path[0]
		if offset.dot(forward)>0. and absf(offset.cross(forward))<TURN_RADIUS: index=1

func update(here,pin):
	if not ready(false): return
	var goal=focus(pin)
	if target!=goal or anchor.distance_squared_to(here)>90.*90.:
		plan(here,goal)
	if path.is_empty():
		if here.distance_to(goal)>12. and anchor.distance_to(here)>14. and Time.get_ticks_msec()>next_replan:
			plan(here,goal)
		return
	while index<path.size()-1:
		var v=path[index+1]-path[index]
		var delta=here-path[index]
		if delta.length_squared()>TURN_RADIUS*TURN_RADIUS:
			if delta.dot(v)<=0. or absf(delta.cross(v.normalized()))>1.6: break
		index+=1
	var closest=Geometry2D.get_closest_point_to_segment(here,anchor if index==0 else path[index-1],path[index])
	if here.distance_to(closest)>15. and Time.get_ticks_msec()>=next_replan:
		plan(here,goal)

func bearing(here,pin):
	var goal=focus(pin)
	if path.is_empty() or goal!=target or here.distance_squared_to(goal)<25.: return goal-here
	# Only update() advances a corner. An independent look-ahead can flip
	# between an upcoming bend and a second one as the player turns.
	return path[index]-here
