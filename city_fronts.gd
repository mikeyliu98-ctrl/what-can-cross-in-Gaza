extends RefCounted

# A continuous palette across tile boundaries. These are artistic neighbourhood
# references, not survey data. Use the same centres the player sees on the map.
const Souq=preload("res://souq.gd")
const UP=Vector3.UP
const SHOP_LABELS=["مخبز الحارة","مكتبة","خضار وفواكه","حلويات","خياطة","بقالة"]
# Plaster, canvas, trim, proportion of palms among existing street trees.
const STYLES={
	"The harbour":[Color("d4d7cc"),Color("22687b"),Color("b66338"),.85],
	"Al-Shati":[Color("9fb5bd"),Color("2e5988"),Color("609696"),.70],
	"Sheikh Radwan":[Color("cec397"),Color("576b39"),Color("7d3e50"),.24],
	"Rimal":[Color("f1e3cf"),Color("326961"),Color("94573e"),.60],
	"City centre":[Color("a8a298"),Color("236048"),Color("b99149"),.48],
	"Old City":[Color("d3b27e"),Color("923e31"),Color("53745b"),.32],
	"Shuja’iyya":[Color("bf8970"),Color("a34232"),Color("ae7741"),.32],
	"Zeitoun":[Color("acaf84"),Color("586535"),Color("886237"),.11],
	"Tel al-Hawa":[Color("e1d5bc"),Color("c48c32"),Color("386675"),.68],
	"Eastern streets":[Color("c59f77"),Color("8f5239"),Color("345864"),.24],
}
static var districts=load_districts()

static func load_districts():
	var centres={}
	for walk in JSON.parse_string(FileAccess.get_file_as_string("res://data/walks.json")):
		if STYLES.has(walk[0]):
			centres[Vector2(walk[1],walk[2])]=STYLES[walk[0]]
	return centres

static func style_at(point):
	var nearest=INF
	var style=STYLES["City centre"]
	for centre in districts:
		var distance=point.distance_squared_to(centre)
		if distance<nearest:
			nearest=distance
			style=districts[centre]
	return style

# Small details share the block's 40 m culling cells. Avoid extra nodes, light
# sources, colliders and random rolls in the stream that places street objects.
static func panel(block,at,across,up,n,tint):
	block.quad(block.props,at-across-up,at+across-up,at+across+up,at-across+up,tint,1,1,n)

static func canopy(block,mid,d,n,width,shade,shop):
	var start=mid+UP*2.88
	var span=d*minf(4.,width*.42)
	var reach=n*1.35-UP*.28
	var lip=start+reach
	var thread=shade.lerp(Color("f2ddae"),.67)
	var bands=16 if shop>=0 else 10
	var brow=(UP+n*.2074).normalized()
	for i in bands:
		var a=start+span*(2.*i/bands-1.)
		var b=start+span*(2.*(i+1)/bands-1.)
		var colour=shade if i%2 else thread
		block.quad(block.props,a,b,b+reach,a+reach,colour,1,1,brow)
		var flap=a+reach-UP*.15
		block.quad(block.props,a+reach,b+reach,b+reach-UP*.15,flap,colour*.82,1,1,n)
	# Support arms sit under the fabric. The sign hangs at the outer edge so
	# projecting balconies can no longer hide it from the pavement.
	for s in [-1,1]:
		var anchor=start+span*.93*s-UP*.58
		var end=lip+span*.93*s-UP*.046
		block.quad(block.props,anchor,end,end+UP*.044,anchor+UP*.044,Color("3c3b35"),1,1,d*s)
	if shop<0: return
	var face=lip+n*.053-UP*.076
	var board=d*1.66
	block.slab(face,board,UP*.285,n*.052,shade.darkened(.46))
	for s in [-1,1]:
		panel(block,face+n*.058+UP*.253*s,board,UP*.012,n,Color("dfbd79"))
	var label=Label3D.new()
	label.font=preload("res://fonts/NotoSansArabic-Regular.ttf")
	label.font_size=68
	label.pixel_size=.0058
	label.outline_size=0
	label.double_sided=false
	label.modulate=Color("f9ebce")
	label.text=SHOP_LABELS[shop]
	label.position=face+n*.071
	label.rotation.y=atan2(n.x,n.z)
	label.visibility_range_end=57
	block.add_child(label)

static func house(block,threshold,d,n,cell,accent,variant):
	# A narrow mosaic frieze over a porch, and an intercom on the jamb.
	# Leave the full width of the moving doors free.
	var header=threshold+UP*2.42+n*.094
	var span=d*cell*.29
	panel(block,header,span,UP*.083,n,accent)
	var tile=d*.051
	for j in range(-3,4):
		var c=header+span*(j*.26)+n*.009
		block.quad(block.props,c-tile,c+UP*.054,c+tile,c-UP*.054,Color("ebdebd"),1,1,n)
	var bell=threshold-d*(cell*.332)+UP*1.31+n*.103
	block.slab(bell,d*.081,UP*.141,n*.06,Color("675f51"))
	panel(block,bell+n*.066+UP*.055,d*.06,UP*.051,n,Color("282c27"))
	panel(block,bell+n*.066-UP*.064,d*.041,UP*.022,n,Color("c5afa1"))
	if variant%3!=0:
		var planter=threshold+d*cell*.36+n*.25+UP*.035
		block.ornaments.place(Souq.CLAY_POT,planter,n,Color.WHITE,Vector3.ONE*(.71+.075*(variant%5)))

static func display(block,base,d,n,accent,trade):
	# One shallow shop cabinet in a neighbouring bay. Shelves are inset
	# behind the front trim, with enough relief to read from either side.
	var back=base+n*.14
	var shelf=back+n*.127
	var span=d*.84
	var timber=Color("98633e")
	var rail=accent.lightened(.13)
	# A solid base supports the case in open bays and at shuttered stalls.
	block.slab(shelf+UP*.384,span,UP*.384,n*.129,accent.darkened(.22))
	for s in [-1,1]:
		var field=shelf+span*.49*s+n*.14
		panel(block,field+UP*.39,d*.359,UP*.27,n,rail)
		panel(block,field+UP*.39+n*.009,d*.331,UP*.246,n,accent)
		panel(block,field+UP*.553+n*.018,d*.076,UP*.018,n,Color("d4b77a"))
	panel(block,back+UP*1.43,span,UP*.66,n,Color("302921"))
	for s in [-1,1]:
		var post=shelf+span*s
		panel(block,post+UP*1.43,n*.13,UP*.66,d*s,accent)
		panel(block,post+n*.13+UP*1.43,d*.033,UP*.66,n,rail)
	for h in [.77,1.43,2.09]:
		var at=shelf+UP*h
		panel(block,at,span,n*.13,UP,timber)
		panel(block,at+n*.13,span,UP*.041,n,rail)
	# The signs, goods and interiors all use the same trade index.
	for row in 2:
		var at=shelf+UP*(.78+.66*row)
		match trade:
			0: # Stacks of flatbread.
				for k in [-1,0,1]:
					var pile=at+d*k*.51
					for j in 3+(k+row)%2:
						var loaf=pile+UP*(.043+j*.084)
						panel(block,loaf+n*.10,d*(.22-.011*j),UP*.039,n,Color("da964b").lightened(.07*j))
						panel(block,loaf+UP*.039,d*(.22-.011*j),n*.10,UP,Color("f1bd76"))
			1,5: # Book spines or tins with paper bands.
				var count=13 if trade==1 else 8
				var step=1.56/count
				for j in count:
					var item=at+d*step*(j-(count-1)*.5)+n*.088
					var height=.19+.04*((j*5+row)%3) if trade==1 else .185
					var paint=[Color("ad603c"),accent,Color("b39453"),Color("46705b"),Color("d1b386")][(j+row*3)%5]
					panel(block,item+UP*height,d*step*.46,UP*height,n,paint)
					panel(block,item+UP*.13+n*.008,d*step*.38,UP*(.018 if trade==1 else .054),n,Color("f0dfc2"))
			2,3: # Fruit trays and small pyramids of pastries.
				for k in [-1,0,1]:
					var tint=[Color("b9472d"),Color("d5912e"),Color("8eaa43")][(k+row+1)%3] if trade==2 else Color("d1a353")
					block.ornaments.place(Souq.FRUIT,at+d*.52*k+UP*.026,n,tint,Vector3(.84,1.06 if trade==2 else .57,.59))
			4: # Fabric samples hanging from two rails.
				for k in range(-2,3):
					var tint=[Color("d19339"),accent,Color("ae4b47"),Color("e4dcc7"),Color("366084")][(k+row+2)%5]
					block.ornaments.place(Souq.CLOTH,at+d*.31*k+UP*.63,n,tint,Vector3(.28,.44+.06*((k+2)%3),1.))

static func pennant(block,base,d,n,accent):
	# Twin brackets fix two-sided woven banners to existing lamp posts.
	var top=base+UP*4.92
	var left=top+n*.165
	var right=top+n*.97
	var end=UP*1.67
	var linen=Color("f0d7a1")
	for row in [top,top-end]:
		block.slab(row+n*.53,d*.027,UP*.023,n*.57,Color("4a4638"))
	block.quad(block.props,left,right,right-end,left-end,accent,1,1,d)
	for s in [-1,1]:
		var centre=top+n*.57+d*.009*s
		for h in [.11,.18,1.49,1.56]:
			panel(block,centre-UP*h,n*.4,UP*.018,d*s,linen)
		var c=centre-UP*.83
		block.quad(block.props,c-n*.28,c+UP*.44,c+n*.28,c-UP*.44,linen,1,1,d*s)
		c+=d*.008*s
		block.quad(block.props,c-n*.177,c+UP*.306,c+n*.177,c-UP*.306,accent,1,1,d*s)

# Narrow grass blades taper to one point. Group them in the opaque
# street mesh and halve the triangle count of each existing tuft.
static func blade(mesh,root,width,tip,tint):
	mesh.set_normal(UP)
	mesh.set_color(tint)
	mesh.add_vertex(root-width)
	mesh.add_vertex(root+width)
	mesh.add_vertex(tip)

static func verge(block,start,end,d,n,span,war):
	# A few clumps at the back edge of the pavement catch low sunlight
	# without a transparent card or an extra draw. Keep the kerb clear.
	var roll=RandomNumberGenerator.new()
	roll.seed=hash(start)+181
	var base=(start+n+UP*.005)
	var last=(end+n+UP*.005)
	block.quad(block.contact,base,last,last+n*.42,base+n*.42,Color.WHITE)
	for i in mini(3,1+int(span/13.)):
		var p=start+d*roll.randf_range(1.3,span-1.3)+n*1.19
		var clump=roll.randf_range(.12,.28)
		var green=Color("908257") if war else Color("626834")
		for j in 6:
			var drift=roll.randf_range(-.74,.74)
			var root=p+d*drift+n*roll.randf_range(-.17,.19)-UP*.046
			var leaf=UP*clump*(1.22-absf(drift))+d*roll.randf_range(-.13,.14)+n*roll.randf_range(-.12,.12)
			var tint=green.lerp(Color("b7a45e"),roll.randf_range(.0,.85))
			blade(block.props,root,d*.052,root+leaf,tint)
			blade(block.props,root,n*.048,root+leaf*.81+n*.11,tint*.83)

static func tree_bed(block,p,d,n,war):
	# A shallow cut in the paving and grasses sheltering at the trunk. Keep
	# the entire bed within the existing path and leave the collider alone.
	var rim=p+UP*.012
	panel(block,rim,d*.56,n*.54,UP,Color("90816a"))
	panel(block,rim+UP*.009,d*.51,n*.49,UP,Color("57432f"))
	if war: return
	var roll=RandomNumberGenerator.new()
	roll.seed=hash(p)
	for i in 12:
		var v=(d*cos(i*2.4)+n*sin(i*2.4))
		var root=(rim+UP*.018)+v*roll.randf_range(.29,.42)
		var blade=UP*roll.randf_range(.18,.46)+v*.19
		var clump=Color("657234").lightened(roll.randf_range(.0,.13))
		block.quad(block.props,root-d*.06,root+d*.06,root+blade+d*.02,root+blade,clump,1,1,(v+UP).normalized())
		block.quad(block.props,root-n*.05,root+n*.05,root+blade*.67-v*.25,root+blade*.65-v*.26,clump*.83)

static func tea(block,table,d,n):
	for j in [-1,1]:
		var place=table+d*.19*j+n*.071
		# Saucer, amber glass, lighter rim and a spoon.
		for k in 6:
			var a=d*cos(k*TAU/6.)+n*sin(k*TAU/6.)
			var b=d*cos((k+1)*TAU/6.)+n*sin((k+1)*TAU/6.)
			block.quad(block.props,place,place+a*.083,place+b*.083,place,Color("d8d1b3"))
			var lip=place+UP*.111
			block.quad(block.props,place+a*.026,place+b*.026,lip+b*.041,lip+a*.041,Color("873f1700"),1,1,a)
			block.quad(block.props,lip+a*.041,lip+b*.041,lip+b*.041+UP*.014,lip+a*.041+UP*.014,Color("cedad400"),1,1,a)
			block.quad(block.props,lip,lip+a*.041,lip+b*.041,lip,Color("49231800"))
		panel(block,place+d*.091+UP*.01,n*.087,d*.009,UP,Color("a4a39c"))

# A raked screen, inset glazing, narrow pillars and door mirrors. Both light
# commercial vehicles use the street shader's reflective glass channel.
static func cab(block,p,d,s,paint,length,width,rise,rake,panes):
	var trim=Color("25292b")
	var glass=Color("31444c00")
	var sill=p+d*length
	var top=sill+UP*rise-d*rake
	var back=p-d*length
	var crown=back+UP*rise+d*.06
	var roof_width=width-.087
	var nose=(d*rise+UP*rake).normalized()
	block.quad(block.props,sill-s*width,sill+s*width,top+s*roof_width,top-s*roof_width,glass,1,1,nose)
	block.quad(block.props,back-s*width,back+s*width,crown+s*roof_width,crown-s*roof_width,glass*.8,1,1,-d)
	block.slab((top+crown)*.5+UP*.034,d*(length-.5*rake),UP*.044,s*(roof_width+.034),paint)
	for j in [-1,1]:
		var side=s*j
		var sw=side*width
		var rw=side*roof_width
		block.quad(block.props,sill+sw,back+sw,crown+rw,top+rw,glass*.88,1,1,side)
		for k in panes+1:
			var u=float(k)/panes
			var low=back.lerp(sill,u)+sw+side*.014
			var high=crown.lerp(top,u)+rw+side*.014
			var left=d*(.097 if k==panes else .039)
			var right=d*(.10 if k==0 else .039)
			block.quad(block.props,low-left,low+right,high+right,high-left,paint if k==0 or k==panes else trim,1,1,side)
		var lower=sill+sw
		block.slab(lower-d*.21+UP*.055+side*.04,d*.088,UP*.073,side*.123,trim)
		panel(block,lower-d*.302+UP*.058+side*.073,side*.069,UP*.049,-d,glass.lightened(.31))
		block.slab(p+side*(width+.02),d*length,UP*.019,side*.024,trim)
		# Thin rubber seals on the windscreen and the rear quarter.
		for pair in [[sill,top,.033],[back,crown,-.043]]:
			var a=pair[0]+sw+d*pair[2]
			var b=pair[1]+rw+d*pair[2]
			block.quad(block.props,a,a-side*.079,b-side*.079,b,paint,1,1,d*signf(pair[2]))

static func grille(block,p,d,s,span):
	panel(block,p,s*span,UP*.136,d,Color("282b29"))
	for j in [-1,0,1]:
		panel(block,p+UP*.081*j+d*.012,s*span,UP*.014,d,Color("8a8b7f"))
	panel(block,p+d*.019,s*.068,UP*.055,d,Color("b1aca1"))

static func shop_door(block,p,d,n,cell):
	# Echo the hinged leaves on the other side of the threshold. On a
	# modelled open bay the two sidelights still show the shop behind them.
	var span=clampf(cell*.247,.57,.97)
	var paint=Color("2d514f")
	var brass=Color("ceab6c")
	for j in [-1,1]:
		var leaf=p+d*(span*.5*j)+n*.06
		panel(block,leaf+UP*1.275,d*(span*.5-.006),UP*1.275,n,paint.darkened(.19))
		for k in 3:
			var field=leaf+n*.009+UP*(.435+k*.83)
			panel(block,field,d*span*.42,UP*.36,n,paint.lightened(.09))
			panel(block,field+n*.01,d*span*.355,UP*.302,n,paint)
		var jamb=p+d*(span*j)+n*.067
		block.slab(jamb+UP*1.275,d*.042,UP*1.275,n*.049,paint)
		block.slab(p+d*.113*j+UP*1.16+n*.129,d*.023,UP*.123,n*.054,brass)
		var lintel=jamb+d*(cell*.44-span)*.5*j
		panel(block,lintel+UP*.30,d*(cell*.44-span)*.5,UP*.295,n,paint)
		panel(block,lintel+UP*2.35,d*(cell*.44-span)*.5,UP*.025,n,paint)

static func vehicle_wheel(block,hub,d,s):
	var tyre=Color("242427")
	var steel=Color("99958c")
	var outer=hub+s*.136
	for k in 14:
		var a=d*cos(k*TAU/14)+UP*sin(k*TAU/14)
		var b=d*cos((k+1)*TAU/14)+UP*sin((k+1)*TAU/14)
		block.quad(block.props,hub+a*.34,hub+b*.34,outer+b*.34,outer+a*.34,tyre,1,1,(a+b).normalized())
		block.quad(block.props,outer+a*.34,outer+b*.34,outer+b*.181,outer+a*.181,tyre,1,1,s)
		block.quad(block.props,outer+a*.181,outer+b*.181,outer+s*.04,outer+s*.04,steel,1,1,s)
		if k%2:
			var c=outer+(a+b)*.062+s*.021
			panel(block,c,d*.018,UP*.018,s,tyre)
	panel(block,outer+s*.042,d*.043,UP*.043,s,steel.darkened(.4))

static func quiet_road(a,b):
	# Keep strings of party flags and civic banners off roads passing
	# through the Gaza War Cemetery and its grounds.
	const CEMETERY=Vector2(2109.,-199.6)
	var near=Geometry2D.get_closest_point_to_segment(CEMETERY,Vector2(a.x,a.z),Vector2(b.x,b.z))
	return near.distance_squared_to(CEMETERY)<45.*45.

static func can_park(doors,p,d,s):
	# tools/streets.py clears footprints. Also leave room for a person
	# facing each actual doorway, including the later infill buildings.
	# Consider a van plus a player's capsule and a few cm of clearance.
	var sector=Vector2i((Vector2(p.x,p.z)/8.).floor())
	for x in range(sector.x-1,sector.x+2):
		for z in range(sector.y-1,sector.y+2):
			var key=Vector2i(x,z)
			if not doors.has(key): continue
			for door in doors[key]:
				var delta=door[0]+door[1]*.78-p
				if absf(delta.dot(d))<2.68 and absf(delta.dot(s))<1.32:
					return false
	return true
