extends Control
# Landmark layer for free roam: markers and travel on the atlas, and a
# plaque with the name and a short note when you walk up to one.

const Block=preload("res://block.gd")
const bold=preload("res://fonts/barlow-Barlow-Bold.ttf")
const regular=preload("res://fonts/barlow-Barlow-Medium.ttf")
const arabic=preload("res://fonts/NotoSansArabic-Regular.ttf")
const gold=Color("e9c46a")
const pale=Color("eae7d7")
const muted=Color("adae9c")
const panel=Color(.044,.064,.053,.84)
var marks=[]
# The atlas and journal both set the city's pin. Derive our selection from
# the same pin, including after a save is loaded or another tab is used.
var destinations={}
var selected:int:
	get:
		var c=city()
		if c.destination>=0 or c.site_index>=0: return -1
		return destinations.get(pin_key(c.pin),-1)
var centers=PackedVector2Array()
var entrances=PackedVector2Array()
var near=-1

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var rows=JSON.parse_string(FileAccess.get_file_as_string("res://data/places.json"))
	if rows: marks=rows
	for i in marks.size():
		var m=marks[i]
		centers.append(Vector2(m.x,m.z))
		entrances.append(Vector2(m.entrance[0],m.entrance[1]))
		destinations[pin_key(entrances[i])]=i

func pin_key(at):
	# tools/places.py writes all arrival pins to the nearest decimetre.
	return Vector2i((at*10.).round())

func atlas():
	return get_parent()

func city():
	return atlas().city

func entrance(i):
	return entrances[i]

func arrival_heading():
	var i=selected
	var target=centers[i]
	if marks[i].has("threshold"):
		var t=marks[i].threshold
		target=Vector2(t[0],t[1])
	var delta=entrance(i)-target
	return atan2(delta.x,delta.y)

func closed_in_layer(mark):
	if not city().world.wartime or not mark.has("tile"): return false
	# A baked block can be shown before live street generation needs this table.
	if Block.damage_db==null:
		Block.damage_db=JSON.parse_string(FileAccess.get_file_as_string("res://data/damage.json"))
	var levels=Block.damage_db.get(mark.tile,{}).get("b",{})
	return levels.get(str(int(mark.building)),0)>=3

func choose(i):
	var c=city()
	c.guide.pause()
	c.shops.clear()
	c.site_index=-1
	var at=entrance(i)
	if not c.allowed(at):
		c.set_pin(at)
	else:
		c.pin=at
		c.destination=-1
		c.marker.position=c.pos(at)
	atlas().follow_place(i)
	atlas().reveal(c.pin)
	atlas().queue_redraw()
	queue_redraw()

func _input(e):
	var c=city()
	if c and c.mode=="map" and atlas().shopping: return
	if c and c.mode=="map" and atlas().searching and e is InputEventKey: return
	if c and c.mode in ["map",""] and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_U:
		var place=selected if c.mode=="map" else near
		if place>=0 and marks[place].name=="Al-Ahli Arab Hospital" and (c.mode=="" or not atlas().landmarks):
			get_viewport().set_input_as_handled()
			get_tree().change_scene_to_file("res://hospital/visit.tscn")
			return
	if c==null or c.mode!="map" or atlas().landmarks: return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_K:
		choose((selected+1)%marks.size() if marks.size() else 0)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		var p=get_global_transform_with_canvas().affine_inverse()*e.position
		var hit=marker_at(p)
		if hit>=0:
			atlas().searching=false
			choose(hit)
			get_viewport().set_input_as_handled()

func marker_at(p):
	# At city scale some icons are closer than a marker's hit radius.
	var a=atlas()
	if not a.bounds.has_point(p): return -1
	var closest=-1
	var best=11.*11.
	for i in marks.size():
		var m=a.project(centers[i])
		var distance=m.distance_squared_to(p)
		if a.bounds.grow(-6).has_point(m) and distance<best:
			best=distance
			closest=i
	return closest

var last_mode=""
var last_pin=Vector2.INF
var last_pan=Vector2.INF
var last_zoom=0.0
var last_tab=false
var last_shopping=false
var last_hud=true
var last_war=false

func _process(_dt):
	var c=city()
	if c==null: return
	var redraw=c.mode!=last_mode or c.show_hud!=last_hud or c.world.wartime!=last_war
	last_mode=c.mode
	last_hud=c.show_hud
	last_war=c.world.wartime
	if c.mode=="map":
		var a=atlas()
		if redraw or c.pin!=last_pin or a.pan!=last_pan or a.zoom!=last_zoom or a.landmarks!=last_tab or a.shopping!=last_shopping:
			last_shopping=a.shopping
			last_pin=c.pin
			last_pan=a.pan
			last_zoom=a.zoom
			last_tab=a.landmarks
			queue_redraw()
		return
	if c.mode=="":
		var here=c.point(c.truck.position if c.mounted else c.player.position)
		var best=-1
		var best_d=45.*45.
		for i in marks.size():
			# A campus gate or a harbour overlook can be far from the map icon.
			var d=minf(here.distance_squared_to(centers[i]),here.distance_squared_to(entrances[i]))
			if d<best_d:
				best_d=d
				best=i
		if best!=near:
			near=best
			redraw=true
	if redraw: queue_redraw()

func diamond(p,r,fill,edge):
	var pts=PackedVector2Array([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)])
	draw_colored_polygon(pts,fill)
	pts.append(pts[0])
	draw_polyline(pts,edge,1.6,true)

func _draw():
	var c=city()
	if c==null: return
	if c.mode=="map":
		var a=atlas()
		if a.landmarks or a.shopping: return
		var active=selected
		for i in marks.size():
			var m=a.project(centers[i])
			if not a.bounds.grow(-6).has_point(m): continue
			diamond(m,7 if i!=active else 10,Color("111915"),gold)
			if a.zoom>=2.2 or i==active:
				var size=14 if i!=active else 17
				var width=bold.get_string_size(marks[i].name,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
				var offset=12 if m.x+12+width<a.bounds.end.x else -width-12
				draw_string(bold,m+Vector2(offset,5),marks[i].name,HORIZONTAL_ALIGNMENT_LEFT,-1,size,gold if i==active else pale)
		var line="K   Next landmark      ·      Click a gold marker to set it as your destination"
		if active>=0:
			line=marks[active].name+"   ·   Enter to travel      ·      K   Next landmark"
		if active>=0 and marks[active].name=="Al-Ahli Arab Hospital":
			line="Al-Ahli    ·    Enter   Travel    ·    U   January 2023 demo"
		var w=bold.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+30
		draw_rect(Rect2(46,712,w,32),panel)
		draw_string(bold,Vector2(61,734),line,HORIZONTAL_ALIGNMENT_LEFT,-1,17,gold)
		return
	if c.mode!="" or not c.show_hud or near<0: return
	var mark=marks[near]
	var title=mark.name.to_upper()
	var labels=bold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+arabic.get_string_size(mark.ar,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+30
	var w=maxf(labels,regular.get_string_size(mark.about,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)+60
	var x=720-w*.5
	draw_rect(Rect2(x,104,w,92),panel)
	draw_rect(Rect2(x,104,4,92),gold)
	draw_string(bold,Vector2(x+24,134),title,HORIZONTAL_ALIGNMENT_LEFT,-1,22,gold)
	draw_string(arabic,Vector2(x+w-24-arabic.get_string_size(mark.ar,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x,134),mark.ar,HORIZONTAL_ALIGNMENT_LEFT,-1,19,pale)
	draw_string(regular,Vector2(x+24,160),mark.about,HORIZONTAL_ALIGNMENT_LEFT,-1,17,pale)
	var hint="Walk in through the signed door" if mark.has("tile") else "Open to walk around"
	if mark.kind=="port": hint="Waterfront overlook"
	if closed_in_layer(mark): hint="Interior closed in this layer   ·   Y   January 2023"
	if mark.name=="Al-Ahli Arab Hospital": hint="U   Walk the January 2023 hospital demo"
	draw_string(regular,Vector2(x+24,184),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,15,muted)
