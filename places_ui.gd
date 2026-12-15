extends Control
# Landmark layer for free roam: markers and travel on the atlas, and a
# plaque with the name and a short note when you walk up to one.

const bold=preload("res://fonts/barlow-Barlow-Bold.ttf")
const regular=preload("res://fonts/barlow-Barlow-Medium.ttf")
const arabic=preload("res://fonts/NotoSansArabic-Regular.ttf")
const gold=Color("e9c46a")
const pale=Color("eae7d7")
const muted=Color("adae9c")
const panel=Color(.044,.064,.053,.84)
var marks=[]
var selected=-1
var near=-1

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var rows=JSON.parse_string(FileAccess.get_file_as_string("res://data/places.json"))
	if rows: marks=rows

func atlas():
	return get_parent()

func city():
	return atlas().city

func entrance(i):
	return Vector2(marks[i].entrance[0],marks[i].entrance[1])

func choose(i):
	var c=city()
	selected=i
	var at=entrance(i)
	if not c.allowed(at):
		c.set_pin(at)
	else:
		c.pin=at
		c.destination=-1
		c.marker.position=c.pos(at)
	atlas().reveal(c.pin)
	atlas().queue_redraw()
	queue_redraw()

func _input(e):
	var c=city()
	if c==null or c.mode!="map" or atlas().landmarks: return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_K:
		choose((selected+1)%marks.size() if marks.size() else 0)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		var p=get_global_transform_with_canvas().affine_inverse()*e.position
		for i in marks.size():
			var m=atlas().project(Vector2(marks[i].x,marks[i].z))
			if atlas().bounds.has_point(m) and m.distance_to(p)<11:
				choose(i)
				get_viewport().set_input_as_handled()
				return

var last_mode=""

func _process(_dt):
	var c=city()
	if c==null: return
	var here=c.point(c.truck.position if c.mounted else c.player.position)
	var best=-1
	var best_d=45.0
	for i in marks.size():
		var d=here.distance_to(Vector2(marks[i].x,marks[i].z))
		if d<best_d:
			best_d=d
			best=i
	if best!=near or c.mode=="map" or c.mode!=last_mode:
		near=best
		last_mode=c.mode
		queue_redraw()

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
		if a.landmarks: return
		for i in marks.size():
			var m=a.project(Vector2(marks[i].x,marks[i].z))
			if not a.bounds.grow(-6).has_point(m): continue
			diamond(m,7 if i!=selected else 10,Color("111915"),gold)
			if a.zoom>=2.2 or i==selected:
				draw_string(bold,m+Vector2(12,5),marks[i].name,HORIZONTAL_ALIGNMENT_LEFT,-1,14 if i!=selected else 17,gold if i==selected else pale)
		var line="K   Next landmark      ·      Click a gold marker to set it as your destination"
		if selected>=0:
			line=marks[selected].name+"   ·   Enter to travel      ·      K   Next landmark"
		draw_rect(Rect2(34,812,898,0),panel)
		var w=bold.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+30
		draw_rect(Rect2(46,762,w,32),panel)
		draw_string(bold,Vector2(61,784),line,HORIZONTAL_ALIGNMENT_LEFT,-1,17,gold)
		return
	if c.mode!="" or not c.show_hud or near<0: return
	var mark=marks[near]
	var title=mark.name.to_upper()
	var w=maxf(bold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x,regular.get_string_size(mark.about,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)+60
	var x=720-w*.5
	draw_rect(Rect2(x,104,w,92),panel)
	draw_rect(Rect2(x,104,4,92),gold)
	draw_string(bold,Vector2(x+24,134),title,HORIZONTAL_ALIGNMENT_LEFT,-1,22,gold)
	draw_string(arabic,Vector2(x+w-24-arabic.get_string_size(mark.ar,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x,134),mark.ar,HORIZONTAL_ALIGNMENT_LEFT,-1,19,pale)
	draw_string(regular,Vector2(x+24,160),mark.about,HORIZONTAL_ALIGNMENT_LEFT,-1,17,pale)
	var hint="Walk in through the signed door" if mark.has("tile") else "Open to walk around"
	if c.world.wartime: hint="Wartime damage shown from UNOSAT satellite data"
	draw_string(regular,Vector2(x+24,184),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,15,muted)
