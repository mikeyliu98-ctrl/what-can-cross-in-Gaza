extends RefCounted

# Keep street props in local batches. A single bag at one end of the district
# should not make a whole row of bags around the corner visible to the GPU.
const CELL=19.
var props=[]
var lights=[]
var last_eye=Vector3.INF
var last_tier=-1

func prepare(group):
	for node in group.find_children("*","MultiMeshInstance3D",true,false):
		var mm=node.multimesh
		if not mm or not mm.mesh or not mm.instance_count: continue
		var size=mm.mesh.get_aabb().size.length()
		var cells={}
		for i in mm.instance_count:
			var p=mm.get_instance_transform(i).origin
			# One batch for each stretch of street or orchard. Keep clusters
			# near the central avenue together to avoid a draw per plant.
			var cell_width=32. if size>=3.6 else CELL
			var key=Vector2i(roundi(p.x/cell_width),roundi((p.z+12.)/cell_width))
			if not cells.has(key): cells[key]=[]
			cells[key].append(i)
		var first=true
		for cell in cells:
			var ids=cells[cell]
			var batch=MultiMesh.new()
			batch.transform_format=MultiMesh.TRANSFORM_3D
			batch.use_colors=mm.use_colors
			batch.use_custom_data=mm.use_custom_data
			batch.mesh=mm.mesh
			batch.instance_count=ids.size()
			var bounds=AABB()
			for i in ids.size():
				var slot=ids[i]
				var xf=mm.get_instance_transform(slot)
				batch.set_instance_transform(i,xf)
				if mm.use_colors: batch.set_instance_color(i,mm.get_instance_color(slot))
				if mm.use_custom_data: batch.set_instance_custom_data(i,mm.get_instance_custom_data(slot))
				var box=xf*mm.mesh.get_aabb()
				bounds=box if i==0 else bounds.merge(box)
			# Provide bounds even before the renderer's first update.
			batch.custom_aabb=bounds.grow(.15)
			var part=node if first else node.duplicate()
			first=false
			if part!=node: node.get_parent().add_child(part)
			part.multimesh=batch
			var radius=bounds.size.length()*.5
			props.append([part,part.visibility_range_end,part.lod_bias,radius,size])
			if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				lights.append([part,part.global_transform*bounds])
	for node in group.find_children("*","MeshInstance3D",true,false):
		if not node.mesh or node.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON: continue
		var bounds=node.global_transform*node.mesh.get_aabb()
		if bounds.size.y<3.6 or bounds.size.length()<5.:
			lights.append([node,bounds])

func apply(tier,persons):
	last_tier=-1
	for prop in props:
		var limit=prop[1]
		var size=prop[4]
		var radius=prop[3]
		# High silhouettes remain visible in distant streets. Reduce small
		# items first. Existing cutoffs on fruit and flowers stay in force.
		if size<3.6:
			var budget=[22.,32.,51.][tier]+radius
			limit=minf(limit,budget) if limit>0. else budget
		prop[0].visibility_range_end=limit
		prop[0].visibility_range_end_margin=1.6 if limit else 0.
		prop[0].lod_bias=prop[2]*[.50,.72,1.][tier]
	for person in persons:
		var f=person.figure
		var cutoff=[10.,14.,18.][tier]
		for slot in f.parts:
			if f.lows.has(slot) or slot in f.FACIAL_DETAIL:
				f.parts[slot].visibility_range_end=cutoff
			if f.lows.has(slot): f.lows[slot].visibility_range_begin=cutoff

func update(eye,tier):
	if last_tier==tier and last_eye.distance_squared_to(eye)<1.0: return
	last_eye=eye
	last_tier=tier
	# Keep long structural shadows. Distant loose props use the baked
	# contact field. The different thresholds prevent rapid toggling.
	for pair in lights:
		var node=pair[0]
		var box=pair[1]
		var threshold=[17.,24.,30.][tier]+(3. if node.cast_shadow else 0.)
		var cast=eye.distance_squared_to(eye.clamp(box.position,box.end))<threshold*threshold
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
