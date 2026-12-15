extends "res://hospital/palette.gd"

# A fictional, playable courtyard hospital. All four walls share one stone
# surface and one glazed surface. Both door openings are left for the sliders.
const TEAL=Color("2d615c")
const SAGE=Color("9bb9ad")
const LINEN=Color("e9e4d4")
const HONEY=Color("d8bb8d")
const SLATE=Color("495451")
const SIGN=Color("124646")
const WINDOW_HALF=.85
const SILL=1.16
const HEAD=3.2
const PORTICO=3.95
const FRONT_WINDOWS=[-16.,-13.,-9.,-5.,5.,9.,13.,16.]
const SIDE_WINDOWS=[-9.,-4.5,0.,4.5,9.]
var stone=SurfaceTool.new()
var glass=SurfaceTool.new()

func build():
	begin()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1,1]:
		elevation(Vector3(0,0,-12.+12*s),Z*s,18.,FRONT_WINDOWS,true)
		elevation(Vector3(18.*s,0,-12.),X*s,12.,SIDE_WINDOWS,false)
	portico()
	skyline()
	var shell=ShaderMaterial.new()
	shell.shader=preload("res://stone.gdshader")
	shell.set_shader_parameter("grain",preload("res://textures/worn_cracked_plaster.jpg"))
	shell.set_shader_parameter("ashlar",preload("res://textures/ashlar.jpg"))
	shell.set_shader_parameter("ashlar_nr",preload("res://textures/ashlar_nr.jpg"))
	surface(stone,shell,"Limestone")
	var clear=ShaderMaterial.new()
	clear.shader=preload("res://hospital/glass.gdshader")
	clear.set_shader_parameter("mottling",preload("res://textures/worn_cracked_plaster.jpg"))
	var panes=surface(glass,clear,"WindowGlass")
	panes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_tool.index()
	bake().name="Millwork"

func surface(tool,material,label):
	tool.index()
	var view=MeshInstance3D.new()
	view.name=label
	view.mesh=tool.commit()
	tool.clear()
	view.material_override=material
	add_child(view)
	return view

func collider(p,size):
	var volume=CollisionShape3D.new()
	volume.shape=BoxShape3D.new()
	volume.shape.size=size
	volume.position=p
	add_child(volume)

# Wall coordinates are measured from the centre of each elevation,
# left-to-right as seen from outside. Maintain a right-handed local frame.
func course(p,n,w,h,d,tint,material=0):
	solid(p,Y.cross(n)*w*.5,Y*h*.5,n*d*.5,tint,material)

func plane_rect(tool,p,n,w,h,tint):
	var r=Y.cross(n)*w*.5
	var up=Y*h*.5
	tool.set_color(tint.srgb_to_linear() if linear_palette else tint)
	tool.set_normal(n)
	for v in [p-r-up,p-r+up,p+r+up,p-r-up,p+r+up,p+r-up]:
		tool.set_uv(Vector2(v.dot(Y.cross(n)),v.y))
		tool.add_vertex(v)

func panel(p,n,w,h,tint,material=0):
	var r=Y.cross(n)*w*.5
	var up=Y*h*.5
	face(p-r-up,p-r+up,p+r+up,p+r-up,tint,material)

func wall_run(base,n,left,right,bottom,top):
	var side=Y.cross(n)
	var p=base+side*((left+right)*.5)
	var w=right-left
	plane_rect(stone,p+n*.20+Y*((bottom+top)*.5),n,w,top-bottom,HONEY)
	# Paint above the continuous hospital dado. The room side has its own normals.
	if bottom<1.:
		panel(p-n*.20+Y*.5,-n,w,1.,SAGE)
	var low_edge=maxf(1.,bottom)
	panel(p-n*.20+Y*((low_edge+top)*.5),-n,w,top-low_edge,LINEN)

func elevation(base,n,half,windows,has_portal):
	var side=Y.cross(n)
	# Collision covers glazed windows too, using long runs instead of one
	# physics object for every sill and jamb.
	if has_portal:
		for s in [-1,1]:
			collider(base+side*(s*10.)+Y*2.1,Vector3(16.,4.2,.4))
		collider(base+Y*3.725,Vector3(4.,.95,.4))
		wall_run(base,n,-2.,2.,3.25,4.2)
		course(base+Y*3.33,n,4.38,.16,.59,TRIM,MARBLE)
		for s in [-1,1]:
			course(base+Y*1.625+side*s*2.09,n,.18,3.25,.56,TRIM,MARBLE)
	else:
		collider(base+Y*2.1,Vector3(.4,4.2,24.))
	var span=half+.2
	var cursor=-span
	for offset in windows:
		if has_portal and cursor<0 and offset>0:
			wall_run(base,n,cursor,-2.,0.,4.2)
			cursor=2.
		wall_run(base,n,cursor,offset-WINDOW_HALF,0.,4.2)
		wall_run(base,n,offset-WINDOW_HALF,offset+WINDOW_HALF,0.,SILL)
		wall_run(base,n,offset-WINDOW_HALF,offset+WINDOW_HALF,HEAD,4.2)
		casement(base+side*offset,n)
		cursor=offset+WINDOW_HALF
	wall_run(base,n,cursor,span,0.,4.2)
	for s in [-1,1]:
		var inner=2. if has_portal else 0.
		var length=span-inner
		var run=base+side*(inner+length*.5)*s
		course(run+Y*.19+n*.24,n,length,.38,.09,Color("947f6b"),BLOCK)
		course(run+Y*.42+n*.25,n,length,.08,.14,STONE)
		course(run+Y*.07-n*.22,n,length,.14,.05,TEAL)
		course(run+Y*.985-n*.231,n,length,.076,.082,TEAL,TIMBER)
		course(run+Y*1.034-n*.237,n,length,.022,.087,TRIM)
		for row in 14:
			var corner=base+side*(span-.31)*s+Y*(.3+row*.58)
			course(corner+n*.207,n,.56 if row%2 else .8,.56,.042,TRIM.darkened(.08+.024*(row%3)))
	course(base+Y*4.144-n*.24,n,span*2,.112,.12,LINEN)
	# The upper floor is a closed shell, with recessed glazing and shutters.
	plane_rect(stone,base+Y*6.2+n*.2,n,span*2,4.,HONEY)
	for trim in [[4.13,.14,.15],[4.30,.20,.25],[7.98,.11,.14],[8.16,.22,.28]]:
		course(base+Y*trim[0]+n*(.185+trim[2]*.5),n,span*2+.24,trim[1],trim[2],TRIM)
	course(base+Y*8.53+n*.045,n,span*2,.64,.31,STONE,BLOCK)
	course(base+Y*8.89+n*.052,n,span*2+.16,.105,.46,TRIM)
	for offset in windows:
		var s=1 if offset>0 else -1
		var on_balcony=has_portal and (absf(offset)==5. or absf(offset)==13.)
		upper_window(base+side*offset+n*.21,n,on_balcony)
		if has_portal and absf(offset)==13.:
			balcony(base+side*offset,n)
		if absf(offset)==windows.back():
			course(base+side*offset+n*.31+Y*8.5,n,1.26,.46,.12,TEAL,INLAY)
	if has_portal:
		for offset in [-1.52,1.52]:
			upper_window(base+side*offset+n*.21,n,true)
		if n.z<0: rail(base+n*.57+Y*4.35,n,6.)

func casement(base,n):
	var side=Y.cross(n)
	var p=base+Y*((SILL+HEAD)*.5)
	var h=HEAD-SILL
	plane_rect(glass,p,n,1.7,h,Color.WHITE)
	course(base+Y*(SILL-.05),n,1.99,.105,.72,TRIM,MARBLE)
	course(base+Y*(HEAD+.075),n,1.99,.15,.53,TRIM)
	course(base+Y*(HEAD+.18)+n*.225,n,2.14,.062,.16,HONEY)
	# Deep limestone returns. Keep the central panes transparent so the
	# sun reaches the ward, and the courtyard is visible from the beds.
	for s in [-1,1]:
		course(p+side*s*.89,n,.11,h,.46,TRIM)
		course(p+side*s*.8,n,.075,h,.145,TEAL,TIMBER)
		course(p+Y*s*(h*.5-.036),n,1.6,.072,.135,TEAL,TIMBER)
		course(p+side*s*.387,n,.027,h,.042,LINEN,TIMBER)
	course(p,n,.065,h,.10,TEAL,TIMBER)
	course(p+Y*.45,n,1.58,.067,.109,TEAL,TIMBER)
	course(p-Y*.295,n,1.58,.029,.045,LINEN)
	course(p-Y*.16-n*.085+side*.085,n,.135,.026,.057,GOLD,BRASS)
	# Retractable linen shades, partially drawn to different heights.
	var drop=.04+.83*pow(.5+.5*sin(p.z*1.6+p.x*.72),2.)
	var roll=base+Y*(HEAD-.06)-n*.145
	course(roll,n,1.66,.102,.091,LINEN)
	if drop>.16:
		panel(roll-Y*drop*.5,n,1.53,drop,Color("d4c6a9"))
		course(roll-Y*drop,n,1.54,.034,.028,TEAL)
		var cord=roll+side*.784
		beam(cord,cord-Y*1.07,.009,LINEN)
		course(cord-Y*1.076,n,.021,.065,.022,WOOD,TIMBER)

func upper_window(base,n,on_balcony):
	var side=Y.cross(n)
	var sill=4.46 if on_balcony else 5.08
	var h=6.67-sill
	var p=base+Y*(sill+h*.5)
	var shade=sin(base.x*1.9+base.z*4.15)
	var tint=TEAL.lightened(.045+.062*shade)
	var pane=GLASS.lightened(.09*shade)
	panel(p,n,1.54,h,pane,PANE)
	for s in [-1,1]:
		course(p+side*s*.85+n*.068,n,.18,h,.18,TRIM)
		course(p+side*s*.742+n*.09,n,.065,h,.086,tint,TIMBER)
		# Tilt a louvred shutter pair away from the face. Slats use one
		# surface each, with the hinge rails giving the profile its depth.
		var hinge=p+side*s*.93+n*.12
		var angle=-s*(.22+.16*shade)
		var axis=side.rotated(Y,angle)
		var out=n.rotated(Y,angle)
		var shutter=hinge+axis*s*.286
		course(shutter,out,.57,h,.048,tint.darkened(.23),TIMBER)
		for end in [-1,1]:
			course(shutter+axis*.251*end+out*.033,out,.065,h,.055,tint,TIMBER)
		for j in 10:
			var k=shutter+Y*h*(j-4.5)*.1+out*.03
			var edge=Y*h*.038-out*.019
			face(k-axis*.22-edge,k-axis*.22+edge,k+axis*.22+edge,k+axis*.22-edge,tint,TIMBER)
	course(p+n*.068,n,.042,h,.072,TRIM)
	course(p+n*.061,n,1.46,.045,.072,TRIM)
	course(base+Y*sill+n*.11,n,2.1,.11,.31,TRIM)
	course(base+Y*6.68+n*.09,n,1.87,.095,.16,TRIM)
	var spring=base+Y*6.72+n*.137
	low=true
	arch(spring,.742,.66,.189,.148,TRIM,side,GLASS,false,0,.045)
	low=false
	for i in [-1,0,1]:
		var angle=i*.76
		beam(spring,spring+side*(sin(angle)*.73)+Y*(cos(angle)*.65),.027,TRIM)
	course(spring+Y*.78,n,.15,.25,.082,HONEY)

func rail(p,n,width):
	var side=Y.cross(n)
	for y in [.13,.86,.975]:
		course(p+Y*y,n,width,.047,.048,IRON,BRASS)
	var sections=roundi(width/.96)
	var step=width/sections
	for i in range(sections+1):
		var post=p+side*(i*step-width*.5)
		course(post+Y*.5,n,.043,1.,.049,IRON,BRASS)
		if i==sections: continue
		# A folded bronze diamond between the handrail and lower rail.
		var mid=post+side*step*.5+Y*.49
		for s in [-1,1]:
			var corner=mid+side*step*.39*s
			beam(corner,mid+Y*.35,.024,SLATE,BRASS)
			beam(corner,mid-Y*.35,.024,SLATE,BRASS)

func balcony(p,n):
	var side=Y.cross(n)
	var depth=1.36 if n.z>0 else .93
	course(p+Y*4.29+n*depth*.5,n,4.55,.25,depth,TRIM)
	rail(p+Y*4.4+n*(depth-.05),n,4.43)
	for s in [-1,1]:
		var edge=p+side*s*2.2
		rail(edge+Y*4.4+n*(depth+.15)*.5,side*s,depth-.2)
		var corbel=p+side*s*1.52
		beam(corbel+n*.16+Y*3.46,corbel+n*(depth-.17)+Y*4.2,.19,HONEY)
		course(corbel+Y*4.11+n*(depth*.5),n,.28,.14,depth,TRIM)
	if p.x<0 and n.z>0: planter(p+side*1.56+Y*4.42+n*(depth*.57),.715,true)

func portico():
	# Three open bays with deep intradoses and stepped stone springers.
	for x in [-7.95,-3.85,3.85,7.95]:
		var p=X*x+Z*PORTICO
		collider(p+Y*1.38,Vector3(.88,2.76,.88))
		box(p+Y*.16,.92,.32,.92,SHALE,BLOCK)
		box(p+Y*.38,.86,.12,.87,TRIM)
		box(p+Y*1.53,.61,2.18,.61,HONEY,BLOCK)
		for s in [-1,1]:
			# Engaged colonnettes flanking each opening.
			drum(p+X*s*.27+Y*.48,.115,1.98,TRIM,MARBLE,8,.098)
		for part in [[.48,.105,.76],[2.5,.12,.71],[2.6,.105,.78],[2.70,.11,.93]]:
			box(p+Y*part[0],part[2],part[1],part[2],TRIM,MARBLE)
		box(p+Y*1.94+Z*.31,.31,.375,.047,TEAL,INLAY)
		box(p+Y*3.65,.58,1.81,.69,HONEY,BLOCK)
		# Across the soffit, beams run all the way back to the main wall.
		box(p+Y*4.25-Z*1.95,.49,.48,3.89,HONEY,BLOCK)
		for side in [-1,1]:
			box(p+X*side*.17+Y*4.012-Z*1.95,.056,.06,3.84,TRIM)
	for offset in [0.,-5.9,5.9]:
		var r=3.52 if offset==0. else 1.72
		var p=Vector3(offset,2.75,4.30)
		arch(p,r,1.44,.278,.70,TRIM,X,null,false,0,.085,HONEY)
		arch(p-Z*.065,r-.09,1.35,.098,.56,HONEY,X,null,false,0,.085)
		box(p+Y*1.587+Z*.027,.29,.341,.13,TRIM)
		for x in [-1,1]:
			box(p+X*x*(r+.166)+Z*.026+Y*.084,.31,.17,.082,TRIM)
	box(Vector3(0,4.614,2.27),16.7,.34,4.15,TRIM)
	box(Vector3(0,4.801,2.27),16.92,.1,4.33,STONE)
	box(Vector3(0,4.36,4.298),16.68,.112,.166,TRIM)
	# Ventilated wooden lining in the shade of the vaulted approach.
	for i in range(-9,10):
		var rib=Vector3(i*.846,4.402,1.943)
		box(rib,.106,.112,3.368,WOOD,TIMBER)
	for span in [[0.,7.14],[-5.9,3.62],[5.9,3.62]]:
		for k in range(1,11):
			var board_base=Vector3(span[0],4.433,.2+k*.302)
			box(board_base,span[1],.051,.288,Color("b58359"),TIMBER)
	for s in [-1,1]:
		rail(Vector3(s*6.37,4.853,4.23),Z,3.81)
		rail(Vector3(s*8.27,4.853,2.26),X*s,4.)
		planter(Vector3(s*7.58,4.85,3.58),.83,s>0)
		lamp(Vector3(s*5.87,4.44,2.38),.85)
		# Stone jambs frame the glazed sliding doors without narrowing the opening.
		var jamb=X*s*2.42+Z*.355
		box(jamb+Y*1.625,.436,3.25,.38,HONEY,BLOCK)
		for y in [.16,3.14]:
			box(jamb+Y*y,.57,.288,.505,TRIM,MARBLE)
		box(jamb+Y*2.11+Z*.24,.242,.55,.105,SLATE,BRASS)
		box(jamb+Y*2.113+Z*.287,.165,.439,.09,Color("ffe3a2"),LIGHT)
		box(jamb+Y*2.113+Z*.346,.026,.441,.026,SLATE,BRASS)
	box(Vector3(0,3.39,.38),5.41,.18,.46,TRIM)
	box(Vector3(0,3.554,.367),5.53,.155,.48,HONEY,BLOCK)
	# Patinated enamel in a brass rim. The lettering remains independent
	# of the stone textures so Godot can shape the Arabic at display size.
	var board=Vector3(0,5.053,4.39)
	box(board,9.,1.33,.16,SIGN)
	for s in [-1,1]:
		box(board+Y*s*.607+Z*.081,8.91,.039,.037,GOLD,BRASS)
		box(board+X*s*4.432+Z*.081,.04,1.18,.034,GOLD,BRASS)
		box(board+X*s*3.82+Z*.084,.78,.785,.029,TEAL,INLAY)
		for y in [-.45,.45]:
			box(board+X*s*4.315+Y*y+Z*.091,.052,.052,.024,GOLD,BRASS)
	lettering("المستشفى الأهلي العربي",board+Y*.195+Z*.095,.57,true)
	lettering("AL-AHLI ARAB HOSPITAL",board-Y*.329+Z*.095,.32,false)

func lettering(value,p,height,is_arabic):
	var text=Label3D.new()
	text.font=preload("res://fonts/NotoSansArabic-Regular.ttf") if is_arabic else preload("res://fonts/barlow-Barlow-Bold.ttf")
	text.font_size=128
	text.pixel_size=height/128.
	text.text=value
	text.position=p
	text.outline_size=0
	text.modulate=Color("f9efce")
	text.double_sided=false
	text.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(text)

func skyline():
	box(Vector3(0,8.15,-12.),35.98,.2,23.98,SHALE)
	# Set the stair headhouse back a little to let the roofline break
	# above the entry. Narrow projecting courses throw real sun shadows.
	var stair=Vector3(-.72,8.21,-3.9)
	box(stair+Y*1.355,6.65,2.71,5.3,HONEY,BLOCK)
	box(stair+Y*2.7,7.06,.215,5.72,TRIM)
	box(stair+Y*2.94,6.76,.285,5.44,HONEY)
	for i in [-1,0,1]:
		var p=stair+X*i*1.46+Y*1.37+Z*2.682
		panel(p,Z,.93,1.18,TEAL,TIMBER)
		for s in [-1,1]:
			box(p+X*s*.485,.108,1.2,.116,TRIM)
		arch(p+Y*.59+Z*.084,.439,.425,.145,.12,TRIM,X,GLASS,false,0,0.)
		for k in 6:
			box(p+Y*(k-2.5)*.167+Z*.037,.85,.042,.049,SLATE)
	box(stair+Y*.779+Z*2.725,5.47,.113,.28,TRIM)
	# Solar collectors and two ribbed water cisterns above the service wing.
	for z in [-6.,-9.]:
		var p=Vector3(12.4,8.22,z)
		drum(p,1.14,2.145,IRON,0,16)
		for k in [0.,.39,1.37,1.71,2.02]:
			drum(p+Y*k,1.175,.086,SLATE,0,16,-1.,false)
		drum(p+Y*2.146,1.12,.232,IRON,0,16,.47)
		drum(p+Y*2.38,.42,.12,SLATE,0,12)
		beam(p+X*1.14+Y*.29,p+X*2.+Y*.29,.124,SLATE)
		beam(p+X*2.+Y*.29,p+X*2.+Y*1.95,.124,SLATE)
	for x in [-11.,-8.,-5.]:
		var p=Vector3(x,9.12,-6.5)
		var tilt=.62
		var up=Y.rotated(X,tilt)
		var back=Z.rotated(X,tilt)
		solid(p,X*1.49,up*.052,back*1.245,SLATE,BRASS)
		solid(p+up*.067,X*1.426,up*.014,back*1.21,Color("294468"),PANE)
		for s in [-1,1]:
			beam(p+X*s-Y*.85-Z*.86,p+X*s-back*.92,.11,SLATE,BRASS)
