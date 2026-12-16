extends Control

const regular=preload("res://fonts/barlow-Barlow-Medium.ttf")
const bold=preload("res://fonts/barlow-Barlow-Bold.ttf")
const title=preload("res://fonts/barlowcondensed-BarlowCondensed-Bold.ttf")
const dark=Color("111915")
const pale=Color("eae7d7")
const muted=Color("adae9c")
const amber=Color("edbf79")
const cyan=Color("86dacd")
const ocean=Color("162b2e")
const panel=Color(.044,.064,.053,.84)
const bounds=Rect2(34,75,898,729)
const SCALE=.0847
const ORIGIN=Vector2(6200,4400)
const LIGHT=Rect2(273,15,144,49)
const VISIT=Rect2(642,15,148,49)
const START_SHIFT=Rect2(801,15,131,49)
const FIT_ROUTE=Rect2(733,15,199,49)
const SHIFT_ROW_HEIGHT=76
const STOPS=preload("res://dispatch_route.gd").STOPS
const Nav=preload("res://campaign_navigation.gd")
const SHIFT_ROWS=Rect2(962,146,440,SHIFT_ROW_HEIGHT*6)
var saved_view=[]
var shift_selection=-1
const BROWSE=Rect2(1148,31,115,48)
const TAB_MODE=Rect2(1273,31,129,48)
const PAGE_SIZE=9
const PLACE_ROWS=Rect2(962,132,440,51*PAGE_SIZE)
var directory=false
var shopping=false
const MARKET=Rect2(23,15,126,49)
const SHOPS=Rect2(157,15,105,49)
const SHOP_ROWS=Rect2(962,144,440,69*6)
var directory_page=0
const SEARCH=Rect2(962,88,286,37)
var order=[]
var query=""
var searching=false
const LAYER=Rect2(428,15,203,49)
var landmarks=false
var footprints={}
var detail_tiles=Rect2i()
var detail_landmarks=false
const TRAVEL=Rect2(962,659,440,57)
const RESUME=Rect2(962,730,208,57)
const MENU=Rect2(962,801,208,57)
const GRAPHICS=Rect2(1184,801,218,57)
const OLD_TOWN=Rect2(1184,730,218,57)
const NEXT=Rect2(962,131,213,43)
const READ=Rect2(1189,131,213,43)
const WALK=Rect2(962,601,440,44)
var city
var network=[PackedVector2Array(),PackedVector2Array(),PackedVector2Array()]
var land=PackedVector2Array()
var sea=PackedVector2Array()
var chart=Control.new()
var streets=Node2D.new()
var symbols=Control.new()
var zoom=1.0
var pan=Vector2.ZERO
var press_origin=Vector2.ZERO
var pressed=false
var dragging=false
var hover=-1
var hover_top=false
var keepsakes=preload("res://keepsakes.gd").new()

func project(v):
	return bounds.position+pan+(v+ORIGIN)*SCALE*zoom

func unproject(p):
	return (p-bounds.position-pan)/(SCALE*zoom)-ORIGIN

func _ready():
	for route in city.roads:
		var list=network[2 if route[0]>=9 else (1 if route[0]>=6 else 0)]
		var pts=route[1]
		for i in range(1,pts.size()):
			list.append((pts[i-1]+ORIGIN)*SCALE)
			list.append((pts[i]+ORIGIN)*SCALE)
	for p in city.water: sea.append((p+ORIGIN)*SCALE)
	for p in city.boundary: land.append((p+ORIGIN)*SCALE)
	chart.position=bounds.position
	chart.size=bounds.size
	symbols.size=bounds.size
	chart.clip_contents=true
	add_child(chart)
	chart.add_child(streets)
	chart.add_child(symbols)
	streets.draw.connect(draw_streets)
	symbols.draw.connect(draw_symbols)

func limit_pan():
	pan=pan.clamp(bounds.size*(1-zoom),Vector2.ZERO)
	streets.position=pan
	streets.scale=Vector2.ONE*zoom
	# Retain the street mesh during drags within the same tile range.
	var tiles=Rect2i()
	if zoom>=8.:
		var first=Vector2i((unproject(bounds.position)/city.CELL).floor())-Vector2i.ONE
		var end=Vector2i((unproject(bounds.end)/city.CELL).floor())+Vector2i(2,2)
		tiles=Rect2i(first,end-first)
	if tiles!=detail_tiles or landmarks!=detail_landmarks:
		detail_tiles=tiles
		detail_landmarks=landmarks
		streets.queue_redraw()
	symbols.queue_redraw()
	queue_redraw()

func zoom_at(p,factor):
	var anchor=p-bounds.position
	var next=clampf(zoom*factor,1,20)
	pan=anchor-(anchor-pan)*(next/zoom)
	zoom=next
	limit_pan()

func reset_view():
	zoom=1
	limit_pan()

func reveal(v):
	if not bounds.grow(-32).has_point(project(v)):
		pan+=bounds.get_center()-project(v)
		limit_pan()

func reset_drag():
	pressed=false
	dragging=false
	hover=-1

func refresh_shops():
	var here=city.point(city.truck.position if city.mounted else city.player.position)
	city.shops.update(city,here)
	return here

func toggle_shops():
	shopping=not shopping
	landmarks=false
	directory=false
	searching=false
	reset_drag()
	if shopping:
		var here=refresh_shops()
		zoom=15.
		pan=bounds.size*.5-(here+ORIGIN)*SCALE*zoom
		limit_pan()
		if city.shops.selected: reveal(city.pin)
	else:
		reset_view()
	queue_redraw()

func select_shop(index):
	refresh_shops()
	city.shops.choose(city,index)
	reveal(city.pin)
	queue_redraw()

func toggle_directory():
	shopping=false
	if landmarks:
		landmarks=false
		reset_view()
	directory=not directory
	reset_drag()
	searching=false
	if directory:
		filter_places("")
		if city.places.selected>=0: follow_place(city.places.selected)
	queue_redraw()

func filter_places(value):
	query=value
	directory_page=0
	order.clear()
	for i in city.places.marks.size():
		var m=city.places.marks[i]
		if query.is_empty() or m.name.findn(query)>=0 or m.ar.contains(query) or m.kind.findn(query)>=0: order.append(i)
	order.sort_custom(func(a,b): return city.places.marks[a].name<city.places.marks[b].name)
	hover=-1
	queue_redraw()

func search_input(e):
	if not directory or not searching: return false
	if e is InputEventMouseButton and e.pressed:
		searching=false
		queue_redraw()
	if not e is InputEventKey: return false
	if e.pressed:
		match e.physical_keycode:
			KEY_ESCAPE:
				searching=false
				filter_places("")
			KEY_ENTER,KEY_KP_ENTER,KEY_DOWN:
				searching=false
				if order: city.places.choose(order[directory_page*PAGE_SIZE])
			KEY_BACKSPACE: filter_places(query.left(-1))
			_:
				if e.unicode>=32 and query.length()<32: filter_places(query+String.chr(e.unicode))
		queue_redraw()
	return true

func follow_place(index):
	if not directory: return
	if index not in order: filter_places("")
	directory_page=order.find(index)/PAGE_SIZE

func turn_page(direction):
	if order.is_empty(): return
	directory_page=posmod(directory_page+direction,ceili(float(order.size())/PAGE_SIZE))
	hover=-1
	queue_redraw()

func toggle_sites():
	shopping=false
	searching=false
	directory=false
	landmarks=not landmarks
	reset_drag()
	if landmarks:
		city.select_site(maxi(0,city.site_index))
		zoom=15.45
		pan=bounds.size*.5-(Vector2(385,471)+ORIGIN)*SCALE*zoom
		limit_pan()
	else:
		city.select(city.nearest)
		reset_view()
	queue_redraw()

# Fit the active road in the campaign or the six stops in a single shift.
# Keep the player's journal zoom and tab for later.
func focus_shift():
	if city.mode!="map" or not city.shift_game: return
	if shift_selection<0 or Nav.enabled(city.shift_game): shift_selection=city.shift_game.target_stop()
	if saved_view.is_empty(): saved_view=[pan,zoom,landmarks]
	reset_drag()
	landmarks=false
	var game=city.shift_game
	var area=Rect2(city.point(game.truck.global_position),Vector2.ZERO)
	if not game.driving: area=area.expand(city.point(game.player.global_position))
	for p in Nav.active_path(game): area=area.expand(p)
	var margin=Vector2(230,150)
	var fit=(bounds.size-margin)/area.size.max(Vector2.ONE)/SCALE
	zoom=clampf(minf(fit.x,fit.y),1.,20.)
	pan=bounds.size*.5-(area.get_center()+ORIGIN)*SCALE*zoom
	limit_pan()

func exit_shift():
	if saved_view.is_empty(): return
	pan=saved_view[0]
	zoom=saved_view[1]
	landmarks=saved_view[2]
	saved_view.clear()
	shift_selection=-1
	reset_drag()
	limit_pan()

func set_shift_target(index):
	var game=city.shift_game
	if Nav.enabled(game): return
	shift_selection=index
	game.select_stop(index)
	reveal(game.route.stop(index))
	symbols.queue_redraw()
	queue_redraw()

func shift_input(e):
	var k=e.physical_keycode
	if k>=KEY_1 and k<=KEY_6:
		set_shift_target(k-KEY_1)
		return
	match k:
		KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_TAB: city.resume_shift()
		KEY_M: city.resume_shift(true)
		KEY_G,KEY_F3: city.graphics.cycle(city)
		KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT:
			var step=1 if k in [KEY_DOWN,KEY_RIGHT] else -1
			set_shift_target(posmod(shift_selection+step,STOPS.size()))
		KEY_EQUAL,KEY_PLUS,KEY_KP_ADD: zoom_at(bounds.get_center(),1.5)
		KEY_MINUS,KEY_KP_SUBTRACT: zoom_at(bounds.get_center(),1./1.5)
		KEY_0: focus_shift()

func shift_click(p):
	if TRAVEL.has_point(p): city.resume_shift()
	elif RESUME.has_point(p): city.resume_shift(true)
	elif OLD_TOWN.has_point(p): city.graphics.cycle(city)
	elif FIT_ROUTE.has_point(p): focus_shift()
	elif Nav.enabled(city.shift_game): return
	elif bounds.has_point(p):
		var game=city.shift_game
		var pick=-1
		var distance=20.
		for i in STOPS.size():
			var marker=shift_marker(game,i)
			var d=project(game.route.stop(i)).distance_to(p)
			if not marker.label.size.is_zero_approx():
				if marker.label.has_point(p-bounds.position):
					pick=i
					break
				d=minf(d,marker.center.distance_to(p-bounds.position))
			if d<distance:
				pick=i
				distance=d
		if pick>=0: set_shift_target(pick)
	else:
		var row=row_at(p)
		if row>=0: set_shift_target(row)
	queue_redraw()

func row_at(p):
	if city.mode!="map": return -1
	if city.shift_game:
		if not Nav.enabled(city.shift_game) and SHIFT_ROWS.has_point(p): return int((p.y-SHIFT_ROWS.position.y)/SHIFT_ROW_HEIGHT)
		return -1
	if shopping:
		if SHOP_ROWS.has_point(p): return int((p.y-SHOP_ROWS.position.y)/69)
		return -1
	if directory:
		if PLACE_ROWS.has_point(p):
			var i=directory_page*PAGE_SIZE+int((p.y-PLACE_ROWS.position.y)/51.)
			if i<order.size(): return i
		return -1
	if landmarks:
		if Rect2(962,148,440,74*city.sites.size()).has_point(p):
			return int((p.y-148)/74)
		return -1
	if Rect2(962,183,440,41*city.pins.size()).has_point(p):
		return int((p.y-183)/41)
	return -1

func map_input(e):
	if city.mode!="map": return false
	if city.shift_game and e is InputEventKey:
		if e.pressed and not e.echo: shift_input(e)
		return true
	if e is InputEventKey and e.pressed and not e.echo:
		var key=e.physical_keycode
		if key==KEY_U:
			city.visit_hospital()
			return true
		if key==KEY_S:
			toggle_shops()
			return true
		if shopping:
			if key>=KEY_1 and key<=KEY_6:
				select_shop(key-KEY_1)
				return true
			if key in [KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN]:
				var direction=1 if key in [KEY_RIGHT,KEY_DOWN] else -1
				var previous=city.shops.trade()
				select_shop(posmod((0 if previous<0 and direction<0 else previous)+direction,6))
				return true
			if key==KEY_K:
				toggle_shops()
				city.places.choose((city.places.selected+1)%city.places.marks.size())
				return true
			if key in [KEY_N,KEY_R,KEY_J,KEY_O]: toggle_shops()
			if key in [KEY_ENTER,KEY_KP_ENTER] and not city.shops.selected:
				select_shop(0)
				return true
		if key==KEY_P:
			toggle_directory()
			return true
		if directory:
			if key==KEY_SLASH:
				searching=true
				filter_places("")
				return true
			if key in [KEY_LEFT,KEY_PAGEUP,KEY_RIGHT,KEY_PAGEDOWN]:
				turn_page(1 if key in [KEY_RIGHT,KEY_PAGEDOWN] else -1)
				return true
			if key in [KEY_DOWN,KEY_UP]:
				if order.is_empty(): return true
				var i=order.find(city.places.selected)
				if i<0 or i/PAGE_SIZE!=directory_page:
					i=directory_page*PAGE_SIZE if key==KEY_DOWN else mini((directory_page+1)*PAGE_SIZE,order.size())-1
				else: i=posmod(i+(1 if key==KEY_DOWN else -1),order.size())
				city.places.choose(order[i])
				return true
			if key in [KEY_N,KEY_J,KEY_R]: toggle_directory()
	if e is InputEventMagnifyGesture and bounds.has_point(e.position):
		zoom_at(e.position,e.factor)
		return true
	if e is InputEventPanGesture and bounds.has_point(e.position):
		pan-=e.delta*15
		limit_pan()
		return true
	if e is InputEventMouseMotion:
		if pressed:
			if not dragging and press_origin.distance_to(e.position)>5:
				dragging=true
			if dragging and zoom>1:
				pan+=e.relative
				limit_pan()
		var row=row_at(e.position)
		var top=e.position.y<bounds.position.y
		if row!=hover or e.position.x>950 or top or hover_top: queue_redraw()
		hover_top=top
		hover=row
		return true
	if not e is InputEventMouseButton: return false
	if e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed:
			if bounds.has_point(e.position):
				press_origin=e.position
				pressed=true
			else:
				click(e.position)
		elif pressed:
			if not dragging and bounds.has_point(e.position): click(e.position)
			reset_drag()
	elif e.pressed and bounds.has_point(e.position):
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP: zoom_at(e.position,1.3)
			MOUSE_BUTTON_WHEEL_DOWN: zoom_at(e.position,1.0/1.3)
			MOUSE_BUTTON_RIGHT:
				if city.shift_game: focus_shift()
				else: reset_view()
	return true

func click(p):
	if city.mode!="map": return
	if city.shift_game:
		shift_click(p)
		return
	if VISIT.has_point(p):
		city.visit_hospital()
		return
	if START_SHIFT.has_point(p):
		city.start_shift()
		return
	var row=row_at(p)
	if row>=0:
		if shopping: select_shop(row)
		elif directory: city.places.choose(order[row])
		elif landmarks: city.select_site(row)
		else: city.select(row)
		reveal(city.pin)
	elif MARKET.has_point(p): city.street.visit(city)
	elif SHOPS.has_point(p): toggle_shops()
	elif BROWSE.has_point(p): toggle_directory()
	elif TAB_MODE.has_point(p): toggle_sites()
	elif directory and SEARCH.has_point(p):
		searching=true
		filter_places("")
	elif directory and WALK.has_point(p): turn_page(-1 if p.x<WALK.get_center().x else 1)
	elif LAYER.has_point(p): city.world.toggle_layer()
	elif LIGHT.has_point(p): city.cycle_light()
	elif TRAVEL.has_point(p):
		if shopping and not city.shops.selected: select_shop(0)
		else: city.travel()
	elif RESUME.has_point(p): city.close_map()
	elif MENU.has_point(p): city.menu()
	elif GRAPHICS.has_point(p): city.graphics.cycle(city)
	elif OLD_TOWN.has_point(p):
		city.select_site(4)
		city.travel()
	elif not landmarks and not directory and not shopping and NEXT.has_point(p):
		city.next_unread()
		reveal(city.pin)
	elif not landmarks and not directory and not shopping and READ.has_point(p): city.open_note(city.destination,true)
	elif not landmarks and not directory and not shopping and WALK.has_point(p): city.district_walk()
	elif bounds.has_point(p):
		if shopping:
			refresh_shops()
			var pick=-1
			var distance=18.
			for i in city.shops.entries.size():
				var entry=city.shops.entries[i]
				if not entry: continue
				var d=project(city.shops.point(entry)).distance_to(p)
				if d<distance:
					pick=i
					distance=d
			if pick>=0:
				select_shop(pick)
				return
			shopping=false
		for i in (city.sites.size() if landmarks else city.pins.size()):
			var target=Vector2(city.sites[i].x,city.sites[i].z) if landmarks else city.pins[i]
			if project(target).distance_to(p)<19:
				if landmarks: city.select_site(i)
				else: city.select(i)
				queue_redraw()
				return
		if zoom>=4. and Rect2(project(city.dispatch_yard())-Vector2(13,13),Vector2(133,26)).has_point(p):
			city.start_shift()
			return
		city.set_pin(unproject(p))
		reveal(city.pin)
	queue_redraw()

func text(s,x,y,sz=22,col=pale,font=regular,w=-1):
	draw_string(font,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_LEFT,w,sz,col)

func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)

func button(rect,s,primary=false,enabled=true):
	var over=rect.has_point(get_viewport().get_mouse_position()) and enabled
	var color=Color("414a40") if over else Color("313830")
	draw_rect(rect,amber if primary else color)
	var font_size=19 if rect.size.y<50 else 22
	text(s,rect.position.x+17,rect.get_center().y+7,font_size,dark if primary else (pale if enabled else Color("90978a")),bold)
	if over: box(rect.position.x,rect.position.y,4,rect.size.y,pale)

# Load only visible building outlines at neighbourhood zoom. Keep points
# in base map coordinates so panning doesn't rebuild their line segments.
func draw_footprints():
	var visible_tiles={}
	for x in range(detail_tiles.position.x,detail_tiles.end.x):
		for z in range(detail_tiles.position.y,detail_tiles.end.y):
			var key="%d_%d"%[x,z]
			if not city.db.file_exists(key): continue
			if not footprints.has(key):
				var edges=PackedVector2Array()
				var rows=city.read_tile(key)[1]
				for index in rows.size():
					var ring=city.coords(rows[index],1)
					for i in ring.size():
						edges.append((ring[i-1]+ORIGIN)*SCALE)
						edges.append((ring[i]+ORIGIN)*SCALE)
				footprints[key]=edges
			visible_tiles[key]=footprints[key]
			if not footprints[key].is_empty():
				streets.draw_multiline(footprints[key],Color("616552"),.056)
	footprints=visible_tiles
	if not landmarks: return
	for site in city.sites:
		var shape=PackedVector2Array()
		for v in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			var corner=(v*Vector2(site.width,site.depth)*.5).rotated(-deg_to_rad(site.yaw))
			shape.append((Vector2(site.x,site.z)+corner+ORIGIN)*SCALE)
		streets.draw_colored_polygon(shape,Color("9b784b"))

func draw_streets():
	streets.draw_colored_polygon(land,Color("3a4137"))
	streets.draw_colored_polygon(sea,ocean)
	if zoom>=8.: draw_footprints()
	var widths=[.31,.53,.81] if zoom>=8. else [1.,1.,1.7]
	for i in 3:
		streets.draw_multiline(network[i],[Color("555749"),Color("727364"),Color("b1a589")][i],widths[i],zoom<8.)

func player_arrow(layer,p,angle,scale_factor):
	var arrow=PackedVector2Array()
	for v in [Vector2(0,-12),Vector2(8,9),Vector2(0,5),Vector2(-8,9)]:
		arrow.append(p+v.rotated(-angle)*scale_factor)
	layer.draw_colored_polygon(arrow,cyan)
	arrow.append(arrow[0])
	layer.draw_polyline(arrow,dark,1.4,true)

func draw_symbols():
	if city.mode!="map": return
	if zoom==1:
		symbols.draw_string(bold,Vector2(38,185),"MEDITERRANEAN",HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color("93ada8"))
		symbols.draw_string(bold,Vector2(110,215),"SEA",HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color("93ada8"))
	symbols.draw_rect(Rect2(15,16,50,79),panel)
	symbols.draw_string(bold,Vector2(33,42),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,19,amber)
	symbols.draw_line(Vector2(40,52),Vector2(40,82),amber,2)
	symbols.draw_polyline(PackedVector2Array([Vector2(32,64),Vector2(40,51),Vector2(48,64)]),amber,2)
	if city.shift_game: draw_shift_symbols()
	else: draw_roam_symbols()
	var meters=50 if zoom>8. else 1000 if zoom<1.8 else (500 if zoom<3.6 else 250)
	var length_px=meters*SCALE*zoom
	symbols.draw_rect(Rect2(14,674,length_px+30,42),panel)
	symbols.draw_string(bold,Vector2(29,695),"%d m"%meters,HORIZONTAL_ALIGNMENT_LEFT,-1,16,pale)
	symbols.draw_line(Vector2(29,705),Vector2(29+length_px,705),pale,2)

func draw_roam_symbols():
	var here=city.point(city.truck.position if city.mounted else city.player.position)
	var guide=city.guide
	if (not shopping or city.shops.selected) and guide.ready(false):
		guide.update(here,city.pin)
		if guide.path.size()>guide.index:
			var line=PackedVector2Array([project(here)-bounds.position])
			for j in range(guide.index,guide.path.size()): line.append(project(guide.path[j])-bounds.position)
			symbols.draw_polyline(line,dark,5.6,true)
			symbols.draw_polyline(line,cyan,2.7,true)
		if guide.active>=0:
			var point=project(guide.focus(city.pin))-bounds.position
			symbols.draw_circle(point,10.,amber,true,-1,true)
			symbols.draw_circle(point,5.,dark,true,-1,true)
	if shopping:
		var shops=city.shops
		for i in shops.entries.size():
			var entry=shops.entries[i]
			if not entry: continue
			var m=project(shops.point(entry))-bounds.position
			var active=shops.trade()==i
			var colour=amber if active else cyan
			symbols.draw_circle(m,14,dark,true,-1,true)
			symbols.draw_arc(m,13,0,TAU,32,colour,2,true)
			symbols.draw_string(bold,m+Vector2(-10,6),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,20,17,colour)
		if shops.selected:
			var m=project(city.pin)-bounds.position
			symbols.draw_arc(m,18,0,TAU,40,amber,2,true)
		player_arrow(symbols,project(here)-bounds.position,city.heading,1.15)
		return
	if zoom>=4.:
		var yard=project(city.dispatch_yard())-bounds.position
		symbols.draw_rect(Rect2(yard-Vector2(13,13),Vector2(26,26)),cyan)
		symbols.draw_string(bold,yard+Vector2(-10,6),"D",HORIZONTAL_ALIGNMENT_CENTER,20,17,dark)
		symbols.draw_rect(Rect2(yard+Vector2(17,-13),Vector2(103,26)),panel)
		symbols.draw_string(bold,yard+Vector2(25,6),"Depot",HORIZONTAL_ALIGNMENT_LEFT,-1,17,cyan)
	for i in (city.sites.size() if landmarks else city.pins.size()):
		var target=Vector2(city.sites[i].x,city.sites[i].z) if landmarks else city.pins[i]
		var p=project(target)-bounds.position
		var active=i==(city.site_index if landmarks else city.destination)
		symbols.draw_circle(p,14,dark,true,-1,true)
		symbols.draw_arc(p,14,0,TAU,32,amber if active else (cyan if i in city.seen else muted),2,true)
		symbols.draw_string(bold,p+Vector2(-10,5),"%02d"%(i+1),HORIZONTAL_ALIGNMENT_CENTER,20,15,amber if active else pale)
	if city.site_index<0: symbols.draw_arc(project(city.pin)-bounds.position,21,0,TAU,40,amber,2,true)
	if city.truck.visible and not city.mounted:
		var parked=project(city.point(city.truck.position))-bounds.position
		symbols.draw_rect(Rect2(parked-Vector2(9,9),Vector2(18,18)),pale)
		symbols.draw_string(bold,parked+Vector2(-5,5),"T",HORIZONTAL_ALIGNMENT_CENTER,10,14,dark)
	player_arrow(symbols,project(here)-bounds.position,city.heading,1.15)

# Alternating labels follow the angle of the story street. Move a number
# clear of the player arrow at a stop and use the same positions for input.
func shift_marker(game,i):
	var p=project(game.route.stop(i))-bounds.position
	if (zoom<8. or Nav.enabled(game)) and i!=game.target_stop():
		return {"center":p,"label":Rect2()}
	var side=-1 if i%2==0 else 1
	var above=side
	if Nav.enabled(game):
		side=1 if p.x<bounds.size.x*.5 else -1
		var path=Nav.active_path(game)
		above=-1 if path[-2].y>=path[-1].y else 1
		if p.y<80.: above=1
		elif p.y>bounds.size.y-80.: above=-1
	var offset=Vector2(side,above)
	var width=bold.get_string_size(STOPS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+24
	var truck=project(city.point(game.truck.global_position))-bounds.position
	var avatar=truck if game.driving else project(city.point(game.player.global_position))-bounds.position
	if p.distance_to(avatar)<24. or p.distance_to(truck)<24.:
		p+=offset*24.
	var label=p+Vector2((width*.5+14)*side,25*above)
	return {"center":p,"label":Rect2(label-Vector2(width*.5,15),Vector2(width,30))}

func draw_shift_symbols():
	var game=city.shift_game
	var line=PackedVector2Array()
	for p in Nav.active_path(game): line.append(project(p)-bounds.position)
	if Nav.enabled(game):
		var cue=Nav.trace(game)
		if cue.along>.1:
			symbols.draw_polyline(line,dark,7,true)
			symbols.draw_polyline(line,muted,3,true)
			line=line.slice(cue.meters.bsearch(cue.along,false))
			line.insert(0,project(cue.foot)-bounds.position)
	if line.size()>=2:
		symbols.draw_polyline(line,dark,10,true)
		symbols.draw_polyline(line,amber,5,true)
	var target=game.target_stop()
	var truck=project(city.point(game.truck.global_position))-bounds.position
	var avatar=truck if game.driving else project(city.point(game.player.global_position))-bounds.position
	var angle=game.truck.global_rotation.y if game.driving else game.player.global_rotation.y
	# Draw the required stop last so it stays legible at city scale.
	var visible_stops=Nav.pins(game)
	for j in visible_stops.size():
		var i=visible_stops[(visible_stops.find(target)+1+j)%visible_stops.size()]
		var marker=shift_marker(game,i)
		var p=marker.center
		var rect=marker.label
		if rect.size.is_zero_approx():
			symbols.draw_circle(p,4,pale,true,-1,true)
			continue
		var tone=amber if i==target else (cyan if i==shift_selection else pale)
		if p!=project(game.route.stop(i))-bounds.position:
			symbols.draw_line(project(game.route.stop(i))-bounds.position,p,tone,2,true)
		symbols.draw_rect(rect,amber if i==target else panel)
		symbols.draw_string(bold,rect.position+Vector2(0,21),STOPS[i],HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,17,dark if i==target else tone)
		symbols.draw_circle(p,14,dark,true,-1,true)
		symbols.draw_arc(p,14,0,TAU,32,tone,2,true)
		symbols.draw_string(bold,p+Vector2(-10,6),Nav.pin_label(game,i),HORIZONTAL_ALIGNMENT_CENTER,20,17,tone)
	if not game.driving and truck.distance_to(avatar)>20.:
		symbols.draw_rect(Rect2(truck-Vector2(10,10),Vector2(20,20)),pale)
		symbols.draw_string(bold,truck+Vector2(-8,6),"T",HORIZONTAL_ALIGNMENT_CENTER,16,16,dark)
	player_arrow(symbols,avatar,angle,1.25)

func shift_status(game,i):
	var book=game.book
	if i==0: return "%d crates in reserve"%book.ids("yard").size()
	if i==1: return "Entry    /    "+book.entry
	if i==4: return "Access    /    "+book.sites[2].access
	var site=book.sites[game.route.SITES.find(i)]
	return "%s    ·    %d of %d received"%[site.access,site.received,site.need]

func draw_shift_map():
	var game=city.shift_game
	var target=game.target_stop()
	var here=city.point(game.truck.global_position if game.driving else game.player.global_position)
	text("GAZA CITY  /  DISPATCH",34,50,30,pale,title)
	text("Fictional shift     ·     "+game.book.clock(),355,48,20,muted)
	button(FIT_ROUTE,"Fit route    /    0")
	draw_rect(bounds,Color("20261f"))
	symbols.queue_redraw()
	draw_circle(Vector2(44,834),6,cyan)
	if Nav.enabled(game):
		draw_campaign_card(game,target)
		return
	text("You     ·     T   Parked truck     ·     Click a stop to mark it     ·     Scroll to zoom     ·     Drag to pan",59,841,19)
	text("© OpenStreetMap contributors   ·   ODbL 1.0   ·   Fictional stops and route. No live access information.",35,878,17,muted)
	text("LOCAL WORK    /    ROUTE",961,73,43,pale,title)
	text("Choose a stop     ·     1–6 or arrows",964,113,21,muted)
	for i in STOPS.size():
		var y=SHIFT_ROWS.position.y+i*SHIFT_ROW_HEIGHT
		if i in [target,shift_selection,hover]:
			box(962,y,440,SHIFT_ROW_HEIGHT-4,Color("363e32") if i==target else Color("29312c"))
		if i==shift_selection: box(962,y,4,SHIFT_ROW_HEIGHT-4,cyan)
		var tone=amber if i==target else pale
		text("%02d"%(i+1),978,y+33,20,tone,bold)
		text(STOPS[i],1020,y+33,23,tone,bold)
		text(shift_status(game,i),1020,y+59,18,muted)
		draw_string(regular,Vector2(1290,y+33),distance_label(here.distance_to(game.route.stop(i))),HORIZONTAL_ALIGNMENT_RIGHT,93,19,tone)
	text("Distances are shown in a straight line.",964,632,19,muted)
	button(TRAVEL,("Resume driving" if game.driving else "Resume walking")+"    /    Enter",true)
	button(RESUME,"Dispatch    /    M")
	button(OLD_TOWN,city.graphics.NAMES[city.graphics.tier]+"    /    G")
	text("Next stop    /    "+STOPS[target],964,833,21,amber,bold)
	text("Travel by truck or on foot during your shift.",964,871,19,muted)

func draw_campaign_card(game,target):
	text("You     ·     T   Parked truck     ·     Scroll to zoom     ·     Drag to pan     ·     0   Fit route",59,841,19)
	text("© OpenStreetMap contributors   ·   ODbL 1.0   ·   Fictional stops and route. No live access information.",35,878,17,muted)
	text("BEFORE NOON",962,73,43,pale,title)
	text("NEXT STOP" if game.campaign.stage<3 else "AT DESTINATION",963,121,18,muted,bold)
	if game.campaign.stage<3:
		draw_string(bold,Vector2(1201,121),"ETA    "+game.campaign.eta(),HORIZONTAL_ALIGNMENT_RIGHT,201,18,cyan)
	box(962,142,440,187,Color("2d382f"))
	box(962,142,5,187,amber)
	text(STOPS[target],985,190,34,amber,title)
	var cue=Nav.trace(game)
	var at_bay=game.route.parked(target,game.truck.global_position)
	var district="Staging yard" if target==1 else Nav.district(target)
	text(district,985,222,21,pale)
	var remaining=distance_label(Nav.distance(game))
	draw_string(bold,Vector2(1241,222),"Here" if at_bay else remaining,HORIZONTAL_ALIGNMENT_RIGHT,136,20,amber)
	box(985,247,391,4,Color("4b5a4d"))
	var ratio=1. if at_bay else clampf(cue.along/maxf(cue.meters[-1],1.),0.,1.)
	if ratio>0.: box(985,247,391*ratio,4,amber)
	var action=Nav.guidance(game)
	if not game.driving:
		if at_bay: action="M    Open dispatch"
		elif not game.book.ids("truck"): action="M    Choose your load" if target==1 else "M    Check dispatch"
		else: action="F    Get in the truck"
	text(action,985,296,22,pale,bold)
	if target in game.route.SITES:
		text("PARTNERS",963,377,18,muted,bold)
		draw_string(bold,Vector2(1201,377),"SIGNED",HORIZONTAL_ALIGNMENT_RIGHT,201,18,muted)
		for j in 3:
			var i=game.route.SITES[j]
			var s=game.book.sites[j]
			var y=397+j*72
			var tone=amber if target==i else pale
			box(963,y,438,1,Color("424f44"))
			text(s.lead+"    /    "+Nav.district(i),964,y+30,21,tone,bold)
			draw_string(bold,Vector2(1284,y+29),"%d / %d"%[s.received,s.need],HORIZONTAL_ALIGNMENT_RIGHT,111,21,tone)
			text(s.access if s.received<s.need else "Request filled",964,y+56,18,muted)
	else:
		text("TRUCK",963,377,18,muted,bold)
		for j in 2:
			var kind="R" if j==0 else "D"
			var y=397+j*60
			box(963,y,438,1,Color("424f44"))
			text(game.book.cargo[kind].name,964,y+38,21,pale,bold)
			draw_string(bold,Vector2(1284,y+38),str(game.book.ids("truck",kind).size()),HORIZONTAL_ALIGNMENT_RIGHT,111,21,pale)
	button(TRAVEL,("Resume driving" if game.driving else "Resume walking")+"    /    Enter",true)
	button(RESUME,"Dispatch    /    M")
	button(OLD_TOWN,city.graphics.NAMES[city.graphics.tier]+"    /    G")
	draw_line(Vector2(964,842),Vector2(997,842),amber,4)
	text("Route",1009,849,19,pale)
	draw_line(Vector2(1100,842),Vector2(1133,842),muted,3)
	text("Travelled",1145,849,19,pale)

func distance_label(meters):
	return "%.1f km"%(meters/1000) if meters>=1000 else "%d m"%roundi(meters)

func map_hint(mouse):
	if MARKET.has_point(mouse): return city.street.label(city)
	if START_SHIFT.has_point(mouse):
		return "Depot    ·    Check the dispatch board for local work"
	if VISIT.has_point(mouse):
		var card=city.progress.get_value("exploration","postcard",{})
		var action="Meet Rania at reception"
		if card is Dictionary and is_same(card.get("asked"),true):
			action="Photograph the garden for Salma"
			if card.get("subject") is String and not card.subject.is_empty(): action="Take the picture to Rania"
			if is_same(card.get("delivered"),true): action="Postcard delivered"
		return "Al-Ahli Arab Hospital    ·    January 2023    ·    "+action
	return "You     ·     Click a street to mark it     ·     Scroll or + / − to zoom     ·     Drag to pan     ·     0 to reset"

func draw_map(here):
	box(0,0,1440,900,dark)
	if city.shift_game:
		draw_shift_map()
		return
	button(MARKET,"Market   T")
	box(MARKET.position.x,MARKET.position.y,4,MARKET.size.y,amber)
	button(SHOPS,"Journal  S" if shopping else "Shops   S")
	box(SHOPS.position.x,SHOPS.position.y,4,SHOPS.size.y,cyan)
	button(VISIT,"Al-Ahli   /   U")
	box(VISIT.position.x,VISIT.position.y,4,VISIT.size.y,amber)
	button(START_SHIFT,"Depot   /   D")
	box(START_SHIFT.position.x,START_SHIFT.position.y,4,START_SHIFT.size.y,cyan)
	button(LIGHT,city.LIGHTS[city.daylight]+"  /  L")
	button(LAYER,"Wartime   /   Y" if city.world.wartime else "January 2023   /   Y")
	draw_rect(bounds,Color("20261f"))
	symbols.queue_redraw()
	draw_circle(Vector2(44,834),6,cyan)
	text(map_hint(get_viewport().get_mouse_position()),59,841,19)
	text("© OpenStreetMap contributors   ·   ODbL 1.0   ·   Fictional scenes and writing. No live access information.",35,878,17,muted)
	button(BROWSE,"Journal  P" if directory else "Places   P")
	button(TAB_MODE,"Journal  Tab" if landmarks else "Old City  Tab")
	if shopping:
		draw_shops(here)
	elif directory:
		draw_directory(here)
	elif landmarks:
		text("OLD CITY",961,76,51,pale,title)
		text("HISTORICAL INTERPRETATIONS",964,113,19,amber,bold)
		for i in city.sites.size():
			var y=148+i*74
			if i==city.site_index or i==hover: box(962,y,440,71,Color("363e32") if i==city.site_index else Color("29312c"))
			text("%02d"%(i+1),975,y+29,20,amber,bold)
			text(city.sites[i].name,1011,y+29,23,pale,bold)
			text(city.sites[i].detail,975,y+55,17,muted)
		text("Y   Return to January 2023 to visit" if city.world.wartime else "B   Enter or leave at the doorway",965,629,20,cyan,bold)
	else:
		text("FIELD JOURNAL",961,68,33,pale,title)
		text("%d / %d  ENTRIES    ·    %d / %d  KEEPSAKES"%[city.seen.size(),city.pins.size(),city.guide.completed(),city.pins.size()],964,111,18,amber,bold)
		button(NEXT,"Next unread    N" if city.seen.size()<city.pins.size() else "All entries read",false,city.seen.size()<city.pins.size())
		button(READ,"Read again    J",false,city.destination in city.seen)
		for i in city.pins.size():
			var y=183+i*41
			if i==city.destination or i==hover: box(962,y,440,40,Color("363e32") if i==city.destination else Color("29312c"))
			text("%02d"%(i+1),979,y+29,20,amber,bold)
			text(city.walks[i][0],1022,y+29,21,pale,bold)
			if i in city.seen: text("Read",1268,y+28,16,cyan)
			var n=city.guide.counts.get(i,0)
			for j in 3:
				var dot=Vector2(1332+21*j,y+21)
				if j<n: draw_circle(dot,5,amber,true,-1,true)
				else: draw_arc(dot,4.7,0,TAU,18,muted,1.3,true)
		var i=city.destination
		var action="Choose a district to walk"
		if i>=0:
			var n=city.guide.counts.get(i,0)
			var verb="Pause" if city.guide.active==i else ("Replay" if n==3 else ("Continue" if n else "Walk"))
			action=verb+"    ·    "+city.guide.stories[i].title+"    /    R"
		button(WALK,action,false,i>=0)
		if i>=0: box(WALK.position.x,WALK.position.y,4,WALK.size.y,cyan)
	var target="Visit landmark" if city.site_index>=0 or city.places.selected>=0 else "Travel to pin" if city.destination<0 else "Travel"
	if city.guide.active>=0: target="Return to start"
	var distance=here.distance_to(city.pin)
	if city.shops.selected: target="Visit shop"
	if shopping and not city.shops.selected: button(TRAVEL,"Choose a shop    /    1–6")
	else: button(TRAVEL,("Start here" if distance<1 else target+"    ·    "+distance_label(distance))+"    /    Enter",true)
	button(RESUME,"Resume    /    M" if city.restored or not city.intro else "Walk here    /    M")
	button(OLD_TOWN,"Old City    /    O")
	button(MENU,"Main menu    /    Q")
	button(GRAPHICS,city.graphics.NAMES[city.graphics.tier]+"    /    G")

func draw_shops(here):
	refresh_shops()
	var shops=city.shops
	text("SHOPS",961,68,39,pale,title)
	text("CHOOSE A DOOR    /    1–6 OR ARROWS",965,111,19,amber,bold)
	for i in shops.entries.size():
		var y=SHOP_ROWS.position.y+i*69
		var record=shops.entries[i]
		var selected=shops.trade()==i
		if selected or i==hover: box(962,y,440,65,Color("363e32") if selected else Color("29312c"))
		if selected: box(962,y,4,65,amber)
		text(str(i+1),978,y+28,21,amber if selected else cyan,bold)
		text(shops.NAMES[i],1008,y+28,23,pale,bold)
		if not record: continue
		var point=shops.point(record)
		var stage=shops.stage(city,record)
		var nearest=0
		for j in city.pins.size():
			if city.pins[j].distance_squared_to(point)<city.pins[nearest].distance_squared_to(point): nearest=j
		var label=city.walks[nearest][0]
		if stage==1: label="Ask the keeper"
		elif stage==2: label="Return to Rawan"
		elif stage==3: label="Order complete"
		text(label,1008,y+52,18,cyan if stage in [1,2] else muted)
		draw_string(regular,Vector2(1295,y+28),distance_label(here.distance_to(point)),HORIZONTAL_ALIGNMENT_RIGHT,90,19,amber)
		draw_string(city.speech.arabic_font,Vector2(1180,y+54),shops.SIGNS[i],HORIZONTAL_ALIGNMENT_RIGHT,205,20,pale)
	var hint="January 2023    /    Help Rawan with an order"
	if city.world.wartime: hint="Wartime    /    Only accessible doors shown"
	if shops.notice: hint=shops.notice
	text(hint,967,592,19,amber,bold,432)
	text("M   Follow the route     ·     B   Enter the shop",967,628,19,muted)

func draw_directory(here):
	text("CITY PLACES",961,68,37,pale,title)
	draw_rect(SEARCH,Color("313830"))
	if searching: box(SEARCH.position.x,SEARCH.position.y,4,SEARCH.size.y,cyan)
	var value=query if searching or query else "Search by name or type    /"
	var font=regular
	for c in value:
		if c.unicode_at(0)>=0x600 and c.unicode_at(0)<=0x6ff:
			font=city.speech.arabic_font
			break
	text(value+("|" if searching else ""),974,113,18,pale if query or searching else muted,font,265)
	var pages=ceili(float(order.size())/PAGE_SIZE)
	text("PAGE %d OF %d"%[directory_page+1,pages] if pages else "0 PLACES",1290,113,18,amber,bold)
	if not pages: text("No places found. Press / to search again.",974,187,20,muted)
	var selected=city.places.selected
	var start=directory_page*PAGE_SIZE
	for i in range(start,mini(start+PAGE_SIZE,order.size())):
		var j=order[i]
		var mark=city.places.marks[j]
		var y=132+(i-start)*51
		if j==selected or i==hover: box(962,y,440,50,Color("363e32") if j==selected else Color("29312c"))
		if j==selected: box(962,y,4,50,cyan)
		text(mark.name,976,y+23,21,pale,bold,332)
		var access="Exterior only" if city.places.closed_in_layer(mark) else ("Walk inside" if mark.has("tile") else "Open grounds")
		if mark.kind=="port": access="Waterfront"
		text(mark.kind.capitalize()+"    ·    "+access,976,y+43,16,muted)
		draw_string(bold,Vector2(1300,y+30),distance_label(here.distance_to(city.places.entrance(j))),HORIZONTAL_ALIGNMENT_RIGHT,87,18,amber)
	button(Rect2(962,601,213,44),"←   Previous")
	button(Rect2(1189,601,213,44),"Next   →")

func draw_note():
	var entry=city.walks[city.note_index]
	var paper=Color("eae2c9")
	var faded=Color("655f4e")
	var red=Color("994831")
	box(0,0,1440,900,Color(.03,.07,.07,.64))
	box(194,197,1076,543,Color(0,0,0,.33))
	box(180,178,1080,544,Color("3b5146"))
	box(192,190,681,520,paper)
	box(873,190,375,520,Color("e2d9bf"))
	box(192,190,5,520,Color("cabf9e"))
	for i in 16:
		box(871-i,190,1,520,Color(.2,.14,.08,.008*(16-i)))
		box(873+i,190,1,520,Color(.2,.14,.08,.012*(16-i)))
	for i in 12:
		var y=226+41*i
		draw_circle(Vector2(859,y),5,faded)
		draw_circle(Vector2(888,y),5,faded)
		draw_line(Vector2(858,y),Vector2(889,y-1),Color("b1a288"),3,true)
	text(city.player.identity.first_name().to_upper()+"’S JOURNAL    /    "+entry[0].to_upper(),247,266,21,faded,bold)
	box(247,286,554,2,Color("baae8f"))
	text(entry[3].to_upper(),244,367,55,dark,title)
	draw_multiline_string(regular,Vector2(247,423),entry[4],HORIZONTAL_ALIGNMENT_LEFT,554,27,6,dark)
	text("R   "+("Pause walk" if city.guide.active>=0 else "Walk this story")+"    /    E or click to close",247,655,20,faded,bold)
	text("Fictional memory",247,686,17,faded)
	text("ENTRY    %02d   /   %02d"%[city.note_index+1,city.pins.size()],944,266,20,red,bold)
	keepsakes.draw(self,city.note_index,Vector2(1060,448))
	for i in city.pins.size():
		var p=Vector2(946+25*i,642)
		if i in city.seen: draw_circle(p,5,red)
		else: draw_arc(p,5,0,TAU,18,faded,1.5,true)
		if i==city.note_index: draw_arc(p,9,0,TAU,24,red,1.6,true)

func draw_memory():
	var guide=city.guide
	var story=guide.stories[guide.active]
	var part=story.steps[guide.page]
	var last_page=guide.page==2
	var paper=Color("f2ead5")
	var ink=Color("233c39")
	var rust=Color("975134")
	box(0,0,1440,900,Color(.02,.07,.07,.56))
	box(240,260,980,425,Color(.02,.05,.04,.32))
	box(230,250,980,425,paper)
	box(230,250,8,425,Color("cd8044"))
	box(879,250,331,425,Color("e4dbc1"))
	for j in 11:
		var y=276+36*j
		draw_circle(Vector2(868,y),3.7,ink)
		draw_circle(Vector2(890,y),3.7,ink)
		draw_line(Vector2(868,y),Vector2(890,y-1),Color("a0957a"),2,true)
	text(city.walks[guide.active][0].to_upper()+"     /     "+story.title.to_upper(),279,315,20,rust,bold)
	text(part.label,277,394,55,ink,title)
	draw_multiline_string(regular,Vector2(279,457),part.text,HORIZONTAL_ALIGNMENT_LEFT,532,26,5,ink)
	text("E   "+("Finish walk" if last_page else "Continue walking")+"    ·    "+str(guide.page+1)+" of 3",279,625,22,ink,bold)
	text("KEEPSAKE FOUND" if last_page else "FIELD JOURNAL",936,315,19,rust,bold)
	keepsakes.draw(self,guide.active,Vector2(1045,466))
	draw_string(bold,Vector2(912,624),story.keepsake if last_page else "Memory "+str(guide.page+1),HORIZONTAL_ALIGNMENT_CENTER,265,23,ink)

func draw_radar(here):
	var center=Vector2(154,746)
	var radius=100.0
	var factor=.84 if city.mounted else 1.24
	draw_circle(center,radius+4,panel,true,-1,true)
	draw_circle(center,radius,Color(.11,.15,.13,.8),true,-1,true)
	# Clip only nearby streamed street segments to the instrument's circle.
	for key in city.nearby_roads:
		if key.distance_squared_to(city.cell)>2: continue
		for row in city.nearby_roads[key]:
			var a=(Vector2(row[1],row[2])-here)*factor
			var b=(Vector2(row[3],row[4])-here)*factor
			var axis=a.direction_to(b)
			var closest=a-axis*a.dot(axis)
			var extent=radius*radius-closest.length_squared()
			if extent<=0: continue
			var reach=sqrt(extent)
			var start=maxf(-reach,a.dot(axis))
			var end=minf(reach,b.dot(axis))
			if start>=end: continue
			var p=center+closest
			draw_line(p+axis*start,p+axis*end,Color("9d9a83") if row[0]>=8 else Color("626959"),maxf(1.6,row[0]*factor*.78),true)
	draw_arc(center,radius+1,0,TAU,96,Color("bbb39c"),1.8,true)
	draw_circle(center+Vector2(0,-radius),12,dark)
	text("N",center.x-6,center.y-radius+5,16,pale,bold)
	if city.truck.visible and not city.mounted:
		var offset=(city.point(city.truck.position)-here)*factor
		if offset.length()<radius-8:
			draw_rect(Rect2(center+offset-Vector2(7,7),Vector2(14,14)),pale)
			text("T",center.x+offset.x-4,center.y+offset.y+4,12,dark,bold)
	# Clip the next part of the shared street path at the radar edge.
	var guide=city.guide
	var start=Vector2.ZERO
	for i in range(guide.index,guide.path.size()):
		var end=(guide.path[i]-here)*factor
		var outside=end.length()>radius-6.
		if outside:
			var d=start.direction_to(end)
			var across=start-d*start.dot(d)
			end=across+d*sqrt(maxf(0.,(radius-6.)*(radius-6.)-across.length_squared()))
		draw_line(center+start,center+end,cyan,3.8,true)
		if outside: break
		start=end
	var delta=(guide.focus(city.pin)-here)*factor
	if delta.length()>8:
		var dot=center+delta.limit_length(radius-8)
		draw_circle(dot,7,dark)
		draw_circle(dot,5,amber)
	player_arrow(self,center,city.heading,1.04)

func draw_heading(here):
	var guide=city.guide
	var bearing=guide.bearing(here,city.pin)
	var dest=city.walks[city.destination][0] if city.destination>=0 else "Waypoint"
	if city.site_index>=0: dest=city.sites[city.site_index].name
	if city.shops.selected: dest=city.shops.NAMES[city.shops.trade()]
	if city.places.selected>=0: dest=city.places.marks[city.places.selected].name
	if guide.active>=0:
		dest="%d / 3    ·    "%(guide.step+1)+guide.stories[guide.active].steps[guide.step].label
	var distance=here.distance_to(guide.focus(city.pin))
	var arrived=distance<=(5 if guide.active>=0 else (14 if city.destination>=0 else 6))
	if city.shops.selected:
		arrived=city.doorway and city.doorway[2]=="shop" and city.doorway[3]==int(city.shops.selected[0])
	var display=dest+"    ·    "+("Arrived" if arrived else distance_label(distance))
	var width=bold.get_string_size(display,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+46
	box(720-width*.5,35,width,40,panel)
	draw_string(bold,Vector2(720-width*.5,62),display,HORIZONTAL_ALIGNMENT_CENTER,width,20,amber)
	if arrived: return
	var angle=wrapf(atan2(bearing.x,-bearing.y)+city.heading,-PI,PI)
	var offset=clampf(angle*153,-294,294)
	draw_line(Vector2(415,85),Vector2(1025,85),Color(1,1,1,.48),1.2)
	for i in range(-4,5):
		var x=720+i*72
		draw_line(Vector2(x,81),Vector2(x,89),pale,1.5)
	var mark=Vector2(720+offset,85)
	draw_circle(mark,7,dark)
	draw_circle(mark,5,amber)
	if absf(angle)>1.94:
		var edge=Vector2(signf(angle)*12,0)
		draw_polyline(PackedVector2Array([mark+edge+Vector2(0,-6),mark+edge*1.6,mark+edge+Vector2(0,6)]),amber,3,true)

func reply_at(p):
	# Row of the reply list under a screen position, or -1.
	if not city.choosing: return -1
	for i in city.replies.size():
		if Rect2(96,REPLY_TOP+i*REPLY_ROW-6,1250,REPLY_ROW-4).has_point(p): return i
	return -1

func room_reply_at(p):
	var room=city.room
	if room==null or not room.choosing: return -1
	for i in room.replies().size():
		if Rect2(96,REPLY_TOP+i*ROOM_ROW-6,1250,ROOM_ROW-4).has_point(p): return i
	return -1

const ROOM_ROW=40

func draw_room_talk():
	# Unvoiced conversations with the people inside: subtitles and replies.
	var room=city.room
	box(0,635,1440,265,Color(.044,.064,.053,.94))
	box(111,675,38,3,amber)
	var name=room.speaker_name()
	var era="WARTIME" if room.damage>0 else "JANUARY 2023"
	if room.choosing:
		text(name[1].to_upper()+"    /    "+room.title.to_upper(),166,684,23,amber,bold)
		text(era+"    /    YOUR REPLY",1020,684,17,muted,bold)
		var rows=room.replies()
		for i in rows.size():
			var y=REPLY_TOP+12+i*ROOM_ROW
			var last=i==rows.size()-1
			if i==city.indoor_choice:
				box(96,y-18,1250,ROOM_ROW-4,Color("3c4436"))
				box(96,y-18,3,ROOM_ROW-4,amber)
			text(str(i+1),111,y+8,20,muted if last else amber,bold)
			draw_string(regular,Vector2(150,y+8),rows[i][1],HORIZONTAL_ALIGNMENT_LEFT,640,21,muted if last else pale)
			draw_string(city.speech.arabic_font,Vector2(800,y+10),rows[i][0],HORIZONTAL_ALIGNMENT_RIGHT,530,23,muted if last else pale)
		text("1–%d, arrows and Enter, or click    /    Choose"%rows.size(),111,885,18,amber,bold)
		text("Esc    /    Step away",1150,885,18,muted,bold)
		return
	var row=room.lines[room.line]
	var who=city.player.identity.first_name() if row[0]==1 else name[1]
	text(who.to_upper()+"    /    "+room.title.to_upper(),166,684,23,amber,bold)
	text(era+"    /    SUBTITLES",1020,684,17,muted,bold)
	draw_string(city.speech.arabic_font,Vector2(111,745),row[1][0],HORIZONTAL_ALIGNMENT_RIGHT,1218,33,pale)
	draw_multiline_string(regular,Vector2(111,795),row[1][1],HORIZONTAL_ALIGNMENT_LEFT,1218,27,2,pale)
	var action="Continue"
	if room.line>=room.lines.size()-1: action="Step away" if room.ending else "Reply"
	text("E or click    /    "+action,111,868,20,amber,bold)
	text("P    /    Auto-advance "+("on" if city.auto_reply else "off"),796,868,20,muted,bold)
	text("Esc    /    Step away",1150,868,20,muted,bold)

const REPLY_TOP=712
const REPLY_ROW=52

func draw_conversation():
	box(0,635,1440,265,Color(.044,.064,.053,.94))
	box(111,675,38,3,amber)
	var who=city.player.identity.first_name() if city.line==1 else city.NAMES[city.speaker]
	text(who.to_upper()+"    /    "+city.walks[city.nearest][0].to_upper(),166,684,23,amber,bold)
	var era="WARTIME" if city.world.wartime else "JANUARY 2023"
	if city.choosing:
		text(era+"    /    YOUR REPLY",1020,684,17,muted,bold)
		var opening=city.conversation[0]
		draw_string(regular,Vector2(166,708),"“"+opening[1]+"”",HORIZONTAL_ALIGNMENT_LEFT,1160,18,muted)
		for i in city.replies.size():
			var y=REPLY_TOP+18+i*REPLY_ROW
			var on=i==city.highlighted
			if on: box(96,y-22,1250,REPLY_ROW-6,Color(1,1,1,.07))
			text(str(i+1),111,y+8,22,amber if on else muted,bold)
			var say=city.replies[i].say
			draw_string(regular,Vector2(150,y+8),say[1],HORIZONTAL_ALIGNMENT_LEFT,640,22,pale if on else muted)
			draw_string(city.speech.arabic_font,Vector2(800,y+10),say[0],HORIZONTAL_ALIGNMENT_RIGHT,530,24,pale if on else muted)
		text("1-%d or click    /    Choose a reply"%city.replies.size(),111,882,18,amber,bold)
		text("Esc    /    Leave",1179,882,18,muted,bold)
		return
	text(era+"    /    %d OF %d"%[city.line+1,city.conversation.size()],1020,684,17,muted,bold)
	var row=city.conversation[city.line]
	draw_string(city.speech.arabic_font,Vector2(111,745),row[0],HORIZONTAL_ALIGNMENT_RIGHT,1218,33,pale)
	draw_multiline_string(regular,Vector2(111,795),row[1],HORIZONTAL_ALIGNMENT_LEFT,1218,27,2,pale)
	var action="Continue"
	if city.line==0 and not city.replies.is_empty(): action="Choose a reply"
	elif city.line>=city.conversation.size()-1: action="Say goodbye"
	elif city.line==1: action="Listen"
	text("E or click    /    "+action,111,868,20,amber,bold)
	if city.speech.enabled and city.line_voiced():
		text("R    /    Replay voice",465,868,20,muted,bold)
	text("P    /    Auto-advance "+("on" if city.auto_reply else "off"),796,868,20,muted,bold)
	text("Esc    /    Leave",1179,868,20,muted,bold)

func _draw():
	if city==null: return
	chart.visible=city.mode=="map"
	if city.mode=="brief": return
	if city.mode=="hospital":
		box(0,0,1440,900,Color("102a29"))
		text("OLD CITY    /    JANUARY 2023",108,516,21,amber,bold)
		text("Al-Ahli Arab Hospital",105,602,68,pale,title)
		text("Opening the hospital gardens…",108,707,24)
		return
	var target=city.truck if city.mounted else city.player
	var here=city.point(target.position)
	if city.mode=="map":
		draw_map(here)
		return
	if city.mode=="memory":
		draw_memory()
		return
	if city.mode=="note":
		draw_note()
		return
	if city.mode=="talk":
		draw_conversation()
		return
	if city.graphics.stats:
		var g=city.graphics
		var active=0
		for tile in city.live.values():
			if not tile.distant: active+=1
		box(38,127,442,86,panel)
		text("%d FPS   /   %s   ·   %s   %d%%"%[Engine.get_frames_per_second(),g.NAMES[g.tier],g.scaler,roundi(g.scale_3d*100.)],54,153,19,amber,bold)
		text(g.timing_line,54,177,17,pale)
		text("%.1f ms   ·   %d near   ·   %d far   ·   %d queued"%[g.frame_ms,active,city.live.size()-active,city.queue.size()],54,201,17,pale)
	if city.mode=="shift": return
	if city.mode=="inside" and city.room.speaking>=0:
		draw_room_talk()
		return
	if city.room and city.room.inspecting:
		box(398,785,644,62,panel)
		draw_string(bold,Vector2(398,824),"E   Take the gold link        ·        Esc   Put the glass back",HORIZONTAL_ALIGNMENT_CENTER,644,22,amber)
		return
	if not city.show_hud or city.gate: return
	if city.mode=="inside":
		box(38,35,442,84,panel)
		text(city.room.title.to_upper(),56,73,30,pale,title)
		var era="WARTIME    /    NO GRID POWER" if city.room.damage>0 else "JANUARY 2023    /    INTERPRETIVE INTERIOR"
		text(era,56,100,17,muted,bold)
		var task=city.room.memory.get("link",0)
		if task in [1,2]:
			box(38,220,460,48,panel)
			text("Look by Marwan’s tea glass on the counter" if task==1 else "Return the necklace link to Marwan",54,251,20,amber,bold)
		var order_step=city.room.memory.get("order",0)
		if order_step in [1,2]:
			box(38,220,460,48,panel)
			text("Ask the keeper about Rawan’s order" if order_step==1 else "Tell Rawan her parcel is ready",54,251,20,amber,bold)
		if city.room.can_search:
			box(520,700,400,58,panel)
			text("E    /    Lift the tea glass",540,736,22,amber,bold)
		elif city.room.near>=0:
			var who=city.room.speaker_name(city.room.near)
			box(520,700,400,74,panel)
			text("E    /    Talk to "+who[1],540,733,22,amber,bold)
			text(city.room.doing(city.room.near).to_upper(),540,758,16,muted,bold)
		box(334,806,772,55,panel)
		var hint="WASD   Walk      Mouse or arrows   Look      B or Esc   Exit      M   Atlas      H   HUD"
		if city.room.kind=="market":
			hint="B   Exit through far gate      Esc   Return to entrance" if city.across_market() else "Walk to the opposite gate to cross the market      B or Esc   Return to entrance"
		draw_string(bold,Vector2(334,841),hint,HORIZONTAL_ALIGNMENT_CENTER,772,20,pale)
		return
	draw_radar(here)
	if not (city.mounted and city.cab_view and not Input.is_physical_key_pressed(KEY_Q)): draw_heading(here)
	box(38,35,327,76,panel)
	text(city.walks[city.nearest][0].to_upper(),56,73,30,pale,title)
	text("EXPLORE     /     "+city.LIGHTS[city.daylight].to_upper()+"     ·     L",56,98,17,muted,bold)
	box(1110,35,291,54,panel)
	text("M   Atlas     V   View     H   HUD",1130,70,20,pale,bold)
	if city.mounted:
		box(1222,785,179,74,panel)
		var gear="R" if city.velocity<-.1 else ("D" if city.velocity>.1 else "P")
		text(gear,1239,831,23,amber,bold)
		draw_string(title,Vector2(1262,837),str(roundi(absf(city.velocity)*3.6)),HORIZONTAL_ALIGNMENT_RIGHT,59,46,pale)
		text("km/h",1330,832,18,muted,bold)
	var hint="WASD   Walk      Shift   Run      F   Call truck      Mouse or arrows   Look"
	if city.mounted: hint="WASD   Drive     Space   Brake     V   Cab     Q   Rear     X   Horn     F   Get out"
	elif city.speaking_to>=0: hint="E   Listen to "+city.NAMES[city.speaking_to]
	elif here.distance_to(city.pins[city.nearest])<=14: hint="E   Read "+city.player.identity.first_name()+"’s journal    /    "+city.walks[city.nearest][3]+"       ·       Shift   Run       F   Truck"
	elif city.truck.visible and city.player.position.distance_to(city.truck.position)<5: hint="F   Enter truck"
	if not city.doorway.is_empty() and not city.mounted:
		var at=city.doorway[0]+Vector3.UP*1.35
		if not city.camera.is_position_behind(at):
			var badge=city.camera.unproject_position(at)
			if Rect2(65,140,1310,560).has_point(badge):
				draw_circle(badge,16,panel)
				draw_arc(badge,15,0,TAU,32,amber,1.3,true)
				draw_string(bold,badge+Vector2(-13,6),"B",HORIZONTAL_ALIGNMENT_CENTER,26,17,pale)
		var entry=("B   Knock and enter   /   " if city.doorway[2]=="home" else "B   Open   /   ")+city.door_label(city.doorway[2])
		if city.doorway[2]=="shop": entry="B   Enter   /   "+city.shops.NAMES[city.doorway[3]%6]
		hint=entry+("        ·        E   Listen" if city.speaking_to>=0 else "")
	var on_walk=city.guide.active>=0
	if on_walk and not city.mounted:
		if city.guide.at_stop(here): hint="E   Read this memory      ·      R   Pause walk"
		elif city.doorway.is_empty() and city.speaking_to<0: hint=("Follow the blue line on your map" if not city.guide.path.is_empty() else "Follow the compass") + "      ·      R   Pause walk"
	elif not city.mounted and city.doorway.is_empty() and here.distance_to(city.pins[city.nearest])<=14. and city.speaking_to<0:
		hint="E   Read journal      ·      R   Walk this story      ·      M   Atlas"
	var local_hint=false
	if not city.mounted:
		var incidental=city.district_life.prompt(city)
		if incidental and city.speaking_to<0 and not city.guide.at_stop(here): hint=incidental
		var local=city.street.prompt(city)
		# Match the order of E actions in city.gd. A direction should
		# never replace a nearby character, door or memory prompt.
		if local.begins_with("E ") or (local and not (hint.begins_with("E ") or hint.begins_with("B "))):
			hint=local
			local_hint=true
		city.street.draw(self)
	if city.by_noticeboard(): hint="Enter   Depot    /    Local work"
	if city.alert_time>0: hint=city.message
	if local_hint or on_walk or city.by_noticeboard() or hint.begins_with("B ") or city.time<20 or city.alert_time>0 or hint.begins_with("E ") or city.mounted or hint.begins_with("F "):
		box(306,803,828,56,panel)
		draw_string(bold,Vector2(306,839),hint,HORIZONTAL_ALIGNMENT_CENTER,828,21,pale)
