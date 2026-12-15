extends RefCounted

# Direct handling and the manual controls share one ledger and physical truck.
# No inventory or receipts are created by the menu.
static func at_yard(g):
	return g.city!=null and g.book.entry=="Pending" and not g.driving and not g.carried and not g.book.ids("held") and g.route.parked(0,g.truck.position) and g.truck.position.distance_to(g.player.position)<9.

static func problem(g):
	if not at_yard(g): return "Park at the yard, put crates down and stand near the truck."
	var b=g.book
	if g.plan.size()!=b.sites.size(): return "Check the three quantities."
	for i in g.plan.size():
		if not g.plan[i] is int or g.plan[i]<0 or g.plan[i]>b.sites[i].need: return "Check the requested amounts."
	var total=g.goal("R")+g.goal("D")
	if total==0: return "Choose at least one crate."
	if total>b.CAPACITY: return "Only eight crates fit."
	for kind in b.cargo:
		if g.goal(kind)>b.ids("yard",kind).size()+b.ids("truck",kind).size():
			return "There is too little stock for that split."
	return ""

static func pack(g):
	var b=g.book
	g.planning_note=problem(g)
	if g.planning_note: return false
	# Marshal the vehicle at the staging mark. Reconcile any manual load
	# with the new manifest, including crates returned to the yard.
	g.truck.transform=g.route.frame(0.)
	g.player.position=g.truck.to_global(Vector3(-3,.045,2))
	g.player.velocity=Vector3.ZERO
	g.speed=0.
	g.strapped=true
	g.straps.show()
	for id in b.ids("truck"):
		b.crates[id].state="yard"
		b.crates[id].slot=-1
	for i in b.sites.size():
		var stock=b.ids("yard",b.sites[i].kind)
		for j in g.plan[i]:
			b.load_crate(stock[j])
	for id in b.crates:
		g.reset_crate(id)
	g.chosen_stop=g.route.SITES[g.plan.find_custom(func(n): return n>0)]
	g.drive_toggle()
	return true

static func available(g,i):
	if i<0 or i>=3 or g.driving or g.site_here()!=i or g.carried or g.book.ids("held") or g.book.ids("zone"): return 0
	if g.player.position.distance_to(g.truck.position)>7.: return 0
	var s=g.book.sites[i]
	if s.access!="Open" or g.book.disabled: return 0
	return mini(s.need-s.received,g.book.ids("truck",s.kind).size())

static func offer(g):
	var i=g.site_here()
	var count=available(g,i)
	if count<=0: return
	g.arrived=i
	g.give_count=clampi(g.plan[i]-g.book.sites[i].received,1,count) if g.plan[i]>0 else 1
	g.page="handoff"

static func sign(g):
	if g.page!="handoff": return
	var i=g.arrived
	if g.give_count<1 or g.give_count>available(g,i): return
	var b=g.book
	var s=b.sites[i]
	if not g.strapped:
		g.strapped=true
		g.straps.show()
		for id in b.ids("truck"): g.reset_crate(id)
	g.just_signed=0
	# Keep the rest on board. Check access again after every signature,
	# including if the water runs out or a story event interrupts delivery.
	for id in b.ids("truck",s.kind):
		if g.just_signed==g.give_count or not b.can_receive(i,id): break
		b.crates[id].state="zone"
		b.crates[id].site=i
		if not g.confirm_crate(i,id): break
		g.just_signed+=1
		if g.page!="handoff": break
	if g.page not in ["handoff","complete"]: return
	g.page="signed"
	g.chosen_stop=g.route.SITES[i]
	g.next_request(i)

static func reserved_short(g):
	var i=g.arrived
	if i==1: return 0
	var other=g.book.sites[2-i]
	if other.access=="Closed": return 0
	var promised=maxi(0,g.plan[2-i]-other.received)
	return maxi(0,promised-(g.book.ids("truck","R").size()-g.give_count))
