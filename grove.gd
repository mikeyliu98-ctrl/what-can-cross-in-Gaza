extends RefCounted

var st=SurfaceTool.new()
var rng=RandomNumberGenerator.new()
const UP=Vector3.UP

func face(a,b,c,tint,normal):
	st.set_color(tint)
	st.set_normal(normal)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func pole(a,b,r,tip,tint=Color("645039")):
	var axis=(b-a).normalized()
	var side=axis.cross(Vector3.RIGHT).normalized()
	for i in 8:
		var u=side.rotated(axis,i*TAU/8)
		var v=side.rotated(axis,(i+1)*TAU/8)
		var shade=tint*rng.randf_range(.8,1.08)
		face(a+u*r,b+u*tip,b+v*tip,shade,u)
		face(a+u*r,b+v*tip,a+v*r,shade,u)

# A twig carries small, bent sprays with a darker underside.
func crown(center):
	for i in 32:
		var dir=Vector3(rng.randf_range(-1,1),rng.randf_range(-.7,.98),rng.randf_range(-1,1)).normalized()
		var v=center+dir*rng.randf_range(.12,.87)
		var lateral=dir.cross(UP).normalized()
		var tint=Color("536036").lerp(Color("879052"),rng.randf())*(.78+.22*dir.y)
		for j in [-1,0,1]:
			var stem=dir*.37+lateral*j*.25
			var tip=v+stem+UP*rng.randf_range(-.15,.18)
			var spread=stem.cross(UP).normalized()*rng.randf_range(.068,.135)
			var middle=v.lerp(tip,.52)+UP*.065
			var n=(dir+UP*1.6).normalized()
			face(v,middle-spread,tip,tint,n)
			face(tip,middle+spread,v,tint*.87,n)

func palm_frond(apex,i):
	var dir=Vector3.RIGHT.rotated(UP,i*2.399)
	var side=dir.cross(UP)
	var height=lerpf(2.4,-1.7,i/19.0)
	var reach=2.8-absf(height)*.5
	var last=apex
	var tint=Color("7d8745").lerp(Color("3d5329"),i/19.0)*rng.randf_range(.9,1.14)
	for k in range(1,13):
		var t=k/12.0
		var point=apex+dir*t*reach+UP*(height*t+3.45*t*(1-t))
		var n=(UP*reach-dir*(height+3.45*(1-2*t))).normalized()
		face(last-side*.04,last+side*.04,point+side*.04,tint*1.3,n)
		face(point+side*.04,point-side*.04,last-side*.04,tint,n)
		for s in [-1,1]:
			var length=.11+.48*sin(t*PI)
			var leaf=point+side*s*length+dir*(.18+t*.15)-UP*length*rng.randf_range(.4,.96)
			face(last,point,leaf,tint*rng.randf_range(.75,1.25),(n+side*s*.64).normalized())
		last=point

func build(palm):
	rng.seed=739
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk=Vector3(.32,6.6 if palm else 2.5,-.05)
	if palm:
		for i in 24:
			var a=trunk*i/24
			var b=trunk*(i+1)/24
			pole(a,b,.207+.08*exp(-i*.5),.18,Color("897050"))
		for i in 20:
			palm_frond(trunk,i)
	else:
		pole(Vector3.ZERO,trunk,.235,.127)
		for i in 11:
			var dir=Vector3.RIGHT.rotated(UP,2.4*i)
			var end=trunk+dir*rng.randf_range(.65,2.16)+UP*rng.randf_range(.28,2.1)
			pole(trunk-UP*.52,end,.11,.025)
			crown(end)
		crown(trunk+UP*2.34)
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=1
	st.set_material(mat)
	return st.commit()
