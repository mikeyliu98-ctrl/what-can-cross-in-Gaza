extends RefCounted

# Truck cab, in millimetres. Assemble trim once per driving camera.
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const SEAL=Color("141a1d")
const RUBBER=Color("242d31")
const SLATE=Color("445259")
const STONE=Color("858b87")
const PAINT=Color("dad7c8")
const SILVER=Color("8b9396a4")
const CHROME=Color("d4d7cf72")
const EDGE=Color("59686c")
const LIGHT=Color("d4ecdd11")
const ORANGE=Color("f0995311")
const BLUE=Color("1370a3")
const RIM=204.
const HAND_Y=59.
const WRIST=Vector3(231,9,38)
const CENTER=Vector3(-65,-314,-530)
const TACH=Vector3(-215,-276,-712)
const SPEED=Vector3(39,-276,-712)
const DISPLAY=Vector3(-88,-246,-709)
const MIRROR=Vector3(142,314,-552)

static func surround(m):
	# A-pillars, windshield seals, a fabric-lined sun visor and roof rails.
	for s in [-1,1]:
		var top=Vector3(s*735,575,-791)
		var base=Vector3(s*1088,-304,-872)
		for strip in [[-60,12,SEAL],[-46,16,RUBBER],[-30,17,PAINT],[0,30,STONE],[27,14,SLATE],[42,8,SEAL]]:
			var d=X*s*strip[0]
			m.tube([top+d,base+d],strip[1],strip[2],10)
		var hi=top.lerp(base,.30)+Z*106
		var lo=top.lerp(base,.60)+Z*106
		m.tube([hi-Z*115,hi-Z*18,hi,lo,lo-Z*18,lo-Z*115],[18,16,14,14,16,18],RUBBER,10)
		for p in [hi,lo]:
			m.oval(p-Z*71,Vector3(23,29,25),EDGE)
			m.oval(p-Z*57,Vector3(11,10,7),SEAL)
		m.panel(Vector3(s*442,540,-766),833,130,21,30,SEAL,s*.023)
		m.panel(Vector3(s*441,535,-758),821,124,21,30,STONE,s*.023)
		m.panel(Vector3(s*437,527,-753),787,87,17,11,Color("696e69"),s*.023)
	# Folded route slips under a steel clip in the passenger visor.
	m.panel(Vector3(416,532,-742),178,113,6,9,Color("d4cbb2"),-.036)
	m.panel(Vector3(423,532,-739),174,106,5,8,Color("ebe4d3"),.03)
	m.panel(Vector3(365,515,-734),46,56,4,8,BLUE)
	for j in 4:
		var p=Vector3(400,496+8*j,-735)
		m.line(p,p+X*(71 if j==0 else 95),2.6,STONE)
	m.panel(Vector3(467,495,-732),17,64,7,9,RUBBER)
	m.panel(Vector3(467,495,-729),11,56,5,6,SILVER)
	# Defrost nozzles, dash-top, lip and recessed lower console.
	m.panel(Vector3(0,-441,-889),2250,443,55,202,SLATE)
	m.panel(Vector3(0,-392,-826),2150,313,28,138,RUBBER)
	m.panel(Vector3(0,-391,-796),2100,283,27,73,EDGE)
	m.panel(Vector3(0,-398,-785),2030,258,26,38,SLATE)
	m.panel(Vector3(0,-336,-780),2030,19,6,16,SILVER)
	m.panel(Vector3(0,-426,-766),1960,146,17,38,RUBBER)
	for s in [-1,1]:
		for i in 12:
			var p=Vector3(s*(423+22*i),-227,-877)
			m.panel(p,16,6,2,7,SEAL)
		var origin=Vector3(s*274,-223,-902)
		var elbow=origin+Vector3(-s*184,4,0)
		m.tube([origin-Y*14,origin,elbow,elbow-87*s*X],5,SEAL,6)
		m.line(elbow-X*210,elbow+X*210,6,SEAL)
		m.line(elbow-X*210+Y*4,elbow+X*210+Y*4,2,EDGE)
		m.line(elbow+X*87,elbow-X*25+Y*8,3,RUBBER)
	# Twin centre vents and the red hazard switch.
	for x in [-511,346,655]:
		var p=Vector3(x,-321,-756)
		m.panel(p,217,125,23,29,SEAL)
		m.panel(p+Z*5,208,118,20,20,SILVER)
		m.panel(p+Z*9,200,111,19,23,SEAL)
		for i in 6:
			var bar=p+Z*16+Y*(34-i*14)
			m.panel(bar,178,7,3,14,SLATE)
			m.line(bar-X*87+Z+Y*2,bar+X*87+Z+Y*2,1.3,EDGE)
		m.panel(p+Z*27,45,17,5,14,RUBBER)
		m.panel(p+Z*30,37,8,4,14,SILVER)
	var switch=Vector3(489,-310,-741)
	m.panel(switch,66,103,10,27,SEAL)
	m.panel(switch+Z*5,57,90,8,12,RUBBER)
	m.panel(switch+Z*10+Y*18,49,47,7,12,Color("a03b33"))
	for i in 3:
		m.line(switch+Z*11+Y*16+Y.rotated(Z,i*TAU/3.)*16,switch+Z*11+Y*16+Y.rotated(Z,(i+1)*TAU/3.)*16,3,PAINT)
	# Recessed centre radio, with a pair of fluted knobs.
	var radio=Vector3(490,-456,-729)
	m.panel(radio,523,137,19,48,SEAL)
	m.panel(radio+Z*4,513,128,14,21,RUBBER)
	m.panel(radio+Z*6+Y*12,301,59,8,13,SEAL)
	m.panel(radio+Z*8+Y*12,288,49,4,11,Color("1a3e4417"))
	for i in 31:
		var p=radio+Vector3((i-15)*8,15,10)
		m.line(p,p+Y*(12 if i%5==0 else 5),2,Color("8abeb717"))
	m.line(radio+Vector3(-121,5,10),radio+Vector3(121,5,10),2,Color("83b9b017"))
	m.line(radio+Vector3(45,0,10),radio+Vector3(45,28,10),4,ORANGE)
	for i in 6: m.panel(radio+Vector3((i-2.5)*50,-37,9),44,22,6,16,SLATE)
	for s in [-1,1]:
		var knob=radio+X*s*196+Z*11
		m.ring(knob,40,4,SEAL)
		m.ring(knob+Z*7,33,5,SILVER)
		m.panel(knob+Z*12,61,61,30,9,RUBBER)
		m.line(knob+Z*13+Y*20,knob+Z*13+Y*30,3,PAINT)
	# Mirror mounted to the visor. The rear camera feed occupies the inset.
	m.tube([MIRROR+Y*151-Z*42,MIRROR+Y*81-Z*36,MIRROR-Z*36],[11,8,8],RUBBER)
	m.panel(MIRROR-Z*10,302,107,21,40,SILVER)
	m.panel(MIRROR,298,105,19,31,RUBBER)
	m.panel(MIRROR+Z*3,283,90,12,11,SEAL)
	m.panel(MIRROR-Y*53+Z*2,49,13,5,14,SLATE)

static func cluster(m):
	# Deep top lip shades the two dial faces.
	var p=Vector3(-89,-303,-735)
	m.panel(p-Z*41,590,289,84,159,SLATE)
	m.panel(p-Z*22,575,277,88,92,EDGE)
	m.panel(p-Z*18,566,270,85,91,RUBBER)
	m.panel(p,556,239,84,58,SEAL)
	for dial in [TACH,SPEED]:
		m.ring(dial-Z*6,84,7,RUBBER)
		m.ring(dial-Z*3,79,3,SILVER)
		m.panel(dial-Z*3,153,153,76,15,Color("0f191b"))
		var maximum=40 if dial==TACH else 60
		for i in maximum+1:
			var dir=Y.rotated(Z,2.14-4.28*i/maximum)
			var major=i%10==0
			var c=ORANGE if i>.80*maximum else LIGHT
			m.line(dial+dir*71,dial+dir*(58 if major else 65),2.6 if major else 1.3,c)
			if not major: continue
			var label=dial+dir*45
			var n=int(i/10)
			if dial==SPEED and i>0:
				m.digit(label-X*5,n,13,c)
				m.digit(label+X*5,0,13,c)
			else: m.digit(label,n,13,c)
		m.oval(dial+Z*6,Vector3(11,11,5),SILVER)
		m.oval(dial+Z*9,Vector3(8,8,4),RUBBER)
	m.panel(DISPLAY,88,107,9,13,Color("43595c"))
	m.panel(DISPLAY+Z*3,82,100,6,10,Color("10252708"))
	m.line(DISPLAY+Vector3(-34,-12,4),DISPLAY+Vector3(34,-12,4),1.8,EDGE)
	# Column stalks with end caps and detent rings.
	for s in [-1,1]:
		var a=Vector3(-74+s*73,-328,-616)
		var b=a+Vector3(s*204,43,5)
		m.tube([a,a.lerp(b,.55),b],10,RUBBER)
		m.tube([b-X*s*47,b-X*s*42,b,b+X*s*6,b+X*s*7],[14,20,20,16,1],RUBBER)
		m.tube([b-X*s*29,b-X*s*25],21,SILVER)

static func wheel(m):
	m.ring(Vector3.ZERO,RIM,21,Color("293034"),88,16)
	m.ring(Z*13,RIM-12,3,Color("171d20"),64,7)
	for i in 100:
		var a=i*TAU/100.
		m.line(Y.rotated(Z,a)*193+Z*19,Y.rotated(Z,a+.033)*191+Z*18,1.8,Color("99887b"))
	for angle in [0.,PI,PI*1.5]:
		var dir=X.rotated(Z,angle)
		m.tube([dir*42,dir*131,dir*174,dir*196],[43,26,29,23],RUBBER,14)
		m.panel(dir*136+Z*23,103,36,13,22,SILVER,angle)
		m.panel(dir*141+Z*27,87,29,11,16,SEAL,angle)
		if angle<4.:
			for i in 3:
				var p=dir*(117+i*23)+Z*30
				m.panel(p,20,24,4,10,SLATE)
				m.line(p-X*4+Z,p+X*4+Z,1.8,PAINT)
	# Moulded airbag pad with a brushed surround.
	m.panel(Z*31,195,135,53,64,SEAL)
	m.panel(Z*39,189,129,53,54,SILVER)
	m.panel(Z*47,180,123,51,45,RUBBER)
	m.panel(Z*51,164,108,49,24,Color("363d40"))
	m.panel(Z*55,61,38,12,11,SEAL)
	for k in 3:
		var p=Z*57+X*(k-1)*14.
		m.line(p-Y*10-X*5,p+Y*10+X*5,6,CHROME)

static func hand(m,s,tone):
	# Palm follows the spoke, with four tapered fingers curling around
	# the back and the thumb laid against the inside of the leather rim.
	var skin=Color(tone)
	skin.a=.79
	var warm=skin.lerp(Color("d28a647f"),.19)
	var nail=skin.lerp(Color("eed9c197"),.4)
	var p=Vector3(s*195,HAND_Y,0)
	var out=X*s
	# A continuous section from wrist to knuckles. The outer edge rolls
	# over the wheel as the fingers curl back under it.
	var section=[
		[38,-67,38,27,25],[36,-49,38,29,27],[32,-34,36,32,28],
		[29,-18,35,36,27],[24,4,32,37,27],[21,21,24,29,24],
		[19,33,16,21,20],[18,40,11,11,13],[18,43,9,1,1]]
	for i in section.size():
		var row=m.points.size()
		var v=section[i]
		var before=section[maxi(i-1,0)]
		var after=section[mini(i+1,section.size()-1)]
		for j in 18:
			var x=cos(j*TAU/18.)
			var z=sin(j*TAU/18.)
			var pos=p+out*(v[0]+x*v[3])+Y*v[1]+Z*(v[2]+z*v[4])
			var link=out*(after[0]-before[0]+x*(after[3]-before[3]))+Y*(after[1]-before[1])+Z*(after[2]-before[2]+z*(after[4]-before[4]))
			var n=link.cross(Z*x*v[4]-out*z*v[3]).normalized()*s
			m.vertex(pos,n,skin.lerp(warm,i*.09))
			if i:
				var next=(j+1)%18
				m.join(row+j-18,row+next-18,row+next,row+j)
	for i in 4:
		var a=p+Y*(32-21*i)+out*(19+i*4)
		var r=[10.,11.,10.,8.7][i]
		var j=a+Z*16
		m.oval(j,Vector3(r*1.3,r*1.2,r*1.9),warm,.04*s)
		m.tube([j+Z*12,j,a-Z*14,a-out*11-Z*28,a-out*34-Z*33,a-out*47-Z*13,a-out*47-Z*9],[r*.92,r,r*.94,r*.86,r*.82,r*.74,r*.3],warm,10)
	var root=p+out*22+Z*33-Y*18
	var joint=p-out*9+Z*34+Y*20
	var tip=p-out*28+Y*41+Z*23
	m.tube([root,root.lerp(joint,.46),root.lerp(joint,.73),joint,joint.lerp(tip,.35),tip,tip-out*4+Y*6],[19,22,18,15,13,11,4],skin,15)
	m.oval(tip,Vector3(12,13,11),warm,s*.71)
	m.oval(tip+Z*10+out*2-Y*4,Vector3(7,10,2),nail,s*.69)

static func sleeve(m,s,tone):
	# Cuff anchor is the driver's wrist. The rest of the arm points
	# toward a fixed elbow so turning never rotates a disconnected sleeve.
	var skin=Color(tone)
	skin.a=.79
	m.tube([Y*23-Z*4,Y*10,Vector3.ZERO,-Y*22,-Y*78],[13,25,28,30,38],skin,18)
	if s<0:
		m.tube([-Y*19,-Y*42],[33,36],RUBBER,20)
		m.panel(Vector3(0,-31,39),43,37,11,15,SILVER)
		m.panel(Vector3(0,-31,42),39,33,9,9,SEAL)
		m.panel(Vector3(0,-31,44),33,26,6,7,Color("334746"))
		for i in 8:
			var p=Vector3((i-3.5)*3.2,-28,46)
			m.line(p,p-Y*7.,1.4,STONE)
	m.tube([-Y*50,-Y*57,-Y*96,-Y*113,-Y*135,-Y*200,-Y*284],[39,46,47,54,51,61,62],Color("254664"),18)
	m.tube([-Y*53,-Y*62],46.5,Color("577089"),18)
	m.tube([-Y*102,-Y*106],52,BLUE,18)
	m.tube([-Y*131,-Y*144],54,Color("497597"),18)
	m.tube([-Y*149,-Y*157],56,STONE,18)
	m.oval(Vector3(s*17,-80,42),Vector3(7,7,4),SILVER)
