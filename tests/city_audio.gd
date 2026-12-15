extends SceneTree
# Test the live mix with the exported Foley bank. The dummy audio driver
# verifies sources and envelopes, not perceived loudness on headphones.
var city
var sound
var checks=0
var failures=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		push_error(label)
		failures+=1

func settle():
	for i in 60:
		sound.update(city,1./60.)

func test_coast():
	check(sound.SURF.format==AudioStreamWAV.FORMAT_QOA,"Compressed surf loop")
	check(sound.SURF.get_length()>12. and sound.SURF.loop_mode==AudioStreamWAV.LOOP_FORWARD,"Wave wash loops")
	check(not sound.surf.playing and not city.wind.playing,"Atlas starts quiet")
	for i in city.places.marks.size():
		if city.places.marks[i].kind=="port":
			city.places.choose(i)
			city.travel()
			break
	settle()
	check(sound.surf.playing and sound.coast_range<15.,"Surf heard at the harbour")
	var level=sound.surf.volume_db
	var air=city.wind.volume_db
	city.mode="talk"
	settle()
	check(sound.surf.volume_db<level-6. and city.wind.volume_db<air-6.,"Speech has room above surf and wind")
	city.mode="memory"
	settle()
	check(not sound.surf.playing and not city.wind.playing,"Quiet journal")
	city.mode=""
	city.select(5)
	city.travel()
	settle()
	check(not sound.surf.playing and sound.coast_range>175.,"No surf inland")
	check(city.wind.playing and absf(city.wind.volume_db-air)<3.,"Breeze resumes")

func test_footsteps():
	var p=city.player.position
	var floor_point=city.point(p)
	var roads=city.nearby_roads
	var cell=city.cell
	city.nearby_roads={cell:[[4.,p.x-10.,p.z,p.x+10.,p.z]]}
	check(sound.surface(city,floor_point)=="tile","Stone alleys in Old City")
	city.nearby_roads[cell].append([9.,p.x,p.z-10.,p.x,p.z+10.])
	check(sound.surface(city,floor_point)=="road","Main road wins at crossing")
	check(sound.surface(city,Vector2(3080.,230.))=="grit","Unpaved ground")
	for i in 60:
		city.time+=.016
		city.step_sound(2.64)
	check(not city.foot.playing,"No footsteps against an obstacle")
	for i in 10:
		city.time+=.016
		city.player.position.z+=.1
		city.step_sound(2.64)
	check(city.foot.playing and city.foot.stream==sound.clips.road,"Stride triggers asphalt footsteps")
	city.foot.stop()
	city.player.position+=Vector3.RIGHT*50.
	city.step_sound(2.64)
	check(not city.foot.playing,"Fast travel makes no footstep")
	city.player.position=p
	city.nearby_roads=roads

func test_inside():
	city.room=city.Interior.new()
	city.room.kind="shop"
	city.room.eye=Vector3(0,1.58,2.)
	var outside=city.wind.volume_db
	city.mode="inside"
	sound.enter(city)
	sound.update(city,.02)
	check(city.wind.volume_db>outside-3.,"Doorway crossfade begins gently")
	settle()
	check(city.wind.volume_db<outside-14.,"Shelter muffles wind")
	check(sound.room_tone.playing and sound.room_tone.stream==sound.clips.vent,"Occupied shop fan")
	check(city.foot.stream==sound.clips.tile,"Tile reflections indoors")
	city.room.hole=Vector3.ONE
	settle()
	check(city.wind.volume_db>outside-13.,"Open roof admits more outdoor sound")
	city.room.kind="bath"
	city.room.hole=null
	sound.enter(city)
	settle()
	check(sound.room_tone.stream==sound.clips.water and sound.room_tone.playing,"Bathhouse water")
	var near=sound.room_tone.volume_db
	city.room.eye.z=6.
	settle()
	check(sound.room_tone.volume_db<near-8.,"Basin fades with distance")
	city.room.free()
	city.room=null
	city.mode=""
	settle()
	check(not sound.room_tone.playing,"No indoor sounds outside")

func test_street():
	var p=city.point(city.player.position)
	check(sound.birds.max_db<=-18. and sound.traffic.max_db<=-18.,"Nearby spatial sounds have a quiet gain ceiling")
	sound.lane=p+Vector2.RIGHT*26.
	sound.direction=Vector2.DOWN
	sound.next_car=.0
	sound.next_bird=.0
	sound.update(city,.016)
	check(sound.next_car>16. and sound.next_bird>8.,"Passing street sound and birds scheduled")
	var start=sound.traffic.position
	sound.update(city,.025)
	check(sound.traffic.position.z>start.z,"Passing sound follows the lane")
	city.daylight=3
	settle()
	check(not sound.birds.playing,"Day birds fall quiet at night")
	city.world.set_wartime(true)
	settle()
	check(not sound.traffic.playing,"Wartime streets omit passing traffic")
	city.room=city.Interior.new()
	city.room.kind="home"
	city.mode="inside"
	sound.enter(city)
	settle()
	check(not sound.room_tone.playing,"No powered fan during outages")
	city.room.free()
	city.room=null
	city.mode=""

func run():
	city=load("res://city.tscn").instantiate()
	var journal="user://city-audio-test-%d.cfg"%OS.get_process_id()
	city.journal_path=journal
	root.add_child(city)
	city.set_process(false)
	city.set_physics_process(false)
	sound=city.soundscape
	test_coast()
	test_footsteps()
	test_inside()
	test_street()
	city.wind.stop()
	city.queue_free()
	for i in 8:
		await process_frame
		OS.delay_msec(15)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(journal))
	print("City sound checks ",checks," failures ",failures)
	quit(1 if failures else 0)
