extends RefCounted

# Small vector drawings in the field journal. All coordinates are local to the paper.
const INK=Color("2d403d")
const GREEN=Color("657454")
const GOLD=Color("d4a84e")
const BLUE=Color("507b89")
const PAPER=Color("ede6cc")
const RED=Color("a6533c")
var page

func line(points,color=INK,width=2.2):
	var path=PackedVector2Array()
	for i in range(0,points.size(),2):
		path.append(Vector2(points[i],points[i+1]))
	page.draw_polyline(path,color,width,true)

func patch(points,tint):
	var ring=PackedVector2Array()
	for i in range(0,points.size(),2):
		ring.append(Vector2(points[i],points[i+1]))
	page.draw_colored_polygon(ring,tint)
	ring.append(ring[0])
	page.draw_polyline(ring,INK,2.1,true)

func disc(x,y,r,tint):
	page.draw_circle(Vector2(x,y),r,tint,true,-1,true)
	page.draw_arc(Vector2(x,y),r,0,TAU,36,INK,2,true)

func leaf(p,tip,width,tint):
	var normal=p.direction_to(tip).orthogonal()*width
	var mid=p.lerp(tip,.5)
	var points=PackedVector2Array([p,mid+normal,tip,mid-normal])
	page.draw_colored_polygon(points,tint)
	page.draw_line(p,tip,INK,1.3,true)

func stem(olive):
	line([-77,81,-38,29,4,-21,48,-61,86,-82],INK,3)
	for i in 5:
		var p=Vector2(-53+i*27,49-i*29)
		for s in [-1,1]:
			var v=Vector2(1,s*.6).rotated(-.82+(.6*s))
			var tip=p+v*(69-i*4)
			leaf(p,tip,9 if olive else 16,GREEN.lightened(i*.035))
		if olive:
			disc(p.x-6,p.y-18,8,INK)
			disc(p.x+14,p.y+5,9,Color("63623b"))
		elif i<3:
			disc(p.x+18,p.y+12,14,Color("455c38"))

func draw(canvas,index,center):
	page=canvas
	page.draw_set_transform(center,-.09,Vector2.ONE*1.12)
	match index:
		0: # A transistor radio.
			line([-58,-36,39,-112],INK,3)
			disc(39,-112,3,INK)
			patch([-91,-48,90,-48,90,54,-91,54],BLUE)
			patch([-80,-36,78,-36,78,-10,-80,-10],PAPER)
			for i in 26:
				line([-74+i*6,-33,-74+i*6,-27+(5 if i%5==0 else 0)],INK,1.25)
			line([28,-33,28,-14],RED,3)
			for i in 6:
				line([-78,i*7,-4,i*7],INK,2.7)
			disc(24,18,14,GOLD)
			disc(62,18,14,PAPER)
			line([24,18,33,11])
			line([62,18,55,9])
		1: # Thread and needle.
			patch([-49,-52,32,-52,32,55,-49,55],BLUE)
			for y in range(-48,54,6):
				line([-47,y,30,y+4],PAPER,1)
			for y in [-62,49]:
				patch([-61,y,44,y,44,y+13,-61,y+13],GOLD)
			line([32,19,65,41,69,67,48,84,7,78,-60,92,-94,79,-89,58],BLUE,3)
			line([-89,75,-61,-59],INK,3)
			disc(-86,61,3,PAPER)
		2: # Ladder and fresh figs.
			for x in [-71,-23]:
				line([x,81,x+46,-97],INK,6)
			for i in 6:
				line([-66+i*7,62-i*28,-19+i*7,62-i*28],GREEN,4)
			for i in 2:
				var x=12+44*i
				patch([x,10,x+12,35,x+22,50,x+18,69,x,76,x-17,68,x-21,52,x-7,35],GREEN)
				leaf(Vector2(x,15),Vector2(x+34,-21),9,GREEN)
		3: # A pocket camera.
			patch([-91,-39,-44,-39,-34,-58,22,-58,34,-39,89,-39,89,58,-91,58],INK)
			patch([-90,-36,87,-36,87,-10,-90,-10],Color("c4bca1"))
			disc(0,10,42,PAPER)
			disc(0,10,35,INK)
			disc(0,10,23,BLUE)
			disc(-8,2,7,PAPER)
			disc(66,-23,7,RED)
			line([-24,-47,15,-47],PAPER,5)
		4: # Two bus tickets tucked into a notebook.
			patch([-61,-79,55,-79,55,87,-61,87],GREEN)
			line([-48,-76,-48,86],PAPER,2)
			patch([-32,-55,37,-55,37,-20,-32,-20],PAPER)
			line([-22,-37,27,-37],INK,2)
			for i in 2:
				var y=4+i*33
				patch([-14,y,87,y-12,90,y+11,-11,y+23],GOLD if i==0 else RED)
				for k in 4:
					line([57,y-4+k*5,58,y-2+k*5],PAPER,2)
				line([-4,y+9,43,y+4],INK,1.5)
		5: stem(false)
		6: # Keys tied with red ribbon.
			for i in 2:
				var x=-36+72*i
				disc(x,-38,24,GOLD)
				disc(x,-38,13,PAPER)
				patch([x-6,-15,x+6,-15,x+6,44,x+22,44,x+22,54,x+12,54,x+12,63,x+22,63,x+22,76,x-6,76],GOLD)
			line([-37,-43,-6,-82,35,-43],RED,6)
			line([-64,-79,-13,-82,50,-96],RED,5)
		7: stem(true)
		8: # A kite with paper bows.
			patch([-65,-30,-7,-100,55,-30,3,43],GOLD)
			patch([-65,-30,-7,-100,-5,-30],RED)
			patch([-5,-30,55,-30,3,43],BLUE)
			line([-7,-100,3,43,29,55,66,54,79,73,71,90],INK,2)
			for v in [Vector2(22,52),Vector2(55,54),Vector2(80,76)]:
				line([v.x-7,v.y-7,v.x+7,v.y+7],RED,7)
		9: # Dispatch book.
			patch([-70,-86,43,-86,43,78,-70,78],PAPER)
			for y in range(-67,70,19):
				line([-59,y,27,y],BLUE,1.5)
				disc(-68,y,4,INK)
			line([-40,-84,-40,76],RED,1.5)
			patch([70,-76,87,-73,62,54,49,71,53,48],GOLD)
			line([56,42,63,43],INK,3)
	page.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	page=null
