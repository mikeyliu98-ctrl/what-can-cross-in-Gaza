extends RefCounted

# A little nursery. Sprays share a single cut-out atlas and shader, including
# their shadows. Each patch of planting can be culled as a unit.
const OLIVE=0
const CITRUS=1
const VINE=2
const HERBS=3
const UP=Vector3.UP
const FORWARD=Vector3.BACK
var rand=RandomNumberGenerator.new()
var leaves=SurfaceTool.new()
static var finish

func _init():
	if finish==null:
		rand.seed=73002
		finish=ShaderMaterial.new()
		finish.shader=preload("res://hospital/botany.gdshader")
		finish.set_shader_parameter("sprays",atlas())
	rand.seed=1266
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)

# Build all four forms at once, from lanceolate olive leaves to tiny
# flowers. A darker second lobe and pale midrib suggest folded leaves.
func atlas():
	var parts=PackedStringArray(['<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="256">'])
	for kind in 4:
		var stems=[7,5,5,11][kind]
		var pairs=[8,5,5,4][kind]
		for s in stems:
			var a=2.*s/(stems-1)-1.
			var root=Vector2(128+kind*256,254)
			var tip=root+Vector2(a*90,-204+absf(a)*rand.randf_range(42.,95.))
			var width=[6.,16.,20.,5.][kind]
			var length=[38.,39.,34.,24.][kind]
			parts.append('<path d="M%.1f %.1f L%.1f %.1f" stroke="#9e8f64" stroke-width="2.7"/>'%[root.x,root.y,tip.x,tip.y])
			for j in pairs:
				var p=root.lerp(tip,.16+.83*j/(pairs-1))
				for side in [-1,1]:
					var angle=rad_to_deg(atan2(a*.48,1))+side*rand.randf_range(22,67)
					var w=width*rand.randf_range(.8,1.08)
					var h=length*rand.randf_range(.69,1.1)
					if ((p.x-kind*256<40 and side<0) or (p.x-kind*256>216 and side>0)): h*=.68
					var lum=rand.randi_range(180,254)
					parts.append('<g transform="translate(%.1f %.1f) rotate(%.1f) scale(%.1f %.1f)"><path fill="#%02x%02x%02x" d="M0 0 Q1.7 -.4 0 -1 Q-1.6 -.4 0 0"/><path fill="#293521" opacity=".23" d="M0 0 Q1.7 -.4 0 -1Z"/></g>'%[p.x,p.y,angle,w,h,lum,lum,lum])
			if kind==HERBS:
				for j in 9:
					parts.append('<ellipse cx="%.1f" cy="%.1f" rx="3.3" ry="3.9" fill="#%s"/>'%[tip.x+rand.randf_range(-4,4),tip.y-3.1*j,["d4a9ff","b893ed","f8cefb"][j%3]])
	parts.append('</svg>')
	var image=Image.new()
	var result=image.load_svg_from_string(''.join(parts))
	assert(result==OK)
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func spray(p,stem,side,kind,tint,normal):
	leaves.set_color(tint.srgb_to_linear().lerp(tint,.24))
	var n=normal.normalized()
	var u=(kind+.01)*.25
	var end=u+.245
	var base=p-side
	var tip=p+stem-side
	leaves.set_normal(n)
	leaves.set_uv(Vector2(u,.998))
	leaves.add_vertex(base)
	leaves.set_uv(Vector2(u,.002))
	leaves.add_vertex(tip)
	leaves.set_uv(Vector2(end,.002))
	leaves.add_vertex(tip+side*2)
	leaves.add_vertex(tip+side*2)
	leaves.set_uv(Vector2(end,.998))
	leaves.add_vertex(base+side*2)
	leaves.set_uv(Vector2(u,.998))
	leaves.add_vertex(base)

func branch(p,r,kind,tint,count):
	for i in count:
		var d=FORWARD.rotated(UP,2.4*i+rand.randf_range(-.41,.4))
		var e=(d+UP*rand.randf_range(-.72,1.85)).normalized()
		var spread=d.cross(UP).rotated(e,rand.randf_range(-1.2,1.2))
		var t=tint*rand.randf_range(.81,1.21)
		var stem=e*r*rand.randf_range(.82,1.51)
		spray(p,stem,spread*r*.57,kind,t,UP*.93+e*.72)

func flowerbed(p,w,d,kind=CITRUS):
	var step=.39 if kind==HERBS else .54
	var nx=ceili(w/step)
	var nz=ceili(d/step)
	for i in nx:
		for j in nz:
			var base=p+Vector3((i+.5)*w/nx+rand.randf_range(-.11,.11)-w*.5,-.029,(j+.5)*d/nz+rand.randf_range(-.11,.11)-d*.5)
			var tint=Color("657837").lerp(Color("acbd68"),rand.randf())
			if kind==HERBS: tint=Color("b8c2ad")
			var h=rand.randf_range(.32,.68)
			for k in 5:
				var dir=FORWARD.rotated(UP,2.4*k+i+j)
				spray(base,(dir*.53+UP)*h,dir.cross(UP)*.32,kind,tint,dir*.14+UP)

func flush(parent):
	leaves.index()
	var view=MeshInstance3D.new()
	view.mesh=leaves.commit()
	view.material_override=finish
	parent.add_child(view)
	leaves.clear()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
