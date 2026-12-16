extends RefCounted

# The last page stays readable after a cold start, when the city is absent.
# Everything on the counter can be drawn from the saved handovers.
const DESK=Color("0c292a")
const PAPER=Color("f6e8c8")
const INK=Color("214d4b")
const GOLD=Color("f3bb70")
const SEA=Color("258278")

static func _first_morning(note):
	if note.signed[2]==4: return "Hala signed on her knee. No room on the table."
	if note.signed[2]>0: return "Hala signed. Her sister took the radio."
	if note.signed[0]==5: return "Rana found Adel’s pencil under the blankets."
	if note.signed[1]>0: return "Sami got a pot on before the pump stopped."
	if note.signed[0]>0: return "Rana asked us to keep the rest on her list."
	return "Rana left the register open for us."

static func _bread(note):
	var call=note.get("called",false)
	if note.bread=="bus_done":
		return ["The shelter team took bread round in time.",
			"The grocer called ahead. People can come" if call else "Lunch had gone out. People will have to",
			"back for their bread together." if call else "come back for bread."]
	return ["Bread and lunch went out together.",
		"The grocer called. One brother gets water" if call else "At the shelter it was time to collect water.",
		"while the other takes bread round." if call else "The bread rounds will have to wait."]

static func _notebook(ui,note,driver):
	ui.draw_set_transform(Vector2(640,126),-.063)
	# Bound cover, stacked pages and the margin for names.
	ui.rect(-8,8,640,658,Color("03141399"))
	ui.rect(-12,-7,640,654,Color("854c36"))
	ui.rect(-3,4,621,633,Color("cbad83"))
	ui.rect(0,0,611,631,Color("d9c09a"))
	ui.rect(0,0,607,625,PAPER)
	for i in 12:
		var y=40+i*49
		ui.draw_circle(Vector2(22,y),7.,Color("b89c6f"))
		ui.draw_circle(Vector2(21,y),5.,DESK)
		ui.rect(-17,y-3,40,7,Color("60472f"))
		ui.rect(-17,y-2,40,3,GOLD)
	ui.rect(63,0,2,625,Color("c56b495c"))
	for i in 12: ui.draw_line(Vector2(39,112+39*i),Vector2(590,112+39*i),Color("40726e42"),1.,true)
	ui.txt("DIMA’S NOTEBOOK",89,73,23,INK,ui.bold)
	ui.txt("OLD CITY",475,73,17,INK,ui.bold)
	ui.rect(89,101,69,4,SEA)
	ui.txt(_first_morning(note),89,143,23,INK)
	ui.txt("At the green gate, two bells and one staircase." if note.choice=="visit"
		else "At six the tea was still hot at the red gate.",89,182,23,INK)
	ui.txt("We gave the cook a lift back to his stove." if note.kitchen=="pots"
		else "We got hot soup to the breakfast table.",89,221,23,INK)
	if note.has("tea"):
		ui.txt("One glass each under the striped awning." if note.tea=="shop" else "Sami found glasses for the last of the tea.",89,260,23,INK)
	ui.txt("FEBRUARY 2025     /     BREAD",89,299,18,Color("974124"),ui.bold)
	var memory=_bread(note)
	for i in memory.size(): ui.txt(memory[i],89,338+39*i,23,INK)
	ui.txt("COFFEE FOR",89,494,18,Color("974124"),ui.bold)
	ui.txt("Dima  +  "+driver,89,538,34,INK,ui.bold)
	ui.draw_polyline(PackedVector2Array([Vector2(88,552),Vector2(213,548),Vector2(300,552)]),SEA,2.,true)
	ui.draw_set_transform(Vector2.ZERO)

static func _cup(ui,center,angle,radius,paint):
	# A glazed saucer and hand-painted diamonds around the rim.
	ui.draw_circle(center+Vector2(9,15),radius+5.,Color("02120f80"),true,-1,true)
	ui.draw_circle(center+Vector2(4,8),radius+2.,Color("34272066"),true,-1,true)
	ui.draw_set_transform(center,angle,Vector2.ONE*radius/100.)
	for band in [[100.,Color("cfb995")],[97.,PAPER],[94.,paint],[90.,PAPER],[74.,paint],[70.,Color("dccaad")]]:
		ui.draw_circle(Vector2.ZERO,band[0],band[1],true,-1,true)
	for i in 28:
		var axis=Vector2.from_angle(i*TAU/28.)
		var p=axis*82.
		var side=axis.orthogonal()
		ui.draw_colored_polygon(PackedVector2Array([p+axis*7.,p+side*7.,p-axis*7.,p-side*7.]),paint)
		ui.draw_circle(p,2.,PAPER,true,-1,true)
	ui.draw_circle(Vector2(1,5),61.,Color("60422855"),true,-1,true)
	ui.draw_arc(Vector2(63,0),17.,-2.,2.,32,Color("997a5f"),14.,true)
	ui.draw_arc(Vector2(62,-3),17.,-2.,2.,32,PAPER,12.,true)
	for band in [[60.,Color("fff9e6")],[55.,Color("b9a286")],[52.,Color("9e613c")],[49.,Color("64351f")],[46.,Color("381d15")]]:
		ui.draw_circle(Vector2.ZERO,band[0],band[1],true,-1,true)
	ui.draw_arc(Vector2.ZERO,43.,3.55-angle,4.84-angle,32,Color("eab17d88"),3.,true)
	for i in 32:
		var p=Vector2.from_angle(1.7+.054*i-angle)*(46.-i*11%6)
		ui.draw_circle(p,1.+i%3*.63,Color("cc8d56aa"),true,-1,true)
	ui.draw_set_transform(Vector2.ZERO)

static func _pencil(ui):
	ui.draw_set_transform(Vector2(1362,146),.15)
	ui.rect(7,6,19,326,Color("02120f66"))
	ui.rect(0,0,18,310,Color("ad6026"))
	ui.rect(0,0,13,310,Color("eca238"))
	ui.rect(0,0,4,310,Color("ffe590"))
	ui.rect(0,0,18,20,Color("be6450"))
	ui.rect(0,20,18,18,Color("81908b"))
	for y in [20,23,33,36]: ui.rect(0,y,18,1,ui.paper)
	ui.draw_colored_polygon(PackedVector2Array([Vector2(0,310),Vector2(18,310),Vector2(9,346)]),Color("efcea1"))
	ui.draw_colored_polygon(PackedVector2Array([Vector2(6,334),Vector2(12,334),Vector2(9,346)]),Color("282724"))
	ui.draw_set_transform(Vector2.ZERO)

static func draw(ui,j):
	var note=j.record
	var driver=note.get("coordinator",ui.game.player.identity.first_name())
	ui.rect(0,0,1440,900,DESK)
	ui.rect(87,92,55,4,GOLD)
	ui.txt("GAZA CITY    /    STORY COMPLETE",162,101,19,GOLD,ui.bold)
	ui.txt("COFFEE",81,262,123,ui.paper,ui.title)
	ui.txt("FOR TWO",81,376,123,ui.paper,ui.title)
	ui.txt("Dima turns the notebook around.",89,459,26,Color("b1cdc4"))
	ui.txt("“You wrote down everyone else’s",89,523,31,ui.paper,ui.bold)
	ui.txt("name. Where’s yours?”",89,562,31,ui.paper,ui.bold)
	_notebook(ui,note,driver)
	_pencil(ui)
	_cup(ui,Vector2(1210,644),.48,147.,Color("195876"))
	_cup(ui,Vector2(682,739),2.6,112.,SEA)
	ui.btn("ticket_explore","Explore mode",89,676,427,65,true)
	ui.btn("ticket_menu","Main menu",89,752,206,61)
	ui.btn("ticket_sources","Field notes",307,752,209,61)
