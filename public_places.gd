extends RefCounted

# A short-lived builder. Small fittings join the block's existing prop mesh,
# so a whole quay or a reading room adds no per-object rendering work.
const UP=Vector3.UP
const STEEL=Color("343f41")
const CHALK=Color("eee9d9")
const HONEY=Color("b88952")
const OAK=Color("765037")
const GLASS=Color(.19,.32,.37,.1)
var b
var wartime

func _init(block,war):
	b=block
	wartime=war

func panel(p,u,v,tint,n=UP):
	b.quad(b.props,p-u-v,p+u-v,p+u+v,p-u+v,tint,1,1,n)

func luminous(p,u,v,tint,normal):
	# Lamps share a position/normal/colour-only surface with the street lights.
	b.lamps.set_normal(normal)
	b.lamps.set_color(tint)
	for vertex in [p-u-v,p+u-v,p+u+v,p-u-v,p+u+v,p-u+v]:
		b.lamps.add_vertex(vertex)

func band(p,inner,outer,tint,count=32):
	for i in count:
		var a=Vector3(cos(i*TAU/count),0,sin(i*TAU/count))
		var c=Vector3(cos((i+1)*TAU/count),0,sin((i+1)*TAU/count))
		b.quad(b.props,p+a*inner,p+a*outer,p+c*outer,p+c*inner,tint)

func skiff(p,x,z,paint,cabin):
	# A narrow transom, flared sides and a raised stem. The gunwale and
	# hull share each section's sheer line, including through the bow.
	var sections=[Vector3(-3,.76,.76),Vector3(-1.6,.79,1.04),Vector3(1,.82,1.1),Vector3(2.5,.95,.65),Vector3(3.35,1.17,.03)]
	for s in [-1,1]:
		var last
		var keel
		for point in sections:
			var top=p+x*point.x+UP*point.y+z*point.z*s
			var base=p+x*point.x*.89-UP*.28+z*point.z*s*.68
			if last!=null:
				var n=(top-last).cross(UP).normalized()*s
				b.quad(b.props,keel,base,top,last,paint,1,1,n)
				var rail=z*s*.025
				b.quad(b.props,last+rail,top+rail,top+rail-UP*.15,last+rail-UP*.15,CHALK,1,1,n)
				b.quad(b.props,last+rail,last-rail*5,top-rail*5,top+rail,HONEY)
			last=top
			keel=base
	b.slab(p-x*2.88+UP*.34,x*.08,UP*.42,z*.73,paint)
	b.slab(p-x*.36+UP*.2,x*2.42,UP*.12,z*.7,OAK)
	if b.distant: return
	for j in [-1,1]:
		b.slab(p+x*j*1.68+UP*.69,x*.21,UP*.06,z*.94,HONEY)
		b.slab(p+x*j*1.25+UP*.6+z*1.06,x*.13,UP*.27,z*.13,Color("263033"))
	if cabin:
		b.slab(p+UP*1.16,x*.96,UP*.55,z*.8,CHALK)
		b.slab(p+UP*1.58,x*.98,UP*.26,z*.82,GLASS)
		b.slab(p+UP*1.91,x*1.13,UP*.08,z*.93,paint)
		for j in [-1,0,1]:
			b.slab(p+x*j*.95+UP*1.59,x*.044,UP*.31,z*.84,CHALK)
	b.slab(p-x*1.38+UP*2.16,x*.032,UP*1.88,z*.032,STEEL)
	panel(p+x*.42+UP*2.4,UP*1.56-x*1.8,x*.018,STEEL,z)
	panel(p-x*1.02+UP*3.72,x*.35,UP*.19,paint,z)

func harbour(p,x,z):
	# The walkable pier narrows at its tip. Put the market on the wide
	# shoulder, keep the approach open and moor the boats beyond the surf.
	var edge=p-z*3.35
	b.slab(edge-x*3+UP*.035,x*6.35,UP*.065,z*1.43,Color("948771"))
	b.slab(edge-x*3-z*1.28+UP*.14,x*6.36,UP*.10,z*.18,Color("cec5b1"))
	for j in 5:
		var boat=p+x*(j*8.6-16)+z*[-18.,-10.,-14.,-11.,-21.][j]
		var d=x.rotated(UP,[.69,-.32,.19,.63,-.52][j])
		var paint=[Color("246081"),Color("146a72"),Color("a03b2b"),Color("28659a"),Color("ca8c25")][j]
		skiff(boat,d,d.cross(UP),paint,j%2==0)
	# Beacon at the outer end of a separate breakwater.
	var beacon=p-x*24-z*39
	b.slab(beacon-x*12+UP*.36,x*15,UP*.62,z*2.5,Color("8a867c"))
	b.ring_band(beacon,1.1,.9,8.5,CHALK,12,.69)
	b.ring_band(beacon,.86,5.6,6.6,Color("ae4631"),12,.81)
	b.drum(beacon+UP*8.5,1.22,.28,STEEL,12)
	b.ring_band(beacon,.74,8.77,10.05,GLASS,12)
	b.ring_band(beacon,1.,10.04,10.8,Color("ae4631"),12,.09)
	if b.distant: return
	for j in 8:
		var side=Vector3(cos(j*TAU/8),0,sin(j*TAU/8))
		b.slab(beacon+side*.78+UP*9.39,x*.04,UP*.67,z*.04,STEEL)
		panel(beacon+side*.74+UP*9.45,side.cross(UP)*.25,UP*.16,Color("ffe7b0"),side)
	for j in 4:
		var bollard=edge+x*(j*3.9-8.8)-z*.89+UP*.10
		b.drum(bollard,.15,.44,STEEL,8)
		b.drum(bollard+UP*.4,.23,.09,STEEL,8)
		for k in 3:
			b.ring_band(bollard,.29,.02+k*.064,.073+k*.064,HONEY,10)
	for j in 3:
		var crate=edge-x*(5.2+j*1.18)+z*.71+UP*.10
		for layer in [2,3,1][j]:
			var base=crate+UP*layer*.39
			b.slab(base+UP*.18,x*.5,UP*.17,z*.34,Color("36636e") if j!=1 else Color("896740"))
			for rail in 3:
				b.slab(base+UP*(rail*.139+.049),x*.53,UP*.046,z*.37,Color("548b99") if j!=1 else HONEY)
	b.prop_collider(edge-x*6.38+z*.71,x,.74,1.24,3.43)

func goal(p,x,z):
	for side in [-1,1]:
		var post=p+z*side*3.66
		b.slab(post+UP*1.22,x*.062,UP*1.22,z*.062,CHALK)
		b.prop_collider(post,x,.13,2.44,.13)
		b.slab(post+x*.85+UP*.03,x*.91,UP*.03,z*.045,CHALK)
	b.slab(p+UP*2.44,x*.062,UP*.062,z*3.72,CHALK)
	# Net: a sloped back and a clear mouth.
	var c=p+x*.87+UP*1.22
	var slope=UP*1.22-x*.87
	for i in 25:
		panel(c+z*(i-12)*.305,z*.012,slope,CHALK,-x)
	for i in 10:
		panel(c+slope*(i/4.5-1),z*3.66,UP*.014,CHALK,-x)
	# Add only the back plane to the block collision soup.
	var a=p+x*1.74-z*3.66
	var d=p-z*3.66+UP*2.44
	b.collision.append_array(PackedVector3Array([a,d,d+z*7.32,a,d+z*7.32,a+z*7.32]))

func stadium(p,x,z,mark):
	var small=mark.name.begins_with("Yarmouk")
	var length=40. if small else 49.
	var width=30. if small else 31.
	var white=Color("b6ac8f") if wartime else CHALK
	var tint=Color("8b8166") if wartime else Color("638747")
	var grass=p+UP*.08
	for j in 12:
		panel(grass+x*(j-5.5)*length/6,x*length/12,z*width,tint.darkened(.054*(j%2)))
	var stripe=grass+UP*.012
	if not b.distant:
		band(stripe,9.07,9.22,white,48)
		panel(stripe,x*.06,z*width,white)
		band(stripe+UP*.005,.01,.23,white,12)
	for s in [-1,1]:
		var end=stripe+x*s*(length-.06)
		panel(end,x*.06,z*width,white)
		panel(stripe+z*s*(width-.06),x*length,z*.06,white)
		if not b.distant:
			goal(end,x*s,z)
			band(end-x*s*11.,.01,.22,white,12)
			for box in [Vector2(5.5,9.16),Vector2(16.5,20.16)]:
				panel(end-x*s*box.x,x*.06,z*box.y,white)
				for e in [-1,1]:
					panel(end-x*s*box.x*.5+z*box.y*e,x*box.x*.5,z*.06,white)
		for e in [-1,1]:
			# Split stands leave a walkable central aisle on both sides.
			var run=length*.37
			var front=p+z*s*(width+2.5)+x*e*(run+2.2)
			var team=Color("266080") if small else Color("985343")
			for step in 6:
				var row=front+z*s*step*.86
				var h=.46*(step+1)
				b.slab(row+UP*h*.5,x*run,UP*h*.5,z*.43,Color("9d978b"))
				if b.distant: continue
				for section in [-1,1]:
					var seat=row+x*section*run*.5+UP*(h+.16)
					var tint_seat=team if step!=3 and step!=4 else CHALK
					b.slab(seat,x*(run*.5-.52),UP*.14,z*.24,tint_seat)
					panel(seat+UP*.27+z*s*.22,x*(run*.5-.52),UP*.18,tint_seat,-z*s)
			b.prop_collider(front+z*s*2.15,x,5.16,3.,run*2)
			var mast=p+z*s*(width+6)+x*e*length*.86
			b.slab(mast+UP*11,x*.15,UP*11,z*.15,STEEL)
			b.prop_collider(mast,x,.32,22,.32)
			var face=mast+UP*22
			b.slab(face,x*1.67,UP*.84,z*.22,STEEL)
			for j in 4:
				for k in 2:
					var light=face+x*(j-1.5)*.8+UP*(k-.5)*.8-z*s*.23
					luminous(light,x*.34,UP*.34,Color(.94,.97,1,.6),-z*s)
	if wartime:
		# The two axes and the arrival path stay open between shelters.
		var rand=RandomNumberGenerator.new()
		rand.seed=hash(mark.name)
		var arrival=Vector3(mark.entrance[0],0,mark.entrance[1])
		for gx in range(-8,9):
			for gz in range(-5,6):
				if gx==0 or gz==0 or abs(gx)*5.6>length-2 or rand.randf()<.25: continue
				var t=p+x*gx*5.6+z*gz*5.4+Vector3(rand.randf_range(-.6,.6),0,rand.randf_range(-.6,.6))
				if t.distance_to(arrival)<4.: continue
				var cloth=[Color("e9e6dc"),Color("4f7fa8"),Color("c9c2b0"),Color("7c8f9a")][rand.randi()%4]
				var ridge=t+UP*1.7
				for s in [-1,1]:
					var l=t-x*1.6+z*s*1.4
					var r=t+x*1.6+z*s*1.4
					b.quad(b.ruin,l,r,ridge+x*1.6,ridge-x*1.6,cloth,1,1,(UP+z*s).normalized())
					b.collision.append_array(PackedVector3Array([l,r,ridge+x*1.6,l,ridge+x*1.6,ridge-x*1.6]))
	return p+z*(width+1.25)+x*4.5

func bench(p,x,z):
	for side in [-1,1]:
		b.slab(p+x*side*.81+UP*.28,x*.07,UP*.28,z*.27,STEEL)
		b.slab(p+x*side*.81+UP*.72+z*.22,x*.05,UP*.31,z*.045,STEEL)
	for j in 3:
		b.slab(p+z*(j-1)*.18+UP*.55,x*1.14,UP*.04,z*.082,OAK)
		b.slab(p+z*.255+UP*(.67+j*.157),x*1.14,UP*.067,z*.037,HONEY)
	b.prop_collider(p,x,.55,1.05,2.28)

func square(p,x,z,mark):
	var memorial=mark.name.begins_with("Unknown")
	var paving=p+UP*.069
	var brick=Color("948771")
	panel(paving,x*14,z*9,brick)
	band(paving+UP*.007,2.25,2.72,CHALK)
	band(paving+UP*.007,6.8,7.2,Color("773c30"))
	band(paving+UP*.007,7.25,7.46,CHALK)
	if memorial:
		# A stone memorial, formal planting beds and two shaded walks.
		b.drum(p,2.2,.5,Color("d8d0bd"),8)
		b.drum(p+UP*.5,1.6,.5,Color("cfc6b2"),8)
		b.ring_band(p,.78,1.,8.5,CHALK,4,.25)
		b.drum(p+UP*8.46,.26,.17,HONEY,4)
		for s in [-1,1]:
			for e in [-1,1]:
				var bed=p+x*e*11+z*s*7
				b.slab(bed+UP*.17,x*6,UP*.17,z*1.2,CHALK)
				b.slab(bed+UP*.35,x*5.87,UP*.03,z*1.07,Color("688042"))
				b.prop_collider(bed,x,2.4,.38,12.)
				if b.distant: continue
				for j in [-1,0,1]:
					b.add_tree(bed+x*j*4.4,true,(j+2)*e,.91+.11*j)
	else:
		# A shaded market kiosk and stalls on the edges of the square.
		b.drum(p,2.15,.42,CHALK,12)
		b.drum(p+UP*.42,1.94,.37,Color("296258"),12)
		b.drum(p+UP*.79,2.08,.12,HONEY,12)
		for j in 8:
			var u=Vector3(cos(j*TAU/8),0,sin(j*TAU/8))
			b.slab(p+u*1.7+UP*2.04,x*.085,UP*1.21,z*.085,OAK)
		b.ring_band(p,2.65,3.15,3.42,HONEY,8)
		b.ring_band(p,2.7,3.42,4.52,Color("28574e"),8,.14)
		b.drum(p+UP*4.49,.14,.33,HONEY)
		if not b.distant:
			for s in [-1,1]:
				for e in [-1,1]:
					b.garden(p+x*s*13.+z*e*4.+UP*.077,z,x*s,0)
				b.add_tree(p+x*s*6+z*8,true,float(s),.88)
	# Cover the full height of the plinth to prevent camera clipping.
	b.prop_collider(p,x,4.12,1.,4.12)
	if not b.distant:
		for s in [-1,1]:
			bench(p+x*s*8.6,z,x*s)
			bench(p+z*s*8.3,x,z*s)
	return p+z*5.-x*2.7

func cemetery(p,x,z):
	panel(p+UP*.069,x*30,z*20,Color("72884e"))
	var sandstone=Color("d6cdb9")
	var walk=Color("bcaa83")
	panel(p+UP*.077,x*30,z*1.69,walk)
	panel(p+UP*.079,x*2.3,z*20,walk)
	for s in [-1,1]:
		for e in [-1,1]:
			# The two walks continue all the way through four real gates.
			var end=p+x*s*30+z*e*11.45
			var side=p+z*s*20+x*e*16.45
			for span in [[end,z,x,8.55],[side,x,z,13.55]]:
				b.slab(span[0]+UP*.55,span[1]*span[3],UP*.55,span[2]*.17,sandstone)
				b.slab(span[0]+UP*1.14,span[1]*span[3],UP*.06,span[2]*.24,CHALK)
				b.prop_collider(span[0],span[1],.38,1.2,span[3]*2)
			var jamb=p+x*s*30+z*e*2.94
			b.slab(jamb+UP*1.18,x*.36,UP*1.18,z*.36,sandstone)
			b.slab(jamb+UP*2.42,x*.44,UP*.1,z*.44,CHALK)
			if not b.distant: b.add_tree(p+x*s*27.+z*e*17.3,false,float(s*e),1.04)
	var memorial=p+x*20+z*9.5
	b.slab(memorial+UP*.4,x*1.4,UP*.4,z*1.4,Color("e3ddd0"))
	b.slab(memorial+UP*4.,x*.2,UP*3.2,z*.2,CHALK)
	b.slab(memorial+UP*5.6,x*.2,UP*.2,z*1.2,CHALK)
	b.prop_collider(memorial,x,2.8,7.2,2.8)
	if not b.distant:
		var arrival=p+Vector3.BACK*6
		for gx in range(-12,13):
			if abs(gx)<2: continue
			for gz in range(-6,7):
				if gz==0: continue
				var base=p+x*gx*2.2+z*gz*2.6
				if base.distance_to(memorial)<3. or base.distance_to(arrival)<3.: continue
				b.slab(base+UP*.43,x*.3,UP*.43,z*.08,CHALK)
				panel(base+UP*.56+z*.085,x*.13,UP*.042,Color("cfc9bd"),z)
				# One standing face per marker joins the block collider.
				var a=base-x*.3
				var c=base+x*.3
				b.collision.append_array(PackedVector3Array([a,c,c+UP*.87,a,c+UP*.87,a+UP*.87]))
	return p-x*29.-z*4.3

# Public buildings use their mapped polygons, never a rectangular room
# that can protrude through the exterior of a narrower wing.
const CEILING=4.18

func accent(mark):
	match mark.kind:
		"hospital": return Color("337d83") if "Children" not in mark.name else Color("529aa5")
		"university": return Color("265c59") if mark.name.begins_with("Islamic") else Color("38507b")
		"cultural": return Color("8c4535") if mark.name.begins_with("Rashad") else Color("93724f")
	return Color("855e36")

func portal(p,x,z,w,mark,stone):
	var trim=accent(mark)
	var post=Color("c4ab80") if stone else Color("dbdacf")
	for s in [-1,1]:
		var edge=p+x*s*w*.5
		b.slab(edge+UP*1.52+z*.04,x*.093,UP*1.54,z*.135,post)
		b.slab(edge+UP*.23+z*.04,x*.142,UP*.24,z*.151,trim)
		var leaf=edge-x*s*.062-z*.55+UP*1.38
		b.slab(leaf,x*.037,UP*1.38,z*.54,trim)
		b.slab(leaf+UP*.27,x*.045,UP*.9,z*.465,OAK if stone else GLASS)
		b.slab(leaf-x*s*.077-z*.41-UP*.19,x*.036,UP*.209,z*.026,HONEY)
		if not stone:
			b.slab(edge+x*s*.34+UP*3.23+z*.28,x*.086,UP*.11,z*.58,STEEL)
	if stone:
		b.slab(p+UP*3.72+z*.12,x*2.15,UP*.11,z*.23,post)
		b.sign_label(p+z*.202,z,mark,3.246)
	else:
		b.slab(p+UP*3.49+z*.55,x*2.41,UP*.071,z*.68,trim)
		panel(p+UP*3.41+z*.55,x*2.41,z*.68,CHALK,-UP)
		b.sign_label(p+z*1.12,z,mark,3.11)

func frontage(a,c,x,z,height,mark,entrance):
	var span=a.distance_to(c)*.5
	if span<1.6: return
	var trim=accent(mark)
	var mid=(a+c)*.5
	b.slab(mid+z*.082+UP*(height-.15),x*span,UP*.15,z*.143,trim)
	if b.distant: return
	# Brise-soleil along long elevations, with deeper entry bays.
	for j in range(1,roundi(height/3.4)):
		var h=j*3.4-.146
		if entrance and j==1: continue
		var shade=mid+UP*h+z*.109
		b.slab(shade,x*span,UP*.067,z*.2,Color("d8ceb6"))
		panel(shade-UP*.068,x*span,z*.20,trim,-UP)
	var bays=maxi(1,roundi(span/1.65))
	for k in range(1,bays):
		var dx=span*(k*2./bays-1.)
		if entrance and abs(dx)<2.5: continue
		b.slab(mid+x*dx+UP*height*.5+z*.05,x*.112,UP*height*.5,z*.181,Color("d6cfbf"))

func lining(a,c,x,z,mark):
	var span=a.distance_to(c)*.5
	if span<.12: return
	var trim=accent(mark)
	var base=(a+c)*.5+z*.025
	panel(base+UP*2.14,x*span,UP*2.14,Color("ece5cf"),z)
	panel(base+UP*.68+z*.009,x*span,UP*.68,trim.lightened(.41),z)
	panel(base+UP*1.32+z*.018,x*span,UP*.061,trim,z)
	panel(base+UP*.18+z*.021,x*span,UP*.11,STEEL,z)
	var bays=int(span/2.5)
	for k in bays:
		var w=base+x*span*((k+.5)*2/bays-1.)+UP*2.48+z*.047
		panel(w,x*1.34,UP*.965,trim,z)
		panel(w+z*.011,x*1.274,UP*.887,GLASS,z)
		for j in [-1,1]:
			panel(w+z*.019+x*j*.433,x*.028,UP*.913,CHALK,z)
		panel(w+z*.022+UP*.38,x*1.28,UP*.029,CHALK,z)
		b.slab(w-UP*.97,x*1.41,UP*.057,z*.123,CHALK)

func reception(p,x,z,trim):
	b.slab(p+UP*.57,x*1.49,UP*.57,z*.51,trim)
	b.slab(p+UP*1.16,x*1.57,UP*.051,z*.581,Color("caa675"))
	panel(p+UP*.66+z*.523,x*1.05,UP*.21,CHALK,z)
	for j in range(4):
		panel(p+x*(j-1.5)*.49+UP*.66+z*.532,x*.147,UP*.047,trim,z)
	b.slab(p+UP*1.382,x*.098,UP*.20,z*.052,STEEL)
	b.slab(p+UP*1.614,x*.44,UP*.257,z*.067,STEEL)
	b.slab(p+UP*1.655+z*.069,x*.102,UP*.053,z*.017,GLASS)
	for j in 3:
		b.slab(p-x*.92+UP*(1.243+j*.055),x*.195,UP*.026,z*.151,CHALK if j%2==0 else HONEY)
	b.prop_collider(p,z,3.14,1.22,1.16)

func waiting(p,x,z,trim,children):
	b.slab(p+UP*.376,x*1.22,UP*.062,z*.106,STEEL)
	for s in [-1,1]:
		b.slab(p+x*.87*s+UP*.2,x*.044,UP*.2,z*.251,STEEL)
	for j in 4:
		var pad=p+x*(j-1.5)*.61
		var tint=[trim,Color("d88e50"),Color("709d8c"),Color("dabd6c")][j] if children else trim
		b.slab(pad+UP*.46,x*.283,UP*.058,z*.276,tint)
		b.slab(pad+UP*.76-z*.244,x*.283,UP*.278,z*.052,tint)
	b.prop_collider(p,z,2.4,1.04,.59)

func stacks(p,x,z,tint):
	var offset=absi(hash(p))%19
	b.slab(p+UP*.98-z*.22,x*1.34,UP*.98,z*.043,OAK)
	for s in [-1,1]:
		b.slab(p+x*s*1.32+UP*.98,x*.051,UP*.98,z*.298,HONEY)
	for shelf in 5:
		var base=p+UP*(.144+shelf*.45)
		b.slab(base,x*1.32,UP*.038,z*.285,HONEY)
		if shelf==4: continue
		# Grouped spines share the shelf's backing. Two triangles per book.
		for j in 18:
			if (j+offset+shelf*5)%11==0: continue
			var h=.107+.057*abs(sin(j*.73+shelf*1.7+offset))
			var spine=[tint,Color("904e3b"),CHALK,Color("48545b"),Color("ce9c57")][(j+shelf*7+offset)%5]
			panel(base+x*(j-8.5)*.14+UP*(h+.036)+z*.189,x*.063,UP*h,spine,z)
	b.prop_collider(p,z,2.74,1.96,.6)

func study(p,x,z):
	b.slab(p+UP*.795,x*1.389,UP*.056,z*.615,HONEY)
	for s in [-1,1]:
		b.slab(p+x*s*1.195+UP*.398,x*.061,UP*.398,z*.531,OAK)
		var page=p+x*s*.54+UP*.855
		for j in [-1,1]:
			panel(page+x*j*.154,x*.15,z*.197,CHALK)
			for k in 5:
				panel(page+x*j*.154+UP*.005+z*(k-2)*.049,x*.117,z*.007,OAK)
		var chair=p+x*s*.72+z*.859
		b.slab(chair+UP*.235,x*.248,UP*.235,z*.239,OAK)
		b.slab(chair+UP*.677+z*.222,x*.248,UP*.209,z*.046,OAK)
	b.prop_collider(p+z*.247,z,2.77,.88,1.722)

func exhibit(p,x,z,tint,index):
	var colour=[tint,Color("315b58"),Color("a25e31"),Color("495370")][absi(hash(p))%4]
	if index%2==0:
		# Glazed pottery vessels on stepped display bases.
		b.slab(p+UP*.45,x*.78,UP*.45,z*.52,tint)
		b.slab(p+UP*.922,x*.83,UP*.042,z*.57,CHALK)
		for j in [-1,1]:
			var vase=p+x*j*.336+UP*.963
			var glaze=Color(.16,.42,.41,.19) if j==1 else Color("b76b48")
			var neck=.57+.13*j*cos(index*1.9)
			b.ring_band(vase,.112,0,.29,glaze,10,.237)
			b.ring_band(vase,.237,.29,neck,glaze,10,.097)
			b.ring_band(vase,.097,neck,neck+.126,glaze,10,.117)
			b.ring_band(vase,.116,neck+.116,neck+.155,HONEY,10)
		b.prop_collider(p,z,1.66,1.1,1.14)
	else:
		# Woven hangings with a repeated diamond border.
		b.slab(p+UP*1.376,x*1.41,UP*1.376,z*.095,OAK)
		panel(p+UP*1.5+z*.104,x*1.312,UP*1.12,CHALK,z)
		var center=p+UP*1.56+z*.115
		panel(center,x*1.17,UP*.896,colour,z)
		for j in range(-2,3):
			for k in range(-1,2):
				var motif=center+x*j*.44+UP*k*.527+z*.012
				panel(motif,(x+UP)*.097,(x-UP)*.097,CHALK if (j+k)%2 else HONEY,z)
				if (index+j)%3: panel(motif+z*.011,(x+UP)*.056,(x-UP)*.056,colour,z)
		b.prop_collider(p,z,2.82,2.74,.19)

func hall(points,triangles,mark,p,x,z,inside):
	var trim=accent(mark)
	b.props.set_normal(-UP)
	b.props.set_color(Color("ebe5d5"))
	for j in triangles:
		var v=points[j]
		v.y=CEILING
		b.props.add_vertex(v)
	var start=p
	start.y=.03
	var count=0
	for row in 14:
		for dx in [-3.61,3.61,-10.3,10.3]:
			# Leave a four metre central aisle. The inset test includes the
			# side edges of each piece to fit angled and concave footprints.
			var at=start+x*dx-z*(4.8+row*5.36)
			if not inside.call(at) or not inside.call(at-x*1.53) or not inside.call(at+x*1.53): continue
			if count>=28: return
			var ceiling=at+UP*(CEILING-.12)
			b.slab(ceiling,x*1.18,UP*.045,z*.329,STEEL)
			for s in [-1,1]:
				luminous(ceiling-UP*.055+z*s*.134,x*1.084,z*.092,Color("fff0da"),-UP)
			# A contrasting trim reads as a path from the main doorway.
			panel(at-x*signf(dx)*2.1+UP*.014,x*.038,z*1.9,trim)
			if row==0 and dx==-3.61:
				reception(at,x,z,trim)
			elif mark.kind=="hospital":
				waiting(at,x,z,trim,"Children" in mark.name)
			elif mark.kind=="university":
				if (dx<0)==(row%2==0): study(at,x,z)
				else: stacks(at,x,z,trim)
			else:
				exhibit(at,x,z,trim,row+int(dx<0))
			count+=1

func carpets(points,at,x,z):
	# Intersect each border with the actual inner wall polyline. A concave
	# prayer hall can produce more than one short rug in the same row.
	var high=0.
	var low=0.
	for point in points:
		var depth=z.dot(point-at)
		high=maxf(high,depth)
		low=minf(low,depth)
	for row in range(floori(low/1.39),ceili(high/1.39)):
		var origin=at+z*(row*1.39+.73)
		origin.y=.046
		var cuts=[]
		for j in points.size():
			var a=points[j-1]-origin
			var c=points[j]-origin
			if (a.dot(z)>0)==(c.dot(z)>0): continue
			cuts.append(x.dot(a.lerp(c,-a.dot(z)/(c-a).dot(z))))
		cuts.sort()
		for j in range(1,cuts.size(),2):
			var half=(cuts[j]-cuts[j-1])*.5-.3
			if half<.26: continue
			var p=origin+x*(cuts[j]+cuts[j-1])*.5
			panel(p,x*half,z*.047,Color("d4b264"))
			panel(p-z*.118,x*half,z*.019,Color("eac888"))
			for k in range(1,int(half*2/1.28)):
				panel(p+x*(1.28*k-half)-z*.22,(x+z)*.054,(x-z)*.054,HONEY)

func pews(at,x,z,inside):
	# Keep the nave and the door in line. The mapped nave turns into a
	# side wing, so test the row ends too.
	at.y=.04
	for row in 11:
		for side in [-1,1]:
			var p=at-z*(5.2+row*1.49)+x*side*2.83
			if not inside.call(p) or not inside.call(p+x*side*1.25): continue
			b.slab(p+UP*.45,x*1.19,UP*.05,z*.255,OAK)
			b.slab(p+UP*.77+z*.22,x*1.19,UP*.30,z*.041,OAK)
			for e in [-1,1]:
				b.slab(p+x*e*1.11+UP*.323,x*.054,UP*.33,z*.26,HONEY)
			b.prop_collider(p,z,2.38,1.05,.55)
	var altar=at-z*23.
	if not inside.call(altar): return
	b.slab(altar+UP*.54,x*1.4,UP*.54,z*.48,CHALK)
	b.slab(altar+UP*1.075,x*1.5,UP*.062,z*.53,HONEY)
	b.prop_collider(altar,z,3.,1.14,1.06)
	var cross=altar-z*.86
	b.slab(cross+UP*2.36,x*.115,UP*2.36,z*.089,OAK)
	b.slab(cross+UP*3.48,x*1.25,UP*.107,z*.11,OAK)
	b.prop_collider(cross,z,.23,4.7,.18)
	for s in [-1,1]:
		b.drum(altar+x*s*1.14+UP*1.128,.074,.37,CHALK,8)

func courtyard(center,x,z,inside):
	# Tiled basin surrounded by low cushioned diwans.
	if inside.call(center):
		b.drum(center,1.28,.422,Color("d1b993"),12)
		band(center+UP*.51,1.01,1.28,Color("418082"),12)
		band(center+UP*.514,.23,1.02,GLASS,12)
		b.drum(center+UP*.51,.264,.49,CHALK,8)
		b.drum(center+UP*.99,.42,.094,Color("418082"),12)
		b.prop_collider(center,z,2.36,.62,2.36)
	for side in [-1,1]:
		for v in [x*side,z*side]:
			var u=v.cross(UP)
			var p=center+v*4.44
			if not inside.call(p) or not inside.call(p-u*1.62) or not inside.call(p+u*1.62): continue
			b.slab(p+UP*.192,u*1.6,UP*.185,v*.427,OAK)
			b.slab(p+UP*.69+v*.39,u*1.6,UP*.352,v*.078,OAK)
			b.prop_collider(p,u,.89,1.,3.2)
			for j in [-1,0,1]:
				var seat=p+u*j*1.04
				var cloth=Color("80503c") if j else Color("497771")
				b.slab(seat+UP*.407,u*.502,UP*.094,v*.391,cloth)
				b.slab(seat+UP*.743+v*.277,u*.491,UP*.276,v*.111,cloth)
				for k in [-1,0,1]:
					panel(seat+UP*.742+v*.157+u*k*.282,(u+UP)*.062,(u-UP)*.062,HONEY,-v)
			var table=p-v*1.42
			if inside.call(table):
				b.drum(table,.41,.275,OAK,8)
				b.drum(table+UP*.367,.541,.052,HONEY,8)
				b.prop_collider(table,u,.91,.47,.91)
