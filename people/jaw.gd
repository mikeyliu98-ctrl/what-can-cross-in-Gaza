extends RefCounted

# MakeHuman's helper meshes have a rigid head bind. Reuse that bind and
# add one local-space speech morph, shared across every copy of a body.
# The front of the jaw drops about 29 mm and swings back about 19 mm
# on the full-open adult mouth target. The back teeth barely move.
static var shapes={}

static func mesh_for(body:String,slot:String,source:ArrayMesh,bounds:AABB) -> ArrayMesh:
	var key=body+"/"+slot
	if shapes.has(key): return shapes[key]
	var arrays=source.surface_get_arrays(0)
	var pos:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var open=pos.duplicate()
	var colours=PackedColorArray()
	var beard=slot=="beard"
	if beard: colours=arrays[Mesh.ARRAY_COLOR]
	else: colours.resize(pos.size())
	var mid=bounds.get_center()
	var scale=bounds.size.x/.069
	for i in pos.size():
		var v=pos[i]
		var advance=clampf((v.z-mid.z)/bounds.size.z+.5,0.,1.1)
		var lower=1.
		if beard:
			# The generated beard shell also includes inner mouth faces.
			# Clear that UV island, and trim strands off the lower lip.
			var p=(uv[i]*4096.-Vector2(2944.,1440.))/Vector2(1152.,1344.)
			var rim=((p-Vector2(.682,.504))/Vector2(.062,.074)).length()
			colours[i].r*=smoothstep(.92,1.17,rim) if p.y<1.53 else 0.
			# Leave the moustache on the upper lip. Feather the lower
			# jaw motion toward the cheeks and the sides of the chin.
			lower=1.-smoothstep(-.009,.003,(v.y-mid.y)/scale)
			lower*=1.-smoothstep(.021,.071,absf(v.x)/scale)
		elif uv[i].x<.66:
			# Recess the tongue in warm shadow behind the incisors.
			colours[i]=Color(.26,.061,.048)
			lower=.8
		else:
			# The two dental islands almost touch along the gum line.
			var upper=uv[i].y>.1023 or (uv[i].y>.1021 and v.y>mid.y)
			if upper: lower=0.
			var light=lerpf(.18,1.,smoothstep(.47,.98,advance))
			colours[i]=Color(1.,.945,.84)*light*(1. if upper else .52)
		open[i]=v+Vector3(0.,-.029,-.019)*scale*advance*lower
	arrays[Mesh.ARRAY_COLOR]=colours
	var target=[]
	target.resize(Mesh.ARRAY_MAX)
	target[Mesh.ARRAY_VERTEX]=open
	target[Mesh.ARRAY_NORMAL]=arrays[Mesh.ARRAY_NORMAL]
	target[Mesh.ARRAY_TANGENT]=arrays[Mesh.ARRAY_TANGENT]
	var result=ArrayMesh.new()
	result.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	result.add_blend_shape("mouth_open")
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[target])
	shapes[key]=result
	return result
