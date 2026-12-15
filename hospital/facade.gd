extends "res://hospital/palette.gd"

# A fictional, playable courtyard hospital. Each material is batched across
# all four elevations, including the 26 transparent ground-floor windows.
# Both openings are left clear for the sliders.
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
var upper=SurfaceTool.new()
var contacts=SurfaceTool.new()
var botany=preload("res://hospital/botany.gd").new()

func build():
	begin()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	upper.begin(Mesh.PRIMITIVE_TRIANGLES)
	contacts.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1,1]:
		elevation(Vector3(0,0,-12.+12*s),Z*s,18.,FRONT_WINDOWS,true)
		elevation(Vector3(18.*s,0,-12.),X*s,12.,SIDE_WINDOWS,false)
	portico()
	notice_case()
	entry_clock()
	shade_canopy()
	threshold_mat()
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
	var dark=ShaderMaterial.new()
	dark.shader=preload("res://hospital/upper_glass.gdshader")
	dark.set_shader_parameter("mottling",preload("res://textures/worn_cracked_plaster.jpg"))
	dark.set_shader_parameter("gamma_output",not linear_palette)
	surface(upper,dark,"UpperStorey")
	var occlusion=ShaderMaterial.new()
	occlusion.shader=preload("res://hospital/medical_shadow.gdshader")
	var shade=surface(contacts,occlusion,"PorticoShade")
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	botany.flush(self)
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
		var u=(v-p).dot(Y.cross(n))/w+.5
		tool.set_uv(Vector2(u,(v.y-p.y)/h+.5))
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
			var width=.56 if row%2 else .8
			var corner=base+side*(span-width*.5+.026)*s+Y*(.3+row*.58)
			var ashlar=TRIM.darkened(.08+.024*(row%3))
			var tile=corner+n*.235
			panel(tile,n,width,.56,ashlar)
			panel(tile-side*(s*width*.5)-n*.021,-side*s,.042,.56,ashlar)
	course(base+Y*4.144-n*.24,n,span*2,.112,.12,LINEN)
	upper_row(base,n,span,windows,has_portal)
	for trim in [[4.13,.14,.15],[4.30,.20,.25],[7.98,.11,.14],[8.16,.22,.28]]:
		course(base+Y*trim[0]+n*(.185+trim[2]*.5),n,span*2+.24,trim[1],trim[2],TRIM)
	course(base+Y*8.53+n*.045,n,span*2,.64,.31,STONE,BLOCK)
	course(base+Y*8.89+n*.052,n,span*2+.16,.105,.46,TRIM)
	if has_portal:
		for s in [-1,1]:
			contact_patch(base+X*s*10.,Vector2(16.,.53))
			downpipe(base+side*s*10.61,n)
	else:
		contact_patch(base,Vector2(.53,24.))
		condenser(base+side*2.26,n)
		condenser(base-side*6.79,n)

func contact_patch(p,size):
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2.ONE,Vector2(-1,-1),Vector2.ONE,Vector2(-1,1)]:
		var local=corner*(size*.5+Vector2.ONE*.59)
		contacts.set_uv2(size*.5)
		contacts.set_uv(local)
		contacts.add_vertex(p+Vector3(local.x,.018,local.y))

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

func upper_row(base,n,span,windows,has_portal):
	# Reach the glass through real jambs. The lower edge of the opening
	# follows the balcony deck and the clerestory sits under its own arch.
	var offsets=windows.duplicate()
	if has_portal:
		offsets.append_array([-1.52,1.52])
		offsets.sort()
	var cursor=-span
	var side=Y.cross(n)
	for offset in offsets:
		var outer=absf(offset)
		var walkout=has_portal and (outer==13. or (n.z>0 and outer<6.))
		var sill=5.08
		if walkout: sill=4.88 if outer<6. else 4.46
		var left=offset-.78
		var origin=base+side*offset
		plane_rect(stone,base+side*(cursor+left)*.5+Y*6.2+n*.2,n,left-cursor,4.,HONEY)
		plane_rect(stone,origin+Y*(4.2+sill)*.5+n*.2,n,1.56,sill-4.2,HONEY)
		plane_rect(stone,origin+Y*7.435+n*.2,n,1.56,1.53,HONEY)
		cursor=offset+.78
		upper_window(origin,n,sill)
		if has_portal and outer==13.: balcony(origin,n)
		if outer==windows.back():
			course(origin+n*.31+Y*8.5,n,1.26,.46,.12,TEAL,INLAY)
	plane_rect(stone,base+side*(cursor+span)*.5+Y*6.2+n*.2,n,span-cursor,4.,HONEY)

func upper_window(base,n,sill):
	var side=Y.cross(n)
	var h=6.67-sill
	var p=base+Y*(sill+h*.5)
	var seed=fposmod(sin(base.x*1.94+base.z*4.15)*39.421,1.)
	var tint=TEAL.lerp(Color("53766c"),seed)
	upper.set_uv2(Vector2(h,seed))
	plane_rect(upper,p-n*.144,n,1.56,h,Color.WHITE)
	for s in [-1,1]:
		var inner=p+side*s*.78
		# Painted reveal, a bronze shadow line and the outer dressed jamb.
		panel(inner+n*.028,-side*s,.35,h,Color("897767"))
		course(p+side*s*.839+n*.24,n,.158,h,.115,TRIM)
		course(p+side*s*.742-n*.088,n,.073,h,.108,tint,TIMBER)
		# One hinge per leaf. Vary opening angles separately, including
		# a few half-closed shutters, rather than mirroring the street.
		var roll=fposmod(seed*3.47+s*.38,1.)
		var hinge=p+side*s*.914+n*.315
		var angle=-s*(.113+.86*roll*roll+(1.93 if roll>.886 else 0.))
		var axis=side.rotated(Y,angle)
		var out=n.rotated(Y,angle)
		var shutter=hinge+axis*s*.331
		course(shutter,out,.658,h,.048,tint.darkened(.29),TIMBER)
		for end in [-1,1]:
			panel(shutter+axis*.299*end+out*.027,out,.061,h,tint,TIMBER)
		for j in 12:
			var k=shutter+Y*h*(j-5.5)/12.+out*.042
			var edge=Y*h*.034-out*.021
			face(k-axis*.27-edge,k-axis*.27+edge,k+axis*.27+edge,k+axis*.27-edge,tint,TIMBER)
		for y in [-.415,.409]:
			panel(shutter+Y*h*y+out*.066,out,.64,.047,IRON,BRASS)
	course(p-n*.089,n,.054,h,.058,TEAL,TIMBER)
	for y in [-.246,.235]:
		course(p-n*.092+Y*y*h,n,1.46,.036,.047,TEAL,TIMBER)
	course(base+Y*sill+n*.11,n,2.1,.11,.73,TRIM)
	course(base+Y*(sill-.08)+n*.234,n,1.86,.078,.28,STONE,BLOCK)
	course(base+Y*6.68+n*.091,n,1.87,.095,.47,TRIM)
	var spring=base+Y*6.72+n*.336
	low=true
	arch(spring,.742,.66,.189,.148,TRIM,side,Color("1a2526"),false,0,.045)
	low=false
	for i in [-1,0,1]:
		var angle=i*.76
		var end=spring+side*(sin(angle)*.73)+Y*(cos(angle)*.65)
		var edge=n.cross(end-spring).normalized()*.019
		face(spring-edge,spring+edge,end+edge,end-edge,TRIM)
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
			strap(corner,mid+Y*.35,n,.027)
			strap(corner,mid-Y*.35,n,.027)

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
	if p.x<0 and n.z>0:
		flowerbox(p+side*1.21+Y*4.42+n*(depth*.61),n,1.41)
	elif n.z<0:
		flowerbox(p-side*.9+Y*4.42+n*.507,n,.95)

func portico():
	# Three open bays with deep intradoses and stepped stone springers.
	for x in [-7.95,-3.85,3.85,7.95]:
		var p=X*x+Z*PORTICO
		contact_patch(p,Vector2(.92,.92))
		collider(p+Y*1.38,Vector3(.88,2.76,.88))
		box(p+Y*.16,.92,.32,.92,SHALE,BLOCK)
		box(p+Y*.38,.86,.12,.87,TRIM)
		box(p+Y*1.53,.61,2.18,.61,HONEY,BLOCK)
		for s in [-1,1]:
			# Engaged colonnettes flanking each opening.
			drum(p+X*s*.27+Y*.48,.115,1.98,TRIM,MARBLE,8,.098)
		for part in [[.48,.105,.76],[2.5,.12,.71],[2.6,.105,.78],[2.70,.11,.93]]:
			box(p+Y*part[0],part[2],part[1],part[2],TRIM,MARBLE)
		box(p+Y*1.94+Z*.31,.35,.417,.047,GOLD,BRASS)
		box(p+Y*1.94+Z*.34,.31,.375,.027,TEAL,INLAY)
		for k in [-1,1]:
			box(p+Y*(1.94+.224*k)+Z*.323,.48,.034,.117,TRIM)
		box(p+Y*3.65,.58,1.81,.69,HONEY,BLOCK)
		# Across the soffit, beams run all the way back to the main wall.
		box(p+Y*4.25-Z*1.95,.49,.48,3.89,HONEY,BLOCK)
		for side in [-1,1]:
			box(p+X*side*.17+Y*4.012-Z*1.95,.056,.06,3.84,TRIM)
	for offset in [0.,-5.9,5.9]:
		var r=3.52 if offset==0. else 1.72
		var p=Vector3(offset,2.75,4.30)
		arch(p,r,1.44,.278,.70,SHALE,X,null,false,0,.085,HONEY)
		cut_stones(p,r,25 if offset==0. else 15)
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
		flowerbox(Vector3(s*(6.37+.26*s),4.86,3.89),Z,2.4-.44*s)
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

func flowerbox(p,n,w):
	var side=Y.cross(n)
	course(p+Y*.198,n,w,.39,.45,Color("95583f"))
	course(p+Y*.36,n,w+.069,.078,.505,Color("bd7755"))
	course(p+Y*.401,n,w-.052,.009,.409,Color("372e1d"))
	var total=ceili(w*4.35)
	for i in total:
		var start=p+side*((i+.5)/total-.5)*w+Y*.37
		var tint=Color("708e43").lerp(Color("a7bc67"),.5+.49*sin(1.42*p.x+i*4.6))
		botany.branch(start,.277,botany.VINE,tint,6)
		var reach=.19+1.09*pow(absf(sin(i*3.27+p.x)),2.)
		if i%2==0:
			botany.spray(start+Y*.04,Y*.41,n.cross(Y)*.18,botany.HERBS,Color("bc9f83"),Y*.62+n)
		for k in 3:
			var anchor=start+n*(.11+k*.13)+Y*(.071*k)
			botany.spray(anchor,n*.279+Y*(.27-.18*k),side*.29,botany.VINE,tint,Y+n*.82)
		botany.spray(start+n*.588+Y*.214,-Y*reach+side*.27*sin(i*4.1),side*.235,botany.VINE,tint,Y*.51+n)
		if (i+roundi(p.x))%3!=0:
			var blossom=start+n*(.28+sin(i)*.08)+Y*(.3+.088*sin(i*2.7))
			botany.blossom(blossom,.147,Color("ff7e79") if p.x<0 else Color("f5ddbc"))

# Visible voussoirs follow the load-bearing ring, with a small open joint
# between stones. Raised facets catch low sun from either side of the court.
func cut_stones(origin,r,segments):
	var count=float(segments)
	for j in segments:
		var front=.038+.012*sin(14.1*j+r)
		var a0=(j+.018)*PI/count
		var a1=(j+.982)*PI/count
		var a=Vector3(-cos(a0),sin(a0)*(1.-.085*absf(cos(a0))),0)
		var b=Vector3(-cos(a1),sin(a1)*(1.-.085*absf(cos(a1))),0)
		var u=origin+a*Vector3(r,1.44,0)
		var v=origin+b*Vector3(r,1.44,0)
		var h=.257 if j!=segments/2 else .304
		var c=TRIM.lerp(STONE,.11+.29*absf(sin(29.34*j)))
		var top_u=u+a*h
		var top_v=v+b*h
		var bevel=Z*front
		var lu=u+a*.016+bevel
		var lv=v+b*.016+bevel
		var hu=top_u-a*.012+bevel
		var hv=top_v-b*.012+bevel
		face(lu,hu,hv,lv,c)
		face(u,lu,lv,v,c.darkened(.13))
		face(hu,top_u,top_v,hv,c)
		face(lu,u,top_u,hu,c.darkened(.12))
		face(lv,hv,top_v,v,c.darkened(.12))

# Rainwater outlets under the parapet, with their wall clips and drains.
func downpipe(base,n):
	var side=Y.cross(n)
	var tube=base+n*.416
	var paint=Color("46635e")
	drum(tube+Y*.206,.066,7.77,paint,BRASS,8,-1.,false)
	for y in [.52,1.61,3.8,4.59,6.42,7.83]:
		var clip=tube+Y*y
		drum(clip,.083,.086,SLATE,BRASS,8)
		course(clip+Y*.043-n*.128,n,.15,.043,.215,IRON,BRASS)
		course(clip+Y*.043-n*.202,n,.306,.097,.04,IRON,BRASS)
	var spout=tube+Y*7.875
	course(spout,n,.295,.25,.33,paint,BRASS)
	course(spout+Y*.109,n,.352,.067,.362,SLATE,BRASS)
	beam(tube+Y*.226,tube+Y*.064+n*.158,.113,paint,BRASS)
	var grate=tube+n*.188+Y*.023
	course(grate,n,.384,.016,.37,IRON)
	for i in range(-3,4):
		course(grate+side*i*.047+Y*.015,n,.018,.012,.33,SLATE,BRASS)

# A serviced side elevation. The covers sit beyond the reveal and above
# head height. All detail is part of the building batch.
func condenser(base,n):
	var side=Y.cross(n)
	var p=base+Y*2.997+n*.481
	var enamel=Color("c5c4aa")
	course(p,n,1.154,.685,.46,enamel)
	for s in [-1,1]:
		var bracket=p+side*s*.368-Y*.367
		course(bracket,n,.057,.062,.589,SLATE,BRASS)
		beam(bracket+n*.213,bracket-n*.251-Y*.37,.044,SLATE,BRASS)
	for i in 12:
		panel(p+n*.232+side*.315+Y*(i-5.5)*.032,n,.317,.019,Color("696b60"))
	var fan=p-side*.187+n*.235
	for i in 16:
		var a=side*cos(i*TAU/16.)+Y*sin(i*TAU/16.)
		var b=side*cos((i+1)*TAU/16.)+Y*sin((i+1)*TAU/16.)
		face(fan,fan+b*.292,fan+a*.292,fan,SLATE)
		face(fan+a*.277+n*.008,fan+b*.277+n*.008,fan+b*.257+n*.008,fan+a*.257+n*.008,enamel)
	for k in range(-5,6):
		var length=sqrt(.263*.263-pow(.047*k,2.))*2.
		panel(fan+Y*k*.047+n*.013,n,length,.014,enamel)
	panel(p+n*.235+side*.315+Y*.251,n,.211,.056,TEAL)
	var lead=p+side*.58-n*.125
	beam(lead,lead+side*.17-Y*.18,.052,IRON)
	beam(lead+side*.17-Y*.18,lead+side*.213-Y*.245-n*.188,.052,IRON)

# A shallow glazed notice case, with individual thumbtacks and loose
# curling corners. The papers are abstract and contain no patient details.
func notice_case():
	var p=Vector3(-3.39,1.82,.262)
	box(p,1.132,1.137,.128,TEAL,TIMBER)
	panel(p+Z*.069,Z,1.052,1.055,Color("876443"))
	for s in [-1,1]:
		box(p+Y*s*.534+Z*.103,1.132,.06,.133,TEAL,TIMBER)
		box(p+X*s*.536+Z*.103,.058,1.088,.133,TEAL,TIMBER)
	for i in 5:
		var center=p+Z*(.077+i*.004)
		var at=center+X*[-.294,.037,.315,-.209,.208][i]+Y*[.197,.205,.211,-.201,-.243][i]
		var w=[.31,.27,.25,.387,.301][i]
		var h=[.417,.383,.375,.35,.42][i]
		var tint=[LINEN,Color("86bab6"),TRIM,LINEN,Color("b1c9d4")][i]
		var angle=.048*sin(i*24.+.5)
		var x=X.rotated(Z,angle)
		var y=Y.rotated(Z,angle)
		var edge=x*w*.5
		var top=y*h*.5
		face(at-edge-top,at-edge+top,at+edge+top,at+edge-top,tint)
		var corners=at-top+edge
		face(corners-x*.067,corners+y*.055,corners+Z*.029,corners-x*.067,tint.darkened(.12))
		var pin=at+y*(h*.5-.018)+Z*.012
		box(pin,.017,.017,.022,[TEAL,Color("a64d32"),GOLD][i%3],BRASS)
		if i==3:
			postcard(at)
			continue
		for j in 8:
			var line=at+y*h*(.337-.086*j)+Z*.0018
			var width=w*(.21 if j==0 else .24+.149*absf(sin(j*.65+i)))
			var height=.009 if j==0 else .0018
			face(line-x*width-y*height,line-x*width+y*height,line+x*width+y*height,line+x*width-y*height,TEAL if j==0 else SLATE)
	plane_rect(glass,p+Z*.129,Z,1.028,1.018,Color.WHITE)
	box(p+X*.536+Z*.17,.026,.072,.036,GOLD,BRASS)

# Narrow wrought iron straps use two crossing ribbons. A full prism would
# spend most of its triangles on end caps and back faces only pixels wide.
func strap(a,b,n,thickness):
	var w=n.cross(b-a).normalized()*thickness*.5
	var d=n*thickness*.47
	face(a-w,a+w,b+w,b-w,SLATE,BRASS)
	face(a-d,a+d,b+d,b-d,IRON,BRASS)

func shade_canopy():
	# A sun-faded green canvas blind over the exposed east balcony.
	# Each stripe follows the slope and the small sag between the arms.
	var base=Vector3(13.,7.624,.236)
	var stripes=19
	for i in stripes:
		var tint=Color("446659") if i%2==0 else Color("c2b9a2")
		var start=base+X*((i-9.5)*.212)
		var end=start+X*.212
		var previous=start
		var next=end
		for j in range(1,5):
			var t=j*.25
			var offset=Z*t*1.35-Y*(.53*t+.104*sin(t*PI))
			var a=start+offset
			var b=end+offset
			face(previous,next,b,a,tint)
			previous=a
			next=b
		var mid=(previous+next)*.5
		face(previous,mid-Y*.168,next-Y*.13,next,tint)
		face(previous,previous-Y*.13,mid-Y*.168,previous,tint)
	for s in [-1,1]:
		var arm=base+X*1.865*s
		beam(arm,arm+Z*1.35-Y*.53,.039,IRON,BRASS)
		beam(arm-Y*.88,arm+Z*.79-Y*.32,.037,SLATE,BRASS)
	box(base,4.14,.137,.161,TEAL,BRASS)
	box(base+Z*1.326-Y*.567,4.1,.041,.045,IRON,BRASS)

func postcard(p):
	# A little drawing held up by a pin: red roof, sun, cypress and sea.
	var a=p+Z*.006
	panel(a+Y*.037,Z,.327,.137,Color("98c5d2"))
	panel(a-Y*.058,Z,.327,.052,Color("46789b"))
	panel(a-Y*.103,Z,.327,.039,Color("eac889"))
	var sun=a+Vector3(.099,.06,.003)
	for j in 10:
		var b=X.rotated(Z,TAU*j/10.)*.028
		var c=X.rotated(Z,TAU*(j+1)/10.)*.028
		face(sun,sun+c,sun+b,sun,Color("e5ad38"))
	var home=a+X*.028-Y*.021+Z*.003
	panel(home,Z,.118,.128,LINEN)
	face(home-X*.084+Y*.034,home+Y*.103,home+X*.078+Y*.034,home-X*.084+Y*.034,Color("bf5030"))
	panel(home+Z*.006-Y*.03,Z,.032,.066,TEAL)
	var tree=a-X*.088-Y*.046+Z*.003
	face(tree-X*.024,tree+Y*.138,tree+X*.027,tree-X*.024,Color("497042"))
	panel(tree-Y*.012,Z,.008,.057,WOOD)

func entry_clock():
	var center=Vector3(3.393,2.184,.259)
	# Fixed hands for the morning vignette.
	for i in 36:
		var angle=i*TAU/36.
		var a=Y.rotated(Z,-angle)
		var b=Y.rotated(Z,-angle-TAU/36.)
		face(center,center+a*.316,center+b*.316,center,LINEN)
		face(center+a*.316,center+a*.354+Z*.012,center+b*.354+Z*.012,center+b*.316,TEAL)
		face(center+a*.354+Z*.012,center+a*.354-Z*.08,center+b*.354-Z*.08,center+b*.354+Z*.012,SLATE)
		if i%3==0:
			var width=X.rotated(Z,-angle)*.011
			var start=center+a*.232+Z*.009
			face(start-width,start-width+a*.061,start+width+a*.061,start+width,IRON)
	for hand in [[2.24,.148,.023],[-.71,.23,.015]]:
		var stem=center+Z*.019
		beam(stem,stem+Y.rotated(Z,hand[0])*hand[1],hand[2],IRON)
	box(center+Z*.033,.031,.031,.011,GOLD,BRASS)

func threshold_mat():
	# Flush ribbed scraper. Ends before the sliding leaves' track and
	# keeps the building entrance level with the accessible paving.
	var p=Vector3(0,.019,.857)
	box(p,3.52,.012,1.173,Color("282923"))
	for s in [-1,1]:
		box(p+X*s*1.738+Y*.006,.039,.011,1.151,SLATE,BRASS)
		box(p+Z*s*.561+Y*.006,3.438,.011,.036,SLATE,BRASS)
	for row in range(-16,17):
		var mid=p+Z*row*.0323+Y*.007
		var tint=Color("4e4639").lerp(Color("87775c"),.21+.17*sin(row*1.24))
		for s in [-1,1]:
			var end=mid+X*1.701*s
			var wear=mid+X*(.67+.1*sin(row*.57))*s
			var edge=Z*.012*s
			face(mid+edge,mid-edge,wear-edge,wear+edge,tint.lightened(.045))
			face(wear+edge,wear-edge,end-edge,end+edge,tint)
