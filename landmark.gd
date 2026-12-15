extends "res://architecture.gd"

# Historical interpretations are streamed with their host tile. Doors use
# the same transform as the travel pin and the masonry, including rotation.
static var sites=JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json"))
var site
var half
var front
var high

static func approach(data,offset):
	var angle=deg_to_rad(data.yaw)
	var side=Vector2(cos(angle),-sin(angle))
	var shift=side*(-1.33 if offset>1. else -.83) if data.id=="church" else Vector2.ZERO
	return Vector2(data.x,data.z)+shift+Vector2(sin(angle),cos(angle))*(data.depth*.5+offset)

func collider(p,w,h,d):
	if low: return
	var shape=CollisionShape3D.new()
	shape.position=p
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(w,h,d)
	add_child(shape)

# Wartime state of each landmark as reported from late 2023 (UNESCO damage
# assessments and press reports): the Omari Mosque, Hammam al-Samra and Qasr
# al-Basha largely destroyed, the Qaisariya market and Sayed Hashim Mosque
# damaged, and St Porphyrius standing beside its collapsed hall. The value
# is the height in metres where the broken walls end (0 keeps the building
# standing, scorched and dusted).
const RUIN_HEIGHT={"omari":4.2,"bath":2.0,"palace":5.2,"market":3.0,"hashim":5.6,"church":0.0}
var ruined=false

func build(data,distant,trees,war=false):
	site=data
	ruined=war
	low=distant
	position=Vector3(data.x,0,data.z)
	rotation.y=deg_to_rad(data.yaw)
	half=data.width*.5
	front=data.depth*.5
	high={"church":9.2,"bath":4.3,"palace":9.8,"omari":8.7,"market":5.6,"hashim":6.7}[data.id]
	begin()
	var main=Y*(high*.5-.05)
	var tint=Color("c2ae91") if data.id in ["palace","church"] else STONE
	box(main,data.width,high+.1,data.depth,tint,BLOCK)
	collider(main,data.width,high+.1,data.depth)
	box(Y*high,data.width+.38,.28,data.depth+.38,TRIM)
	box(Y*(high+.26),data.width,.34,data.depth,tint,BLOCK)
	box(Y*.36,data.width+.17,.78,data.depth+.17,SHALE,BLOCK)
	var count=floori(data.depth/5)
	for sign_side in [-1,1]:
		for i in count:
			var p=X*sign_side*half+Z*(data.depth*(i+.5)/count-front)
			if data.id!="market":
				window(p+Y*high*.65,1.05,high*.21,-Z*sign_side,data.id!="palace")
			if data.id in ["church","omari"]:
				box(p+Z*(front/count)+Y*high*.39,.85,high*.78,1.03,tint,BLOCK)
				box(p+Z*(front/count)+Y*high*.78,1.05,.28,1.16,TRIM)
		for j in [-1,1]:
			box(X*sign_side*(half-.24)+Z*j*(front-.25)+main,.7,high,.74,TRIM,BLOCK)
	var entry=Z*front
	match data.id:
		"omari": omari(entry)
		"church": church(entry)
		"palace": palace(entry,trees)
		"bath": bath(entry)
		"market": market(entry)
		"hashim": hashim(entry)
	if not low and not ruined:
		for j in [-1,1]:
			var arm=entry+X*j*minf(half-.35,3.38)+Y*(3.28 if data.id=="bath" else 4.12)
			beam(arm,arm+Z*.83,.066,IRON,BRASS)
			beam(arm-Y*.4,arm+Z*.56,.045,IRON,BRASS)
			lamp(arm+Z*.77,.26)
		var plaque_x=0. if data.id in ["market","bath","hashim"] else minf(half-2.05,3.8)
		if data.id=="omari": plaque_x=6.9
		if data.id=="palace": plaque_x=3.12
		var plaque_y={"market":5.06,"bath":3.92,"hashim":5.48}.get(data.id,2.14)
		plaque(data.arabic,entry+Vector3(plaque_x,plaque_y,.48),3.7)
		forecourt(entry)
	var view=bake()
	if ruined:
		var broken=view.material_override.duplicate()
		broken.set_shader_parameter("ruin",RUIN_HEIGHT[data.id])
		broken.set_shader_parameter("ruin_seed",float(hash(data.id)%97))
		broken.set_shader_parameter("scorched",true)
		view.material_override=broken

func forecourt(entry):
	var reach={"palace":14.,"omari":12.,"hashim":6.,"bath":3.4,"market":4.3,"church":8.}[site.id]
	var w=minf(site.width,18.3)
	box(entry+Z*reach*.5,w,.06,reach,Color("baa88f"),TILE)
	for i in [-1,1]:
		for j in [0.,.27]:
			var edge=entry+Z*reach*.5+X*(w*.5-.2-j)*i
			box(edge+Y*.031,.13,.017,reach,SHALE,TILE)
		var pot=entry+X*i*minf(4.95,w*.5-.95)+Z*(1.13 if site.id!="church" else 3.94)
		planter(pot,1.12 if i>0 else .86,site.id!="market")
		collider(pot+Y*.35,.88,.69,.88)
		if w>=12.:
			var seat=entry+X*i*(w*.5-1.42)+Z*2.29
			box(seat+Y*.51,2.38,.14,.67,TRIM,MARBLE)
			for s in [-1,1]: box(seat+X*.85*s+Y*.27,.33,.54,.6,SHALE,BLOCK)
			collider(seat+Y*.28,2.38,.56,.67)
			var bush=entry+X*i*(w*.5-.97)+Z*(reach-.84)
			planter(bush,.8,true)
			collider(bush+Y*.32,.75,.66,.75)
	# Distinct runs of dressed blocks along the front cornice.
	var pieces=ceili(site.width/.74)
	for j in pieces:
		var top=entry+X*((j+.5)/pieces-.5)*site.width+Y*(high-.31)
		box(top,site.width/pieces-.018,.24,.41,TRIM.darkened((j%3)*.035))
		if site.id in ["hashim","omari"]: box(top-Y*.21,.19,.22,.33,TRIM)

func tower(p,base_height,tiers):
	box(p+Y*base_height*.5,4.2,base_height,4.2,STONE,BLOCK)
	box(p+Y*base_height,4.62,.35,4.62,TRIM)
	for j in 4:
		var n=Z.rotated(Y,j*PI*.5)
		window(p+n*2.1+Y*(base_height-2.9),.67,1.54,Y.cross(n))
	var top=p+Y*base_height
	for level in tiers:
		var r=2.06-.135*level
		drum(top,r,3.25,STONE,BLOCK,8)
		drum(top,r+.16,.23,TRIM,0,8)
		if not low:
			for j in 8:
				var n=Z.rotated(Y,j*PI*.25)
				var field=top+n*(r*.924)
				var side=Y.cross(n)
				solid(field+Y*1.56,side*.33,Y*.77,n*.03,SHALE)
				arch(field+Y*2.33+n*.08,.33,.43,.105,.1,TRIM,side,SHALE)
		top+=Y*3.25
	drum(top,1.55,1.3,TRIM,0,16,2.46)
	top+=Y*1.3
	drum(top,2.55,.24,SHALE,0,16)
	drum(top+Y*.24,1.38,4.,WOOD,TIMBER,12)
	for i in 24:
		var n=Z.rotated(Y,i*TAU/24.)
		var rail=top+n*2.38
		beam(rail,rail+Y*1.25,.1,IRON)
		if i%2==0:
			beam(top+n*1.69,top+n*1.69+Y*4.1,.105,WOOD)
			solid(top+n*1.35+Y*2.55,Y.cross(n)*.21,Y*.85,n*.055,Color("79bb9b"),LIGHT)
	drum(top+Y*1.2,2.46,.126,IRON,0,24,2.46,false)
	drum(top+Y*4.,1.98,.45,Color("466752"),BRASS,16,1.48)
	dome(top+Y*4.4,1.46,2.3,Color("4c6959"),BRASS)
	drum(top+Y*6.6,.057,1.64,GOLD,BRASS,8)
	for i in 12:
		var a=lerpf(.72,TAU-.72,i/12.)
		var b=lerpf(.72,TAU-.72,(i+1)/12.)
		var c=top+Y*8.64
		beam(c+Vector3(sin(a),cos(a),0)*.59,c+Vector3(sin(b),cos(b),0)*.59,.105,GOLD,BRASS)

func arcade(p,count,span,h,side=X,domes=false):
	for i in range(count+1):
		var foot=p+side*(i-count*.5)*span
		column(foot,h,.34)
		collider(foot+Y*h*.5,.68,h,.68)
		if i<count:
			var center=foot+side*span*.5+Y*h
			arch(center,span*.5-.16,span*.49,.32,.78,TRIM,side,null,false,0,.03 if site.id=="omari" else .38,STONE)
			if domes: dome(center+Y*span*.51-side.cross(Y)*2.1,span*.46,1.45,TRIM)

func omari(entry):
	box(Y*10.,10.8,4.4,site.depth,STONE,BLOCK)
	for i in [-1,1]:
		solid(Y*13.02+X*i*2.65,Vector3(2.78,-.9*i,0),Y*.19,Z*(front+.34),Color("8b8b7f"))
		box(entry+X*5.25*i+Y*5.44,.95,10.9,.94,TRIM,BLOCK)
		window(entry+X*i*8.9+Y*4.22,1.38,3.)
	portal(entry,1.65,3.2)
	for j in 3:
		arch(entry+Y*3.2+Z*(.37+j*.09),2.09+j*.245,2.31+j*.245,.19,.52,TRIM)
		for i in [-1,1]: column(entry+X*i*(2.18+j*.245)+Z*(.47+j*.1),3.2,.118)
	var center=entry+Y*9.36+Z*.22
	for j in 36:
		var a=Vector3(cos(j*TAU/36.),sin(j*TAU/36.),0)
		var b=Vector3(cos((j+1)*TAU/36.),sin((j+1)*TAU/36.),0)
		face(center,center+b*1.12,center+a*1.12,center,GLASS,PANE)
		face(center+a*1.12,center+b*1.12,center+b*1.44,center+a*1.44,TRIM,MARBLE)
		face(center+a*1.44,center+b*1.44,center+b*1.55,center+a*1.55,SHALE)
	for j in 8:
		beam(center+Z*.12,center+Z*.12+Vector3(cos(j*PI*.25),sin(j*PI*.25),0)*1.12,.07,TRIM)
	tower(Vector3(-half+1.6,0,front-6.1),15.,4)
	# Courtyard on the north side of the prayer hall.
	var court=-X*(half+11.)
	box(court,22.,.065,39.,Color("dbcdb2"),TILE)
	arcade(court-X*7.9+Z*.2,6,5.7,3.1,-Z)
	box(court-X*9.55+Y*6.0,4.1,.39,35.,TRIM)
	box(court-X*11.+Y*3,1.,6.,35.,STONE,BLOCK)
	collider(court-X*11.+Y*3,1.,6.,35.)
	for i in [-1,1]:
		arcade(court+Z*16.8*i,4,5.4,3.1,X*i)
		box(court+Z*15.*i+Y*5.98,22.,.34,4.1,TRIM)

func church(entry):
	portal(entry,1.03,2.54)
	arcade(entry+Z*2.61,2,4.02,3.02)
	box(entry+Y*5.22+Z*1.31,9.3,.31,3.2,TRIM)
	for i in [-1,1]:
		window(entry+X*i*2.45+Y*7.04,.81,1.6)
		solid(Y*9.85+X*i*2.26,Vector3(2.36,-.66*i,0),Y*.17,Z*(front+.3),SHALE)
	var base=Vector3(-2.39,9.48,front-2.05)
	box(base+Y*.58,3.18,1.4,3.18,STONE,BLOCK)
	for i in [-1,1]:
		for j in [-1,1]: box(base+Vector3(i*1.29,2.46,j*1.29),.52,3.18,.52,TRIM,BLOCK)
		arch(base+Z*i*1.55+Y*3.16,1.05,.91,.33,.55,TRIM,X*i)
		arch(base+X*i*1.55+Y*3.16,1.05,.91,.33,.55,TRIM,-Z*i)
	drum(base+Y*1.66,.72,1.27,GOLD,BRASS,16,.33)
	box(base+Y*4.36,3.48,.33,3.48,TRIM)
	dome(base+Y*4.48,1.46,1.27,SHALE)
	box(base+Y*6.66,.135,2.35,.135,GOLD,BRASS)
	box(base+Y*7.,1.38,.14,.14,GOLD,BRASS)

func lion_relief(p,sign_side):
	# A pair of small facing lions, the Baybars emblem, in shallow relief.
	var outline=PackedVector2Array([Vector2(-.88,.24),Vector2(-.72,.43),Vector2(-.29,.34),Vector2(.19,.43),Vector2(.39,.66),Vector2(.46,.79),Vector2(.55,.7),Vector2(.76,.71),Vector2(.88,.52),Vector2(1.,.4),Vector2(.9,.26),Vector2(.68,.27),Vector2(.55,.15),Vector2(.54,-.22),Vector2(.8,-.25),Vector2(.77,-.36),Vector2(.33,-.36),Vector2(.24,-.05),Vector2(-.26,-.04),Vector2(-.45,-.2),Vector2(-.21,-.27),Vector2(-.22,-.37),Vector2(-.75,-.37),Vector2(-.77,-.23),Vector2(-.6,.01)])
	var triangles=Geometry2D.triangulate_polygon(outline)
	var pts=[]
	for v in outline: pts.append(p+Vector3(v.x*sign_side,v.y,0)*.71)
	for i in range(0,triangles.size(),3):
		var a=pts[triangles[i]]
		face(a,pts[triangles[i+1]],pts[triangles[i+2]],a,TRIM)
	for j in pts.size():
		var a=pts[j-1]
		var b=pts[j]
		face(a,b,b-Z*.1,a-Z*.1,STONE)
	beam(p-X*sign_side*.52+Y*.19,p-X*sign_side*.81+Y*.55,.069,TRIM)
	beam(p-X*sign_side*.81+Y*.55,p-X*sign_side*.51+Y*.73,.069,TRIM)

func palace(entry,trees):
	portal(entry,1.48,2.72,true)
	box(entry+Y*5.34,site.width+.29,.3,.62,TRIM)
	box(entry+Y*6.79+Z*.16,3.54,1.63,.32,SHALE,BLOCK)
	for i in [-1,1]:
		lion_relief(entry+Y*6.65-X*.79*i+Z*.42,i)
		box(entry+Y*(6.79+.86*i)+Z*.32,3.74,.19,.19,TRIM,INLAY)
	for s in [-1,1]:
		for j in [2.4,4.62]:
			window(entry+X*s*j+Y*7.14,1.22,2.06,X,false)
			box(entry+X*s*j+Vector3(0,8.48,.13),1.69,.45,.32,TRIM,INLAY)
		window(entry+X*s*5.25+Y*2.31,1.01,1.62)
	for i in 10: box(entry+Vector3(i*1.43-6.42,9.43,.17),.43,.46,.54,TRIM)
	var wing=entry-X*13.6+Z*2.5
	box(wing+Y*4.41,9.4,8.87,14.,STONE,BLOCK)
	collider(wing+Y*4.41,9.4,8.87,14.)
	box(wing+Y*8.99,9.81,.32,14.4,TRIM)
	for i in [-1,1]:
		window(wing+X*4.7+Z*i*3.85+Y*6.3,1.45,1.98,-Z,false)
		window(wing+Z*7.+X*i*1.53+Y*6.3,1.4,2.,X,false)
		var palm=entry+X*i*5.72+Z*7.1
		drum(palm,1.13,.37,TRIM,BLOCK,12)
		drum(palm+Y*.37,.91,.09,Color("435b36"),0,12)
		var plant=MeshInstance3D.new()
		plant.mesh=trees[1 if i<0 else 0]
		plant.position=palm
		add_child(plant)
		collider(palm+Y*.2,1.63,.43,1.63)
	var gate=entry+Z*14.
	for i in [-1,1]:
		box(gate+Vector3(i*5.8,2,0),7.3,4,.83,STONE,BLOCK)
		collider(gate+Vector3(i*5.8,2,0),7.3,4,.83)
		column(gate+X*2.2*i,3.1,.27)
	arch(gate+Y*3.1+Z*.52,2.,2.34,.4,1.03,TRIM,X,null,true)
	for j in [-1,1]:
		var hinge=gate+X*j*2.05
		for k in range(10):
			var bar=hinge-Z*(k*.196)
			box(bar+Y*1.58,.075,3.18,.047,IRON,BRASS)
		for y in [.23,1.08,2.86]: box(hinge+Y*y-Z*.91,.091,.092,1.96,IRON,BRASS)

func bath(entry):
	portal(entry,1.1,1.99,true)
	for i in [-1,1]:
		for j in [3.8,6.7]:
			window(entry+X*i*j+Y*2.62,.68,.77)
		for j in [-1,1]: dome(Vector3(i*6.45,high+.35,j*4.6),2.62,1.81,Color("ab9479"))
	var crown=Y*(high+.35)
	drum(crown,4.98,1.,STONE,BLOCK,16)
	dome(crown+Y,4.96,3.45,TRIM)
	for i in 16:
		var n=Z.rotated(Y,i*PI/8.)
		drum(crown+n*2.61+Y*3.82,.21,.23,GLASS,PANE,8)

func market(entry):
	portal(entry,1.99,2.11,true)
	portal(-entry,1.99,2.11,true,-X)
	for i in [-1,1]:
		var shopfront=entry+X*i*2.85
		box(shopfront+Y*1.52+Z*.13,.68,2.94,.27,WOOD,TIMBER)
		for y in range(9): box(shopfront+Y*(.3+y*.3)+Z*.28,.69,.048,.06,TRIM)
		box(shopfront+Y*3.13+Z*.5,1.33,.16,1.16,Color("486356"))
		box(shopfront+Y*3.+Z*1.05,1.33,.28,.09,Color("486356"))
	for i in [-1,1]:
		column(entry+X*i*3.29+Z*.29,4.91,.29)
		for j in 6:
			var p=Z*(j*6.9-17.25)+X*2.4*i
			dome(p+Y*6.,1.54,.79,TRIM)
	box(Y*6.52,2.1,1.16,site.depth-.5,SHALE,BLOCK)

func hashim(entry):
	portal(entry,1.92,2.84,true)
	for s in [-1,1]:
		for j in range(1,4):
			var p=entry+X*(j*4.+.72)*s
			window(p+Y*3.16,1.5,2.2)
			dome(p-Z*2.38+Y*7.,2.01,1.32,TRIM)
	var crown=Vector3(-half+5.,high,-front+5.)
	drum(crown,4.46,2.,STONE,BLOCK,16)
	dome(crown+Y*2.,4.46,4.,TRIM)
	tower(Vector3(half-3.,0,front-5.),11.,3)
