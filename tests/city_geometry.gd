extends SceneTree
# Exhaustive offline build. Pass -- war for the second period, -- low for
# distant models, or -- war low for both. Exercise only one tile at a time.
const Block=preload("res://block.gd")
func _initialize():
	call_deferred("run")
func run():
	var city=load("res://city.tscn").instantiate()
	city.journal_path="user://geometry-sweep-%d.cfg"%OS.get_process_id()
	root.add_child(city)
	city.wind.stop()
	city.set_physics_process(false)
	var tiles=0
	var buildings=0
	var doors=0
	var shapes=0
	var places={}
	var seen={}
	var meshes=0
	var vertices=0
	var keys=city.db.get_files()
	Block.Greenery.has_tile("0_0") # Initialise the scenery index.
	for k in Block.Greenery.land:
		if not city.db.file_exists(k): keys.append(k)
	var wartime="war" in OS.get_cmdline_user_args()
	var low="low" in OS.get_cmdline_user_args()
	Block.wartime=wartime
	var start=Time.get_ticks_msec()
	print("war ",wartime," distant ",low)
	for key in keys:
		if key=="index": continue
		var data=city.read_tile(key)
		var tile=Block.new()
		tile.tile_key=key
		tile.prepare(city.trees,low)
		var ready=tile.build_slice(data,city.materials,city.scenery.get(key,city.EMPTY_SCENERY),0)
		if not ready or tile.building_index!=data[1].size()+Block.infill_db.get(key,[]).size():
			push_error("Missing building in "+key)
			quit(1)
			return
		for child in tile.find_children("*","MeshInstance3D",true,false):
			if not child.mesh or not child.mesh.get_aabb().is_finite():
				push_error("Invalid bounds in "+key)
				quit(1)
				return
			meshes+=1
			if child.mesh is ArrayMesh:
				for surface in child.mesh.get_surface_count():
					vertices+=child.mesh.surface_get_array_len(surface)
		for group in tile.doors.values():
			for door in group:
				if not door[0].is_finite() or not door[1].is_normalized():
					push_error("Bad entrance in "+key)
					quit(1)
					return
				doors+=1
				places[door[2]]=places.get(door[2],0)+1
				if door[2] in city.DOOR_LABEL:
					seen[door[3]]=true
		shapes+=tile.find_children("*","CollisionShape3D",true,false).size()
		tiles+=1
		buildings+=tile.building_index
		tile.free()
		if tiles%8==0: await process_frame
		if tiles%100==0:print("Streamed ",tiles," tiles / ",buildings," footprints, ",Time.get_ticks_msec()-start," ms")
	print("Total ",tiles," tiles / ",buildings," footprints / ",meshes," meshes / ",vertices," vertices / ",shapes," collision shapes / ",doors," doors / ",seen.size()," distinct ordinary door keys")
	print(places)
	var journal=city.journal_path
	city.queue_free()
	for i in 6:
		await process_frame
		OS.delay_msec(15)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	var complete=tiles==2497 and buildings==54755 and meshes>0 and vertices>0
	var usable=doors==0 if low else seen.size()>25000
	if not complete or not usable: push_error("Unexpected tile, footprint or entrance total")
	quit(0 if complete and usable else 1)
