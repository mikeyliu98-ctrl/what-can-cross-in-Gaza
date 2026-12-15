extends SceneTree
# Move across a detail threshold and back. The two shoreline blocks left
# behind are small enough to fit together on Balanced in both periods.
var city
var checks=0
var failures=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func settle(at):
	city.player.position=city.pos(at,.08)
	city.stream(at,true)
	for i in 5000:
		if city.queue.is_empty(): break
		city.stream(at)
	await physics_frame
	await physics_frame
	check(city.queue.is_empty() and city.pending==null,"Finished loading")
	check(city.live.size()==city.desired.size(),"Original streaming radius")
	check(not city.live[city.cell].distant,"Detailed street under player")
	var tier=city.graphics.tier
	check(city.return_blocks.size()<=city.RETURN_LIMIT[tier],"Block limit")
	check(city.return_vertices>=0 and city.return_vertices<=city.RETURN_VERTICES[tier],"Vertex limit")

func run():
	city=load("res://city.tscn").instantiate()
	var journal="user://stream-returns-%d.cfg"%OS.get_process_id()
	city.journal_path=journal
	root.add_child(city)
	city.set_physics_process(false)
	city.graphics.tier=1
	city.graphics.apply(city)
	var origin=city.pin
	var turn=origin+Vector2(130,0)
	var space=city.get_world_3d().space
	for war in [false,true]:
		city.world.set_wartime(war)
		await settle(origin)
		var k=city.cell
		var tile=city.live[k]
		var rid=tile.get_rid()
		var shapes=PhysicsServer3D.body_get_shape_count(rid)
		var entrances=tile.doors.size()
		check(shapes>0 and entrances>0,"Source block has collisions and entrances")
		check(is_same(city.read_tile(tile.tile_key),city.read_tile(tile.tile_key)),"Reuse decoded outlines")
		var hits=city.return_hits
		await settle(turn)
		check(city.live[k].distant and city.return_blocks.has(k),"Distant model takes over")
		check(not tile.is_inside_tree() and not tile.get_parent(),"No hidden processing or rendering")
		check(not PhysicsServer3D.body_get_space(rid).is_valid(),"No detached colliders")
		await settle(origin)
		check(city.return_hits>hits and city.live[k]==tile,"Restore without rebuilding")
		check(tile.is_inside_tree() and tile.get_parent()==city.world,"Block attached once")
		check(PhysicsServer3D.body_get_space(rid)==space and PhysicsServer3D.body_get_shape_count(rid)==shapes,"Restore all colliders")
		check(tile.doors.size()==entrances and not city.return_blocks.has(k),"Restore all entrances")
		await settle(turn)
		check(city.return_blocks.has(k),"Retain on a second pass")
		city.world.set_wartime(not war)
		check(city.return_blocks.is_empty() and not is_instance_valid(tile),"Era swap drops cached geometry")
	await settle(origin)
	await settle(turn)
	city.graphics.tier=0
	city.graphics.apply(city)
	await settle(turn)
	var previous=city.return_blocks.values()
	await settle(city.pins[7])
	for entry in previous:
		check(not is_instance_valid(entry[0]),"Travel releases distant neighbourhood")
	for key in city.db.get_files():
		if key!="index": city.read_tile(key)
		if city.tile_rows.size()>=city.ROW_LIMIT: break
	city.read_tile("2_4")
	check(city.tile_rows.size()==city.ROW_LIMIT and "index" not in city.tile_rows,"Bound decoded data")
	city.graphics.tier=1
	city.graphics.apply(city)
	await settle(origin)
	await settle(turn)
	var held=city.return_blocks.values()
	check(not held.is_empty(),"Closing with cached geometry")
	city.wind.stop()
	city.queue_free()
	for i in 6:
		await process_frame
		OS.delay_msec(15)
	for entry in held:
		check(not is_instance_valid(entry[0]),"Scene exit frees detached nodes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	print("Street return checks ",checks," failures ",failures)
	quit(1 if failures else 0)
