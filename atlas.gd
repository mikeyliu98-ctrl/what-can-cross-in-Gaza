extends Control

const regular=preload("res://fonts/barlow-Barlow-Medium.ttf")
const bold=preload("res://fonts/barlow-Barlow-Bold.ttf")
const title=preload("res://fonts/barlowcondensed-BarlowCondensed-Bold.ttf")
const dark=Color("111915")
const pale=Color("eae7d7")
const muted=Color("adae9c")
const amber=Color("edbf79")
const ocean=Color("162b2e")
const bounds=Rect2(34,75,898,729)
var city
var network=[PackedVector2Array(),PackedVector2Array(),PackedVector2Array()]
var land=PackedVector2Array()
var sea=PackedVector2Array()

func project(v):
	return bounds.position+(v+Vector2(6200,4400))*.0847

func _ready():
	for route in city.roads:
		var list=network[2 if route[0]>=9 else (1 if route[0]>=6 else 0)]
		var pts=route[1]
		for i in range(1,pts.size()):
			list.append(project(pts[i-1]))
			list.append(project(pts[i]))
	for p in city.water: sea.append(project(p))
	for p in city.boundary: land.append(project(p))

func click(p):
	if p.x>=962 and p.x<1402:
		if p.y>=187 and p.y<627:
			city.select(int((p.y-187)/44))
		elif p.y>=659 and p.y<723: city.travel()
		elif p.y>=735 and p.y<793: city.close_map()
		elif p.y>=805 and p.y<864: city.menu()
	elif bounds.has_point(p):
		for i in city.pins.size():
			if project(city.pins[i]).distance_to(p)<19:
				city.select(i)
				queue_redraw()
				return
		city.set_pin((p-bounds.position)/.0847-Vector2(6200,4400))
	queue_redraw()

func text(s,x,y,sz=22,col=pale,font=regular,w=-1):
	draw_string(font,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_LEFT,w,sz,col)

func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)

func button(y,s,primary=false):
	var over=Rect2(962,y,440,57).has_point(get_viewport().get_mouse_position())
	box(962,y,440,57,amber if primary else Color("313830"))
	text(s,984,y+37,22,dark if primary else pale,bold)
	if over: box(962,y,4,57,pale)

func _draw():
	if city==null: return
	var target=city.truck if city.mounted else city.player
	var here=city.point(target.position)
	if city.mode=="map":
		box(0,0,1440,900,dark)
		text("GAZA CITY    /    EXPLORATION",34,50,30,pale,title)
		text("JAN 2023    /    HISTORICAL LAYOUT",610,47,19,muted,bold)
		draw_rect(bounds,Color("20261f"))
		draw_colored_polygon(land,Color("3a4137"))
		draw_colored_polygon(sea,ocean)
		for i in 3:
			draw_multiline(network[i],[Color("555749"),Color("727364"),Color("b1a589")][i],[1,1,1.7][i],true)
		text("MEDITERRANEAN",72,260,23,Color("93ada8"),bold)
		text("SEA",146,291,23,Color("93ada8"),bold)
		text("N",69,135,20,amber,bold)
		draw_line(Vector2(76,146),Vector2(76,188),amber,2)
		draw_line(Vector2(76,146),Vector2(67,160),amber,2)
		draw_line(Vector2(76,146),Vector2(85,160),amber,2)
		for i in city.pins.size():
			var p=project(city.pins[i])
			draw_circle(p,13,dark,true,-1,true)
			draw_arc(p,13,0,TAU,32,amber if i==city.destination else muted,2,true)
			text("%02d"%(i+1),p.x-8,p.y+5,15,amber if i==city.destination else pale,bold)
		draw_arc(project(city.pin),20,0,TAU,40,amber,2,true)
		var blip=project(here)
		draw_circle(blip,8,Color("86dacd"))
		draw_circle(blip,3,dark)
		draw_circle(Vector2(46,837),6,Color("86dacd"))
		text("Your position     /     Click a street to set a waypoint. Use the list for journal stops.",62,844,20)
		text("© OpenStreetMap contributors   ·   ODbL 1.0   ·   Fictional scenes and writing. No live access information.",35,878,17,muted)
		text("FIELD JOURNAL",961,86,59,pale,title)
		text("%02d   /   10    MEMORIES FOUND"%city.seen.size(),964,129,20,amber,bold)
		text("Choose a stop, then travel or walk there.",964,164,20,muted)
		for i in city.pins.size():
			var y=187+i*44
			if i==city.destination: box(962,y,440,43,Color("363e32"))
			text("%02d"%(i+1),979,y+29,20,amber,bold)
			text(city.walks[i][0],1022,y+29,21,pale,bold)
			if i in city.seen: text("Read",1342,y+29,17,muted)
		button(659,"Travel here     /     Enter",true)
		button(735,"Explore from here     /     M" if city.intro else "Resume     /     M")
		button(805,"Main menu     /     Q")
		return
	if city.mode=="note":
		box(0,0,1440,900,Color(0,0,0,.49))
		box(340,212,760,476,Color("dcd4b9"))
		var entry=city.walks[city.nearest]
		text(city.player.identity.first_name().to_upper()+"’S JOURNAL    /    "+entry[0].to_upper(),397,284,21,Color("5a5544"),bold)
		text(entry[3].to_upper(),397,360,57,dark,title)
		draw_multiline_string(regular,Vector2(398,423),entry[4],HORIZONTAL_ALIGNMENT_LEFT,642,28,-1,dark)
		text("Fictional memory     /     E to close",398,631,21,Color("5a5544"),bold)
		return
	box(38,35,327,76,Color(.044,.064,.053,.8))
	text(city.walks[city.nearest][0].to_upper(),56,73,30,pale,title)
	text("GAZA CITY     /     FREE ROAM",56,98,17,muted,bold)
	var bearing=city.pin-here
	var angle=wrapf(atan2(bearing.x,-bearing.y)+city.heading,-PI,PI)
	var offset=clampf(angle*153,-347,347)
	draw_line(Vector2(360,63),Vector2(1080,63),Color(1,1,1,.4),1.2)
	draw_circle(Vector2(720+offset,63),5,amber)
	var dist="%d m"%roundi(bearing.length())
	draw_string(bold,Vector2(635+offset,49),dist,HORIZONTAL_ALIGNMENT_CENTER,170,19,amber)
	box(1161,35,240,54,Color(.044,.064,.053,.8))
	text("M    Map & journal",1183,70,21,pale,bold)
	var hint="WASD   Walk      Shift   Run      F   Call truck      Mouse or arrows   Look"
	if city.mounted: hint="W / S   Drive or reverse      A / D   Steer      Space   Brake      F   Get out"
	elif city.speaking_to>=0: hint="E   Listen"
	elif here.distance_to(city.pins[city.nearest])<=14: hint="E   Read "+city.player.identity.first_name()+"’s journal    /    "+city.walks[city.nearest][3]+"       ·       Shift   Run       F   Truck"
	elif city.truck.visible and city.player.position.distance_to(city.truck.position)<5: hint="F   Enter truck"
	if city.alert_time>0: hint=city.message
	if city.time<20 or city.alert_time>0 or hint.begins_with("E ") or city.mounted or hint.begins_with("F "):
		box(328,803,784,56,Color(.044,.064,.053,.83))
		draw_string(bold,Vector2(328,839),hint,HORIZONTAL_ALIGNMENT_CENTER,784,21,pale)
