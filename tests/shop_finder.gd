extends SceneTree
# Select by key and row, visit the real doorway, and track a request after
# leaving the district and loading a fresh City scene.
var city
var journal="user://shop-finder-%d.cfg"%OS.get_process_id()
var failures=0
var checks=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		push_error(label)
		failures+=1
	return ok

func press(k):
	for down in [true,false]:
		var event=InputEventKey.new()
		event.physical_keycode=k
		event.pressed=down
		root.push_input(event,true)

func settle():
	await physics_frame
	await physics_frame

func launch():
	city=load("res://city.tscn").instantiate()
	city.journal_path=journal
	root.add_child(city)
	city.set_physics_process(false)
	await settle()

func unload():
	for audio in [city.wind,city.engine,city.speech,city.foot,city.latch]: audio.stop()
	city.queue_free()
	for n in 6:
		await process_frame
		OS.delay_msec(15)

func visit(i):
	var tag="Trade %d, wartime %s"%[i,city.world.wartime]
	var shop=city.shops.selected
	if not check(shop and city.shops.trade()==i,tag+" selected"): return
	press(KEY_ENTER)
	await settle()
	city.nearby_door()
	var entrance=city.doorway
	check(city.mode=="" and not city.mounted and city.clear_at(city.player.position,.32,.32,0.),tag+" arrived clear")
	if check(entrance and entrance[2]=="shop" and entrance[3]==int(shop[0]),tag+" intended door"):
		press(KEY_B)
		city.finish_entry()
		check(city.room and city.room.trade==i and (city.room.damage>0)==city.world.wartime,tag+" matching shop")
		press(KEY_ESCAPE)
	press(KEY_M)

func run():
	await launch()
	var ui=city.ui
	var original=city.pin
	press(KEY_S)
	check(ui.shopping and city.pin==original,"Opening the finder preserves the pin")
	var address
	for war in [false,true]:
		if war:
			city.world.set_wartime(true)
			await settle()
			check(city.shops.selected.is_empty(),"A different layer requires choosing a new shop")
		ui.refresh_shops()
		check(city.shops.entries.size()==6 and city.shops.period==war,"Current layer")
		for i in 6:
			if i%2: ui.click(Vector2(1020,ui.SHOP_ROWS.position.y+69*i+30))
			else: press(KEY_1+i)
			await visit(i)
			if not war and i==5:
				address=city.shops.selected
				var key="shop_%s_false"%int(address[0])
				city.memories[key]["order"]=1
				city.save_place()
				await unload()
				await launch()
				ui=city.ui
				check(city.shops.trade()==5 and city.pin.distance_to(city.shops.point(address))<.03,"Resume shop navigation after restart")
				city.select(5)
				press(KEY_ENTER)
				await settle()
				press(KEY_M)
				ui.click(ui.SHOPS.get_center())
				press(KEY_6)
				check(city.shops.selected and city.shops.selected[0]==address[0],"Return to Rawan across town")
	press(KEY_P)
	check(ui.directory and not ui.shopping,"Places still accessible")
	press(KEY_SLASH)
	var e=InputEventKey.new()
	e.physical_keycode=KEY_S
	e.unicode=115
	e.pressed=true
	root.push_input(e,true)
	check(ui.query=="s" and not ui.shopping,"Search input keeps S")
	press(KEY_ESCAPE)
	press(KEY_S)
	press(KEY_TAB)
	check(ui.landmarks and not ui.shopping and city.shops.selected.is_empty(),"Historical sites replace the shop")
	await unload()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	print("Shop finder checks ",checks," failures ",failures)
	quit(1 if failures else 0)
