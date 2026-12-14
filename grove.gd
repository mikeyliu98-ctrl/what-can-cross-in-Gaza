extends RefCounted

var st=SurfaceTool.new()
var rng=RandomNumberGenerator.new()
const UP=Vector3.UP

func face(a,b,c,tint):
	st.set_color(tint)
	st.set_normal((b-a).cross(c-a).normalized())
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func pole(a,b,r,tip):
	var axis=(b-a).normalized()
	var normal=axis.cross(Vector3.RIGHT).normalized()
	for i in 6:
		var u=normal.rotated(axis,i*TAU/6)
		var v=normal.rotated(axis,(i+1)*TAU/6)
		var bark=Color("4e4031")*rng.randf_range(.8,1.15)
		face(a+u*r,b+u*tip,b+v*tip,bark)
		face(a+u*r,b+v*tip,a+v*r,bark)

func crown(center):
	for i in 76:
		var a=rng.randf()*TAU
		var axis=Vector3(cos(a),rng.randf_range(-.65,.8),sin(a))
		var v=center+axis*rng.randf_range(.06,1.11)
		var spread=axis.cross(UP)*rng.randf_range(.08,.27)
		var tip=v+axis*.42+UP*.11
		var c=Color("596137")*rng.randf_range(.64,1.37)
		face(v-spread,tip,v+spread,c)
		face(tip,v+spread,v-UP*.17,c*.83)

func build(palm):
	rng.seed=739
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk=Vector3(.32,6.6 if palm else 2.5,-.05)
	pole(Vector3.ZERO,trunk,.235,.127)
	if palm:
		for i in 18:
			var dir=Vector3.RIGHT.rotated(UP,i*2.399)
			var side=dir.cross(UP)
			var size=rng.randf_range(.62,1.07)
			var rise=rng.randf_range(-.4,1.86)
			var prev=trunk
			for j in range(1,13):
				var t=j/12.0
				var next=trunk+dir*t*3.6*size+UP*(rise*t+sin(t*PI)*.88-1.42*t*t)
				var c=Color("50542c")*rng.randf_range(.67,1.37)
				pole(prev,next,.044,.032)
				for s in [-1,1]:
					var end=next+side*s*(.21+sin(t*PI)*.24)-UP*.24+dir*.23
					face(prev,next,end,c)
					face(prev,prev+(end-next)*.67,end,c*.88)
				prev=next
	else:
		for i in 10:
			var dir=Vector3.RIGHT.rotated(UP,2.4*i)
			var end=trunk+dir*rng.randf_range(.65,2.35)+UP*rng.randf_range(.52,2.16)
			pole(trunk-UP*.52,end,.11,.025)
			crown(end)
		crown(trunk+UP*2.34)
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=1
	st.set_material(mat)
	return st.commit()
