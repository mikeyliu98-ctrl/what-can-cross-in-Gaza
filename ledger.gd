extends RefCounted

const CAPACITY = 8
const INLAND_DELAY = 65
var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/shift.json"))
var sites = data.sites
var cargo = data.cargo
var variant
var crates = {}
var minutes = 480
var entry = "Pending"
var incident = ""
var coordinator = "Mariam"
var medical = "No injuries reported to dispatch."
var disabled = false
var affected = -1
var meals = false
var record = []

func _init(index = 0):
	variant = data.variants[index]
	for site in sites:
		site.received = 0
		site.voice = site.lead.to_lower()
		if not site.has("time") or not site.has("line"):
			site.time = "Unknown"
			site.line = "No current report. Need remains on file."
			site.access = "Unknown"
			site.voice = ""
	for kind in cargo:
		for i in int(cargo[kind].count):
			crates[kind + str(i+1)] = {"kind":kind,"state":"yard","slot":-1,"site":-1}

func clock():
	return "%02d:%02d" % [minutes / 60, minutes % 60]

func update(i, access, line, voice):
	sites[i].voice = voice
	sites[i].access = access
	sites[i].time = clock()
	sites[i].line = line

func advance(n):
	minutes += n
	if minutes >= 720 and sites[1].access == "Open":
		update(1,"Closed","The water tank is empty and the last burner's out. Please hold the dry food.","noon")
		record.append("The kitchen ran out of water and fuel at noon.")

func ids(state, kind = ""):
	var result = []
	for id in crates:
		var c = crates[id]
		if c.state == state and (kind == "" or kind == c.kind):
			result.append(id)
	return result

func load_crate(id):
	var c = crates[id]
	if c.state=="yard" and entry!="Pending": return false
	if disabled or c.state not in ["yard","held","zone"]:
		return false
	var slots = []
	for other in ids("truck"):
		slots.append(crates[other].slot)
	for i in CAPACITY:
		if i not in slots:
			c.slot = i
			c.state = "truck"
			c.site = -1
			return true
	return false

func present():
	if entry != "Pending" or ids("truck").is_empty():
		return false
	advance(25)
	if variant.get("entry_denied",false):
		entry = "Denied"
		for id in ids("truck"):
			crates[id].state = "yard"
		record.append("Cargo entry denied. All food remains at the staging yard.")
		return false
	entry = "Cleared"
	for id in ids("truck"):
		crates[id].state = "storage"
	record.append("Food cleared for entry. Cargo transferred through crossing storage.")
	return true

func transfer():
	for id in ids("storage"):
		crates[id].state = "truck"

func inland():
	if entry != "Cleared" or sites[2].access != "Pending":
		return
	advance(INLAND_DELAY)
	var yes = variant.inland == "Open"
	update(2,variant.inland,"Movement cleared. I can receive parcels here." if yes else "Movement denied at the inland checkpoint. We still need the parcels.","north_yes" if yes else "north_no")
	record.append("Inland movement " + ("authorized." if yes else "denied. North gardens remains out of reach."))

func can_receive(i, id):
	if i < 0 or entry != "Cleared":
		return false
	var site = sites[i]
	return site.access == "Open" and site.received < site.need and crates[id].kind == site.kind

func confirm(i, id):
	var c = crates[id]
	if c.state != "zone" or c.site != i or not can_receive(i,id):
		return false
	c.state = "received"
	sites[i].received += 1
	if i == 1:
		meals = true
	advance(5)
	return true

func incident_due():
	return incident == "" and variant.event != "none" and ids("received").size() >= variant.get("after",1)

func disrupt(i):
	if not incident_due():
		return
	incident = variant.event
	affected = i
	var site = sites[i]
	if incident == "evacuation":
		update(i,"On hold","An Israeli military evacuation order just reached us. Families are moving. Stop unloading.","evac_"+site.lead.to_lower())
		record.append("Evacuation order at " + site.name + ". Handoff suspended.")
		return
	disabled = true
	for id in ids("truck"):
		crates[id].state = "destroyed"
	record.append("An Israeli military airstrike disabled the truck and destroyed all food aboard.")
	medical = "Adel is hurt but conscious. The crew survived. Other injuries remain unknown."
	if incident == "truck":
		update(i,"Open","We can take one parcel already on the ground. Then everyone must leave.","loss")
	else:
		update(i,"Closed","Dispatch has suspended all movement here. Withdraw.",incident)
		if incident == "player":
			medical = coordinator+", our coordinator, died in the strike. We spoke just before the handoff. Other injuries are unknown."
		elif incident == "colleague":
			medical = "Adel, our driver, died in the strike. He used to bring coffee for the early shift. Other injuries are unknown."
	for id in ids("held") + ids("zone"):
		if incident != "truck" or crates[id].state != "zone" or not can_receive(i,id):
			crates[id].state = "inaccessible"

func verify():
	if incident != "evacuation" or sites[affected].access != "On hold":
		return
	advance(30)
	var src = affected
	var dest = 2 if src == 0 else 0
	var moved = mini(2,maxi(0,sites[src].need - sites[src].received - 1))
	if sites[src].kind == "R":
		sites[src].need -= moved
	sites[dest].need += 2 if src == 1 else maxi(1,moved)
	update(src,"Closed","Some families remain. We cannot reopen the distribution point.","suspended")
	update(dest,sites[dest].access,"Families have reached us. We need ready-to-eat food here, subject to access.","moved_"+sites[dest].lead.to_lower())
	record.append("Reports verified. Families moved toward " + sites[dest].name + ". Some stayed behind.")

func close():
	if disabled:
		for id in ids("zone"):
			crates[id].state = "inaccessible"
	for i in sites.size():
		var s = sites[i]
		var shortfall = int(s.need - s.received)
		if shortfall == 0:
			s.reason = "Request filled"
		elif s.access != "Open":
			if i==1 and minutes>=720:
				s.reason = "Kitchen out of water and fuel"
			elif s.access=="Unknown":
				s.reason = "No current report"
			elif i==2 and i!=affected:
				s.reason = s.access+"  /  no movement clearance"
			else:
				s.reason = s.access+"  /  handoff suspended"
		elif entry != "Cleared":
			s.reason = "Food did not cross"
		elif disabled:
			s.reason = "Movement suspended after strike"
		else:
			s.reason = "Shift ended before receipt" if ids("truck",s.kind).size() else "No further matching food assigned"

func held_count():
	return crates.size() - ids("received").size() - ids("destroyed").size() - ids("inaccessible").size()
