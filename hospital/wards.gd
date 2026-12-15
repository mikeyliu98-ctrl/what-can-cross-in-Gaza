extends "res://hospital/palette.gd"

# Artistic January 2023 interior. The plan, furnishings, wayfinding and
# people are fictional. All distances are metres relative to the front door.
const WALL=Color("e9e4d4")
const SAGE=Color("9bb9ad")
const LINEN=Color("f7f6ec")
const PINE=Color("16534f")
const TEAL=Color("2d7875")
const BLUE=Color("345d77")
const AQUA=Color("8fc2bf")
const HONEY=Color("ce9a5c")
const BEECH=Color("af7750")
const GRAPE=Color("ad5750")
const STEEL=Color("adbab8")
const INK=Color("283d40")
const TERRAZZO=12
const CURTAIN=15
const Wheelchair=preload("res://models/hospital/wheelchair.glb")
var shadows=SurfaceTool.new()
var paint=ShaderMaterial.new()
var terrazzo

var joinery=ShaderMaterial.new()
var fittings={}

func prepare_fittings():
	# Share the mesh, material and Godot-generated LODs across all rows.
	var kit=preload("res://models/hospital/clinic_fittings.glb").instantiate()
	for child in kit.find_children("*","MeshInstance3D",true,false):
		fittings[child.name]=child.mesh
	kit.free()
	joinery.shader=preload("res://hospital/medical_joinery.gdshader")
	joinery.set_shader_parameter("grain",preload("res://textures/worn_cracked_plaster.jpg"))
	joinery.set_shader_parameter("wood",preload("res://textures/hospital/wood_table_001_diff_1k.jpg"))
	joinery.set_shader_parameter("wood_relief",preload("res://textures/hospital/wood_table_001_nor_gl_1k.jpg"))

func fixture(kind,at,angle=0.):
	var child=MeshInstance3D.new()
	child.mesh=fittings[kind]
	child.material_override=joinery
	child.position=at
	child.rotation.y=angle
	add_child(child)

func build():
	prepare_fittings()
	paint.shader=preload("res://hospital/medical.gdshader")
	paint.set_shader_parameter("finish_map",preload("res://textures/worn_cracked_plaster.jpg"))
	paint.set_shader_parameter("printed_matter",preload("res://textures/hospital/clinic_prints.png"))
	paint.set_shader_parameter("wood_map",preload("res://textures/hospital/wood_table_001_diff_1k.jpg"))
	shadows.begin(Mesh.PRIMITIVE_TRIANGLES)
	begin()
	floor_and_ceiling()
	blinds()
	for s in [-1,1]: doorway(s)
	reception()
	waiting()
	batch("Entrance")
	clinic()
	batch("Clinic")
	pharmacy()
	batch("Pharmacy",false)
	var shade=MeshInstance3D.new()
	shade.mesh=shadows.commit()
	shadows.clear()
	shade.material_override=ShaderMaterial.new()
	shade.material_override.shader=preload("res://hospital/medical_shadow.gdshader")
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shade)

func batch(label,more=true):
	var view=MeshInstance3D.new()
	view.name=label
	mesh_tool.index()
	view.mesh=mesh_tool.commit()
	mesh_tool.clear()
	view.material_override=paint
	add_child(view)
	if more: begin()

# One collision primitive for an entire connected furnishing. Shadows are
# drawn in a single buffer shared by the desks, beds and public seating.
func barrier(centre,size):
	var body=CollisionShape3D.new()
	var shape=BoxShape3D.new()
	shape.size=size
	body.shape=shape
	body.position=centre
	add_child(body)
	return body

func block(c,w,d,h):
	barrier(c+Y*h*.5,Vector3(w,h,d))
	footprint(c,w,d)

func wheelchair(at,angle):
	# A shared GLB with generated LODs. Keep the thin, spoked wheels out
	# of physics and turn a single collision box along with the chair.
	var chair=Wheelchair.instantiate()
	chair.position=at
	chair.rotation.y=angle
	add_child(chair)
	var centre=at+chair.basis.z*.018
	var shape=barrier(centre+Y*.48,Vector3(.68,.96,1.07))
	shape.rotation.y=angle
	footprint(at-chair.basis.z*.06,.5,.5,chair.basis)
	# The wheel contacts are much tighter than the diffuse seat shadow.
	for s in [-1,1]:
		footprint(at+chair.basis*Vector3(.281*s,0,-.209),.043,.093,chair.basis,.17)
		footprint(at+chair.basis*Vector3(.207*s,0,.201),.032,.048,chair.basis,.115)

func footprint(c,w,d,rotation_basis=Basis.IDENTITY,softness=1.):
	var extent=Vector2(w,d)/softness
	for uv in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.RIGHT]:
		var delta=(uv-Vector2(.5,.5))*(extent+Vector2(1.4,1.4))
		shadows.set_uv(delta)
		shadows.set_uv2(extent*.5)
		shadows.add_vertex(c+rotation_basis*Vector3(delta.x*softness,.012,delta.y*softness))

func lettering(at,axis,words,font,room,height):
	var sign=Label3D.new()
	sign.font=font
	sign.font_size=68
	sign.pixel_size=minf(height/68.,room/font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,68).x)
	sign.text=words
	sign.double_sided=false
	sign.outline_size=0
	sign.modulate=Color("fff9e6")
	sign.position=at
	sign.rotation.y=atan2(axis.x,axis.z)
	sign.visibility_range_end=34.
	add_child(sign)

func signboard(at,normal,width,arabic,english):
	var side=Y.cross(normal)
	solid(at,side*(width*.5+.03),Y*.395,normal*.06,BEECH,TIMBER)
	solid(at+normal*.065,side*width*.5,Y*.36,normal*.02,PINE)
	solid(at-Y*.338+normal*.091,side*width*.5,Y*.021,normal*.012,HONEY,BRASS)
	lettering(at+normal*.094+Y*.143,normal,arabic,preload("res://fonts/NotoSansArabic-Regular.ttf"),width-.22,.234)
	lettering(at+normal*.094-Y*.152,normal,english,preload("res://fonts/barlow-Barlow-Bold.ttf"),width-.22,.186)

func floor_and_ceiling():
	face(Vector3(-18,0,0),Vector3(-18,0,-24),Vector3(18,0,-24),Vector3(18,0,0),Color("d4c8ad"),TERRAZZO)
	# Isolate the polished floor from all objects reflected in it.
	terrazzo=paint.duplicate()
	var tiles=MeshInstance3D.new()
	tiles.mesh=mesh_tool.commit()
	mesh_tool.clear()
	tiles.material_override=terrazzo
	tiles.layers=4
	tiles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tiles)
	begin()
	box(Vector3(0,4.265,-12),36.,.13,24.,WALL,14)
	for z in [-3.,-10.,-16.,-21.]:
		var rib=Vector3(0,3.97,z)
		box(rib,16.,.46,.44,TRIM,BLOCK)
		box(rib-Y*.235,16.,.08,.48,WALL)
		for s in [-1,1]:
			var p=Vector3(s*7.61,0,z)
			box(p+Y*1.87,.59,3.74,.56,TRIM,BLOCK)
			box(p+Y*.21,.66,.42,.63,SHALE,MARBLE)
			box(p+Y*3.59,.78,.28,.7,WALL,MARBLE)
			box(p+Y*3.43,.68,.065,.63,HONEY)
			block(p,.65,.63,3.74)
	for x in [-15.,-10.,-5.,0.,5.,10.,15.]:
		for z in [-1.6,-6.5,-13.,-18.5,-22.6]:
			var p=Vector3(x,4.17,z)
			# Recess, enamel frame and a ribbed diffuser with two long tubes.
			box(p+Y*.018,1.693,.049,.633,INK)
			box(p,1.633,.072,.59,STEEL,BRASS)
			box(p-Y*.042,1.548,.024,.493,Color("efe5cd"),13)
	for x in [-13.,-4.8,4.8,13.]:
		for z in [-6.,-17.]:
			var bulb=OmniLight3D.new()
			bulb.position=Vector3(x,3.64,z)
			bulb.light_color=Color("fff0d3") if absf(x)<8. else Color("e6f4f4")
			bulb.light_energy=1.48
			bulb.omni_range=8.6
			bulb.omni_attenuation=1.18
			bulb.light_specular=.36
			bulb.distance_fade_enabled=true
			bulb.distance_fade_begin=22.
			bulb.distance_fade_length=6.
			add_child(bulb)
	# A suspended directory clear of heads, seen on entering from either end.
	# Keep the orbit camera out of the hanging panels when looking down.
	barrier(Vector3(0,3.22,-10.),Vector3(6.86,.8,.24))
	for s in [-1,1]:
		var at=Vector3(s*1.73,3.22,-10.)
		beam(at+Y*.36,at+Y*.56,.038,INK,BRASS)
		var arabic="غرفة الفحص" if s<0 else "الصيدلية"
		var english="EXAMINATION" if s<0 else "PHARMACY"
		signboard(at,Z,3.32,arabic,english)
		var end=at+X*s*1.35+Z*.11
		for d in [-1,1]: beam(end,end-X*s*.17+Y*d*.17,.052,LINEN)
		box(at-Z*.079,3.32,.68,.053,PINE)

func doorway(s):
	# A 3 m opening with a clerestory and a guard rail on both sides.
	for pair in [[-.2,-11.5],[-14.5,-23.8]]:
		var span=pair[0]-pair[1]
		var at=Vector3(s*8.,0,(pair[0]+pair[1])*.5)
		box(at+Y*2.1,.2,4.2,span,WALL)
		box(at+Y*.53,.225,1.06,span,SAGE)
		box(at+Y*.075,.25,.15,span,PINE)
		box(at+Y*1.04,.3,.079,span,TEAL)
		box(at+Y*4.07,.33,.2,span,TRIM)
		block(at,.29,span,4.2)
	var head=Vector3(s*8.,3.58,-13.)
	barrier(head,Vector3(.51,1.24,3.))
	box(head,.24,1.24,3.,WALL)
	box(head-Y*.53,.35,.17,3.28,PINE)
	for k in [-1,1]:
		box(head-Y*2.08+Z*k*1.53,.34,3.,.12,TEAL)
	signboard(head-X*s*.16-Y*.04,-X*s,2.68,"غرفة الفحص" if s<0 else "الصيدلية","EXAMINATION" if s<0 else "PHARMACY")

func paperwork(p):
	footprint(p-Y*.01,.39,.255,Basis.IDENTITY,.09)
	for j in 3:
		var file=p+Y*(.022+j*.047)+X*.022*j
		box(file,.41,.044,.29,[BLUE,GRAPE,HONEY][j])
		box(file+Z*.003,.414,.034,.284,LINEN)
	var cup=p+X*.327+Z*.046
	drum(cup,.048,.118,TEAL,PANE,9,.059)
	drum(cup+Y*.118,.054,.003,INK,0,9)
	footprint(cup-Y*.01,.073,.073,Basis.IDENTITY,.064)
	for j in [-1,0,1]:
		var pen=cup+X*j*.051+Y*(.217+.012*j)
		beam(cup+X*j*.022+Y*.111,pen,.01,[TEAL,GRAPE,BLUE][1+j])
		beam(pen,pen+Y*.017,.011,STEEL,BRASS)

func terminal(at):
	footprint(at-Y*.01,.36,.19,Basis.IDENTITY,.11)
	footprint(at-Z*.27-Y*.01,.49,.14,Basis.IDENTITY,.08)
	box(at+Y*.02,.38,.04,.22,INK)
	box(at+Y*.2,.069,.36,.065,STEEL,BRASS)
	box(at+Y*.44,.65,.4,.06,INK)
	box(at+Y*.437+Z*.046,.337,.262,.064,INK)
	box(at+Y*.467+Z*.081,.116,.032,.006,STEEL,BRASS)
	for j in 9:
		for side in [-1,1]:
			box(at+Y*(.369+.017*j)+X*.236*side+Z*.031,.086,.005,.006,Color("11181c"))
	var lead=at+Y*.318+Z*.069
	for step in [Vector3(.108,.047,.124),Vector3(.235,.007,.117),Vector3(.308,.006,.064),Vector3(.275,.008,-.141),Vector3(.162,.017,-.214)]:
		beam(lead,at+step,.008,INK)
		lead=at+step
	box(at+Y*.44-Z*.034,.59,.35,.012,BLUE,PANE)
	for j in 5: box(at+Y*(.33+j*.042)-Z*.045,.38-.032*j,.011,.008,AQUA)
	box(at-Z*.27+Y*.021,.51,.042,.15,INK)
	for j in [-1,0,1]: box(at-Z*.27+Y*.046+Z*j*.044,.48,.011,.024,Color("657473"))

func reception():
	notices(Vector3(-7.793,2.117,-5.24),X)
	wall_clock(Vector3(-7.812,2.51,-8.351),X)
	coast_print(Vector3(-7.805,2.21,-18.46),X,false)
	coast_print(Vector3(7.805,2.21,-18.46),-X,true)
	notices(Vector3(7.793,2.251,-7.72),-X)
	wall_clock(Vector3(7.812,2.45,-4.66),-X)
	var at=Vector3(-5.,0,-8.)
	block(at,4.3,1.14,1.04)
	fixture("Desk",at)
	keepsakes(at+Vector3(-.72,1.04,.168))
	var plate=at+Z*.598
	lettering(plate+Y*.62,Z,"الاستقبال",preload("res://fonts/NotoSansArabic-Regular.ttf"),1.39,.176)
	lettering(plate+Y*.445,Z,"RECEPTION",preload("res://fonts/barlow-Barlow-Bold.ttf"),1.37,.132)
	# The enamel task lamp above the letter trays. Shadows from small
	# desktop props are baked into the model, with just this local pool.
	var lamp=SpotLight3D.new()
	lamp.position=at+Vector3(1.447,1.649,-.466)
	lamp.basis=Basis.looking_at(Vector3(-.442,-.656,.205))
	lamp.spot_range=1.5
	lamp.spot_angle=40.
	lamp.spot_attenuation=1.1
	lamp.light_energy=1.09
	lamp.light_color=Color("ffcc8f")
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=9.
	lamp.distance_fade_length=6.
	add_child(lamp)
	for j in [-1,1]:
		beam(at+X*j*1.48+Y*3.16,at+X*j*1.48+Y*4.2,.034,INK,BRASS)
	barrier(at+Y*2.91,Vector3(3.32,.81,.21))
	signboard(at+Y*2.91,Z,3.25,"الاستقبال","RECEPTION")
	# Low cabinet of paper folders behind the desk.
	var shelf=Vector3(-5.4,0,-10.65)
	block(shelf,3.41,.63,1.24)
	# Desk props are close enough for a player to inspect from either side.
	var top=at+Y*1.03
	var bases=[
		[-1.368,-.02,.34,.19],[-1.368,-.268,.43,.14],[-1.659,-.268,.13,.16],
		[-.72,.168,.17,.18],[-.335,.218,.534,.066],[.88,-.116,.24,.221],
		[1.355,-.017,.33,.352],[1.85,-.225,.195,.195],[.929,.234,.08,.08],
		[.765,.218,.113,.065]]
	for item in bases:
		footprint(top+Vector3(item[0],0,item[1]),item[2],item[3],Basis.IDENTITY,.095)
	footprint(top+Vector3(.4,0,.16),.406,.329,Basis(Y,.118),.06)
	for x in [-1.28,1.3]:
		footprint(shelf+Vector3(x,1.224,0),.48,.21,Basis.IDENTITY,.085)

func waiting():
	wheelchair(Vector3(3.12,0,-4.96),-.53)
	for x in [4.25,6.42]:
		for z in [-6.9,-3.35]:
			var p=Vector3(x,0,z)
			block(p,.77,2.96,1.04)
			fixture("Waiting",p)
			for k in [-1,1]: footprint(p+Z*k*1.12,.65,.063,Basis.IDENTITY,.32)
	for s in [-1,1]:
		for z in [-19.14,-16.89]:
			var bench=Vector3(5.47*s,0,z)
			block(bench,3.58,.73,1.04)
			fixture("Gallery",bench,PI if z<-18. else 0.)
			for k in [-1,1]: footprint(bench+X*k*1.53,.071,.48,Basis.IDENTITY,.27)
		var pot=Vector3(3.21*s,0,-21.58)
		planter(pot,1.16,true)
		block(pot,1.02,1.02,.93)

func bed(at):
	# A recessed steel base, folded cotton throw and raised pillow.
	block(at,1.22,2.38,1.18)
	for s in [-1,1]:
		for t in [-1,1]:
			var foot=at+Vector3(s*.47,0,t*.94)
			box(foot+Y*.29,.064,.39,.064,STEEL,BRASS)
			drum(foot,.069,.121,INK,0,10)
			footprint(foot,.098,.098,Basis.IDENTITY,.154)
		var bar=at+X*.57*s
		for j in [-1,1]: box(bar+Z*j*.62+Y*.719,.048,.44,.05,STEEL,BRASS)
		for y in [.81,.94]: box(bar+Y*y,.042,.042,1.32,STEEL,BRASS)
	box(at+Y*.485,1.15,.095,2.16,STEEL,BRASS)
	fixture("Bedding",at)
	box(at+Y*1.026-Z*1.1,1.18,.79,.087,WALL)
	box(at+Y*1.124-Z*1.05,1.,.23,.03,AQUA)
	box(at+Y*.754+Z*1.105,1.15,.45,.064,WALL)
	box(at+Y*.814+Z*1.147,.88,.17,.022,TEAL)
	box(at+Y*.986+Z*1.107,1.17,.058,.084,BEECH,TIMBER)
	var locker=at+X*1.28-Z*.53
	block(locker,.74,.62,.94)
	box(locker+Y*.47,.73,.92,.6,WALL)
	box(locker+Y*.96,.79,.056,.64,LINEN)
	for k in 3:
		box(locker+Y*(.22+k*.286)+Z*.303,.67,.242,.043,TEAL)
		box(locker+Y*(.27+k*.286)+Z*.337,.23,.032,.049,STEEL,BRASS)
	drum(locker+Y*.997-X*.186-Z*.071,.073,.13,LINEN,0,9,.083)
	drum(locker+Y*1.128-X*.186-Z*.071,.074,.006,TEAL,0,9)
	# A reading lamp and service rail on a narrow headboard backing.
	var trunk=at-Z*1.225
	box(trunk+Y*1.24,2.24,2.48,.105,SAGE)
	box(trunk+Y*2.445,2.31,.084,.173,BEECH,TIMBER)
	box(trunk+Y*1.77,2.24,.058,.154,HONEY,TIMBER)
	for s in [-1,1]: box(trunk+X*s*1.088+Y*1.23,.078,2.46,.17,BEECH,TIMBER)
	box(trunk+Y*1.55,2.2,.26,.159,LINEN)
	for i in [-2,-1,1,2]:
		var port=trunk+X*i*.4+Y*1.55+Z*.087
		box(port,.129,.15,.043,STEEL,BRASS)
		disc(port+Z*.023,Z,.049,HONEY if abs(i)==1 else TEAL)
		disc(port+Z*.025,Z,.028,INK)
		disc(port+Z*.027,Z,.019,STEEL)
	box(trunk+Y*2.08,1.18,.109,.265,STEEL,BRASS)
	box(trunk+Y*2.03+Z*.06,1.08,.04,.173,Color("ffecca"),LIGHT)
	block(trunk,2.24,.146,2.48)

func privacy(at):
	# Drawn-back accordion privacy screen on an overhead track.
	var p=at+Y*2.74
	for s in [-1,1]:
		beam(p+Z*s*1.53,p+Z*s*1.53+Y*1.46,.029,STEEL,BRASS)
	box(p,.07,.07,3.54,STEEL,BRASS)
	# Each half-wave has four strips with shared analytic normals. Height
	# varies a little along the bottom hem, clear of the polished floor.
	for j in 68:
		for v in [Vector2.DOWN,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.RIGHT,Vector2.ONE]:
			var t=(j+v.x)*.25
			var x=-.048*cos(t*PI)
			var h=.13+v.y*(2.38+.015*sin(t*1.81))
			mesh_tool.set_normal(Vector3(-1.,0.,1.267*sin(t*PI)).normalized())
			mesh_tool.set_color(AQUA.srgb_to_linear() if linear_palette else AQUA)
			mesh_tool.set_uv(Vector2(CURTAIN,x))
			mesh_tool.add_vertex(p+Vector3(x,-h,-1.69+t*.119))
	for j in range(1,17,2):
		var hook=p+Vector3(.048,-.13,-1.69+j*.119)
		beam(hook,hook+Y*.13,.023,STEEL,BRASS)
	block(at-Z*.67,.12,2.02,2.65)

func clinic():
	var trolley=Vector3(-15.053,0,-15.27)
	fixture("Monitor",trolley,.26)
	block(trolley,.64,.59,1.59)
	wheelchair(Vector3(-10.25,0,-19.94),-.63)
	visitor_corner()
	coast_print(Vector3(-8.193,2.16,-5.7),-X,true)
	for z in [-6.,-16.]:
		var station=Vector3(-14.,0,z)
		bed(station)
		if z==-16.: children_art(station+Vector3(1.34,.997,-.363))
		privacy(station+X*2.88+Z*.56)
		privacy(station-X*1.58+Z*.56)
	# Nurse's station, chart shelves and hand basin.
	var work=Vector3(-12.28,0,-22.92)
	block(work,7.27,1.18,1.)
	box(work+Y*.46,7.2,.92,1.14,TEAL)
	box(work+Y*.943,7.29,.061,1.22,LINEN,MARBLE)
	for j in 10:
		var front=work+X*(j-4.5)*.696+Z*.592
		box(front+Y*.51,.66,.77,.059,SAGE)
		box(front+Y*.779+Z*.046,.24,.048,.042,STEEL,BRASS)
	terminal(work+X*1.05+Y*.976)
	paperwork(work+X*2.28+Y*.976)
	var sink=work+Y*.986-X*2.54
	box(sink,1.02,.068,.66,STEEL,BRASS)
	box(sink+Y*.03,.88,.024,.565,BLUE,PANE)
	beam(sink-Z*.38,sink-Z*.38+Y*.394,.047,STEEL,BRASS)
	beam(sink-Z*.38+Y*.394,sink-Z*.06+Y*.394,.046,STEEL,BRASS)
	beam(sink-Z*.06+Y*.394,sink-Z*.06+Y*.3,.046,STEEL,BRASS)
	drum(sink+X*.77,.075,.22,TEAL,0,9)
	drum(sink+X*.77+Y*.22,.042,.067,LINEN,0,9)
	var cart=Vector3(-16.46,0,-11.)
	block(cart,.65,1.22,1.)
	for z in [-.53,.53]:
		for x in [-.25,.25]:
			var post=cart+Vector3(x,0,z)
			beam(post+Y*.06,post+Y*1.07,.041,STEEL,BRASS)
			drum(post+Y*.027,.06,.073,INK,0,8)
	for y in [.23,.61,.98]:
		box(cart+Y*y,.63,.057,1.18,STEEL,BRASS)
		for m in 3:
			box(cart+Y*(y+.107)+Z*(m-1)*.34,.51,.146,.309,LINEN)
			box(cart+Y*(y+.115)+Z*(m-1)*.34+X*.259,.026,.037,.13,BLUE)
	# An upholstered consultation bench and a small reading table.
	var bench=Vector3(-9.1,0,-5.7)
	block(bench,.87,3.2,1.1)
	box(bench+Y*.25,.87,.5,3.2,INK)
	box(bench+Y*.796+X*.345,.194,.715,3.2,TEAL)
	for j in [-1,0,1]: box(bench+Y*.494+Z*1.06*j,.83,.174,1.02,AQUA,CARPET)
	var table=Vector3(-9.1,0,-8.)
	block(table,.9,.9,.7)
	box(table+Y*.33,.78,.66,.78,BEECH,TIMBER)
	box(table+Y*.691,.87,.058,.87,WALL)
	planter(table+Y*.719,.39,true)

func pharmacy():
	var counter=Vector3(13.,0,-15.)
	block(counter,6.91,1.19,1.05)
	box(counter+Y*.5,6.76,1.,1.09,PINE)
	box(counter+Y*1.015,6.92,.082,1.19,LINEN,MARBLE)
	for j in 9:
		var front=counter+Vector3((j-4)*.714,.52,.561)
		box(front,.67,.81,.065,TEAL,INLAY)
		box(front,.595,.72,.071,SAGE)
	signboard(counter+Y*.578+Z*.615,Z,2.43,"الصيدلية","PHARMACY")
	for k in [-1,1]:
		terminal(counter+X*k*1.84+Y*1.06)
		paperwork(counter+X*k*2.7+Y*1.06)
	# Modular shelves with packed, colour-banded cartons. A closed
	# cabinet and an open stock display alternate along the back wall.
	writing_desk(counter+Y*1.061+Z*.29)
	var stock=Vector3(13.,0,-19.35)
	block(stock,7.86,.89,2.75)
	box(stock+Y*1.36,7.86,2.72,.59,WALL)
	box(stock+Y*2.78,7.94,.18,.81,PINE)
	for k in 7:
		var bay=stock+Vector3((k-3)*1.12,0,.445)
		box(bay+Y*.478,1.049,.846,.19,TEAL)
		box(bay+Y*.774+Z*.109,.292,.039,.053,STEEL,BRASS)
		if k%3==0:
			box(bay+Y*1.84,1.048,1.78,.197,BLUE,PANE)
			box(bay+Y*1.84,.045,1.78,.241,AQUA)
		else:
			for j in 5:
				var ledge=bay+Y*(.935+.348*j)
				box(ledge,1.13,.052,.56,TRIM)
				for m in 6:
					if (k+j+m)%13==0: continue
					var p=ledge+X*(m-2.5)*.17+Y*.027
					var tint=[TEAL,BLUE,GRAPE,HONEY][(m/3+j+k)%4]
					var h=.152+.052*((m/3+2*j+k)%3)
					box(p+Y*h*.5,.144,h,.322,LINEN)
					box(p+Y*h*.66+Z*.164,.145,.05,.009,tint)
	# A writing ledge and freestanding consultation desk by the windows.
	var table=Vector3(13.,0,-5.62)
	block(table,4.76,1.38,.86)
	box(table+Y*.814,4.76,.097,1.38,BEECH,TIMBER)
	for s in [-1,1]:
		box(table+X*s*2.22+Y*.39,.103,.778,1.24,STEEL,BRASS)
		for k in [-1,1]:
			var stool=table+X*k*1.24+Z*1.176*s
			drum(stool,.26,.086,STEEL,BRASS,9)
			drum(stool+Y*.075,.061,.34,STEEL,BRASS,8)
			drum(stool+Y*.4,.283,.116,TEAL,0,12)
			block(stool,.54,.54,.524)
		paperwork(table+X*s*1.31+Y*.87)
	planter(table+Y*.858,.45,true)

# Small details tied to the residents' conversations. The front of a
# painting or clock always faces n, including on the two opposing walls.
func disc(p,n,r,tint):
	var side=Y.cross(n)
	for j in 24:
		var a=TAU*j/24.
		var b=TAU*(j+1)/24.
		face(p,p+(side*cos(a)+Y*sin(a))*r,p+(side*cos(b)+Y*sin(b))*r,p,tint)

# Negative UV.x reserves atlas coordinates without adding a separate
# surface to the three room meshes. All other faces use a finish ID.
func print_vertex(point,normal,px):
	mesh_tool.set_normal(normal)
	mesh_tool.set_color(Color.WHITE)
	mesh_tool.set_uv(Vector2(-1.-px.x/1024.,px.y/1024.))
	mesh_tool.add_vertex(point)

func artwork(p,right,up,rect):
	var n=right.cross(up).normalized()
	for uv in [Vector2.DOWN,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.RIGHT,Vector2.ONE]:
		var surface=p+right*(2.*uv.x-1.)+up*(1.-2.*uv.y)
		print_vertex(surface,n,rect.position+uv*rect.size)

func wall_clock(p,n):
	var side=Y.cross(n)
	disc(p,n,.421,INK)
	disc(p+n*.005,n,.4,STEEL)
	var centre=p+n*.009
	var origin=Vector2(160,864)
	for j in 40:
		print_vertex(centre,n,origin)
		for k in [j+1,j]:
			var a=TAU*k/40.
			var xy=Vector2(cos(a),sin(a))
			print_vertex(centre+(side*xy.x+Y*xy.y)*.384,n,origin+xy*Vector2(156,-156))
	beam(p+n*.025,p+n*.025+Y*.116-side*.199,.026,INK)
	beam(p+n*.028,p+n*.028+Y*.211+side*.157,.018,INK)
	beam(p+n*.039+Y*.066,p+n*.039-Y*.316,.006,GRAPE)
	disc(p+n*.05,n,.023,GRAPE)

func notices(p,n):
	var side=Y.cross(n)
	solid(p,side*1.47,Y*.796,n*.063,WOOD,TIMBER)
	solid(p+n*.06,side*1.413,Y*.741,n*.023,BEECH)
	for i in 8:
		var angle=.048*sin(i*3.67)
		var up=Y*cos(angle)+side*sin(angle)
		var r=side*cos(angle)-Y*sin(angle)
		var at=p+n*.092+side*((i%4-1.5)*.665)+Y*((i/4-.5)*.691+.026*cos(i*2.35))
		solid(at,r*.225,up*.311,n*.005,LINEN)
		var slot=(i+(3 if n==X else 0))%8
		artwork(at+n*.011,r*.223,up*.309,Rect2(3+256*(slot%4),3+352*(slot/4),250,346))
		solid(at+n*.02+up*.286,r*.009,up*.009,n*.009,GRAPE)

func coast_print(p,n,setting):
	# A framed print in cut-paper shapes of the harbour at two times of day.
	var right=Y.cross(n)
	solid(p,right*1.55,Y*.85,n*.049,WOOD,TIMBER)
	p+=n*.047
	solid(p,right*1.49,Y*.79,n*.02,LINEN)
	p+=n*.025
	solid(p,right*1.362,Y*.684,n*.008,Color("d9b48d") if setting else AQUA)
	disc(p+n*.017+right*.63+Y*.23,n,.221,Color("e58745") if setting else Color("f3dfa1"))
	for j in 13:
		var h=.167+.225*absf(sin(j*.831))
		var at=p+right*(j*.159-.12)+n*.023+Y*(h*.5-.24)
		solid(at,right*.081,Y*(h*.5),n*.004,[TEAL,BLUE,SHALE][j%3])
	for j in 4:
		solid(p+Y*(-.62+j*.119)+n*.035,right*1.359,Y*.064,n*.008,[PINE,BLUE,TEAL,AQUA][j])
	var boat=p-right*.63-Y*.396+n*.055
	face(boat-right*.235,boat-right*.361+Y*.113,boat+right*.361+Y*.113,boat+right*.235,WOOD)
	face(boat+Y*.161,boat+Y*.813,boat+Y*.161+right*.272,boat+Y*.161,LINEN)
	face(boat+Y*.161-right*.037,boat+Y*.703-right*.037,boat+Y*.161-right*.269,boat+Y*.161-right*.037,HONEY)

func writing_desk(at):
	# The pharmacist's pen, tied down with a cord beside an open register.
	footprint(at-Y*.012,.72,.4,Basis.IDENTITY,.089)
	box(at,.73,.021,.411,BLUE)
	for s in [-1,1]:
		var page=at+X*.178*s+Y*.026
		box(page,.344,.039,.398,LINEN)
		for j in 8: box(page+Y*.021+Z*(j-3.5)*.041,.298,.002,.003,SAGE)
	var pen=at+Y*.058+X*.184
	beam(pen-X*.107-Z*.058,pen+X*.105+Z*.057,.019,BLUE)
	var last=at+X*.6+Y*.039
	drum(last-Y*.039,.043,.039,STEEL,BRASS,8)
	for i in range(1,13):
		var t=i/12.
		var q=at+Vector3(.6-.311*t,.039+.021*t+.084*sin(PI*t),.057*t-.162*sin(t*PI))
		beam(last,q,.009,INK)
		last=q

func keepsakes(at):
	# A tulip-shaped glass of tea on a glazed saucer. Two postcards
	# echo the fishing boat and the oranges in the courtyard.
	drum(at,.084,.013,LINEN,MARBLE,18,.108)
	drum(at+Y*.013,.108,.009,TEAL,PANE,18,.113)
	drum(at+Y*.021,.108,.003,LINEN,MARBLE,18)
	drum(at+Y*.024,.044,.009,HONEY,PANE,16,.049)
	drum(at+Y*.033,.048,.045,Color("833411"),PANE,16,.044)
	drum(at+Y*.078,.044,.047,Color("a24512"),PANE,16,.058,false)
	drum(at+Y*.125,.059,.004,HONEY,BRASS,16)
	drum(at+Y*.129,.057,.003,Color("783009"),PANE,16)
	beam(at+X*.019+Y*.094,at+X*.091+Y*.174,.008,STEEL,BRASS)
	for j in 2:
		var picture=at+Vector3(.242+.29*j,.025,.05)
		box(picture,.261,.05,.058,BEECH,TIMBER)
		var up=Vector3(0,.993,-.118)
		var front=X.cross(up)
		var card=picture+up*.114
		solid(card,X*.132,up*.101,front*.003,LINEN)
		artwork(card+front*.005,X*.122,up*.089,Rect2(324+352*j,708,344,246))

func children_art(at):
	# A miniature yellow bus on the bedside cabinet and two dark wheels.
	footprint(at-Y*.018,.291,.122,Basis.IDENTITY,.105)
	box(at+Y*.097,.32,.121,.137,HONEY)
	for k in range(-2,3): box(at+Vector3(.059*k,.115,.069),.042,.044,.014,BLUE)
	for k in [-1,1]:
		disc(at+Vector3(.098*k,.047,.082),Z,.046,INK)
		disc(at+Vector3(.098*k,.047,.093),Z,.021,STEEL)

func blinds():
	for s in [-1,1]:
		for z in [-3.,-7.5,-12.,-16.5,-21.]:
			var top=Vector3(s*17.61,3.28,z)
			box(top,.134,.119,1.98,WALL)
			var n=4 if s==1 else (9 if z in [-7.5,-16.5] else 5)
			for j in n:
				var p=top-Y*(.135+j*.1)
				solid(p,X*.082+Y*.034*s,Y*.011,Z*.912,LINEN)
			for j in [-1,1]:
				var p=top+Z*j*.62
				beam(p,p-Y*(n*.1+.085),.009,SHALE)

func visitor_corner():
	# A companion's chair turned towards the bed. The book, folded shawl
	# and the print of the garden echo the oranges outside.
	var chair=Vector3(-16.58,0,-13.21)
	block(chair,.92,.87,1.08)
	for s in [-1,1]:
		var edge=chair+Z*.398*s
		beam(edge-X*.36,edge-X*.492+Y*1.065,.056,WOOD,TIMBER)
		beam(edge+X*.296,edge+X*.249+Y*.643,.057,WOOD,TIMBER)
		box(edge+Y*.64-X*.064,.807,.067,.088,BEECH,TIMBER)
		box(edge-X*.034+Y*.366,.68,.086,.055,WOOD,TIMBER)
	box(chair+Y*.432,.739,.151,.751,Color("d9a561"),CARPET)
	solid(chair-X*.391+Y*.779,X*.078+Y*.008,Y*.32-X*.042,Z*.384,Color("b96940"),CARPET)
	for j in 3:
		box(chair+Y*(.538+j*.057)-Z*.164,.412,.062,.28,[WALL,GRAPE,HONEY][j],CARPET)
	box(chair+Y*.54+Z*.192,.286,.041,.219,PINE)
	box(chair+Y*.54+Z*.192+X*.007,.281,.03,.214,LINEN)
	var plant=Vector3(-17.18,0,-14.53)
	planter(plant,.68,true)
	block(plant,.67,.67,.51)
	# Keep the patients' view through the windows open. The framed
	# citrus illustration sits on the pier between them.
	var centre=Vector3(-17.724,2.185,-14.245)
	box(centre,.075,1.492,1.982,BEECH,TIMBER)
	box(centre+X*.04,.036,1.406,1.902,LINEN)
	box(centre+X*.066,.017,1.217,1.72,Color("efd4aa"))
	var root=centre+X*.084+Y*.014
	for j in [-1,0,1]:
		var tip=root+X*.001*j+Z*.59*j+Y*(.311 if j==0 else .118)
		beam(root-Y*.53,tip,.027,Color("606138"))
		for k in 6:
			var start=(root-Y*.53).lerp(tip,.36+.108*k)+X*(.019+k*.002)
			var n=(Z*(1 if k%2 else -1)+Y*.61).normalized()
			var mid=start+n*.111
			var w=n.cross(X)*.061
			face(start,mid+w,mid+n*.11,mid-w,TEAL if k%3 else PINE)
		disc(tip+X*.068,X,.151,Color("db7924"))
		disc(tip+X*.071+Y*.059+Z*.032,X,.044,HONEY)
