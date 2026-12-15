extends SceneTree

# The rigged people: every look the game can dress loads its body and
# clothes, the motion clips are there and move the skeleton, walkers keep
# their feet on the ground, sitters meet the seat, and the baked
# background crowds come out as whole figures.
#   godot --headless --path . --script tests/people.gd

const Figure=preload("res://figure.gd")
const Walker=preload("res://walker.gd")
const Block=preload("res://block.gd")
const CLIPS=["idle","talk","walk","walk_calm","jog","sprint","sit","sit_talk","kneel_work","crouch","reach","pick_up","cook","sweep","lean","browse","read","hug","carry_can","carry_sack"]
var failures=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	if ok:
		print("PASS ",label)
	else:
		failures+=1
		push_error(label)

func walker(gender,style,tone,crew,variant,activity=""):
	var w=Walker.new()
	w.npc=true
	w.crew=crew
	w.variant=variant
	w.identity.gender=gender
	w.identity.style=style
	w.identity.tone=tone
	w.carries=false
	w.activity=activity
	w.seated=activity!=""
	root.add_child(w)
	w.rebuild()
	return w

func run():
	Figure.library()
	var missing=[]
	for clip in CLIPS:
		if Figure.clip_length(clip)<=0: missing.append(clip)
	check(missing.is_empty(),"Every motion clip is in the library %s"%[missing])
	var walk=Figure.clip_speed("walk")
	var jog=Figure.clip_speed("jog")
	var sprint=Figure.clip_speed("sprint")
	check(walk>.9 and walk<1.6 and jog>walk and sprint>jog and sprint<8.,"Walk, jog and sprint have rising, human ground speeds (%.2f, %.2f, %.2f m/s)"%[walk,jog,sprint])

	# Every combination the street can dress.
	var undressed=[]
	var floating=[]
	var heights=[]
	var bodies={}
	var trousers_under_dress=false
	for crew in [false,true]:
		for gender in 3:
			for style in 3:
				for variant in 16:
					var w=walker(gender,style,variant%3,crew,variant)
					var look=w.outfit()
					bodies[look[0]]=true
					for slot in look[1]:
						if not w.figure.parts.has(slot): undressed.append("%s:%s"%[look[0],slot])
					if "trousers" in look[1] and (look[1].has("jilbab") or look[1].has("thobe") or look[1].has("jalabiya")): trousers_under_dress=true
					w.animate(0,0)
					var feet=minf(w.figure.bone_point("foot_l").y,w.figure.bone_point("foot_r").y)
					if feet<-.02 or feet>.2: floating.append("%s %.2f"%[look[0],feet])
					heights.append(w.figure.bone_point("head").y)
					w.free()
	check(bodies.size()==5,"All five bodies are used %s"%[bodies.keys()])
	check(undressed.is_empty(),"Every garment an outfit names is modelled %s"%[undressed.slice(0,6)])
	check(not trousers_under_dress,"Long dresses are worn without trousers poking through")
	check(floating.is_empty(),"Standing feet rest on the ground %s"%[floating.slice(0,6)])
	heights.sort()
	check(heights[0]>1.25 and heights[-1]<1.9,"Heads stand at adult heights (%.2f to %.2f m)"%[heights[0],heights[-1]])

	# Walking moves the limbs, and running moves them further.
	var w=walker(1,2,1,false,4)
	var still=w.figure.bone_point("hand_l")
	var swing=0.
	for k in 40:
		w.animate(1./30,1.3)
		swing=maxf(swing,w.figure.bone_point("hand_l").distance_to(still))
	check(swing>.05,"A walker's arms swing (%.2f m)"%swing)
	var stride=0.
	var knees=[]
	for k in 60:
		w.animate(1./30,5.)
		knees.append(w.figure.bone_point("calf_l").z)
	knees.sort()
	stride=knees[-1]-knees[0]
	check(stride>.3,"A runner's knees travel through a stride (%.2f m)"%stride)
	w.head.rotation.y=.6
	w.finish_pose()
	var look=w.figure.bone_frame("head").basis.z
	check(absf(look.x)>.2,"Turning the head holder turns the head bone")
	check(w.figure.parts.keys().all(func(k): return k in w.figure.worn) and w.figure.lows.keys().all(func(k): return k in w.figure.worn),"Only worn meshes join the scene")
	check(w.figure.parts.eyes.visibility_range_end==Figure.NEAR,"Facial detail has a distance limit")
	for side in [1.,-1.]:
		w.attention=Vector3(side*1.5,1.58,-2.)
		w.gaze_wait=3.
		w.glance_left=0.
		for i in 45: w.animate(1./60,0.)
		var gaze=w.figure.bone_frame("head").basis.z
		check(gaze.x*side>.25,"Head follows a visitor on side %d"%int(side))
	w.free()

	# The distance budget only reduces posing, never physical movement.
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	var distant=walker(1,2,1,false,0)
	distant.position.z=-77.
	distant.walk_speed=1.
	distant._process(1./60)
	check(distant.gait>0. and distant.pose_elapsed>0.,"Distant actor still accelerates between poses")
	distant.attention=Vector3.ZERO
	distant._process(1./60)
	check(distant.pose_elapsed==0.,"Attention brings back full-rate animation")
	distant.free()
	camera.free()

	# Sitters meet the seat.
	for activity in ["sit","read","hug"]:
		var s=walker(0,1,1,false,3,activity)
		s.animate(0,0)
		var hips=s.figure.position+s.figure.bone_point("pelvis")
		check(absf(hips.y-(s.seat+(.1 if activity=="hug" else .09)))<.05,"A %s pose puts the hips on the seat (%.2f m)"%[activity,hips.y])
		if activity=="read":
			s.indoor=true
			s.talking=true
			s.attention=Vector3(0.,1.62,-1.6)
			s.gaze_wait=2.
			var opened=0.
			for i in 45:
				s.animate(1./60,0.)
				opened=maxf(opened,s.speech())
			var facing=s.figure.bone_frame("head").basis.z
			check(facing.y>0. and facing.z<-.8,"Reader looks up toward a standing visitor")
			s.talking=false
			check(opened>.1 and s.speech()==0.,"Indoor reply has jaw movement and rests when listening")
		s.free()

	# Background crowds bake from the same figures.
	Block.bake_extras()
	check(Block.extras_meshes.size()==8,"Eight background people are baked")
	var bad=[]
	for i in Block.extras_meshes.size():
		var mesh=Block.extras_meshes[i]
		var box=mesh.get_aabb()
		var sitting=i>=5
		var tall=box.end.y
		# Count the triangle corners submitted to the GPU. Shared vertices
		# are stored only once in the indexed meshes.
		var ok=mesh.get_surface_count()==1 and mesh.surface_get_array_index_len(0)>3000 and box.position.y>-.05
		ok=ok and (tall>1.0 and tall<1.45 if sitting else tall>1.45 and tall<1.95)
		if not ok: bad.append("%d: %.2f to %.2f m, %d verts"%[i,box.position.y,tall,mesh.surface_get_array_len(0)])
	check(bad.is_empty(),"Baked people are whole and the right height %s"%[bad])
	var cached=Block.extras_meshes.duplicate()
	check(ResourceLoader.exists(Block.EXTRA_LIBRARY),"Offline crowd library is packaged")
	Block.bake_extras(true)
	var stale=[]
	for i in cached.size():
		var a=cached[i].surface_get_arrays(0)
		var b=Block.extras_meshes[i].surface_get_arrays(0)
		if a[Mesh.ARRAY_COLOR]!=b[Mesh.ARRAY_COLOR] or a[Mesh.ARRAY_INDEX]!=b[Mesh.ARRAY_INDEX]:
			stale.append(i)
			continue
		# Different CPUs may round skinned vertex positions differently.
		for v in a[Mesh.ARRAY_VERTEX].size():
			if a[Mesh.ARRAY_VERTEX][v].distance_squared_to(b[Mesh.ARRAY_VERTEX][v])>1.e-8:
				stale.append(i)
				break
	check(stale.is_empty(),"Street outfits and poses match the offline library %s"%[stale])
	quit(failures)
