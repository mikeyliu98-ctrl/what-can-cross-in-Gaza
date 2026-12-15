extends SceneTree

# The exterior sign, resident, counter and remembered order all share the
# same footprint seed. Exercise the interaction through the room's controls.
const Interior=preload("res://interior.gd")
const Fronts=preload("res://city_fronts.gd")
var sky=Environment.new()
var checks=0
var failures=0

func _initialize(): call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func visit(seed_value,memory,damage=0,kind="shop"):
	var room=Interior.new()
	room.memory=memory
	room.auto_reply=false
	room.build(kind,"",seed_value,0,sky,damage)
	root.add_child(room)
	return room

func talk(room,person):
	var body=room.occupants[person].body
	var point=Vector3(0,1.58,body.position.z if person else -1.02)
	check(room.walkable(point),room.title+" clear approach")
	room.eye=point
	room.tend(point,point.direction_to(body.position+Vector3.UP*1.35),0.)
	check(room.near==person,room.title+" can face resident")
	if room.near!=person: return false
	room.interact()
	room.advance()
	check(room.choosing,room.title+" player choices")
	for row in room.replies():
		check(row.size()==2 and row[0]!="" and row[1]!="",room.title+" bilingual choice")
	return true

func pick(room,index):
	room.pick(index)
	for row in room.lines:
		check(row[1].size()==2 and row[1][0]!="" and row[1][1]!="",room.title+" bilingual response")
		room.advance()
	check(room.speaking<0,room.title+" return to walking")

func errand(seed_value):
	var journal={}
	var room=visit(seed_value,journal)
	var placard=room.get_children().filter(func(node):return node is Label3D)
	check(placard.size()==1 and placard[0].text==Fronts.SHOP_LABELS[seed_value%6],room.title+" inside and outside agree")
	check(not room.parcel.visible and room.occupants.size()==2,room.title+" order starts unwrapped")
	for n in 20:
		check(room.walkable(room.eye.lerp(Vector3(0,1.58,-1.02),n/19.)),room.title+" entrance to counter")
	if talk(room,1): pick(room,0)
	check(journal.get("order")==1,room.title+" Rawan requests help")
	var host=room.occupants[0].role
	var open=room.talk_data(host).open
	room.free()
	room=visit(seed_value,journal.duplicate())
	if talk(room,0):
		var decoy=room.replies().find(room.lines_data.shops[room.trade].other)
		check(decoy>=0,room.title+" restored order")
		if decoy>=0: pick(room,decoy)
	check(room.memory.get("order")==1 and not room.parcel.visible,room.title+" safe retry")
	if talk(room,0):
		var correct=room.replies().find(room.lines_data.shops[room.trade].item)
		check(correct>=0,room.title+" correct order offered")
		if correct>=0: pick(room,correct)
	check(room.memory.get("order")==2 and room.parcel.visible,room.title+" wrapped parcel on the counter")
	journal=room.memory.duplicate()
	room.free()
	room=visit(seed_value,journal)
	check(room.parcel.visible,room.title+" parcel stays between visits")
	if talk(room,1): pick(room,0)
	check(journal.get("order")==3 and not room.parcel.visible,room.title+" tell Rawan her parcel is ready")
	room.free()
	for damage in [1,2]:
		room=visit(seed_value,{},damage)
		check(room.occupants.size()==1 and not room.parcel and room.talk_data(host).open!=open,room.title+" separate wartime scene")
		var approach=Vector3(.32,1.58,.37)
		check(clear_path(room,room.eye,approach),room.title+" clear path to keeper in wartime")
		room.eye=approach
		room.tend(approach,approach.direction_to(room.occupants[0].body.position+Vector3.UP*1.35),0.)
		check(room.near==0,room.title+" can face keeper in wartime")
		room.interact()
		room.advance()
		check(room.replies().size()==4,room.title+" requests never displace wartime dialogue")
		room.free()
	return host

func clear_path(room,a,b):
	for t in 24:
		if not room.walkable(a.lerp(b,t/23.)): return false
	return true

func homes():
	var shapes=[]
	for damage in [0,1,2]:
		for i in 3:
			var room=visit(947100+i,{},damage,"home")
			var name="Home %d, damage %d "%[i,damage]
			var salon=Vector3(0,1.58,2.1)
			check(clear_path(room,room.eye,salon),name+"main entrance")
			for side in [-1,1]:
				var aisle=Vector3(side*2.1,1.58,2.1)
				check(clear_path(room,salon,aisle),name+"salon")
				check(clear_path(room,aisle,Vector3(aisle.x,1.58,-2.32)),name+"rear doorway")
			if not damage:
				var count=0
				for child in room.get_children():
					if child is MeshInstance3D and child.mesh is ArrayMesh:
						count=maxi(count,child.mesh.surface_get_array_len(0))
				check(count>0 and not shapes.has(count),name+"distinct furnishings")
				shapes.append(count)
			room.free()
		await process_frame

func run():
	await homes()
	var keepers=[]
	for i in 6:
		var host=errand(938400+i)
		check(not keepers.has(host),"Distinct trade for "+host)
		keepers.append(host)
		await process_frame
	print("Neighbourhood room checks ",checks," failures ",failures)
	quit(1 if failures else 0)
