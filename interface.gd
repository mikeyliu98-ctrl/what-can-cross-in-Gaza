extends Control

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
		KEY_ENTER,KEY_SPACE: game.action(actions[focus][0])

func _draw():
	if not game: return
	b=game.book
	actions.clear()
	mouse=get_viewport().get_mouse_position()
	if last!=game.page:
		last=game.page
		focus=0
	match last:
		"title": opening()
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
				txt("Israeli military airstrike. We received no warning. Stop the handoff.",57,855,27,paper,bold)
				if game.options["Sound captions"]: txt("[Distant impact]",1150,815,21,paper)
		"black": rect(0,0,1440,900,Color.BLACK)
		_:
			rect(0,0,1440,900,Color(0.02,0.09,0.1,0.55))
			match last:
				"board": board()
				"plan": planner()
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
	paragraph("You’re "+game.player.identity.first_name()+", a Palestinian aid coordinator. Follow a fictional shift inspired by 2024–2025 reporting, or explore a city remembered.",86,412,498,22,pale)
	var buttons_list=[
		["start","One truck, three requests","STORY"],
		["explore","Explore Gaza City","FREE ROAM"],
		["hospital","Al-Ahli Arab Hospital","WALKING DEMO"],
		["profile","Choose character",game.player.identity.first_name().to_upper()],
		["settings","Effects & subtitles",""],
		["shift","Change shift","%02d    /    %02d"%[game.shift+1,b.data.variants.size()]]]
	for i in buttons_list.size():
		var y=478+i*46
		var r=Rect2(84,y,503,45)
		var sel=focus==i or r.has_point(mouse)
		if sel:
			rect(84,y,503,45,Color(.89,.84,.69,.1))
			rect(84,y+6,3,36,amber)
		txt(buttons_list[i][1],105,y+32,26,pale if sel else light,bold)
		draw_string(bold,Vector2(406,y+30),buttons_list[i][2],HORIZONTAL_ALIGNMENT_RIGHT,161,17,amber)
		actions.append([buttons_list[i][0],r])
	paragraph("Story includes displacement, sudden strikes and non-graphic death. Adjust effects before playing.",86,776,517,19,pale)
	paragraph(LIGHT,86,855,990,17,light)
	txt("08:00    /    STAGING YARD",1137,853,20,pale,bold)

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

func board():
	rect(60,40,1320,820,paper)
	rect(60,40,1320,117,ink)
	txt("DISPATCH BOARD",103,116,59,paper,title)
	txt("SHIFT  %02d       /       %s       /       %.1f L"%[game.shift+1,b.clock(),game.fuel],942,108,24,pop,bold)
	for i in 3:
		var s=b.sites[i]
		var x=102+i*420
		rect(x,189,397,262,soft)
		rect(x,189,397,6,teal if s.kind=="R" else red)
		txt(s.name,x+21,236,31,ink,bold)
		txt("%s   /   %s   ·   %s"%[s.lead,s.job,s.time],x+21,267,19,grey,bold)
		paragraph(s.get("line","Unknown"),x+21,302,355,20,ink,3)
		txt("NEED      %d × %s"%[s.need-s.received,b.cargo[s.kind].name],x+21,394,21,ink,bold)
		txt("ACCESS     "+s.get("access","Unknown").to_upper(),x+21,428,20,teal if s.access=="Open" else red,bold)
	txt("ROUTE    /    SCHEMATIC",105,497,19,grey,bold)
	rect(119,530,1160,3,Color("aec0b3"))
	var names=["Yard","Crossing","Cedar","Olive","Checkpoint","North"]
	var stops=[0,90,170,245,335,410]
	for j in 6:
		var x=119+stops[j]*2.81
		draw_circle(Vector2(x,531),9,ink)
		txt(names[j],x-18,571,20,ink,bold)
	draw_circle(Vector2(119-game.truck.position.z*2.81,531),7,pop)
	txt("MANIFEST    /    %d OF 8    ·    %s"%[b.ids("truck").size(),"SECURED" if game.strapped else "LOOSE"],105,621,21,ink,bold)
	for j in 8:
		var x=105+63*j
		rect(x,640,55,47,soft)
		for id in b.ids("truck"):
			if b.crates[id].slot==j:
				rect(x,640,55,47,teal if id[0]=="R" else red)
				txt(id,x+15,671,21,paper,bold)
	txt("Yard reserve     %d ready   /   %d dry"%[b.ids("yard","R").size(),b.ids("yard","D").size()],105,718,21,grey)
	txt("Cargo entry   ·   "+b.entry+"      /      Inland   ·   "+b.sites[2].access,665,622,22,teal,bold)
	paragraph("WASD move   ·   V camera   ·   E lift or place   ·   Q set down   ·   R rotate   ·   G dolly   ·   B add second   ·   Z recover   ·   T straps   ·   F drive or park   ·   Space brake   ·   H sign receipt   ·   M dispatch",665,660,640,21,ink)
	btn("play","Resume route" if b.minutes>480 or b.ids("truck") else "Begin loading",104,759,350,64,true)
	btn("settings","Effects & subtitles",470,759,265,64)
	if b.entry=="Pending": btn("plan","Plan load",752,759,213,64)
	btn("finish","End shift",1111,759,216,64)
	btn("notes","Voice notes     /     1   2   3",586,71,272,56)

func hud():
	var distance=-game.truck.position.z
	var loc="STAGING YARD" if distance<15 else "TRANSFER YARD"
	var task="E   Lift a crate, then stand beside the bed and press E to load"
	if game.driving:
		var n=0
		var names=["Cargo crossing","Cedar shelter","Olive kitchen","Inland checkpoint","North gardens"]
		var stops=[90,170,245,335,410]
		while n<4 and stops[n]+8<distance:
			n+=1
		loc=names[n].to_upper()+"   /   %d m"%abs(stops[n]-distance)
		task="W / S   Drive or reverse      A / D   Steer      Space   Brake      F   Park"
		if n==3 and b.sites[2].access=="Closed" and distance>320:
			loc="INLAND   /   DENIED"
			task="S   Return south to an open site     /     M   Check reports or end shift"
		elif abs(stops[n]-distance)<=8:
			task="Space   Brake     /     F   Park at "+names[n]

	else:
		var i=game.site_here()
		if i>=0:
			loc=b.sites[i].name.to_upper()+"    /    "+b.sites[i].access.to_upper()
			task="T   Release straps   /   E   Unload   /   Carry to the marked square on the right"
		elif b.entry=="Cleared":
			task="F   Drive to an open site     /     M   Check route or end shift"
		elif b.ids("truck"):
			task="E   Lift or load     /     T   Secure at bed     /     F   Drive"
		if game.in_zone(i):
			task="E   Stage suitable food     /     H   Confirm one receipt"
		elif game.carried:
			task="Carrying "+", ".join(game.carried)+"     /     E   Place     R   Rotate     Q   Drop"
		elif game.nearby()!="":
			task="E   Lift   "+game.nearby()+"   ·   "+b.cargo[game.nearby()[0]].name
		if game.dolly:
			task+="     /     B   Add   ·   40 kg max"
	rect(31,30,480,88,ink)
	txt(b.clock()+"     /     "+loc,54,66,23,paper,bold)
	txt("M   Dispatch     ·     V   Camera     ·     %.1f L"%game.fuel,54,99,20,pop)
	rect(1048,30,360,88,ink)
	txt("READY    %d       DRY    %d       /    8"%[b.ids("truck","R").size(),b.ids("truck","D").size()],1073,66,22,paper,bold)
	txt(("Secured" if game.strapped else "Loose")+"    ·    "+("%d km/h"%abs(game.speed*3.6) if game.driving else "F   Drive     G   Dolly"),1073,98,20,pop)
	rect(186,806,1068,63,ink)
	txt(task,216,846,23,paper,bold)
	if b.entry=="Pending" and game.plan.max()>0:
		rect(1048,118,360,47,paper)
		txt("Plan    %d ready   /   %d dry"%[game.goal("R"),game.goal("D")],1073,149,21,teal,bold)
	if game.fade>0:
		rect(186,720,1068,79,paper)
		txt(game.notice,210,755,22,ink,bold)
		if game.options["Sound captions"]: txt("["+game.subtitle+"]",210,783,18,grey)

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
		rect(369,top,702,149,ink)
		txt(spoken[0].to_upper()+"     /     ARABIC",388,top+29,17,pop,bold)
		if game.speech.enabled: txt("R    /    REPLAY",949,top+29,17,paper,bold)
		var arabic=game.speech.arabic_font
		var point_size=26
		while point_size>16 and arabic.get_string_size(spoken[1],HORIZONTAL_ALIGNMENT_LEFT,-1,point_size).x>660:
			point_size-=1
		draw_string(arabic,Vector2(388,top+72),spoken[1],HORIZONTAL_ALIGNMENT_RIGHT,662,point_size,paper)
		paragraph(spoken[2],388,top+107,662,21,paper,2)
	for i in buttons.size():
		btn(buttons[i][0],buttons[i][1],369,y+251+extra+i*67,702,56,i==0)

func dialog():
	match last:
		"note":
			var site=b.sites[game.note_site]
			card(site.name.to_upper(),site.line,[["next_note","Next message    /    "+b.sites[(game.note_site+1)%3].lead],["board","Return to dispatch    /    Esc"]],"VOICE NOTE   %d OF 3    /    %s    /    %s"%[game.note_site+1,site.time,site.access.to_upper()])
		"settings":
			var buttons=[]
			for k in game.options:
				buttons.append([k,k+"     /     "+("On" if game.options[k] else "Off")])
			buttons.append(["back","Return"])
			card("EFFECTS & SUBTITLES","Arabic voices are synthetic. Spoken lines have Arabic and English subtitles. Sound captions describe effects. Dispatch reports stay visible.",buttons,"PREFERENCES")
		"arrival":
			var s=b.sites[game.arrived]
			var available=b.ids("truck",s.kind).size()
			var count=mini(s.need-s.received,available)
			var opts=[["board","Check the other requests"]]
			var reply=s.line
			if s.access=="Open" and count>0:
				reply="I can take %d %s crates from this load. "%[count,b.cargo[s.kind].name.to_lower()]+s.line
				opts.push_front(["play","Release straps with T, then bring food to the square"])
			elif s.access=="Open":
				reply="I have no further use for this load. Please check with the other sites."
			card(s.name.to_upper()+"    /    "+s.access.to_upper(),reply,opts,s.lead.to_upper()+"    /    "+s.job.to_upper())
		"border":
			card("CARGO CROSSING","Manifest    /    %d ready-to-eat    ·    %d dry.\nFood entry is pending. The inland checkpoint requires a separate movement decision."%[b.ids("truck","R").size(),b.ids("truck","D").size()],[["present","Present manifest   /   25 min"],["hold","Hold outside and close shift"]])
		"wait":
			card("WAITING FOR A REPLY","Dispatch is checking access. Skipping the wait still advances the shift clock.",[["skip","Skip wait   /   %d s"%ceil(game.wait)]])
		"denied":
			card("ENTRY DENIED","The crossing did not clear the food. We have kept every crate at the staging yard outside Gaza.",[["finish","Close shift"]])
		"storage":
			card("FOOD CLEARED FOR ENTRY","Crossing storage now holds "+", ".join(b.ids("storage"))+". The receiving crew will move the load to the Gaza side. Inland movement remains pending.",[["transfer","Accept transfer into the holding yard"]])
		"choice":
			card("WHERE SHOULD WE GO?","Rana and Sami can receive food now. Hala’s request is urgent, but movement north is pending. Holding for a reply costs 65 minutes. Sami’s kitchen closes at noon.",[["play","Leave now for a cleared site"],["inland","Hold for the inland decision   /   65 min"]])
		"checkpoint":
			card("INLAND CHECKPOINT","We have permission to bring food into Gaza. We still need permission to move north.",[["inland","Request inland movement   /   65 min"],["play","Reverse toward cleared sites"],["hold","Hold in the yard and close shift"]])
		"inland_result":
			var yes=b.sites[2].access=="Open"
			var opts=[["hold","Hold in the yard and close shift"]]
			for i in 3:
				var s=b.sites[i]
				if s.access=="Open" and s.need>s.received and b.ids("truck",s.kind):
					opts.push_front(["board","Read confirmed alternatives and choose a stop"])
					break
			card("INLAND MOVEMENT "+("CLEARED" if yes else "DENIED"),b.sites[2].line+" Cargo entry remains cleared. Return south in reverse if needed.",opts)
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
			card("AFTER THE SHIFT","WFP reported on 20 October 2025 that an oven in Nuseirat was baking again as supplies returned. Support opens WFP’s official campaign in your browser.",[["donate","Support WFP’s food assistance in Gaza"],["fallback","Campaign landing page"],["sources","Read the sources"],["credits","Credits"],["restart","Main menu"],["exit","Exit"]],"EPILOGUE    /    20 OCT 2025")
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
	txt("Held    /    %d staged outside Gaza     ·     %d aboard     ·     %d awaiting receipt or in transit"%[b.ids("yard").size(),b.ids("truck").size(),b.held_count()-b.ids("yard").size()-b.ids("truck").size()],150,502,21,grey)
	paragraph(" ".join(b.record) if b.record else "The team closed the shift at the staging yard.",150,550,1110,23,ink,4)
	paragraph(b.medical,150,683,1110,23,ink,3)
	btn("closing","Continue",149,755,318,60,true)
	btn("sources","Read the sources",485,755,275,60)

func history():
	rect(74,38,1292,824,paper)
	txt("FIELD NOTES   /   SOURCES",123,118,54,ink,title)
	txt("Sites, dialogue, parameters and mission events are fictional. Select a publisher to open the report.",125,161,22,grey)
	for i in game.sources.size():
		var s=game.sources[i]
		var y=207+i*112
		txt(s[0],126,y+21,21,teal,bold)
		txt(s[2],385,y+21,23,ink,bold)
		paragraph(s[3],385,y+51,900,20)
		btn("source"+str(i),s[1],126,y+37,186,46)
	btn("closing","To closing screen",125,780,300,58,true)
	btn("debrief","Back to debrief",440,780,243)


func planner():
	rect(145,79,1150,741,paper)
	txt("LOAD PLAN",201,175,62,ink,title)
	txt("%d / 8    POSITIONS"%(game.goal("R")+game.goal("D")),974,164,26,teal,bold)
	paragraph("Set aside food for each partner. This is a working plan. You still load the crates yourself and can change the split if access changes.",201,225,1000,23)
	for i in 3:
		var s=b.sites[i]
		var y=295+i*99
		rect(200,y,1032,90,soft)
		txt(s.name,221,y+38,26,ink,bold)
		txt(s.access.to_upper(),221,y+67,19,teal if s.access=="Open" else red,bold)
		txt("%d × %s requested"%[s.need,b.cargo[s.kind].name],520,y+54,22)
		btn("less"+str(i),"−",973,y+16,64)
		txt(game.plan[i],1077,y+55,28,ink,bold)
		btn("add"+str(i),"+",1140,y+16,64)
	txt("Reserve at yard    /    %d ready-to-eat    ·    %d dry"%[b.cargo.R.count-game.goal("R"),b.cargo.D.count-game.goal("D")],201,639,24,teal,bold)
	txt(game.planning_note,201,682,22,red)
	btn("board","Return to dispatch",200,716,360,60,true)
