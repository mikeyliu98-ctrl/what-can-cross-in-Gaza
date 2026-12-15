extends SceneTree

# The building kit loads, every piece kit.gd places exists in the glTF, and
# a wall rebuilt from the kit produces bays for each floor plus a parapet.
#   godot --headless --path . --script tests/kit.gd

const Kit=preload("res://kit.gd")
var failures=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	if ok:
		print("PASS ",label)
	else:
		failures+=1
		push_error(label)

func run():
	check(Kit.available(),"Kit glTF is in the project")
	Kit.load_meshes()
	var used=["shop_open","shop_closed","entrance","ground_window","parapet","war_shop","war_window","war_window_b","war_hole","war_balcony"]+Kit.ROOF
	for group in [Kit.UPPER_SETS,Kit.STONE_SETS]:
		for program in group:
			used.append_array(program)
	var missing=[]
	for piece in used:
		if not Kit.meshes.has(piece): missing.append(piece)
	check(missing.is_empty(),"Every placed piece is modelled %s"%[missing])
	var bad=[]
	for piece in Kit.meshes:
		for i in Kit.meshes[piece].get_surface_count():
			if Kit.meshes[piece].surface_get_material(i)==null: bad.append(piece)
	check(bad.is_empty(),"Every kit surface has a game material %s"%[bad])
	for war in [false,true]:
		var kit=Kit.new()
		kit.facade(Vector3(0,0,0),Vector3(9.9,0,0),Vector3.BACK,4,3,1.5,0,Color("aa997c"),2 if war else 0,"shop",7,war)
		var count=0
		var war_pieces=0
		for key in kit.chunks:
			for piece in kit.chunks[key]:
				count+=kit.chunks[key][piece].size()
				if piece.begins_with("war_"): war_pieces+=kit.chunks[key][piece].size()
		check(count==3*4+3,"A 3-bay, 4-floor wall gets 12 bays and 3 parapets (war=%s)"%war)
		check((war_pieces>0)==war,"Damaged bays only in wartime (war=%s)"%war)
		var holder=Node3D.new()
		kit.build(holder)
		var faces_out=true
		for child in holder.get_children():
			var mm=child.multimesh
			for k in mm.instance_count:
				if mm.get_instance_transform(k).basis.z.dot(Vector3.BACK)<.99: faces_out=false
		check(holder.get_child_count()>0 and faces_out,"Bays face the street (war=%s)"%war)
		holder.free()
	quit(failures)
