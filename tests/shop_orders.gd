extends SceneTree
var city
var journal="user://shop-orders-%d.cfg"%OS.get_process_id()
var seen=[]
var checks=0
var failures=0

func _initialize(): call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func press(k):
	var event=InputEventKey.new()
	event.physical_keycode=k
	event.pressed=true
	city._input(event)

# Leave the room after every step. Returning through the same street door
# must restore the request, parcel, and final handoff.
func visit(door,p):
	var k=door[3]%6
	for stage in 3:
		city.nearby_door()
		press(KEY_B)
		if not city.room:
			return false
		city.finish_entry()
		var r=city.room
		check(r.trade==k and r.memory.get("order",0)==stage,"Correct building order")
		var who=0 if stage==1 else 1
		var b=r.occupants[who].body
		r.eye=Vector3(0,1.58,b.position.z if who==1 else -1.02)
		var aim=b.position-r.eye
		r.yaw=atan2(-aim.x,-aim.z)
		r.pitch=-.15
		r.walk(city,0.)
		check(r.near==who,"face resident")
		press(KEY_E)
		press(KEY_E)
		check(r.choosing,"choose")
		var option=r.replies().find(r.lines_data.shops[k].item) if not who else 0
		press(KEY_1+option)
		press(KEY_E)
		press(KEY_E)
		check(r.speaking<0 and r.memory.get("order")==stage+1,"stored order")
		check(r.parcel.visible==(stage==1),"parcel state")
		press(KEY_ESCAPE)
		check(not city.room and city.player.position.is_equal_approx(p),"exit to same street")
		var on_disk=ConfigFile.new()
		on_disk.load(journal)
		var key="shop_%s_false"%door[3]
		check(on_disk.get_value("exploration","conversations",{}).get(key,{}).get("order")==stage+1,"order on disk")
	print(city.walks[city.destination][0]," ",k," ",door[3]," at ",p)
	return true

func run():
	city=load("res://city.tscn").instantiate()
	city.journal_path=journal
	root.add_child(city)
	city.set_physics_process(false)
	await physics_frame
	city.memories.clear()
	city.auto_reply=false
	for i in [3,0,1,7,5]:
		city.select(i)
		city.travel()
		await physics_frame
		await physics_frame
		for tile in city.live.values():
			for group in tile.doors.values():
				for door in group:
					if door[2]!="shop" or seen.has(door[3]%6): continue
					var p=door[0]+door[1]*1.66
					if city.point(p).distance_to(city.pin)>128: continue
					if not city.clear_at(p,.4,.4,0.): continue
					city.player.position=p
					city.nearby_door()
					if city.doorway==door and visit(door,p):
						seen.append(door[3]%6)
						await process_frame
		if seen.size()==6: break
		press(KEY_M)
	check(seen.size()==6,"six shop types")
	print("Checked ",checks," failures ",failures)
	for audio in [city.wind,city.engine,city.speech,city.foot,city.latch]: audio.stop()
	city.queue_free()
	for i in 8:
		await process_frame
		OS.delay_msec(15)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	quit(1 if failures else 0)
