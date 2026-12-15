extends Node3D

# A rigged resident: a MakeHuman body from models/people/<body>.glb, dressed
# in the garments modelled for it in Blender (tools/blender/people.py) and
# moved by motion capture from models/people/motions.glb
# (tools/blender/motions.py). walker.gd decides who the person is and what
# they are doing; this node blends the clips, turns the head, opens the
# mouth and blinks, and carries the props.
#
# Clips are sampled and blended here rather than in an AnimationTree so the
# same code can pose a figure outside the scene tree (block.gd bakes posed
# passers-by into static meshes for the street).

const DIR="res://models/people/"
const BODIES=["woman","man","nonbinary","elder_woman","elder_man"]
const HAIR_KINDS=["hair_short","hair_long","beard"]
const TOPS=["shirt","sweater","jacket","jilbab","thobe","jalabiya"]
const LEGS=["trousers","jilbab","thobe","jalabiya"]
const LONG=["jilbab","thobe","jalabiya"]
const HEADS=["hijab","hijab_crew","kufiya"]
const FEET=["shoes","boots"]
const SPINE=["spine_01","spine_02","spine_03","neck_01","head"]
# Beyond this the low-detail copies take over.
const NEAR=18.0
const Jaw=preload("res://people/jaw.gd")
const FACIAL_DETAIL=["eyes","teeth","lashes"]

static var scenes={}
static var anims={}
static var info={}
static var maps={}
static var shaders={}
static var mask_texture
# A swatch from each diffuse map normalizes the source complexion.
# Character selection still owns skin tone. Each face loads once on demand.
const PORTRAITS={
	"woman":["a","d19a7b"],
	"man":["b","edb79c"],
	"nonbinary":["c","e5b497"],
	"elder_woman":["d","e1a888"],
	"elder_man":["e","df9a73"]
}
static var portraits={}
# The motion skeleton's rest: each bone's local rest rotation and its
# parent's rest rotation in skeleton space.
static var motion_rest={}
static var motion_parent={}

var body_name=""
var root:Node3D
var skeleton:Skeleton3D
var parts={}
var lows={}
var worn=[]
var body:MeshInstance3D
var rest=[]
var bone={}
var bone_count=0
var rot=[]
# Per bone, clip rotations become this body's as pre*q*post: the turn each
# bone makes away from the motion skeleton's rest, carried over in
# skeleton space onto this body's rest (MakeHuman bodies differ in bone
# roll, most of all in the toes).
var pre=[]
var post=[]
var pelvis_pos=Vector3.ZERO
var pelvis_rest=Vector3.ZERO
var motion=1.0
var masks={}
var skin_material:ShaderMaterial
var eye_material:ShaderMaterial
var lash_material:ShaderMaterial
var last_blink=0.
var jaw_parts=[]
var last_mouth=0.
var inflection=0.
var last_focus=Vector2.ZERO
var tints={}
var mouth_shape=-1
var blink_shape=-1
var smile_shape=-1

static func library():
	if not anims.is_empty(): return
	var scene=load(DIR+"motions.glb").instantiate()
	var player:AnimationPlayer=scene.find_children("*","AnimationPlayer",true,false)[0]
	for n in player.get_animation_list():
		anims[str(n)]=player.get_animation(n)
	var source:Skeleton3D=scene.find_children("*","Skeleton3D",true,false)[0]
	var globals=[]
	for b in source.get_bone_count():
		var local=source.get_bone_rest(b).basis.get_rotation_quaternion()
		var parent=source.get_bone_parent(b)
		var above=globals[parent] if parent>=0 else Quaternion.IDENTITY
		globals.append(above*local)
		motion_rest[source.get_bone_name(b)]=local
		motion_parent[source.get_bone_name(b)]=above
	scene.free()
	info=JSON.parse_string(FileAccess.get_file_as_string(DIR+"motions.json"))

static func clip_length(clip):
	library()
	return anims[clip].length if anims.has(clip) else 1.0

static func clip_speed(clip):
	library()
	return info.clips[clip].get("speed",1.0)

func setup(name,outfit,colours={}):
	library()
	body_name=name
	if not scenes.has(name): scenes[name]=load(DIR+name+".glb")
	root=scenes[name].instantiate()
	# The glTF faces +Z; walkers face -Z.
	root.rotation.y=PI
	skeleton=root.find_children("*","Skeleton3D",true,false)[0]
	bone_count=skeleton.get_bone_count()
	var globals=[]
	for b in bone_count:
		var bone_name=skeleton.get_bone_name(b)
		bone[bone_name]=b
		rest.append(skeleton.get_bone_rest(b).basis.get_rotation_quaternion())
		rot.append(rest[b])
		var parent=skeleton.get_bone_parent(b)
		var above=globals[parent] if parent>=0 else Quaternion.IDENTITY
		globals.append(above*rest[b])
		var source_above=motion_parent.get(bone_name,above)
		var source_rest=motion_rest.get(bone_name,rest[b])
		pre.append(above.inverse()*source_above)
		post.append(source_rest.inverse()*source_above.inverse()*above*rest[b])
	pelvis_rest=skeleton.get_bone_rest(bone.pelvis).origin
	motion=pelvis_rest.length()/float(info.hip_height)
	for child in skeleton.get_children():
		if not child is MeshInstance3D: continue
		var slot=String(child.name)
		if slot.ends_with("_lo"): lows[slot.trim_suffix("_lo")]=child
		else: parts[slot]=child
	body=parts.body
	var dental_bounds=parts.teeth.mesh.get_aabb()
	for slot in ["teeth","beard"]:
		if slot not in parts or (slot=="beard" and "beard" not in outfit): continue
		var part=parts[slot]
		part.mesh=Jaw.mesh_for(name,slot,part.mesh,dental_bounds)
		jaw_parts.append(part)
	mouth_shape=body.find_blend_shape_by_name("mouth_open")
	blink_shape=body.find_blend_shape_by_name("blink")
	smile_shape=body.find_blend_shape_by_name("smile")
	worn=["body","eyes","teeth","lashes"]+outfit
	if "kufiya" in outfit and parts.has("agal"): worn.append("agal")
	var hide=Vector4(float(has_any(TOPS)),float(has_any(LEGS)),float(has_any(HEADS)),float(has_any(FEET)))
	# Strip all unused clothes before attaching to a world. Otherwise every
	# instance, even a seated neighbour, registers the entire wardrobe with
	# the rendering server and Skeleton3D.
	for slot in parts.keys():
		if slot not in worn:
			parts[slot].free()
			parts.erase(slot)
			continue
		var mat=material_for(slot,colours,hide)
		parts[slot].material_override=mat
		if lows.has(slot) or slot in FACIAL_DETAIL:
			parts[slot].visibility_range_end=NEAR
		if slot in FACIAL_DETAIL:
			parts[slot].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for slot in lows.keys():
		if slot not in worn or slot in FACIAL_DETAIL:
			lows[slot].free()
			lows.erase(slot)
			continue
		lows[slot].visibility_range_begin=NEAR
		lows[slot].material_override=parts[slot].material_override
	add_child(root)

func has_any(kinds):
	for k in kinds:
		if k in worn: return true
	return false

static func shader(name):
	if not shaders.has(name): shaders[name]=load("res://people/"+name+".gdshader")
	return shaders[name]

func material_for(slot,colours,hide):
	var colour=Color(colours.get(slot,"7a7366"))
	tints[slot]=colour
	match slot:
		"body":
			var m=ShaderMaterial.new()
			m.shader=shader("skin")
			if mask_texture==null: mask_texture=load("res://textures/people/skin_masks.png")
			m.set_shader_parameter("masks",mask_texture)
			var map=PORTRAITS[body_name]
			if not portraits.has(body_name):
				portraits[body_name]=load("res://textures/people/face_"+map[0]+".jpg")
			m.set_shader_parameter("portrait",portraits[body_name])
			m.set_shader_parameter("reference",Color(map[1]))
			m.set_shader_parameter("cavities",preload("res://textures/people/face_ao.png"))
			m.set_shader_parameter("detail",preload("res://textures/people/face_normal.jpg"))
			m.set_shader_parameter("hairline",has_any(["hair_short","hair_long"]))
			m.set_shader_parameter("stubble",1. if "beard" in worn else 0.)
			m.set_shader_parameter("complexion",colour)
			m.set_shader_parameter("hide",hide)
			m.set_shader_parameter("speech_open",0.)
			m.set_shader_parameter("brow_tint",colours.get("brows",.1))
			m.set_shader_parameter("brow_arch",float(body_name in ["woman","elder_woman"]))
			skin_material=m
			return m
		"eyes":
			var m=ShaderMaterial.new()
			m.shader=shader("eye")
			m.set_shader_parameter("iris",Color(colours.get("eyes","3a2414")))
			m.set_shader_parameter("phase",float(get_instance_id()%109)*.71)
			eye_material=m
			return m
		"teeth":
			var m=StandardMaterial3D.new()
			# Shade the teeth for the occlusion from the lips.
			m.albedo_color=Color("64514a")
			m.vertex_color_use_as_albedo=true
			m.roughness=.81
			m.metallic_specular=.095
			return m
		"lashes":
			lash_material=ShaderMaterial.new()
			lash_material.shader=shader("lashes")
			return lash_material
		"agal":
			var m=StandardMaterial3D.new()
			m.albedo_color=Color("141110")
			m.roughness=.6
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			return m
		"hair_short","hair_long","beard":
			var m=ShaderMaterial.new()
			m.shader=shader("hair")
			m.set_shader_parameter("scalp",Color(colours.get("body","a06446")))
			m.set_shader_parameter("colour",colour)
			m.set_shader_parameter("beard",slot=="beard")
			m.set_shader_parameter("crop",slot=="hair_short" and not has_any(["cap","kufiya"]))
			m.set_shader_parameter("sweep",-.61 if "beard" in worn else .47)
			m.set_shader_parameter("grey",colours.get("grey",0.))
			return m
	var m=ShaderMaterial.new()
	m.shader=shader("cloth")
	m.set_shader_parameter("fabric_scan",preload("res://textures/fabric/weave.png"))
	m.set_shader_parameter("dye",colour)
	var pattern={"sweater":1,"trousers":2,"kufiya":3,"thobe":4,"vest":5,"shoes":6,"boots":6,"pack":7}.get(slot,0)
	if slot=="trousers" and not colours.get("denim",true): pattern=0
	m.set_shader_parameter("pattern",pattern)
	if slot=="thobe":
		m.set_shader_parameter("accent",Color(colours.get("accent","a3192a")))
		m.set_shader_parameter("accent2",Color(colours.get("accent2","1e4a2c")))
	# UV.y on the trunk is one minus the height in the rest pose.
	var at=func(name): return skeleton.get_bone_global_rest(bone[name]).origin.y
	m.set_shader_parameter("band_y",1.-(at.call("spine_03")+.1))
	m.set_shader_parameter("chest_panel",Vector2(1.-(at.call("neck_01")-.03),1.-(at.call("spine_03")-.05)))
	m.set_shader_parameter("waist_y",1.-(at.call("pelvis")-.05))
	m.set_shader_parameter("hem_top",1.-(at.call("foot_l")+.2))
	m.set_shader_parameter("sheen",.05 if pattern==6 else .22)
	return m

# Sampling. Each clip's rotation tracks are found once per skeleton layout.
func track_map(clip):
	var key=body_name+":"+clip
	if maps.has(key): return maps[key]
	var anim:Animation=anims[clip]
	var rot_tracks=PackedInt32Array()
	rot_tracks.resize(bone_count)
	rot_tracks.fill(-1)
	var pos=-1
	for t in anim.get_track_count():
		var path=String(anim.track_get_path(t))
		var b=bone.get(path.get_slice(":",1),-1)
		if b<0: continue
		var kind=anim.track_get_type(t)
		if kind==Animation.TYPE_ROTATION_3D: rot_tracks[b]=t
		elif kind==Animation.TYPE_POSITION_3D and b==bone.pelvis: pos=t
	# Most finger joints, among others, have just one key. Retarget
	# those once per body and clip, including partial arm overlays.
	var fixed=[]
	fixed.resize(bone_count)
	for b in bone_count:
		var t=rot_tracks[b]
		if t>=0 and anim.track_get_key_count(t)==1:
			fixed[b]=pre[b]*anim.rotation_track_interpolate(t,0.)*post[b]
	maps[key]=[rot_tracks,pos,fixed]
	return maps[key]

# Blend `clip` at `time` into the pose with `weight` (1 replaces it), over
# all bones or only those listed.
func blend(clip,time,weight,only=[]):
	if weight<=.001 or not anims.has(clip): return
	var anim:Animation=anims[clip]
	var m=track_map(clip)
	var tracks:PackedInt32Array=m[0]
	var fixed:Array=m[2]
	time=fposmod(time,anim.length) if info.clips.get(clip,{}).get("loop",true) else clampf(time,0,anim.length)
	var w=minf(weight,1.)
	if only.is_empty():
		for b in bone_count:
			var t=tracks[b]
			if t<0: continue
			var q=fixed[b]
			if q==null: q=pre[b]*anim.rotation_track_interpolate(t,time)*post[b]
			if w>=1.: rot[b]=q
			elif rot[b]!=q: rot[b]=rot[b].slerp(q,w)
		if m[1]>=0:
			var p=anim.position_track_interpolate(m[1],time)*motion
			pelvis_pos=p if w>=1. else pelvis_pos.lerp(p,w)
	else:
		for name in only:
			var b=bone[name]
			var t=tracks[b]
			if t<0: continue
			var q=fixed[b]
			if q==null: q=pre[b]*anim.rotation_track_interpolate(t,time)*post[b]
			if w>=1.: rot[b]=q
			elif rot[b]!=q: rot[b]=rot[b].slerp(q,w)

# Turn the neck and head (yaw left, pitch up, roll) in the body's own frame.
func look(yaw,pitch,roll=0.,target=null):
	# A quick eye movement leads the slower neck turn. Send a residual
	# angle only while tracking a nearby visitor, in the eyes' UV units.
	var focus=Vector2.ZERO
	if target is Vector2:
		focus=(target-Vector2(yaw,pitch)).limit_length(.29)/PI
	if eye_material and (focus-last_focus).length_squared()>.000001:
		eye_material.set_shader_parameter("fixation",focus)
		last_focus=focus
	# Both rotations use the same parent chain. Only the neck changes
	# during the first turn, so carry that transform into the second.
	if is_zero_approx(yaw) and is_zero_approx(pitch) and is_zero_approx(roll): return
	var neck=bone.neck_01
	var frame=global_rest_basis(skeleton.get_bone_parent(neck))
	turn_bone(neck,frame,yaw*.4,pitch*.4,roll*.4)
	turn_bone(bone.head,frame*Basis(rot[neck]),yaw*.6,pitch*.6,roll*.6)

func turn_bone(b,frame:Basis,yaw:float,pitch:float,roll:float):
	var turn=Basis(Vector3.UP,yaw)*Basis(Vector3.LEFT,pitch)*Basis(Vector3.FORWARD,roll)
	var local=frame.transposed()*turn*frame
	rot[b]=(local.get_rotation_quaternion()*rot[b]).normalized()

# The parent chain's current rotation, for turning bones in body space.
func global_rest_basis(b):
	var q=Quaternion.IDENTITY
	while b>=0:
		q=rot[b]*q
		b=skeleton.get_bone_parent(b)
	return Basis(q)

func commit():
	for b in bone_count:
		skeleton.set_bone_pose_rotation(b,rot[b])
	skeleton.set_bone_pose_position(bone.pelvis,pelvis_pos)

func face(mouth,blink,smile=0.):
	# Brows lift over a phrase instead of bouncing on each syllable.
	if skin_material and (mouth>0. or inflection>0.):
		inflection=lerpf(inflection,clampf(mouth*2.,0.,1.),.105)
		if inflection<.003: inflection=0.
		skin_material.set_shader_parameter("inflection",inflection)
	if lash_material and blink!=last_blink:
		lash_material.set_shader_parameter("blink",blink)
		last_blink=blink
	if mouth!=last_mouth:
		for part in jaw_parts: part.set_blend_shape_value(0,clampf(mouth,0,1))
		last_mouth=mouth
	if mouth_shape>=0: body.set_blend_shape_value(mouth_shape,clampf(mouth,0,1))
	if blink_shape>=0: body.set_blend_shape_value(blink_shape,clampf(blink,0,1))
	if smile_shape>=0: body.set_blend_shape_value(smile_shape,clampf(smile,0,1))

# Keep long skirts above the floor at world height `y` (for seated poses).
func rest_skirts_on(y):
	for slot in LONG:
		if slot in worn and parts[slot].material_override is ShaderMaterial:
			parts[slot].material_override.set_shader_parameter("floor_y",y)

func reset_pose():
	for b in bone_count: rot[b]=rest[b]
	pelvis_pos=pelvis_rest

# Bone transforms in skeleton space, worked out from the pose arrays so
# they are right even outside the scene tree.
func global_pose(b):
	var t=Transform3D(Basis(rot[b]),pelvis_pos if b==bone.pelvis else skeleton.get_bone_rest(b).origin)
	var parent=skeleton.get_bone_parent(b)
	return global_pose(parent)*t if parent>=0 else t

# Where a bone is now, in this node's space.
func bone_point(name,offset=Vector3.ZERO):
	return root.transform*(global_pose(bone[name])*offset)

func bone_frame(name):
	return root.transform*global_pose(bone[name])

# A node that follows a bone, holding `child` where it is now relative to
# that bone (pose the figure first).
func attach(name,child,at:Transform3D):
	var holder=BoneAttachment3D.new()
	holder.bone_name=name
	skeleton.add_child(holder)
	var frame=global_pose(bone[name])
	holder.add_child(child)
	child.transform=frame.affine_inverse()*root.transform.affine_inverse()*at
	return holder

# The outermost point of a garment in a direction from a point (rest pose,
# this node's space), for badges and pockets.
func surface_point(slot,from:Vector3,direction:Vector3,radius=.03):
	if not parts.has(slot): return from
	var arrays=parts[slot].mesh.surface_get_arrays(0)
	var best=from
	var reach=-INF
	var inv=root.transform.affine_inverse()
	var f=inv*from
	var d=(inv.basis*direction).normalized()
	for v in arrays[Mesh.ARRAY_VERTEX]:
		var rel=v-f
		var along=rel.dot(d)
		if (rel-d*along).length()<radius and along>reach:
			reach=along
			best=v
	return root.transform*best

# Static copy of the low-detail outfit in its current pose, coloured by
# vertex for the street's passers-by. Skinning is done here so the figure
# need not be in the scene tree.
func bake_static():
	var globals=[]
	for b in bone_count: globals.append(global_pose(b))
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hide=skin_material.get_shader_parameter("hide") if skin_material else Vector4.ZERO
	var to_walker=transform*root.transform
	for slot in worn:
		var mi:MeshInstance3D=lows.get(slot,null)
		if mi==null:
			if slot in ["eyes","teeth","lashes"]: continue
			mi=parts.get(slot,null)
		if mi==null: continue
		var skin:Skin=mi.skin
		var binds=[]
		for i in skin.get_bind_count():
			var b=skin.get_bind_bone(i)
			if b<0: b=bone.get(String(skin.get_bind_name(i)),0)
			binds.append(globals[b]*skin.get_bind_pose(i))
		var arrays=mi.mesh.surface_get_arrays(0)
		var verts=arrays[Mesh.ARRAY_VERTEX]
		var bones=arrays[Mesh.ARRAY_BONES]
		var weights=arrays[Mesh.ARRAY_WEIGHTS]
		var colors=arrays[Mesh.ARRAY_COLOR]
		var index=arrays[Mesh.ARRAY_INDEX]
		var per=bones.size()/verts.size()
		var posed=PackedVector3Array()
		posed.resize(verts.size())
		for i in verts.size():
			var p=Vector3.ZERO
			var total=0.
			for k in per:
				var w=weights[i*per+k]
				if w<=0.: continue
				p+=(binds[bones[i*per+k]]*verts[i])*w
				total+=w
			posed[i]=to_walker*(p/total if total>0 else verts[i])
		# A skirt that would hang through the floor lies on it.
		if slot in LONG:
			for i in posed.size(): posed[i].y=maxf(posed[i].y,.005)
		var tint=tints.get(slot,Color.GRAY)
		if slot in HAIR_KINDS: tint=tint.lightened(.05)
		st.set_color(tint)
		for t in range(0,index.size(),3):
			var a=index[t]
			var b=index[t+1]
			var c=index[t+2]
			if slot=="body" and colors.size()>0:
				var cover=Vector4(colors[a].r,colors[a].g,colors[a].b,colors[a].a)
				if cover.dot(hide)>.5: continue
			if slot in HAIR_KINDS and colors.size()>0 and colors[a].r+colors[b].r+colors[c].r<1.2: continue
			st.add_vertex(posed[a])
			st.add_vertex(posed[b])
			st.add_vertex(posed[c])
	st.generate_normals()
	st.index()
	st.optimize_indices_for_cache()
	return st.commit()
