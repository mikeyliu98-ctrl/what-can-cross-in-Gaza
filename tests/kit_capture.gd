extends SceneTree

# Screenshots of the modelled building kit in the streets:
#   WCC_CAPTURES=/tmp/shots godot --path . --script tests/kit_capture.gd
# Optional: WCC_KIT=0 turns the kit off for a before/after comparison,
# WCC_STOPS=3,8 picks journal stops, WCC_WAR=1 shows the wartime layer and
# WCC_LIGHT=0..3 picks morning, midday, sunset or night.

var city

func _initialize():
	call_deferred("run")

func drain():
	var ticks=0
	while not city.queue.is_empty() and ticks<4000:
		city.stream(city.point(city.player.position))
		ticks+=1

func snap(label):
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var path=OS.get_environment("WCC_CAPTURES")
	if path!="":
		root.get_texture().get_image().save_png(path+"/"+label+".png")
		print("saved ",label)

func run():
	preload("res://kit.gd").enabled=OS.get_environment("WCC_KIT")!="0"
	city=load("res://city.tscn").instantiate()
	city.journal_path="user://kit-capture-%d.cfg"%OS.get_process_id()
	root.add_child(city)
	await physics_frame
	var war=OS.get_environment("WCC_WAR")=="1"
	var light=OS.get_environment("WCC_LIGHT")
	var stops=OS.get_environment("WCC_STOPS")
	if stops=="": stops="3,8"
	if war: city.world.set_wartime(true)
	if light!="":
		city.daylight=int(light)
		city.world.set_daylight(city.daylight)
	var tag=("kit" if preload("res://kit.gd").enabled else "flat")+("_war" if war else "")
	for s in stops.split(","):
		city.select(int(s))
		city.travel()
		drain()
		city.show_hud=false
		city.ui.visible=false
		for k in 120:
			await physics_frame
		drain()
		await snap("%s_%s_a"%[tag,s])
		# A second view looking back along the street.
		city.heading+=PI*.75
		city.player.rotation.y=city.heading
		for k in 30:
			await physics_frame
		await snap("%s_%s_b"%[tag,s])
	quit()
