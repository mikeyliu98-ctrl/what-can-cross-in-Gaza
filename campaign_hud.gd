extends RefCounted

# Keep the road clear. Long-form notes and receipts remain in dispatch.
const Nav=preload("res://campaign_navigation.gd")
const District=["","Cargo entry","Rimal","City centre","","Sheikh Radwan"]
const COLOR=Color("f8ba65")
const PLATE=Color(.023,.081,.084,.88)
const LIGHT=Color("fff6df")
const MINT=Color("90d5bb")

static func drive(ui):
	var g=ui.game
	var c=g.campaign
	var stop=c.to_stop
	var cue=Nav.trace(g)
	var meters=roundi(cue.remaining()+cue.away)
	var speed=roundi(absf(g.speed)*3.6)
	var dest=g.route.STOPS[stop]
	var remaining=("%.1f km"%(meters*.001)) if meters>=1000 else ("%d m"%meters)
	Nav.draw_guide(ui)
	ui.rect(36,33,368,86,PLATE)
	ui.rect(36,33,5,86,COLOR)
	ui.txt(dest.to_upper(),56,74,34,LIGHT,ui.title)
	ui.txt(remaining+"    /    "+("ETA  "+c.eta() if c.stage<3 else "Arrived"),57,103,19,MINT,ui.bold)
	ui.rect(1110,36,294,53,PLATE)
	ui.txt(g.book.clock()+"     ·     %d READY     %d DRY"%[g.book.ids("truck","R").size(),g.book.ids("truck","D").size()],1130,70,19,LIGHT,ui.bold)
	var mapbox=Rect2(36,622,316,190)
	ui.draw_rect(mapbox.grow(3),PLATE)
	ui.show_map(mapbox,ui.city_point(g.truck))
	ui.rect(33,570,322,52,PLATE)
	var direction=Nav.guidance(g)
	ui.txt(direction,48,604,20,COLOR,ui.bold,293)
	ui.rect(33,812,322,32,PLATE)
	ui.txt("© OpenStreetMap contributors",47,834,15,LIGHT)
	# Speed, gear and fuel all read in one corner.
	var center=Vector2(1300,752)
	ui.draw_circle(center,87.,PLATE,true,-1,true)
	ui.draw_arc(center,75.,PI*.76,PI*2.24,64,Color(.7,.82,.8,.24),5.,true)
	ui.draw_arc(center,75.,PI*.76,PI*(.76+1.48*minf(1.,speed/53.)),64,COLOR,5.,true)
	ui.draw_string(ui.title,center+Vector2(-60,12),str(speed),HORIZONTAL_ALIGNMENT_CENTER,120,59,LIGHT)
	ui.txt("km/h",1278,790,18,MINT,ui.bold)
	ui.txt("%.1f L"%g.fuel,1276,821,17,LIGHT,ui.bold)
	ui.txt("R" if g.speed<-.15 else "D",1293,713,17,COLOR,ui.bold)
	if c.yielding:
		prompt(ui,"Space    ·    Yield to the cart")
	elif g.fade>0.:
		prompt(ui,g.notice)
	elif cue.away>Nav.OFF_ROUTE and absf(g.speed)<.3:
		prompt(ui,"Delete    Rejoin route")
	elif Input.is_physical_key_pressed(KEY_Q):
		prompt(ui,"Rear view")
	elif cue.next_bend!=-1 and cue.away<9. and g.speed>6. and cue.meters[cue.next_bend]-cue.along<g.speed*2.35 and absf(cue.turn(cue.next_bend))>deg_to_rad(48.):
		prompt(ui,"Space    Brake for turn")
	elif meters<24.:
		prompt(ui,("Space    Brake" if absf(g.speed)>.6 else "F    Park") if g.route.parked(stop,g.truck.position) else "Stop in the gold bay    ·    F    Park")
	elif stop==1:
		prompt(ui,"WASD    Drive      ·      Space    Brake      ·      F    Park")
	elif absf(g.speed)<.25:
		prompt(ui,"V   Camera    ·    Hold Q   Rear view    ·    M   Dispatch    ·    Tab   Map")
	if g.skyline.caption:
		ui.rect(37,131,300,42,PLATE)
		ui.txt("[Distant blast, low rumble]",51,159,19,LIGHT,ui.bold)
	if g.city.graphics.stats:
		var gfx=g.city.graphics
		ui.rect(461,33,536,84,PLATE)
		ui.txt("%d FPS     ·     %s     ·     %s     ·     %d%%"%[Engine.get_frames_per_second(),gfx.NAMES[gfx.tier],gfx.scaler,roundi(gfx.scale_3d*100.)],480,67,20,MINT,ui.bold)
		ui.txt(gfx.timing_line,480,97,18,LIGHT)

static func prompt(ui,label):
	var width=clampf(ui.bold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+42,175,788)
	ui.rect((1440-width)*.5,787,width,56,PLATE)
	ui.draw_string(ui.bold,Vector2((1440-width)*.5,822),label,HORIZONTAL_ALIGNMENT_CENTER,width-2,20,LIGHT)

static func decision(ui):
	var g=ui.game
	var dry=ui.b.ids("truck","D").size()
	var ready=ui.b.ids("truck","R").size()
	ui.rect(163,505,1114,318,PLATE)
	ui.rect(163,505,78,6,COLOR)
	ui.txt("DIMA     /     "+ui.b.clock(),202,552,20,COLOR,ui.bold)
	ui.txt("WHO GOES FIRST?",200,610,48,LIGHT,ui.title)
	ui.txt("%d ready   ·   %d dry"%[ready,dry],1034,603,22,LIGHT,ui.bold)
	ui.btn("leave_now","Sami    /    11:05     ·     Leave now" if dry else "Rana    /    11:28     ·     Leave now",201,642,506,67,true)
	ui.btn("call_hala","Hala    /    12:44     ·     Wait 65 min",733,642,506,67)
	ui.txt("Hala can’t meet you today.",204,758,23,LIGHT)
	ui.txt("Miss the kitchen." if ready else "No ready food for Hala.",736,758,23,COLOR if not ready else LIGHT)
	ui.txt("←  /  →    Choose      ·      Enter    Confirm",202,800,17,MINT)

static func leg(ui):
	var c=ui.game.campaign
	var stop=c.to_stop
	var name=ui.game.route.STOPS[stop]
	var initial=c.path[0].distance_to(c.path[-1])
	var length=0.
	for i in range(1,c.path.size()): length+=c.path[i-1].distance_to(c.path[i])
	var can_drive=stop!=5 or ui.b.ids("truck","R").size()>0
	ui.rect(55,565,856,284,PLATE)
	ui.rect(55,565,83,5,COLOR)
	ui.txt(District[stop].to_upper()+"     /     %.1f km     /     %d min     /     %.0f L"%[maxf(length,initial)*.001,c.minutes(),c.cost()],89,613,19,COLOR,ui.bold)
	ui.txt(name.to_upper(),87,673,51,LIGHT,ui.title)
	ui.txt("ETA   "+c.eta(),689,667,25,MINT,ui.bold)
	ui.btn("drive_on","Take the wheel    /    W",88,697,386,62,true)
	ui.btn("ride","Let Adel drive most of it",486,697,390,62)
	if stop==3:
		ui.btn("detour","Cancel the call" if c.detour else "Verify address by phone   ·   +40 min",88,777,447,52)
		ui.txt("Tickets matched tomorrow" if c.detour else "Pump off at noon",557,812,20,COLOR if c.detour else LIGHT,ui.bold)
	elif can_drive:
		ui.txt("Follow the gold arrows.    J    Hand over to Adel",90,810,21,LIGHT)
	else:
		ui.txt("No ready food aboard.",86,812,21,COLOR)
		ui.btn("hold","Call Rana and finish",527,777,349,52)

static func passage(ui):
	var c=ui.game.campaign
	var t=clampf(1.-c.remaining_cut/c.CUT_SECONDS,0.,1.)
	ui.rect(0,0,1440,900,PLATE)
	ui.txt("ADEL     /     DRIVING",166,306,23,COLOR,ui.bold)
	ui.txt(District[c.to_stop].to_upper(),162,416,90,LIGHT,ui.title)
	var span=Rect2(c.path[0],Vector2.ZERO)
	for p in c.path: span=span.expand(p)
	var thin=PackedVector2Array()
	for p in c.path:
		thin.append(Vector2(859,446)+(p-span.get_center())*minf(537./maxf(1.,span.size.x),490./maxf(1.,span.size.y)))
	# Draw the full route behind a growing, warm trace.
	for i in range(thin.size()): thin[i].x+=167.
	ui.draw_polyline(thin,Color("4b716b"),5.,true)
	var cursor=clampi(ceili((thin.size()-1)*t),1,thin.size()-1)
	ui.draw_polyline(thin.slice(0,cursor+1),COLOR,5.,true)
	ui.draw_circle(thin[cursor],9.,LIGHT)
	ui.txt("Your turn at the final approach.",166,480,26,LIGHT)
	ui.txt("Space   /   Skip",168,775,19,MINT,ui.bold)

static func arrival(ui):
	var g=ui.game
	var i=g.arrived
	var s=ui.b.sites[i]
	var cap=g.Manifest.available(g,i)
	var n=g.give_count
	var kind=ui.b.cargo[s.kind].label
	var top=212
	ui.rect(879,top,514,487,PLATE)
	ui.rect(879,top,82,6,COLOR)
	ui.txt(s.name.to_upper()+"    /    "+ui.b.clock(),917,top+52,19,COLOR,ui.bold)
	ui.txt(s.lead.to_upper(),915,top+119,58,LIGHT,ui.title)
	ui.txt("%d %s needed"%[s.need-s.received,kind],1137,top+109,20,MINT,ui.bold)
	if cap>0 and n>0:
		var count=mini(n,g.events.kitchen_limit(ui.b,0)) if i==1 else n
		ui.btn("send_load","Hand over %d     ·     %d min      /      Enter"%[count,count*5],917,top+283,438,60,true)
		ui.btn("give_less","−",918,top+149,65,58)
		ui.btn("give_more","+",1290,top+149,65,58)
		for j in cap:
			ui.rect(1004+j*53,top+153,43,50,(MINT if s.kind=="R" else COLOR) if j<n else Color("4a6560"))
			ui.txt(str(j+1),1019+j*53,top+187,22,ui.ink if j<n else LIGHT,ui.bold)
		var shortfall=g.Manifest.reserved_short(g)
		var hint="←  /  →     Change amount"
		if shortfall>0: hint="%s will be %d short."%[ui.b.sites[2-i].lead,shortfall]
		if count<n: hint="Only %d before noon."%count
		ui.txt(hint,917,top+254,21,COLOR if not hint.begins_with("←") else LIGHT,ui.bold)
		ui.btn("play","Handle by hand",917,top+357,210,56)
		ui.btn("board","Dispatch",1142,top+357,213,56)
		ui.txt("F   Walk around",920,top+453,19,MINT)
	else:
		ui.txt("Nothing left to sign here.",917,top+179,25,LIGHT)
		if g.campaign.can_continue(g): ui.btn("next_leg","Drive to Rana",917,top+222,437,61,true)
		else: ui.btn("finish","Call in and finish",917,top+222,437,61,true)
		ui.btn("board","Review requests",917,top+298,437,61)
		ui.btn("play","Walk around",917,top+374,437,58)
	var spoken=g.speech.radio_text()
	if spoken: ui.subtitles(spoken,53,673)

static func ending(ui):
	var g=ui.game
	ui.rect(97,492,1246,352,PLATE)
	ui.rect(97,492,104,6,COLOR)
	ui.txt("BEFORE NOON     /     "+ui.b.clock(),142,543,20,COLOR,ui.bold)
	ui.txt("SHIFT COMPLETE",140,614,59,LIGHT,ui.title)
	for i in 3:
		var s=ui.b.sites[i]
		var x=661+i*204
		ui.txt(s.lead,x,560,22,MINT,ui.bold)
		ui.txt("%d / %d"%[s.received,s.need],x,615,42,LIGHT,ui.title)
	var reply=g.events.callback()
	ui.txt(reply if reply else "Three replies in Dima’s notebook.",144,681,24,LIGHT)
	ui.btn("tickets",g.journal.day_label()+"    /    "+g.journal.next_stop(),141,729,423,65,true)
	ui.btn("notebook","Read replies",579,729,219,65)
	ui.btn("roam","Explore the city",813,729,260,65)
	ui.btn("restart","Menu",1088,729,205,65)
