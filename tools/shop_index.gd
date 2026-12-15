extends SceneTree
# Gather a small fallback catalogue at district starts and memory stops.
# Godot 4.6 --headless --script tools/shop_index.gd
const Finder=preload("res://shop_finder.gd")

func _initialize():
	call_deferred("run")

func run():
	var city=load("res://city.tscn").instantiate()
	var journal="user://shop-index-%d.cfg"%OS.get_process_id()
	city.journal_path=journal
	city.use_bakes=false
	root.add_child(city)
	city.set_physics_process(false)
	city.guide.ready()
	var catalogue=[]
	for war in [false,true]:
		city.world.set_wartime(war)
		var indexed={}
		var anchors=PackedVector2Array(city.pins)
		for walk in city.guide.walks: anchors.append_array(walk)
		# Include blocks between districts without retaining them in memory.
		for x in range(-5300,4000,620):
			for z in range(-4300,4400,620):
				var at=city.guide.street_point(Vector2(x,z))
				if at.distance_to(Vector2(x,z))<240. and city.allowed(at): anchors.append(at)
		for here in anchors:
			city.pin=here
			city.travel()
			await physics_frame
			await physics_frame
			for candidate in Finder.candidates(city,here):
				if indexed.has(candidate[0]): continue
				city.heading=candidate[3]
				city.player.position=Vector3(candidate[1],.06,candidate[2])
				city.nearby_door()
				if city.doorway and city.doorway[2]=="shop" and city.doorway[3]==candidate[0]:
					indexed[candidate[0]]=candidate
			city.atlas()
		catalogue.append(indexed.values())
		print("Shops in wartime ",war," ",indexed.size())
	var file=FileAccess.open("res://data/shops.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(catalogue,"",false)+"\n")
	file.close()
	city.wind.stop()
	city.queue_free()
	for n in 6:
		await process_frame
		OS.delay_msec(15)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	quit()
