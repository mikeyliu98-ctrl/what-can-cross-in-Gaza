extends Control

const DriveHUD=preload("res://campaign_hud.gd")
const Nav=preload("res://campaign_navigation.gd")

const regular=preload("res://fonts/barlow-Barlow-Medium.ttf")
const bold=preload("res://fonts/barlow-Barlow-Bold.ttf")
const title=preload("res://fonts/barlowcondensed-BarlowCondensed-Bold.ttf")
const ink=Color("113838")
const paper=Color("fff9ec")
const soft=Color("eee9d9")
const pop=Color("ffb454")
const teal=Color("0c726b")
const red=Color("a54124")
const grey=Color("486263")
const LIGHT="Independent educational game inspired by public reporting. It is not affiliated with or endorsed by WFP or the United Nations."
var game
var b
var actions=[]
var focus=0
var last=""
var mouse=Vector2(-1,-1)

func rect(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)

func txt(s,x,y,sz=22,c=ink,f=regular,width=-1):
	draw_string(f,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_LEFT,width,sz,c)

func paragraph(s,x,y,w,sz=22,c=ink,lines=4):
	draw_multiline_string(regular,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,w,sz,lines,c)

func btn(k,s,x,y,w,h=58,primary=false):
	var r=Rect2(x,y,w,h)
	var selected=focus==actions.size() or r.has_point(mouse)
	var bg=teal if primary else soft
	if selected:
		bg=ink if primary else Color("dde5d7")
	rect(x,y,w,h,bg)
	var col=paper if primary else ink
	txt(s,x+19,y+h/2+7,22,col,bold,w-37)
	if primary:
		draw_polyline(PackedVector2Array([Vector2(x+w-30,y+h/2-7),Vector2(x+w-23,y+h/2),Vector2(x+w-30,y+h/2+7)]),pop,3,true)
	if selected:
		rect(x,y,5,h,pop)
	actions.append([k,r])

func click(p):
	if game.page!=last:
		return
	for a in actions:
		if a[1].has_point(p):
			game.action(a[0])
			return

func keypress(k):
	if actions.is_empty() or last!=game.page:
		return
	match k:
		KEY_TAB,KEY_DOWN,KEY_RIGHT: focus=(focus+1)%actions.size()
		KEY_UP,KEY_LEFT: focus=posmod(focus-1,actions.size())
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: game.action(actions[focus][0])

func _draw():
	if not game: return
	b=game.book
	chart.visible=game.page=="board" or (game.page=="" and game.driving)
	actions.clear()
	mouse=get_viewport().get_mouse_position()
	if last!=game.page:
		last=game.page
		focus=0
	match last:
		"title": opening()
		"loading_film": loading_film()
		"tickets": game.journal.draw(self)
		"incident": game.events.draw(self)
		"leg": DriveHUD.leg(self)
		"passage": DriveHUD.passage(self)
		"choice":
			if game.campaign.active: DriveHUD.decision(self)
			else:
				rect(0,0,1440,900,Color(.02,.09,.1,.55))
				dialog()
		"arrival","signed","handoff":
			if last=="arrival" and game.campaign.active: DriveHUD.arrival(self)
			else: visit()
		"letters":
			if game.campaign.active and game.journal_saved: DriveHUD.ending(self)
			else:
				rect(0,0,1440,900,Color(.02,.09,.1,.55))
				letters()
		"city_load":
			rect(0,0,1440,900,ink)
			txt("EXPLORATION    /    GAZA CITY",108,516,21,pop,bold)
			txt("Al-Ahli Arab Hospital" if game.loading_scene==game.HOSPITAL_SCENE else "Preparing the streets",105,602,68,paper,title)
			rect(108,650,1224,4,Color("405555"))
			rect(108,650,1224*game.city_progress*(.2 if game.loading_scene==game.HOSPITAL_SCENE else 1.),4,pop)
			txt("An imagined visit to the Old City in January 2023." if game.loading_scene==game.HOSPITAL_SCENE else "On the atlas, press O to walk through the Old City or G to change graphics.",108,707,24,paper)
		"profile": character_menu()
		"": hud()
		"impact":
			if game.strike>0.88:
				rect(0,766,1440,134,ink)
				txt("DIMA   /   DISPATCH",57,814,21,pop,bold)
				txt("Airstrike. Stop the handoff.",57,855,27,paper,bold)
				if game.options["Sound captions"]: txt("[Distant impact]",1150,815,21,paper)
		"black": rect(0,0,1440,900,Color.BLACK)
		_:
			rect(0,0,1440,900,Color(0.02,0.09,0.1,0.55))
			match last:
				"board": board()
				"plan": planner()
				"notebook": letters()
				"debrief": debrief()
				"sources": history()
				_: dialog()

func opening():
	for x in range(0,1080,3):
		rect(x,0,3,900,Color(.022,.035,.03,.96*(1-smoothstep(180,1080,x))))
	for y in range(680,900,2):
		rect(0,y,1440,2,Color(.021,.036,.03,.94*smoothstep(680,900,y)))
	var pale=Color("f1eddf")
	var amber=Color("e9be78")
	var light=Color("babcae")
	rect(84,84,38,3,amber)
	txt("G A Z A     /     F I E L D    J O U R N A L",141,92,17,amber,bold)
	txt("WHAT CAN",79,218,122,pale,title)
	txt("CROSS?",78,355,165,pale,title)
	paragraph("Drive across Gaza City as "+game.player.identity.first_name()+". Three partners. One truck.",86,401,485,22,pale)
	var buttons_list=[
		["chapter","Before Noon","CITY DRIVE"],
		["start","Single shift","%02d    /    %02d"%[game.shift+1,b.data.variants.size()]],
		["ticket_bread","The Bread Run","FEB 2025  /  PRACTICE"],
		["ticket_preview","Try both drives","DAY 4  /  PRACTICE"],
		["explore","Explore Gaza City","FREE ROAM"],
		["hospital","Al-Ahli Arab Hospital","WALKING DEMO"],
		["profile","Choose character",game.player.identity.first_name().to_upper()],
		["settings","Effects & subtitles",""],
		["shift","Change shift","%02d    /    %02d"%[game.shift+1,b.data.variants.size()]]]
	if game.journal.available():
		var chapter="One More Bowl" if game.journal.record.get("kitchen","")!="" else "Two Bus Tickets"
		if game.journal.record.get("ride","")!="": chapter="Who Rides Tomorrow?"
		if game.journal.record.get("bread","")!="": chapter="Bread run · resume"
		buttons_list.insert(2,["tickets",chapter,game.journal.day_label().to_upper()+"   /   "+game.journal.next_stop().to_upper()])
	if game.journal.record.get("appointment")!="done":
		buttons_list.insert(2,["ticket_practice","One More Bowl","PRACTICE  /  NO SAVE"])
	buttons_list.append(["classic_chapter","Short route","LOCAL"])
	if game.checkpoint.saved:
		buttons_list.push_front(["continue_shift","Continue shift",game.checkpoint.describe()])
	var height=mini(39,floori(300./buttons_list.size()))
	for i in buttons_list.size():
		var y=454+i*height
		var r=Rect2(84,y,503,height-1)
		var sel=focus==i or r.has_point(mouse)
		if sel:
			rect(84,y,503,height-1,Color(.89,.84,.69,.1))
			rect(84,y+5,3,height-10,amber)
		txt(buttons_list[i][1],105,y+height/2+8,24,pale if sel else light,bold)
		draw_string(bold,Vector2(354,y+height/2+6),buttons_list[i][2],HORIZONTAL_ALIGNMENT_RIGHT,213,16,amber)
		actions.append([buttons_list[i][0],r])
	paragraph("Fiction set during Israeli airstrikes in Gaza. Includes displacement and non-graphic death.",86,776,517,19,pale)
	paragraph(LIGHT,86,855,990,17,light)
	txt(("09:50" if focus<actions.size() and actions[focus][0]=="chapter" else "08:00")+"    /    STAGING YARD",1137,853,20,pale,bold)

func character_menu():
	var who=game.player.identity
	for x in range(0,930,3):
		rect(x,0,3,900,Color(.028,.044,.036,.97*(1-smoothstep(360,930,x))))
	txt("YOUR COORDINATOR",82,142,72,paper,title)
	txt(who.first_name().to_upper(),87,208,34,pop,bold)
	paragraph("Choose your character for story and free roam. Clothing and appearance are yours to choose.",87,266,480,23,paper)
	var choices=[["gender","Gender",who.GENDERS[who.gender]],["style","Headwear",who.STYLES[who.style]],["tone","Skin tone",str(who.tone+1)+"   /   3"],["turn","Turn around","90°"],["saved","Save and return","Esc"]]
	for i in choices.size():
		var y=363+i*78
		var r=Rect2(86,y,511,66)
		var sel=focus==i or r.has_point(mouse)
		rect(86,y,511,66,Color("d9b677") if i==4 else Color(.12,.15,.13,.92))
		if sel: rect(86,y,5,66,paper)
		txt(choices[i][1],111,y+42,24,ink if i==4 else paper,bold)
		draw_string(bold,Vector2(345,y+42),choices[i][2],HORIZONTAL_ALIGNMENT_RIGHT,227,22,ink if i==4 else pop)
		actions.append([choices[i][0],r])
	txt("Select a row to cycle through options.",87,809,21,paper)

# The atlas stores its street network in game metres. Cache just the streets
# near the delivery area in three CanvasItem batches. Panning and turning
# the small map then change a transform without traversing the whole city.
const STOPS=preload("res://dispatch_route.gd").STOPS
const STOP_LABELS=["YARD","ENTRY","CEDAR","OLIVE","INLAND","NORTH"]
const MINT=Color("74ddca")
const CHART=Color("132e30")
const PLATE=Color(.038,.119,.122,.94)
var chart=Control.new()
var roads=Node2D.new()
var marks=Node2D.new()
var network=[]
var coverage=Rect2()
var map_xform=Transform2D.IDENTITY

func _ready():
	chart.clip_contents=true
	chart.mouse_filter=Control.MOUSE_FILTER_IGNORE
	chart.hide()
	add_child(chart)
	chart.add_child(roads)
	chart.add_child(marks)
	roads.draw.connect(draw_roads)
	marks.draw.connect(draw_marks)

func city_point(actor):
	return Vector2(actor.global_position.x,actor.global_position.z)

func cache_streets(area):
	if coverage.encloses(area): return
	coverage=area.grow(180.)
	network=[PackedVector2Array(),PackedVector2Array(),PackedVector2Array()]
	for row in game.city.roads:
		var points=row[1]
		var tier=2 if row[0]>=9 else (1 if row[0]>=6 else 0)
		for i in range(1,points.size()):
			if coverage.intersects(Rect2(points[i-1],points[i]-points[i-1]).abs(),true):
				network[tier].append(points[i-1])
				network[tier].append(points[i])
	roads.queue_redraw()

func draw_roads():
	for tier in network.size():
		if not network[tier].is_empty():
			roads.draw_multiline(network[tier],[Color("294144"),Color("385556"),Color("507071")][tier],[3.,5.,8.][tier],true)

func show_map(bounds,here):
	chart.position=bounds.position
	chart.size=bounds.size
	draw_rect(bounds,CHART)
	var centre=here
	var anchor=bounds.size*Vector2(.5,.63)
	var angle=game.truck.global_rotation.y
	var zoom=1.5
	if game.page=="board":
		var leg=Nav.active_path(game)
		var span=Rect2(leg[0],Vector2.ZERO)
		for p in leg: span=span.expand(p)
		# Keep all six stops readable even when the driver explores away
		# from the shift. Tab still shows the whole city at any time.
		if span.grow(100.).has_point(here): span=span.expand(here)
		centre=span.get_center()
		angle=0.
		anchor=bounds.size*.5
		zoom=minf((bounds.size.x-116.)/maxf(1.,span.size.x),(bounds.size.y-84.)/maxf(1.,span.size.y))
	map_xform=Transform2D(angle,Vector2.ONE*zoom,0.,anchor-centre.rotated(angle)*zoom)
	roads.transform=map_xform
	cache_streets(map_xform.affine_inverse()*Rect2(Vector2.ZERO,bounds.size))
	marks.queue_redraw()

func arrow(p,angle,tint):
	var shape=PackedVector2Array()
	for v in [Vector2(0,-14),Vector2(10,11),Vector2(0,6),Vector2(-10,11)]:
		shape.append(p+v.rotated(angle))
	marks.draw_colored_polygon(shape,tint)
	shape.append(shape[0])
	marks.draw_polyline(shape,CHART,2.,true)

func map_label(s,p,sz,tint):
	marks.draw_string(bold,p+Vector2(-50,sz*.35),s,HORIZONTAL_ALIGNMENT_CENTER,100,sz,tint)

func draw_marks():
	if game.page not in ["board",""]: return
	var overview=game.page=="board"
	var size=chart.size
	var inset=Rect2(Vector2.ONE*17.,size-Vector2.ONE*34.)
	var path=map_xform*Nav.active_path(game)
	var target=game.target_stop()
	var here=map_xform*city_point(game.truck)
	marks.draw_polyline(path,CHART,8.,true)
	marks.draw_polyline(path,Color("d2c19a"),3.5,true)
	for i in Nav.pins(game):
		var p=map_xform*game.route.stop(i)
		if not inset.has_point(p): continue
		var active=target==i
		var c=pop if active else paper
		if overview:
			# Put labels on alternating sides of the street, leaving
			# the true positions visible even when the truck is parked.
			var side=1 if i%2 else -1
			if p.x<125: side=1
			if p.x>size.x-125: side=-1
			var badge=p+Vector2(36*side,0)
			marks.draw_line(p,badge,c,1.5,true)
			marks.draw_circle(p,4.,c,true,-1,true)
			var centre=badge+Vector2(50*side,0)
			marks.draw_rect(Rect2(centre-Vector2(35,12),Vector2(70,24)),CHART)
			map_label(STOP_LABELS[i],centre,15,c)
			p=badge
		marks.draw_circle(p,15.,CHART,true,-1,true)
		marks.draw_circle(p,12.,c,true,-1,true)
		map_label(Nav.pin_label(game,i),p,17,CHART)
		if active: marks.draw_arc(p,18.,0,TAU,32,pop,2.,true)
	if overview:
		marks.draw_line(Vector2(24,22),Vector2(24,44),paper,2.)
		marks.draw_polyline(PackedVector2Array([Vector2(18,30),Vector2(24,20),Vector2(30,30)]),paper,2.,true)
		map_label("N",Vector2(24,58),16,paper)
		if not inset.has_point(here):
			marks.draw_rect(Rect2(9,size.y-32,226,25),CHART)
			marks.draw_string(bold,Vector2(16,size.y-14),"Truck off map     /     Tab   Atlas",HORIZONTAL_ALIGNMENT_LEFT,-1,16,paper)
	else:
		var offset=map_xform*Nav.arrow_point(game)-here
		if not inset.has_point(here+offset):
			# Put an indicator on the correct edge including when the
			# selected destination is behind the moving vehicle.
			var reach=(inset.end if offset.x>0 else inset.position).x-here.x
			var rise=(inset.end if offset.y>0 else inset.position).y-here.y
			var t=minf(absf(reach)/maxf(absf(offset.x),.001),absf(rise)/maxf(absf(offset.y),.001))
			arrow(here+offset*t,offset.angle()+PI/2,pop)
	if inset.has_point(here):
		arrow(here,map_xform.get_rotation()-game.truck.global_rotation.y,MINT)
	if not game.driving:
		var person=map_xform*city_point(game.player)
		if here.distance_to(person)>12.:
			marks.draw_circle(person,7.,CHART,true,-1,true)
			marks.draw_circle(person,5.,MINT,true,-1,true)

func board():
	rect(55,35,1330,830,paper)
	rect(55,35,1330,102,ink)
	txt("BEFORE NOON" if game.chapter else "DISPATCH BOARD",89,106,56,paper,title)
	txt(("STORY" if game.chapter else "SHIFT  %02d"%(game.shift+1))+"    /    %s    /    %.1f L"%[b.clock(),game.fuel],484,98,23,pop,bold)
	var ready=game.Manifest.at_yard(game) and not b.ids("truck")
	if ready: btn("plan","Choose load   /   P",89,776,316,61,true)
	else: btn("play","Resume shift",89,776,316,61,true)
	btn("notes","Voice notes    /    Keys  1–3",1046,58,306,56)
	var dest=game.target_stop()
	txt("CITY MAP     /     TAB",90,178,19,grey,bold)
	draw_string(bold,Vector2(275,178),"Next    ·    "+STOPS[dest],HORIZONTAL_ALIGNMENT_RIGHT,342,20,teal)
	show_map(Rect2(90,196,528,355),city_point(game.truck))
	txt("© OpenStreetMap contributors   ·   Fictional delivery stops",90,575,17,grey)
	txt("CARGO    /    %d OF 8    ·    %s"%[b.ids("truck").size(),"SECURED" if game.strapped else "LOOSE"],90,623,20,ink,bold)
	for j in 8:
		var x=90+67*j
		rect(x,641,58,46,soft)
		for id in b.ids("truck"):
			if b.crates[id].slot==j:
				rect(x,641,58,46,teal if id[0]=="R" else red)
				txt(id,x+17,672,21,paper,bold)
	txt("At yard     %d ready   /   %d dry"%[b.ids("yard","R").size(),b.ids("yard","D").size()],90,720,20,grey)
	txt("F3   Graphics     /     I   Performance     /     V   Camera",90,744,18,grey)
	txt("PARTNERS    /    Listen" if game.campaign.active else "REQUESTS    /    Select a delivery stop",650,178,20,grey,bold)
	for i in 3:
		var site=b.sites[i]
		var stop=game.route.SITES[i]
		var y=196+155*i
		var row=Rect2(650,y,702,143)
		var pin=game.target_stop()==stop if game.campaign.active else game.chosen_stop==stop
		var hover=focus==actions.size() or row.has_point(mouse)
		draw_rect(row,Color("e0ece1") if pin else soft)
		if hover: draw_rect(row,teal,false,2.)
		rect(650,y,5,143,teal if pin else Color("cdcbbd"))
		draw_circle(Vector2(689,y+34),17.,teal if pin else ink,true,-1,true)
		txt(Nav.pin_label(game,stop),683,y+41,20,paper,bold)
		txt(site.name,720,y+43,29,ink,bold)
		draw_string(bold,Vector2(1111,y+39),(Nav.district(stop) if game.campaign.active else ("Selected" if pin else "Select")) + "    /    "+site.access.to_upper(),HORIZONTAL_ALIGNMENT_RIGHT,219,18,teal if site.access=="Open" else red)
		txt("%s   ·   %s   ·   %s"%[site.lead,site.job,site.time],673,y+72,18,grey)
		draw_string(bold,Vector2(1072,y+72),"%d × %s"%[site.need-site.received,b.cargo[site.kind].name],HORIZONTAL_ALIGNMENT_RIGHT,258,19,ink)
		paragraph(site.get("line","No current report."),673,y+102,644,20,ink,2)
		actions.append(["voice"+str(i) if game.campaign.active else "target"+str(stop),row])
	txt("Entry   ·   "+b.entry+"        Inland   ·   "+b.sites[2].access,650,689,20,teal,bold)
	if game.campaign.active and game.driving:
		paragraph("WASD   Drive       Space   Brake       F   Park       Hold Q   Rear view\nDelete   Rejoin the route when stopped",650,720,702,19,grey,2)
	else:
		paragraph("WASD   Move or steer     E   Lift or place     Q   Drop     R   Rotate     G   Dolly\nB   Second crate     Z   Recover     T   Straps     F   Drive or park     H   Receipt",650,720,702,19,grey,2)
	btn("settings","Effects & subtitles",426,776,253,61)
	if ready: btn("play","Load by hand",699,776,195,61)
	elif b.entry=="Pending": btn("plan","Load   /   P",699,776,195,61)
	elif game.campaign.can_continue(game): btn("next_leg","Drive to Rana",699,776,195,61)
	elif game.Manifest.available(game,game.site_here())>0: btn("handoff","Hand over",699,776,195,61)
	elif game.campaign.can_ride(game) and (game.strapped or not b.ids("truck")): btn("ride","Adel   /   J",699,776,195,61)
	btn("save_shift","Save shift   /   S",914,776,212,61)
	btn("finish","End shift",1146,776,206,61)

func key_marker(at,key):
	if game.cam.is_position_behind(at): return
	var p=game.cam.unproject_position(at).round()
	if not Rect2(78,180,1284,525).has_point(p): return
	var width=bold.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+24
	draw_line(p,p+Vector2(0,-14),pop,2.)
	draw_circle(p,3.,pop,true,-1,true)
	rect(p.x-width/2,p.y-46,width,32,PLATE)
	draw_string(bold,p+Vector2(-width/2,-24),key,HORIZONTAL_ALIGNMENT_CENTER,width,18,paper)

func hud():
	if game.campaign.active and game.driving:
		DriveHUD.drive(self)
		return
	var stop=game.target_stop()
	var truck=city_point(game.truck)
	var delta=game.route.stop(stop)-truck
	var meters=roundi(delta.length())
	var loc=STOPS[stop].to_upper()+"    /    %d m"%meters
	var task="M   Dispatch   /   P   Choose load on the board      ·      E   Lift or load by hand"
	if game.driving:
		show_map(Rect2(32,132,296,210),truck)
		rect(32,342,296,30,PLATE)
		txt("© OpenStreetMap contributors",45,363,16,Color("c0cebd"))
		task="W / S   Drive or reverse      A / D   Steer      Space   Brake      F   Park"
		if game.route.parked(stop,game.truck.global_position):
			task="Hold Space to brake at "+STOPS[stop] if absf(game.speed)>.6 else "F   Park at "+STOPS[stop]
		if b.sites[2].access=="Closed" and game.route.parked(4,game.truck.global_position):
			loc="INLAND   /   DENIED"
			task="M   Select an open site or end the shift"
		elif stop in game.route.SITES:
			var site=b.sites[game.route.SITES.find(stop)]
			if site.access!="Open" or site.received>=site.need:
				task=site.name+"    /    "+("Request filled" if site.received>=site.need else site.access)+"    /    M   Select another site"
	else:
		var i=game.site_here()
		var distance=truck.distance_to(city_point(game.player))
		var pick=game.nearby()
		if i>=0:
			loc=b.sites[i].name.to_upper()+"    /    "+b.sites[i].access.to_upper()
			task="T   Release straps   /   E   Unload   /   Carry to the marked square" if game.strapped else "E   Unload and carry to the marked square"
		elif b.entry=="Cleared":
			task="F   Drive to an open site     /     M   Check route or end shift"
		elif b.ids("truck"):
			task="F   Start driving     /     T   Release straps" if game.strapped else "E   Lift or load     /     T   Secure at bed     /     F   Drive"
		if distance>13.:
			loc="TRUCK    /    %d m"%roundi(distance)
			task="Tab    Find the truck on the city map"
		if game.in_zone(i):
			task="E   Stage suitable food     /     H   Confirm one receipt"
			if b.ids("zone"): key_marker(game.zone(i)+Vector3.UP*.95,"H")
		elif game.carried:
			var action="E   Place"
			if game.near_bed():
				action="T   Release straps" if game.strapped else "E   Load"
				key_marker(game.truck.to_global(Vector3(0,1.66,.86)),"T" if game.strapped else "E")
			task="Carrying "+", ".join(game.carried)+"     /     "+action+"     R   Rotate     Q   Drop"
		elif not game.dolly and game.city.speaking_to>=0:
			var person=game.city.speaking_to
			task="Enter   Listen to "+game.city.NAMES[person]
			key_marker(game.city.people[person].global_position+Vector3.UP*2.,"Enter")
		elif not game.dolly and not game.city.doorway.is_empty():
			var door=game.city.doorway
			task=("Enter   Knock and enter" if door[2]=="home" else "Enter   Step inside")+"    /    "+game.city.door_label(door[2])
			key_marker(door[0]+Vector3.UP*1.35,"Enter")
		elif pick!="":
			task="E   Lift   "+pick+"   ·   "+b.cargo[pick[0]].name
			key_marker(game.bodies[pick].global_position+Vector3.UP*.45,"E")
		if i>=0 and game.Manifest.available(game,i)>0 and not game.carried:
			task="H   Choose delivery amount     /     F   Drive     /     M   Check remaining requests"
		if game.dolly and game.carried.size()<2:
			task+="     /     B   Add   ·   40 kg max"
	rect(32,30,469,90,PLATE)
	rect(32,30,4,90,pop)
	txt(b.clock()+"     /     "+loc,54,67,22,paper,bold)
	txt("M   Dispatch    ·    Tab   Atlas    ·    "+("I   Stats" if game.driving else "V   Camera")+"    ·    %.1f L"%game.fuel,54,99,18,pop)
	rect(1048,30,360,90,PLATE)
	txt("READY    %d       DRY    %d       /    8"%[b.ids("truck","R").size(),b.ids("truck","D").size()],1073,66,22,paper,bold)
	txt(("Secured" if game.strapped else "Loose")+"    ·    "+("%d km/h"%abs(game.speed*3.6) if game.driving else "F   Drive     G   Dolly"),1073,98,20,pop)
	rect(186,806,1068,63,PLATE)
	txt(task,216,846,23,paper,bold)
	if b.entry=="Pending" and game.plan.max()>0:
		rect(1048,120,360,47,paper)
		txt("Plan    %d ready   /   %d dry"%[game.goal("R"),game.goal("D")],1073,151,21,teal,bold)
	if game.fade>0:
		rect(186,720,1068,79,paper)
		txt(game.notice,210,755,22,ink,bold)
		if game.options["Sound captions"]: txt("["+game.subtitle+"]",210,783,18,grey)
	if game.city.graphics.stats:
		var gfx=game.city.graphics
		rect(518,30,513,90,PLATE)
		txt(gfx.timing_line,538,99,18,paper)
		txt("%d FPS   %.1f ms    /    %s   ·   %s   %d%%"%[Engine.get_frames_per_second(),gfx.frame_ms,gfx.NAMES[gfx.tier],gfx.scaler,roundi(gfx.scale_3d*100.)],538,62,19,MINT,bold)

func card(heading,body,buttons,tag="DIMA     /     DISPATCH"):
	var spoken=game.speech.radio_text()
	var extra=160 if not spoken.is_empty() else 0
	var y=450-(280+extra+buttons.size()*67)/2.0
	rect(321,y,798,900-y*2,paper)
	rect(321,y,798,7,pop)
	txt(tag,369,y+51,21,teal,bold)
	var size=53
	while size>32 and title.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>701:
		size-=1
	txt(heading,369,y+118,size,ink,title)
	paragraph(body,369,y+166,697,24)
	if extra:
		var top=y+242
		subtitles(spoken,369,top)
	for i in buttons.size():
		btn(buttons[i][0],buttons[i][1],369,y+251+extra+i*67,702,56,i==0)

func subtitles(spoken,x,top):
	rect(x,top,702,149,ink)
	txt(spoken[0].to_upper()+"     /     ARABIC",x+19,top+29,17,pop,bold)
	if game.speech.enabled: txt("R    /    REPLAY",x+580,top+29,17,paper,bold)
	var arabic=game.speech.arabic_font
	var point_size=26
	while point_size>16 and arabic.get_string_size(spoken[1],HORIZONTAL_ALIGNMENT_LEFT,-1,point_size).x>660:
		point_size-=1
	draw_string(arabic,Vector2(x+19,top+72),spoken[1],HORIZONTAL_ALIGNMENT_RIGHT,662,point_size,paper)
	paragraph(spoken[2],x+19,top+107,662,21,paper,2)

func dialog():
	match last:
		"try_ride":
			card("WHO RIDES TOMORROW?","Yesterday the kitchen van made one trip. Choose what it carried and drive the other job this morning.",[
				["ticket_pots","1     Sent meals yesterday      /      Pick up the cook"],
				["ticket_cooks","2     Collected the cooks      /      Deliver the first batch"],
				["ticket_cancel","Back    /    Esc"]],"DAY 04     /     PRACTICE     ·     NO SAVE")
		"journal_error":
			card("COULD NOT SAVE TOMORROW","The previous notebook is intact. Check free space and retry.",[["finish","Retry"],["journal_skip","Read today’s replies"]])
		"saved_shift":
			card("SHIFT SAVED","Resume from the main menu or the city briefing. The truck will be stopped. Your city journal is saved separately.",[["play","Resume shift"],["board","Return to dispatch"],["restart","Main menu"]],game.checkpoint.describe())
		"save_error":
			card("COULD NOT SAVE","Check that there is free space on this device. You can continue playing and try again from dispatch.",[["board","Return to dispatch"]])
		"missing_shift":
			card("SAVE UNAVAILABLE","The saved shift could not be opened on this device. Your city journal is separate.",[["return_to_start","Go back"]])
		"replace_shift":
			var previous=game.checkpoint.describe() if game.checkpoint.saved else "UNREADABLE SAVE"
			card("REPLACE SAVED SHIFT?","This device keeps one shift at a time. Replacing it removes the earlier checkpoint. The city journal stays intact.",[["board","Keep previous save"],["replace_shift","Replace with current shift"]],previous)
		"brief":
			var options=[["start","Open dispatch board"],["chapter","Before Noon     /     Story chapter"],["shift","Change shift     /     %02d of %02d"%[game.shift+1,b.data.variants.size()]],["settings","Effects & subtitles"],["cancel_shift","Return to the street" if game.city.brief_from_street else "Return to the city map"]]
			if game.checkpoint.saved:
				options[0][1]="Start new shift"
				options.push_front(["continue_shift","Continue    /    "+game.checkpoint.describe()])
			card("ONE TRUCK, THREE REQUESTS","Take a fictional aid shift on the city streets. This story includes displacement, sudden strikes and non-graphic deaths. Adjust effects before starting.",options,"GAZA CITY    /    STORY")
		"note":
			var site=b.sites[game.note_site]
			card(site.name.to_upper(),site.line,[["next_note","Next message    /    "+b.sites[(game.note_site+1)%3].lead],[game.note_back,"Return to load    /    Esc" if game.note_back=="plan" else "Return to dispatch    /    Esc"]],"VOICE NOTE   %d OF 3    /    %s    /    %s"%[game.note_site+1,site.time,site.access.to_upper()])
		"settings":
			var buttons=[]
			for k in game.options:
				buttons.append([k,k+"     /     "+("On" if game.options[k] else "Off")])
			buttons.append(["back","Return"])
			card("EFFECTS & SUBTITLES","Quiet drive skips road events, including distant strikes. The separate single shifts have scripted scenes. Arabic voices are synthetic.",buttons,"PREFERENCES")
		"border":
			if game.campaign.active:
				card("CARGO ENTRY","%d ready    ·    %d dry    /    Crew transfer   +25 min"%[b.ids("truck","R").size(),b.ids("truck","D").size()],[["present","Present manifest"],["hold","End shift"]],b.clock()+"    /    TRANSFER BAY")
				return
			card("CARGO CROSSING","Manifest    /    %d ready-to-eat    ·    %d dry.\nFood entry is pending. The inland checkpoint requires a separate movement decision."%[b.ids("truck","R").size(),b.ids("truck","D").size()],[["present","Present manifest   /   25 min"],["hold","Hold outside and close shift"]])
		"wait":
			card("WAITING FOR A REPLY","Dispatch is checking access. Skipping the wait still advances the shift clock.",[["skip","Skip wait   /   %d s"%ceil(game.wait)]])
		"denied":
			card("ENTRY DENIED","The crossing did not clear the food. We have kept every crate at the staging yard.",[["finish","Close shift"]])
		"storage":
			card("FOOD CLEARED FOR ENTRY","Crossing storage now holds "+", ".join(b.ids("storage"))+". The receiving crew will move the load to the Gaza side. Inland movement remains pending.",[["transfer","Accept transfer into the holding yard"]])
		"choice":
			if game.chapter:
				window_choice()
				return
			card("WHERE SHOULD WE GO?","Rana and Sami can receive food now. Hala’s request is urgent, but movement north is pending. Holding for a reply costs 65 minutes. Sami’s kitchen closes at noon.",[["play","Leave now for a cleared site"],["inland","Hold for the inland decision   /   65 min"]])
		"checkpoint":
			card("INLAND CHECKPOINT","We have permission to bring food into Gaza. We still need permission to move north.",[["inland","Request inland movement   /   65 min"],["play","Return to a cleared site"],["hold","Hold in the yard and close shift"]])
		"inland_result":
			var yes=b.sites[2].access=="Open"
			var opts=[["hold","Hold in the yard and close shift"]]
			for i in 3:
				var s=b.sites[i]
				if s.access=="Open" and s.need>s.received and b.ids("truck",s.kind):
					opts.push_front(["board","Read confirmed alternatives and choose a stop"])
					break
			if game.chapter:
				if not b.ids("truck","R"):
					card("NO MATCHING FOOD","Hala can receive parcels, but the truck only has dry ingredients. Sami’s pump will stop before you can reach him.",[["board","Check the other requests"],["hold","Hold the food and close shift"]],"DIMA    /    "+b.clock())
					return
				opts.push_front(["drive_on","Drive on to "+STOPS[game.target_stop()]])
				card("HALA IS WAITING","“I’ve got someone to cover the radio. We’ll be by the jasmine.” The wait has cost 65 minutes. Sami’s kitchen will be closed by the time you arrive.",opts,"NORTH GARDENS    /    "+b.clock())
				return
			card("INLAND MOVEMENT "+("CLEARED" if yes else "DENIED"),b.sites[2].line+" Cargo entry remains cleared. Choose an open site on the board.",opts)
		"evac":
			var s=b.sites[b.affected]
			card("HANDOFF SUSPENDED",s.line,[["check","Pause and verify new needs   /   30 min"],["board","Check other confirmed requests"],["finish","Withdraw and report"]],s.lead.to_upper()+"    /    "+s.name.to_upper())
		"complete":
			card("RECEIPT COMPLETE","The site lead has signed for the full request. Check the board for other open sites or close the shift.",[["board","Check remaining requests"],["finish","Close shift"]])
		"loss":
			var opts=[["assist","Assist Adel and evacuate"]]
			for id in b.ids("zone"):
				if b.can_receive(b.affected,id):
					opts.append(["salvage","Request receipt for "+id+" and withdraw"])
					break
			card("TRUCK DISABLED",b.medical+" "+b.sites[b.affected].line,opts)
		"dispatch":
			card("MOVEMENT STOPPED",b.medical+" I’ve logged %d confirmed receipts. I’m closing the route."%b.ids("received").size(),[["finish","Record the shift as Dima"]],"DIMA    /    DISPATCHER’S ACCOUNT")
		"closing":
			card("AFTER THE SHIFT","WFP reported on 20 October 2025 that an oven in Nuseirat was baking again as supplies returned. Support opens WFP’s official campaign in your browser.",[["sources","Read the sources"],["donate","Support WFP’s food assistance in Gaza"],["fallback","Campaign landing page"],["credits","Credits"],["roam","Explore the city"],["restart","Main menu"],["exit","Exit"]],"EPILOGUE    /    20 OCT 2025")
		"credits":
			card("WHAT CAN CROSS?","Map © OpenStreetMap contributors (ODbL). MakeHuman and Poly Haven assets. WFP mark © WFP. Fictional dialogue. Synthetic Arabic by Piper (Kareem and ClArTTS). See data/DIALOGUE.md for sources.",[["closing","Return"]],"CREDITS")

func debrief():
	rect(96,50,1248,800,paper)
	txt("SHIFT DEBRIEF",147,142,67,ink,title)
	txt(b.clock()+"    /    DIMA’S LOG",1016,129,24,teal,bold)
	var counts=[b.ids("received").size(),b.held_count(),b.ids("inaccessible").size(),b.ids("destroyed").size()]
	for i in 4:
		var x=149+i*288
		rect(x,177,273,86,ink)
		txt(counts[i],x+19,236,48,pop,title)
		txt(["Delivered","Held","Inaccessible","Destroyed"][i],x+79,231,23,paper,bold)
	for i in 3:
		var s=b.sites[i]
		var y=318+i*57
		txt(s.name,150,y,24,ink,bold)
		txt("%d / %d %s    ·    %d unmet"%[s.received,s.need,b.cargo[s.kind].label,s.need-s.received],407,y,21,teal,bold)
		txt(s.reason,759,y,21,ink)
	rect(148,465,1140,1,grey)
	txt("Held    /    %d at the yard     ·     %d aboard     ·     %d awaiting receipt or in transit"%[b.ids("yard").size(),b.ids("truck").size(),b.held_count()-b.ids("yard").size()-b.ids("truck").size()],150,502,21,grey)
	paragraph(" ".join(b.record) if b.record else "The team closed the shift at the staging yard.",150,550,1110,23,ink,4)
	paragraph(b.medical,150,683,1110,23,ink,3)
	btn("letters" if game.chapter else "closing","Last messages" if game.chapter else "Continue",149,755,318,60,true)
	btn("sources","Read the sources",485,755,275,60)
	btn("roam","Explore the city",783,755,295,60)

func history():
	rect(74,38,1292,824,paper)
	txt("FIELD NOTES   /   SOURCES",123,118,54,ink,title)
	txt("Sites, dialogue, parameters and mission events are fictional. Select a publisher to open the report.",125,161,22,grey)
	for i in game.sources.size():
		var s=game.sources[i]
		var y=183+i*84
		txt(s[0],126,y+21,21,teal,bold)
		txt(s[2],385,y+21,23,ink,bold)
		paragraph(s[3],385,y+51,900,20)
		btn("source"+str(i),s[1],126,y+29,186,44)
	btn("letters" if game.chapter else "closing","Last messages" if game.chapter else "To closing screen",125,780,300,58,true)
	btn("debrief","Back to debrief",440,780,243)


func loading_film():
	var t=game.film.elapsed
	rect(0,0,1440,104,Color("071312"))
	rect(0,796,1440,104,Color("071312"))
	txt("GAZA CITY    /    "+b.clock(),78,64,20,pop,bold)
	txt("Skip    /    Space",1190,64,20,paper,bold)
	rect(0,897,1440*t/game.film.DURATION,3,pop)
	if game.chapter:
		txt("DIMA",80,858,21,pop,bold)
		txt("Write their names down first. Leave room for what they say.",193,858,28,paper)
	else:
		txt("STAGING YARD",80,858,21,pop,bold)
		txt("%d %s secured. The crew checks the straps."%[b.ids("truck").size(),"crate" if b.ids("truck").size()==1 else "crates"],300,858,27,paper)

func planner():
	var total=game.goal("R")+game.goal("D")
	actions.append([]) # Reserve first focus for the launch button.
	var selected=game.plan_row
	var warn=game.Manifest.problem(game)
	rect(66,56,1308,788,paper)
	rect(876,56,498,788,ink)
	rect(66,56,84,7,pop)
	txt(("CHAPTER  01" if game.chapter else "DISPATCH")+"      /      "+b.clock()+"      /      STAGING YARD",112,119,19,teal,bold)
	txt("BEFORE NOON" if game.chapter else "CHOOSE THE LOAD",109,194,71,ink,title)
	paragraph("“I’ve got all three on the line. What do I tell them?”  —  Dima" if game.chapter else "Choose how much to take for each stop. The crew will repack the truck.",113,241,725,23,grey,2)
	for i in 3:
		var s=b.sites[i]
		var y=285+i*131
		var tint=teal if s.kind=="R" else red
		var active=selected==i
		rect(110,y,720,119,Color("e1ece3") if active else soft)
		rect(110,y,5,119,tint if active else Color("cdcbbd"))
		txt(s.lead+"    /    "+s.name,138,y+37,26,ink,bold)
		txt(["No water for cooking","The pump stops at noon","Waiting for clearance"][i],138,y+69,21,grey)
		txt("%d  ×  %s"%[s.need,b.cargo[s.kind].name],138,y+98,19,tint,bold)
		txt("Voice  "+str(i+1),505,y+36,18,teal,bold)
		actions.append(["voice"+str(i),Rect2(120,y+2,488,114)])
		if focus==actions.size()-1 or actions[-1][1].has_point(mouse): rect(505,y+41,62,2,teal)
		for j in 2:
			var r=Rect2(622+125*j,y+29,61,61)
			var hot=focus==actions.size() or r.has_point(mouse)
			draw_rect(r,teal if hot else ink)
			txt("+" if j else "−",r.position.x+20,y+69,29,pop if hot else paper,bold)
			actions.append([("add" if j else "less")+str(i),r])
		txt(str(game.plan[i]),706,y+72,33,ink,bold)
	txt("Up / Down    Select     ·     Left / Right    Change     ·     1–3    Listen",112,716,19,grey)
	btn("board","Dispatch    /    Esc",111,751,300,58)
	btn("play","Handle crates by hand",429,751,400,58)
	txt("TRUCK    /    %d OF 8"%total,921,121,23,pop,bold)
	var requested=0
	for site in b.sites: requested+=site.need
	txt("%d crates still requested."%(requested-total),921,173,25,paper,bold)
	var seat=0
	for k in 8:
		while seat<3 and k>=sum_plan(seat): seat+=1
		var x=921+102*(k%4)
		var y=204+98*(k/4)
		var r=Rect2(x,y,93,89)
		draw_rect(r,Color("315555"))
		if seat<3:
			var s=b.sites[seat]
			draw_rect(r,Color("87d2bc") if s.kind=="R" else Color("edb683"))
			txt(b.cargo[s.kind].label,x+12,y+36,19,ink,bold)
			txt(s.lead,x+12,y+65,19,ink)
		else:
			txt("0"+str(k+1),x+35,y+52,18,Color("a7c3bb"),bold)
	for i in 2:
		var kind="R" if i==0 else "D"
		var y=440+i*46
		txt(b.cargo[kind].name,921,y,22,paper)
		txt("%d / %d"%[game.goal(kind),b.cargo[kind].count],1238,y,22,paper,bold)
	rect(921,515,400,1,Color("45706a"))
	var hint="Rana and Hala share six ready-to-eat crates. You can change their split on arrival."
	if game.campaign.active: hint="WASD    Drive       Space    Brake       F    Park\n\nSami closes at noon. Waiting for Hala means missing his kitchen."
	elif game.chapter: hint="Waiting for Hala’s reply takes 65 minutes. If you wait, you’ll miss the kitchen. If you leave, Hala can’t meet you."
	if b.ids("truck"): hint="Confirming replaces the current load with this split."
	paragraph(hint,921,558,400,22,paper,5)
	paragraph(game.planning_note if game.planning_note else warn,921,692,399,19,pop,2)
	var launch=Rect2(921,751,400,58)
	draw_rect(launch,pop if not warn else Color("adc1b4"))
	txt("Load and drive     /     Enter",946,788,23,ink,bold)
	if launch.has_point(mouse) or focus==0: draw_rect(launch.grow(4),paper,false,2)
	actions[0]=["load_plan",launch]

func sum_plan(i):
	var n=0
	for j in i+1: n+=game.plan[j]
	return n

func visit():
	var site=b.sites[game.arrived]
	var left=site.need-site.received
	var available=game.Manifest.available(game,game.arrived)
	var aboard=b.ids("truck",site.kind).size()
	var opts=[]
	var reply=""
	var heading=site.name.to_upper()
	var tag=site.lead.to_upper()+"    /    "+site.job.to_upper()
	rect(0,0,1440,64,PLATE)
	txt(b.clock()+"     /     "+heading,54,42,20,pop,bold)
	rect(0,836,1440,64,PLATE)
	txt("%d  /  %d  signed     ·     %d  %s aboard"%[site.received,site.need,aboard,b.cargo[site.kind].name.to_lower()],54,877,22,paper,bold)
	if last=="handoff":
		handoff(site,available,aboard)
		return
	if last=="arrival":
		heading=site.lead.to_upper()
		tag=site.job.to_upper()+"    /    "+site.access.to_upper()
		reply=site.line
		opts.append(["board","Check the other requests"])
		if site.access=="Open" and mini(left,aboard)>0:
			opts.push_front(["play","Handle crates by hand"])
			if available: opts.push_front(["handoff","Choose how much to give"])
		else:
			if site.access=="Open":
				reply="We signed for everything. Thank you." if left==0 else "We can only use "+b.cargo[site.kind].name.to_lower()+" crates. Check with the others."
			opts.append(["play","Return to the truck"])
		var spoken=game.speech.radio_text()
		if spoken: subtitles(spoken,54,642)
	else:
		heading="%d OF %d SIGNED"%[game.just_signed,game.give_count]
		reply=[
			"“Leave me that pencil, would you? This one barely writes.”",
			"“Put those by the stove, please. Wait. Take a bowl for the road.”",
			"“Watch the jasmine. My sister’s been growing that since it was a cutting.”"
		][game.arrived]
		if game.just_signed<game.give_count: reply="The kitchen closed at noon. Unsigned crates stayed aboard."
		if game.campaign.active:
			if game.campaign.can_continue(game): opts.append(["next_leg","Drive to Rana   /   Rimal"])
			else: opts.append(["finish","Call in and finish" if game.arrived!=0 else "Finish the shift"])
		elif game.target_stop()!=game.route.SITES[game.arrived]:
			opts.append(["drive_on","Drive on to "+STOPS[game.target_stop()]])
		if available: opts.append(["handoff","Offer more to "+site.lead])
		opts.append(["board","Review requests"])
		if not game.campaign.active or game.campaign.can_continue(game): opts.append(["finish","End shift"])
	var top=450-(286+68*opts.size())*.5
	rect(901,top,483,900-top*2,paper)
	rect(901,top,82,7,pop)
	txt(tag,941,top+54,19,teal,bold)
	txt(heading,939,top+123,57,ink,title)
	paragraph(reply,941,top+168,404,24,ink,4)
	for i in opts.size():
		btn(opts[i][0],opts[i][1],941,top+255+68*i,403,58,i==0)

func handoff(s,limit,aboard):
	var amount=game.give_count
	rect(889,118,495,664,paper)
	rect(889,118,82,7,pop)
	txt(s.lead.to_upper()+"     /     "+b.cargo[s.kind].name.to_upper(),927,174,20,teal,bold)
	txt("HOW MUCH CAN STAY?",925,239,45,ink,title)
	txt("%d still needed    ·    %d aboard"%[s.need-s.received,aboard],927,284,24,grey)
	btn("send_load","Hand over %d    /    Enter"%amount,927,604,419,62,true)
	btn("give_less","−",927,320,58,60)
	btn("give_more","+",1288,320,58,60)
	for n in limit:
		rect(1000+n*55,325,48,50,teal if n<amount else Color("e1dfce"))
		txt(str(n+1),1018+n*55,358,22,paper if n<amount else grey,bold)
	txt("Left / Right    Change    ·    %d min to sign"%(amount*5),927,424,21,grey)
	var warning=""
	if game.Manifest.reserved_short(game)>0:
		warning="%s would be %d short of your plan."%[b.sites[2-game.arrived].lead,game.Manifest.reserved_short(game)]
	if game.arrived==1 and b.minutes+5*(amount-1)>=720:
		warning="The pump stops at noon. Any unsigned crates will stay on board."
	var after="After signing, %d %s will be left on the truck."%[aboard-amount,"matching crate" if aboard-amount==1 else "matching crates"]
	paragraph(warning if warning else after,927,492,410,24,red if warning else teal,4)
	btn("play","Step back   /   Esc",927,680,419,62)

func window_choice():
	rect(213,125,1014,650,paper)
	rect(213,125,1014,8,pop)
	txt("DIMA     /     "+b.clock()+"     /     AFTER THE TRANSFER",279,202,20,teal,bold)
	txt("SHE’S STILL ON THE LINE",276,285,65,ink,title)
	paragraph("“Hala’s sister is here to take over the radio. I can keep Hala with us for the clearance call, but she can’t come back later.”",279,349,865,26,ink,3)
	var dry=b.ids("truck","D").size()
	var ready=b.ids("truck","R").size()
	txt("On board     /     %d ready-to-eat     ·     %d dry"%( [ready,dry] ),279,465,22,teal,bold)
	btn("leave_now","Leave now    /    Hala can’t receive today",278,504,881,66,true)
	if ready:
		btn("call_hala","Stay on the line    /    %d min    ·    "%b.INLAND_DELAY+("miss Sami’s kitchen" if dry else "north movement reply"),278,585,881,66)
	var hint="Rana can receive ready-to-eat crates on either route."
	if not dry: hint="No dry ingredients aboard. Sami can’t use this load."
	elif not ready: hint="No ready-to-eat food aboard. Hala and Rana can’t use dry goods."
	elif b.minutes>=720: hint="It’s already noon. Sami’s kitchen has closed."
	paragraph(hint,279,710,880,21,grey,2)

func letters():
	rect(135,64,1170,772,paper)
	rect(135,64,1170,9,pop)
	txt("BEFORE NOON     /     "+b.clock()+"     /     DIMA’S NOTEBOOK",197,138,20,teal,bold)
	txt("IN THE MARGIN",194,213,65,ink,title)
	paragraph("Adel turns the page. Three names in pencil. You write the replies beside them.",197,261,1030,23,grey,2)
	for i in 3:
		var s=b.sites[i]
		var y=318+i*126
		rect(197,y-14,1046,1,Color("cccab8"))
		txt(s.lead,197,y+24,29,teal,bold)
		txt("%d of %d signed"%[s.received,s.need],197,y+58,19,grey)
		paragraph(game.Morning.message(game,i),419,y+27,810,25,ink,3)
	if game.campaign.active and game.journal_saved: btn("letters","Back to results",197,717,342,63,true)
	else: btn("debrief","Read the shift log",197,717,342,63,true)
	if game.campaign.active and game.journal_saved: btn("debrief","Read shift log",555,717,331,63)
	else: btn("roam","Explore the city",555,717,331,63)
	btn("restart","Main menu",902,717,340,63)
