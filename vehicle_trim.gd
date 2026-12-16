extends RefCounted

# A small mesh builder for millimetre-scale cab parts. One draw per rigid
# group, including the instrument markings and all the stitching.
var points=PackedVector3Array()
var normals=PackedVector3Array()
var colours=PackedColorArray()
var indices=PackedInt32Array()
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK

func finish(parent,material):
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=points
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_COLOR]=colours
	a[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var item=MeshInstance3D.new()
	item.mesh=mesh
	item.material_override=material
	item.layers=1<<18
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item

func vertex(p,n,c):
	points.append(p)
	normals.append(n)
	colours.append(c)

func join(a,b,c,d):
	indices.append_array(PackedInt32Array([a,b,c,a,c,d]))

func face(p,x,y,c):
	var i=points.size()
	var n=x.cross(y).normalized()
	for pt in [p-x-y,p+x-y,p+x+y,p-x+y]: vertex(pt,n,c)
	join(i,i+1,i+2,i+3)

func line(a,b,width,c):
	var d=(b-a)*.5
	face(a+d,d,Z.cross(d).normalized()*width*.5,c)

# Rounded die-cast bezels, with a continuous bevel and a recessed side.
func panel(p,w,h,r,depth,c,roll=0.):
	var orient=Basis(Z,roll)
	var bevel=minf(r*.55,depth*.29)
	var start=points.size()
	vertex(p,Z,c)
	var count=20
	for layer in 3:
		for corner in 4:
			var anchor=Vector3((w*.5-r)*(1 if corner in [0,3] else -1),(h*.5-r)*(1 if corner<2 else -1),0)
			for k in 5:
				var a=(corner+k*.25)*PI*.5
				var n=Vector3(cos(a),sin(a),0)
				var edge=orient*(anchor+n*(r-bevel if layer==0 else r))
				var j=points.size()
				var prev=j-1 if corner!=0 or k!=0 else j+count-1
				if layer==0:
					vertex(p+edge,Z,c)
					indices.append_array(PackedInt32Array([start,prev,j]))
				else:
					vertex(p+edge-Z*(bevel if layer==1 else depth),(orient*n+Z*(.42 if layer==1 else 0.)).normalized(),c)
					join(prev-count,j-count,j,prev)

func tube(path,radii,c,steps=9,closed=false):
	var size=path.size()
	var first=points.size()
	var prior=Vector3.ZERO
	for i in size:
		var a=path[posmod(i-1,size) if closed else maxi(0,i-1)]
		var b=path[(i+1)%size if closed else mini(i+1,size-1)]
		var axis=(b-a).normalized()
		var up=prior if i else (Y if absf(axis.z)>.94 else Z)
		var right=axis.cross(up).normalized()
		up=right.cross(axis).normalized()
		prior=up
		var radius=radii if radii is float or radii is int else radii[i]
		var row=points.size()
		for j in steps:
			var angle=j*TAU/steps
			var n=cos(angle)*up+sin(angle)*right
			vertex(path[i]+n*radius,n,c)
			if i or closed:
				var before=row-steps if i else first+(size-1)*steps
				var next=(j+1)%steps
				join(before+j,before+next,row+next,row+j)

func ring(p,r,thick,c,steps=40,sides=8):
	var path=[]
	for i in steps:
		var angle=i*TAU/steps
		path.append(p+Vector3(cos(angle),sin(angle),0)*r)
	tube(path,thick,c,sides,true)

func oval(p,r,c,angle=0.,steps=14):
	var turn=Basis(Z,angle)
	for i in 9:
		var phi=PI*(i/8.-.5)
		var row=points.size()
		for j in steps:
			var a=TAU*j/steps
			var n=Vector3(cos(phi)*cos(a),sin(phi),cos(phi)*sin(a))
			vertex(p+turn*(r*n),turn*(n/r).normalized(),c)
			if i:
				var next=(j+1)%steps
				join(row+j-steps,row+next-steps,row+next,row+j)

const DIGITS=[63,6,91,79,102,109,125,7,127,111]
func digit(p,d,height,c):
	var mask=DIGITS[d]
	var x=X*height*.24
	var y=Y*height*.50
	var thick=height*.1
	for k in 7:
		if mask&(1<<k):
			var a=[-x+y,x+y,x,x-y,-x-y,-x,-x][k]
			var b=[x+y,x,x-y,-x-y,-x,-x+y,x][k]
			line(p+a.lerp(b,.065),p+a.lerp(b,.935),thick,c)
