extends RefCounted

# A shop is identified by the same seed as the fascia, keeper and save slot.
# Keep the approach as well since large buildings can have several doors.
const NAMES=["Bakery","Bookshop","Fruit and vegetables","Sweet shop","Tailor’s workshop","Corner grocery"]
const SIGNS=preload("res://city_fronts.gd").SHOP_LABELS

static func frontage(city,door,streets):
	var normal=city.point(door[1])
	var at=city.point(door[0])+normal*1.72
	if not city.allowed(at): return []
	var position=city.pos(at,.06)
	if not city.clear_at(position,.44,.44,0.): return []
	var approach=Vector2.INF
	var distance=18.*18.
	for segment in streets:
		var p=Geometry2D.get_closest_point_to_segment(at,segment[0],segment[1])
		var offset=p-at
		var d=offset.length_squared()
		if d>=distance or offset.dot(normal)<.4*sqrt(d): continue
		approach=p
		distance=d
	if not approach.is_finite(): return []
	# Reject a threshold obstructed by a wall or a parked vehicle.
	var space=city.get_world_3d().direct_space_state
	var end=door[0]+door[1]*.19
	var eye=Vector3.UP*1.35
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(position+eye,end+eye,1)): return []
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(position+Vector3.UP*.65,city.pos(approach,.65),1)): return []
	return [door[3],snappedf(at.x,.01),snappedf(at.y,.01),snappedf(atan2(normal.x,normal.y),.0001)]

static func candidates(city,here):
	var streets=[]
	for rows in city.nearby_roads.values():
		for row in rows:
			var a=Vector2(row[1],row[2])
			var b=Vector2(row[3],row[4])
			if a!=b and Geometry2D.get_closest_point_to_segment(here,a,b).distance_squared_to(here)<150.*150.:
				streets.append([a,b])
	var possible=[]
	for tile in city.live.values():
		if tile.distant: continue
		for bin_doors in tile.doors.values():
			for door in bin_doors:
				if door[2]!="shop": continue
				var distance=city.point(door[0]).distance_squared_to(here)
				if distance<125.*125.: possible.append([distance,door])
	possible.sort_custom(func(a,b): return a[0]<b[0])
	var seen={}
	var result=[]
	for pair in possible:
		var door=pair[1]
		var trade=door[3]%6
		if trade in seen: continue
		var record=frontage(city,door,streets)
		if record.is_empty(): continue
		seen[trade]=true
		result.append(record)
		if seen.size()==6: break
	return result

var catalogue
var entries=[]
var selected=[]
var selected_war=false
var origin=Vector2.INF
var period=false
var notice=""

static func point(record):
	return Vector2(record[1],record[2])

static func kind(record):
	return int(record[0])%6

func trade():
	return -1 if selected.is_empty() else kind(selected)

func stage(city,record):
	if city.world.wartime: return -1
	var memory=city.memories.get("shop_%s_false"%int(record[0]),{})
	return memory.get("order",0) if memory is Dictionary else 0

static func valid(city,record):
	if not record is Array or record.size()!=4: return false
	for value in record:
		if not (value is int or value is float) or not is_finite(value): return false
	return record[0]>=0 and record[0]<=4294967295 and absf(record[3])<=3.142 and city.allowed(point(record))

func restore(city,pin):
	var record=city.progress.get_value("exploration","shop",[])
	if not valid(city,record) or not point(record).is_equal_approx(pin): return false
	selected=record
	selected_war=city.world.wartime
	return true

func clear():
	selected=[]
	notice=""

func choose(city,index):
	if entries.is_empty() or entries[index]==null: return
	city.guide.pause()
	city.destination=-1
	city.site_index=-1
	selected=entries[index]
	selected_war=city.world.wartime
	city.pin=point(selected)
	city.marker.position=city.pos(city.pin)
	notice=""

func update(city,here):
	if origin==here and period==city.world.wartime: return
	if catalogue==null:
		catalogue=JSON.parse_string(FileAccess.get_file_as_string("res://data/shops.json"))
	origin=here
	period=city.world.wartime
	var choices=candidates(city,here)
	choices.append_array(catalogue[int(period)])
	# Include the exact doorway of unfinished orders even when that street
	# has streamed out. Only the January version has this interaction.
	if not period:
		for key in city.memories:
			var memory=city.memories[key]
			if memory is Dictionary and memory.get("order",0) in [1,2]:
				var record=memory.get("shop",[])
				if valid(city,record): choices.append(record)
	entries=[null,null,null,null,null,null]
	var scores=[INF,INF,INF,INF,INF,INF]
	for record in choices:
		var i=kind(record)
		var score=point(record).distance_squared_to(here)
		if stage(city,record) in [1,2]: score-=1e9
		if score<scores[i]:
			entries[i]=record
			scores[i]=score
	if selected and selected_war==period: entries[trade()]=selected

func changed_period(city):
	if not selected or selected_war==city.world.wartime or city.shift_game: return
	# Never silently take the player to a different address across periods.
	var prior=trade()
	clear()
	city.select(city.nearest)
	notice=NAMES[prior]+"    /    Choose again in this period"
