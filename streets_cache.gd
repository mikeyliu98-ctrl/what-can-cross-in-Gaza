extends RefCounted

# Precompute the busiest historic blocks during packaging. Store the generated
# static nodes only. The visitor, actors, physics state and saves stay live.
# Increment when previously baked geometry would alter visitor access.
const GEOMETRY_VERSION=3
const ROOT="res://baked_city/"
const Block=preload("res://block.gd")
const Landmark=preload("res://landmark.gd")
const KEYS=["1_1","2_1","2_2","1_3","2_3","3_3","1_4","2_4","3_4"]
static func path(key,war):
	return ROOT+("damaged_" if war else "historic_")+key+".scn"

static func prepare_owner(parent,tile):
	for child in parent.get_children():
		if child is MultiMeshInstance3D and child.multimesh.instance_count>0:
			assert(not child.multimesh.buffer.is_empty(), "Missing instance buffer")
		child.owner=tile
		for group in ["war_collider","war_detail"]:
			if child.is_in_group(group):
				child.remove_from_group(group)
				child.add_to_group(group,true)
		if child is Landmark: child.set_meta("place_id",child.site.id)
		prepare_owner(child,tile)

static func bake(tile,war):
	prepare_owner(tile,tile)
	tile.set_meta("geometry_version",GEOMETRY_VERSION)
	tile.set_meta("entrances",tile.doors)
	tile.set_meta("lights",tile.lamps_near)
	var scene=PackedScene.new()
	var result=scene.pack(tile)
	if result!=OK: return result
	return ResourceSaver.save(scene,path(tile.tile_key,war),ResourceSaver.FLAG_COMPRESS)

static func read(key,war,prepared=null):
	if not Block.Kit.enabled or not key in KEYS: return null
	var file=path(key,war)
	if not ResourceLoader.exists(file): return null
	var scene=prepared if prepared else load(file) as PackedScene
	if scene==null: return null
	var tile=scene.instantiate()
	if tile.get_meta("geometry_version",0)!=GEOMETRY_VERSION:
		tile.free()
		return null
	tile.tile_key=key
	tile.doors=tile.get_meta("entrances")
	tile.lamps_near=tile.get_meta("lights")
	for child in tile.get_children():
		if child is Landmark:
			child.ruined=war
			for info in Landmark.sites:
				if info.id==child.get_meta("place_id"):
					child.site=info
					break
	return tile
