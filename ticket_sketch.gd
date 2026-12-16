extends RefCounted

# Both halves are vector drawings. Sliding the right coupon aligns the ink
# and the green stripe. Shape, text and a keyboard shortcut mirror the clue.
const INK=Color("205350")
const LIGHT=Color("d4e0cc")
const MINT=Color("127466")
const ORANGE=Color("b94c29")
const TICKET=Color("fff5d8")
const DARK=Color("0c292a")
const Events=preload("res://campaign_events.gd")

static func _line(ui,x,y,a,b,color=INK,width=2.):
	ui.draw_line(Vector2(x,y),Vector2(a,b),color,width,true)

static func _coupon(ui,right,aligned):
	# A punched bus ticket with a dry-ink number and torn outer edge.
	ui.rect(5,9,415,356,Color("07131299"))
	ui.rect(0,0,415,356,TICKET)
	for i in 12:
		ui.draw_circle(Vector2(415 if right else 0,14+i*30),4.,DARK,true,-1,true)
	ui.rect(16,14,383,43,INK)
	ui.txt("GAZA    /    CITY LINE",30,43,19,TICKET,ui.bold)
	ui.txt("0514" if right else "0513",325,43,19,TICKET,ui.bold)
	for i in 14: ui.rect(15+28*i,296,15,2,Color("978a6a"))
	ui.txt("02      /      EAST" if right else "01      /      WEST",23,335,19,INK,ui.bold)
	for i in 20:
		ui.rect(274+6*i,313,2 if i%3==0 else 4,25,INK)
	# Hand-drawn shop facade and residential gates.
	var door=271 if right else 50
	ui.rect(door-8,161,103,114,Color("e4cca4"))
	ui.draw_arc(Vector2(door+44,162),51.,PI,TAU,32,INK,3.,true)
	ui.draw_arc(Vector2(door+44,162),43.,PI,TAU,32,INK,2.,true)
	for i in 5:
		var ray=Vector2.from_angle(PI+(i+1)*PI/6.)*43.
		_line(ui,door+44,162,door+44+ray.x,162+ray.y)
	ui.rect(door,162,87,113,MINT if right else ORANGE)
	for i in 6:
		_line(ui,door+6+i*15,166,door+6+i*15,271,INK,1.)
	ui.draw_circle(Vector2(door+68,220),4.,TICKET,true,-1,true)
	var window=0 if right else 225
	ui.rect(window,164,190,110,LIGHT)
	for i in 6:
		var xx=window+10+i*29
		_line(ui,xx,167,xx+2,272,INK,1.)
	for row in 2:
		var top=212+row*32
		ui.rect(window,top,190,23,Color("d6a86f"))
		for i in 10: ui.draw_circle(Vector2(window+10+i*19,top+2-(i*7%5)),8.,ORANGE if row else MINT,true,-1,true)
		_line(ui,window,top+9,window+190,top+9)
	_line(ui,0,275,415,275)
	# The join is half a stripe on each ticket.
	for n in 6:
		var a=0 if n==0 else n*40-20
		var b=n*40+20
		var x1=a if right else 415-a
		var x2=b if right else 415-b
		var shade=MINT if n==0 and aligned else (ORANGE if n%2==0 else Color("edcf91"))
		var slope=1. if right else -1.
		ui.draw_colored_polygon(PackedVector2Array([Vector2(x1,104),Vector2(x2,104),Vector2(x2+slope*b*.095,157),Vector2(x1+slope*a*.095,157)]),shade)
		var xx1=x1+slope*a*.095
		var xx2=x2+slope*b*.095
		ui.rect(minf(xx1,xx2),157,absf(xx1-xx2),18,shade.darkened(.13))
		_line(ui,xx1,174,xx2,174)
	_line(ui,0 if right else 195,104,220 if right else 415,104)
	_line(ui,0 if right else 173,157,242 if right else 415,157)
	for i in 3:
		var xx=15+i*68 if right else 220+i*68
		ui.rect(xx,69,46,26,LIGHT)
		_line(ui,xx,94,xx+46,94)
		_line(ui,xx+23,69,xx+23,94)
		_line(ui,xx,82,xx+46,82)

static func _note(journal):
	var note=journal.record
	# Older journals store the original English text as well as the outcome.
	# Read the stable key so those tickets use the current story too.
	if note.outcome in Events.NOTES: return Events.NOTES[note.outcome]
	if note.get("verified"): return "The grocer lined up the stripes with us over the phone."
	if note.signed[1]>0: return "Sami recognised the red gate."
	if note.signed[0]>0: return "Rana marked the doors in pencil."
	if note.signed[2]>0: return "Hala drew the grocer’s awning."
	return "The grocer drew both gates on the backs of two tickets."

static func _follow_up(note):
	# Show what happened even if the player changed the plan after an encounter.
	if note.signed==[0,0,0]: return "No team signed for a crate"
	if note.held.D>0 and note.signed[1]==0: return "Sami’s dry food is still on hold"
	for i in 3:
		if note.signed[i]<note.promised[i]:
			return "%s received less than planned"%["Rana","Sami","Hala"][i]
	return "All planned handoffs signed"

static func draw(ui,journal):
	var stage=journal.stage
	var offset=journal.offset if stage=="align" else 0
	var note=journal.record
	ui.rect(0,0,1440,900,DARK)
	ui.rect(66,56,95,6,ui.pop)
	var done=note.get("appointment","")=="done"
	var morning=done and note.choice=="visit"
	ui.txt("DAY  03      /      OLD CITY" if morning else "DAY  02      /      OLD CITY",66,111,21,ui.pop,ui.bold)
	ui.txt("TWO BUS TICKETS",64,186,75,ui.paper,ui.title)
	_line(ui,66,706,910,706,Color("396060"))
	for right in [false,true]:
		ui.draw_set_transform(Vector2(68 if not right else 487,266+(offset*37 if right else 0)))
		_coupon(ui,right,offset==0)
	ui.draw_set_transform(Vector2.ZERO)
	if note.outcome=="checked":
		ui.draw_arc(Vector2(484,405),77.,.05,6.17,44,INK,3.,true)
	ui.txt("DAY  01     /     "+_follow_up(note),66,754,18,ui.pop,ui.bold)
	ui.txt(_note(journal),66,794,23,ui.paper)
	var totals="Signed / planned       Rana  %d / %d       Sami  %d / %d       Hala  %d / %d      ·      Held  %d ready,  %d dry"
	ui.txt(totals%[note.signed[0],note.promised[0],note.signed[1],note.promised[1],
		note.signed[2],note.promised[2],note.held.R,note.held.D],66,839,19,Color("b4d2c8"))
	ui.rect(966,56,408,790,ui.paper)
	ui.rect(966,56,408,6,ui.pop)
	var speaker="THE GROCER    /    08:15" if stage=="align" else "PARTNER RUNNER"
	ui.txt(speaker,998,123,18,MINT,ui.bold)
	if stage=="align":
		ui.txt("MATCH THE STRIPES",997,193,44,ui.ink,ui.title)
		ui.paragraph("“Same shop. Can you line up the awning?”",998,252,336,25)
		var direction="Move up" if offset>0 else "Move down"
		ui.txt(direction+"   ·   "+str(abs(offset)) if offset else "✓   Aligned",998,356,25,ORANGE if offset else MINT,ui.bold)
		ui.btn("ticket_find","Check    /    Enter" if offset else "Show both doors",998,406,345,62,true)
		ui.btn("ticket_up","Up    /    W",998,482,164,60)
		ui.btn("ticket_down","Down    /    S",1174,482,169,60)
		ui.btn("ticket_guide","Ask the grocer    /    H",998,556,345,60)
		if journal.hint: ui.paragraph(journal.hint,998,669,338,22,MINT,2)
	elif stage=="choose":
		ui.txt("TWO GATES",997,193,52,ui.ink,ui.title)
		ui.paragraph("“We packed one parcel. The family chose the red gate.”",998,259,336,25)
		ui.btn("ticket_visit","01    Red gate     ·     140 m",998,372,345,62,true)
		ui.paragraph("Hand it over now. Green gate tomorrow at 08:00.",998,466,335,21,ui.grey,3)
		ui.btn("ticket_verify","02    Green gate   ·   254 m",998,539,345,62)
		ui.paragraph("Check directions for the morning crew. Red gate at 18:00.",998,637,335,21,ui.grey,3)
		if journal.hint: ui.paragraph(journal.hint,998,705,335,20,ORANGE,2)
	else:
		var visit=note.choice=="visit"
		for red in [true,false]:
			if done or red==visit: _stamp(ui,red)
		ui.txt("BOTH VISITS" if done else ("RED GATE" if visit else "GREEN GATE"),997,193,52,ORANGE if visit and not done else MINT,ui.title)
		if done:
			ui.paragraph("“He showed us his sister’s bell. They share the stairs.”" if visit else "“We made it by six. They kept the tea hot for us.”",998,255,336,25)
		else:
			ui.paragraph("“She’ll take it upstairs. Green gate at eight tomorrow.”" if visit else "“He showed us his sister’s plate. Red gate at six.”",998,255,336,25)
		ui.rect(998,373,345,136,Color("e4ebdf"))
		ui.txt("BOTH SAVED" if done else "VISIT SAVED    /    NEXT DRIVE",1016,408,17,MINT,ui.bold)
		if done:
			ui.txt("Day 2    ·    Parcel handed over" if visit else "Day 2    ·    Directions checked",1016,449,21,ui.ink)
			ui.txt("Day 3    ·    Directions checked" if visit else "18:00    ·    Parcel handed over",1016,481,21,ui.ink)
			var replay=note.get("kitchen","") in ["pots","cooks"]
			var y=525
			if replay:
				var task="Pick up the cook" if note.kitchen=="pots" else "Deliver the first batch"
				if note.get("ride","")=="done": task="Replay Day 4"
				ui.btn("ticket_ride",task,998,y,345,46,true)
				y+=52
			ui.btn("ticket_kitchen","Replay One More Bowl" if replay else "Drive to the kitchen",998,y,345,46,not replay)
			ui.btn("ticket_revisit","Replay the return drive",998,y+52,345,46)
			ui.btn("ticket_drive","Replay the first drive",998,y+104,345,46)
			ui.btn("ticket_back","Return    /    Esc",998,y+156,345,46)
			if journal.hint: ui.paragraph(journal.hint,998,794,335,19,ORANGE,2)
		else:
			ui.txt("Find the second bell" if visit else "Deliver from the truck",1016,449,22,ui.ink,ui.bold)
			ui.txt("Day 3   ·   08:00   ·   394 m" if visit else "Day 2   ·   18:00   ·   394 m",1016,481,20,ui.ink)
			ui.btn("ticket_continue","Drive to green gate" if visit else "Drive to red gate",998,537,345,62,true)
			ui.btn("ticket_drive","Replay the first drive",998,613,345,62)
			ui.btn("ticket_back","Return    /    Esc",998,689,345,62)
			if journal.hint: ui.paragraph(journal.hint,998,784,335,19,ORANGE,2)
		return
	ui.btn("ticket_back","Return    /    Esc",998,754,345,58)

static func _stamp(ui,red):
	var seal=Vector2(268 if red else 685,587)
	var ink=ORANGE if red else MINT
	ui.draw_set_transform(seal,-.095)
	ui.draw_rect(Rect2(-66,-20,132,40),TICKET)
	ui.draw_rect(Rect2(-66,-20,132,40),ink,false,2.,true)
	ui.txt("DELIVERED" if red else "MAPPED",-47 if red else -38,7,20,ink,ui.bold)
	ui.draw_set_transform(Vector2.ZERO)
