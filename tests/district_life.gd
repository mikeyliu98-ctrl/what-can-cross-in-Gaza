extends SceneTree

var failures=0

func check(ok,text):
	if not ok:
		printerr("District failure: ",text)
		failures+=1

func _initialize(): call_deferred("run")

func run():
	var c=preload("res://city.tscn").instantiate()
	c.journal_path="user://life-test-%s.cfg"%OS.get_process_id()
	root.add_child(c)
	current_scene=c
	c.set_process(false)
	c.set_physics_process(false)
	c.mode=""
	c.mounted=false
	var life=c.district_life
	var kinds={}
	for war in [false,true]:
		c.world.set_wartime(war)
		for s in life.spots:
			c.stream(s.center,true)
			await physics_frame
			await physics_frame
			c.player.position=c.pos(s.center)
			for i in 12: life.tick(c,.1)
			check(life.active.size()<=life.BUDGET,"crowd budget")
			check(life.active.has(s.id),"missing "+str(s.id))
			if not life.active.has(s.id): continue
			var corner=life.active[s.id]
			var radius={"cart":1.8,"pass":.62,"tea":1.05,"mend":.94,"sweep":1.06,"market":1.15,"chat":1.15}.get(s.kind,.63)
			check(c.clear_at(c.pos(s.center),radius,s.half+radius,atan2(s.axis.x,s.axis.y)),"street obstruction "+str(s.id))
			for p in corner.group:
				check(p.collision_layer==0 and p.collision_mask==0 and not p.is_processing(),"blocking or ticking twice")
			kinds[s.kind]=true
			var actor=corner.group[0]
			c.player.position=actor.global_position+corner.basis.z*.51*sign(s.side)
			check(life.prompt(c).ends_with(s.action),"missing prompt "+str(s.id))
			if not war:
				check(life.interact(c) and c.message==s.line,"greeting "+str(s.id))
			check(life.interact(c) and c.message==s.again,"memory "+str(s.id))
			if s.kind=="tea":
				life.helped=true
				for i in 3: life.tick(c,.1)
				check(corner.greeted,"flask delivery acknowledgement")
				life.helped=false
			c.truck.position=c.pos(s.center)
			c.mounted=true
			check(life.prompt(c)=="" and not life.interact(c),"dialogue while driving")
			life.horn(c)
			check(corner.horn_time>0.,"no reaction")
			for i in 6: life.tick(c,.1)
			check(actor.street_focus is Vector3,"no gaze")
			c.mounted=false
			if s.kind=="pass":
				var start=corner.ball.position.x
				for i in 19: life.tick(c,.1)
				check(absf(corner.ball.position.x-start)>1.,"pass")
			if s.kind=="cart":
				var start=actor.wheels[0].rotation.x
				c.player.position+=Vector3.RIGHT*10.
				for i in 65: life.tick(c,.1)
				check(absf(actor.wheels[0].rotation.x-start)>.001,"wheels")
		c.player.position=Vector3.ZERO
		life.tick(c,.033)
		check(life.active.is_empty(),"cleanup")
	check(kinds.size()>=10,"variety")
	print("Checked ",life.spots.size()," streets, ",kinds.size()," activities, both periods. Failures: ",failures)
	if FileAccess.file_exists(c.journal_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(c.journal_path))
	c.queue_free()
	for n in 3: await process_frame
	quit(1 if failures else 0)
