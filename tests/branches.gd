extends SceneTree
const Ledger = preload("res://ledger.gd")
var failures = 0

func expect(value, label):
	if not value:
		failures += 1
		push_error(label)
	else:
		print("PASS ",label)

func entered(shift, loadout):
	var m=Ledger.new(shift-1)
	for id in loadout:
		m.load_crate(id)
	m.present()
	m.transfer()
	return m

func stage(m,id,i):
	if m.crates[id].state=="truck":
		m.crates[id].state="zone"
		m.crates[id].site=i

func deliver(m,id,i):
	stage(m,id,i)
	return m.confirm(i,id)

func outcome(split):
	var m=entered(7,["R1","R2","R3","R4","R5","D1","D2","D3"])
	for id in ["R1","R2","R3"]:
		deliver(m,id,0)
	if split:
		m.inland()
		for id in ["R4","R5"]:
			deliver(m,id,2)
		deliver(m,"D1",1)
	else:
		deliver(m,"R4",0)
		deliver(m,"R5",0)
	m.close()
	return m

func _initialize():
	call_deferred("run")

func run():
	var full=outcome(false)
	var split=outcome(true)
	expect(full.sites[0].received==5 and full.sites[0].reason=="Request filled","full shelter receipt")
	expect(split.sites[0].received==3 and split.sites[1].received==1 and split.sites[2].received==2 and split.meals,"partial across three sites")
	expect(full.held_count()!=split.held_count() and full.sites[0].reason!=split.sites[0].reason,"allocation affects debrief")
	expect(not full.confirm(0,"R1"),"no duplicate receipt")
	expect(not deliver(full,"D2",0) and not deliver(split,"R1",1),"no cross-credit")
	var blocked=entered(4,["D1"])
	expect(blocked.entry=="Denied" and blocked.ids("yard").size()==12,"denied at entry")
	var inside=entered(3,["R2","D2"])
	expect(inside.entry=="Cleared" and not inside.can_receive(2,"R2"),"pending inland blocks handoff")
	inside.inland()
	expect(inside.sites[2].access=="Closed" and not inside.can_receive(2,"R2") and deliver(inside,"R2",0),"inland denial and reroute")
	expect(not deliver(inside,"D2",0),"wrong cargo at open site")
	inside.advance(300)
	expect(not inside.can_receive(1,"D2"),"kitchen cutoff")
	var evac=entered(1,["R1","R2","R3","R4"])
	for id in ["R1","R2","R3"]:
		deliver(evac,id,0)
	evac.disrupt(0)
	expect(not deliver(evac,"R4",0) and evac.sites[0].access=="On hold","late order suspends receipt")
	evac.verify()
	expect(evac.sites[2].need==5 and evac.sites[0].need==4 and evac.sites[0].received==3,"verified displacement")
	for variant in [2,5,6,8]:
		for reduced in [true,false]:
			var g=load("res://mission.tscn").instantiate()
			root.add_child(g)
			g.book=entered(variant,["R1","R2","R3","D1"])
			var m=g.book
			for k in g.options: g.options[k]=not reduced
			deliver(m,"R1",0)
			stage(m,"R2",0)
			g.begin_strike(0)
			g.animate_strike(1.0)
			g.animate_strike(0.55)
			g.animate_strike(3.0)
			if variant in [5,6]:
				expect(g.page=="black","cut to black")
				g.animate_strike(1.8)
				expect(g.page=="dispatch" and ("Mariam" if variant==6 else "Adel") in m.medical,"dispatcher confirms death")
			else:
				expect(g.page=="loss","crew survives")
			m.disrupt(0)
			expect(m.ids("received")==["R1"] and m.ids("destroyed").size()==2 and not deliver(m,"R3",0),"loss preserves earlier receipt and forbids destroyed cargo")
			g.action("salvage" if variant==2 and not reduced else "finish")
			expect(g.page=="debrief" and m.held_count()==8 and m.ids("received").size()+m.ids("inaccessible").size()==2,"debrief accounts for 12")
			g.action("closing")
			expect(g.page=="closing","closing reachable")
			g.audio.stop()
			g.engine.stop()
			g.free()
	# Give the audio mixer time to release the final playback.
	await process_frame
	OS.delay_msec(300)
	await process_frame
	print("Failures: ",failures)
	quit(failures)
