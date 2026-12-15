extends StaticBody3D

# Local +Z faces the street. All dimensions below are in metres.
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const STONE=Color("c9ac83")
const TRIM=Color("edd9b5")
const SHALE=Color("857060")
const WOOD=Color("724631")
const IRON=Color("343937")
const GOLD=Color("c99b52")
const DARK=Color("24201f")
const GLASS=Color("455d61")
const BLOCK=1
const TIMBER=2
const PANE=3
const BRASS=4
const LIGHT=5
const TILE=6
const CARPET=7
const WATER=8
const DAYLIGHT=9
const INLAY=10
const MARBLE=11
static var finish
var mesh_tool=SurfaceTool.new()
var low=false

func begin():
	mesh_tool.begin(Mesh.PRIMITIVE_TRIANGLES)

func bake():
	if finish==null:
		finish=ShaderMaterial.new()
		finish.shader=preload("res://masonry.gdshader")
		finish.set_shader_parameter("grain",preload("res://textures/worn_cracked_plaster.jpg"))
		finish.set_shader_parameter("patina",preload("res://textures/worn_mossy_plasterwall.jpg"))
		finish.set_shader_parameter("plaster_nr",preload("res://textures/plaster_nr.jpg"))
		finish.set_shader_parameter("ashlar_nr",preload("res://textures/ashlar_nr.jpg"))
	var view=MeshInstance3D.new()
	view.mesh=mesh_tool.commit()
	mesh_tool.clear()
	view.material_override=finish
	add_child(view)
	return view

func face(a,b,c,d,tint,material=0):
	var normal=(d-a).cross(b-a).normalized()
	if normal.length_squared()<.5: normal=(c-b).cross(b-a).normalized()
	mesh_tool.set_normal(normal)
	mesh_tool.set_color(tint)
	mesh_tool.set_uv(Vector2(material,0))
	for v in [a,b,c,a,c,d]:
		mesh_tool.add_vertex(v)

func solid(p,r,h,n,tint,material=0):
	face(p-r-h+n,p-r+h+n,p+r+h+n,p+r-h+n,tint,material)
	face(p+r-h-n,p+r+h-n,p-r+h-n,p-r-h-n,tint,material)
	face(p+r-h+n,p+r+h+n,p+r+h-n,p+r-h-n,tint,material)
	face(p-r-h-n,p-r+h-n,p-r+h+n,p-r-h+n,tint,material)
	face(p-r+h+n,p-r+h-n,p+r+h-n,p+r+h+n,tint,material)
	face(p-r-h-n,p-r-h+n,p+r-h+n,p+r-h-n,tint,material)

func box(p,w,h,d,tint,material=0):
	solid(p,X*w*.5,Y*h*.5,Z*d*.5,tint,material)

func beam(a,b,w,tint,material=0):
	var dir=(b-a).normalized()
	var r=dir.cross(Y if absf(dir.y)<.99 else Z).normalized()*w*.5
	solid((a+b)*.5,r,(b-a)*.5,r.cross(dir),tint,material)

func drum(p,r,h,tint,material=0,sides=16,upper=-1.0,cap=true):
	if upper<0: upper=r
	var top=p+Y*h
	for i in sides:
		var a=Z.rotated(Y,(i-.5)*TAU/sides)
		var b=Z.rotated(Y,(i+.5)*TAU/sides)
		face(p+a*r,top+a*upper,top+b*upper,p+b*r,tint,material)
		if cap: face(top,top+b*upper,top+a*upper,top,tint,material)

func dome(p,r,h,tint,material=0,sides=20):
	var count=4 if low else 9
	var last=p
	var radius=r
	for i in range(1,count+1):
		var angle=PI*.5*i/count
		var up=p+Y*h*sin(angle)
		var radius2=maxf(.01,r*cos(angle))
		drum(last,radius,up.y-last.y,tint,material,sides,radius2,false)
		radius=radius2
		last=up

func column(p,h,r,tint=TRIM):
	drum(p,r,h,tint,MARBLE,12,r*.88)
	for part in [[0,1.42,.16],[.16,1.18,.09],[h-.42,1.06,.08],[h-.34,1.28,.19]]:
		drum(p+Y*part[0],r*part[1],part[2],tint,MARBLE,12)
	box(p+Y*(h-.10),r*3.2,.20,r*3.2,TRIM,MARBLE)

# A pointed arch made of individual wedge stones. Optional tympanum fills
# the opening, while open arcades retain an intrados, soffit and reverse.
func arch(p,r,rise,band,depth,tint,side=X,fill=null,striped=false,material=0,pointed=.38,spandrel=null):
	var normal=side.cross(Y)
	var n=6 if low else 16
	var last
	for j in range(n+1):
		var t=PI*j/n
		var x=-cos(t)
		var y=sin(t)*(1.-pointed*absf(x))
		var a=p+side*x*r+Y*y*rise
		var b=p+side*x*(r+band)+Y*y*(rise+band)
		if j>0:
			var c=SHALE if striped and j%2==0 else tint*(.91+.09*absf(sin(j*19.)))
			var u=last[0]
			var v=last[1]
			var back=normal*depth
			face(u,v,b,a,c,material)
			face(a-back,b-back,v-back,u-back,c,material)
			face(u-back,u,a,a-back,c*.89,material)
			face(v,b,b-back,v-back,c,material)
			if spandrel!=null:
				var lintel=p.y+rise+band+.12
				var ta=Vector3(v.x,lintel,v.z)
				var tb=Vector3(b.x,lintel,b.z)
				face(v,ta,tb,b,spandrel,BLOCK)
				face(b-back,tb-back,ta-back,v-back,spandrel,BLOCK)
			if fill!=null:
				var inset=normal*.035
				face(p-inset,u-inset,a-inset,p-inset,fill,PANE if fill==GLASS else 0)
		last=[a,b]

func window(p,w,h,side=X,arched=true,inside=false):
	var n=side.cross(Y)
	var tint=TRIM.darkened(.08)
	solid(p+n*.02,side*(w*.5+.11),Y*(h*.5+.1),n*.04,tint)
	solid(p+n*.065,side*w*.5,Y*h*.5,n*.016,GLASS,DAYLIGHT if inside else PANE)
	solid(p-Y*h*.5+n*.12,side*(w*.5+.17),Y*.081,n*.19,TRIM)
	if arched: arch(p+Y*h*.5+n*.14,w*.5,w*.55,.14,.12,tint,side,GLASS)
	if low: return
	for j in [-1,0,1]:
		solid(p+side*w*.48*j+n*.11,side*.032,Y*h*.5,n*.034,IRON,BRASS)
	for j in [-.42,0,.42]:
		solid(p+Y*h*j+n*.11,side*w*.5,Y*.023,n*.035,IRON,BRASS)

func portal(p,r,h,striped=false,side=X):
	var n=side.cross(Y)
	var rise=r*1.14
	solid(p+Y*h*.5+n*.04,side*r,Y*h*.5,n*.06,DARK)
	arch(p+Y*h+n*.26,r,rise,.29,.26,TRIM,side,DARK,striped)
	arch(p+Y*h+n*.19,r+.32,rise+.32,.1,.18,STONE,side)
	for i in [-1,1]:
		solid(p+side*(r+.18)*i+Y*h*.5+n*.16,side*.18,Y*h*.5,n*.16,TRIM,BLOCK)
		column(p+side*(r+.32)*i+n*.32,h,.14)
		var leaf=p+side*r*.49*i+n*.13
		solid(leaf+Y*h*.5,side*r*.475,Y*h*.5,n*.026,WOOD,TIMBER)
		for j in 3:
			var panel=leaf+Y*h*(j+.5)/3.
			solid(panel+n*.035,side*r*.384,Y*h*.132,n*.019,WOOD.lightened(.12),TIMBER)
			solid(panel+n*.061,side*r*.32,Y*h*.105,n*.014,WOOD,TIMBER)
		solid(leaf-side*r*.32*i+Y*1.05+n*.105,side*.043,Y*.17,n*.05,GOLD,BRASS)
	for j in range(-4,5):
		var t=j*.305
		beam(p+Y*h+n*.24,p+Y*(h+rise*cos(t)*(1.-.38*absf(sin(t))))+side*r*sin(t)+n*.24,.038,GOLD,BRASS)
	solid(p+Y*h+n*.23,side*r,Y*.065,n*.06,IRON,BRASS)
	solid(p+Y*.018+n*.24,side*(r+.6),Y*.05,n*.52,TRIM,MARBLE)

func planter(p,scale_factor=1.,blooms=false):
	var s=scale_factor
	var base=Color("995739")
	drum(p,.33*s,.087*s,base,0,14)
	drum(p+Y*.08*s,.305*s,.61*s,base,0,14,.49*s)
	drum(p+Y*.57*s,.472*s,.05*s,TRIM,INLAY,14,.48*s)
	drum(p+Y*.66*s,.512*s,.09*s,base,0,14)
	drum(p+Y*.75*s,.43*s,.013*s,DARK,0,14)
	var root=p+Y*.76*s
	for j in 17:
		var n=Z.rotated(Y,j*2.4)
		var side=Y.cross(n)
		var end=root+(n*(.27+.29*absf(sin(j*2.61)))+Y*(.56+.51*sin(j*4.77)))*s
		var twig=end-root
		beam(root,end,.018*s,Color("63613e"))
		for k in range(1,6):
			var stalk=root+twig*(k/5.)
			for d in [-1,1]:
				var mid=stalk+(side*d*.12+n*.066+Y*.064)*s
				var hue=Color("627344") if (k+j)%2 else Color("495c36")
				face(stalk,mid+n*.064*s,mid+(mid-stalk)*.79,mid-n*.064*s,hue)
		if blooms and j%2==0:
			for k in 5:
				var a=n.rotated(Y,k*TAU/5.)
				var mid=end+(a*.05+Y*.022)*s
				face(end,mid+a.cross(Y)*.05*s,mid+a*.044*s,mid-a.cross(Y)*.05*s,Color("b34e63") if j%4 else Color("e38e85"))

func lamp(p,drop):
	beam(p,p-Y*drop,.025,IRON,BRASS)
	var base=p-Y*drop
	drum(base-Y*.36,.16,.36,Color("ffd792"),LIGHT,8)
	drum(base,.23,.17,GOLD,BRASS,8,.04)
	drum(base-Y*.47,.055,.12,GOLD,BRASS,8,.2)
	for j in 4:
		var q=base+Z.rotated(Y,j*PI*.5)*.16
		beam(q,q-Y*.36,.024,IRON,BRASS)

func plaque(label,p,w):
	var sign=Label3D.new()
	sign.font=preload("res://fonts/NotoSansArabic-Regular.ttf")
	sign.font_size=112
	sign.pixel_size=minf(.006,w/sign.font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,112).x)
	sign.outline_size=0
	sign.modulate=Color("f7dfb0")
	sign.position=p+Z*.056
	sign.text=label
	sign.double_sided=false
	sign.visibility_range_end=50
	add_child(sign)
	box(p,w,.83,.09,Color("264438"),BRASS)
	for s in [-1,1]:
		box(p+Y*.385*s+Z*.05,w,.034,.02,GOLD,BRASS)
