extends RefCounted

# A separate local slot. The exploration journal can autosave without
# overwriting dispatch and the two can be resumed independently.
const FORMAT=1
const CITY_FORMAT=2
const Drive=preload("res://campaign_drive.gd")
const Ledger=preload("res://ledger.gd")
const BOOK=["minutes","entry","incident","coordinator","affected","meals","record","crates","sites"]
const SHIFT=["shift","chosen_stop","plan","arrived","fuel","next_clock","strapped","driving","dolly","overhead","yaw","pitch","carried","held_angles"]
var path=""
var run_id=""
var saved={}
var unreadable=false

func setup(journal):
	path=journal+".shift"
	refresh()

func refresh():
	unreadable=FileAccess.file_exists(path)
	saved=read_file(path) if unreadable else {}
	if saved: unreadable=false

func describe():
	if saved.is_empty(): return ""
	var mins=saved.book.minutes
	if saved.get("chapter",false): return "BEFORE NOON   ·   %02d:%02d"%[mins/60,mins%60]
	return "SHIFT %02d   ·   %02d:%02d"%[saved.shift+1,mins/60,mins%60]

func owned():
	return not saved.is_empty() and saved.id==run_id

func digest(bytes):
	var sha=HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(bytes)
	return sha.finish()

func read_file(filename):
	var file=FileAccess.open(filename,FileAccess.READ)
	if file==null or file.get_length()<=32 or file.get_length()>262144: return {}
	var checksum=file.get_buffer(32)
	var bytes=file.get_buffer(file.get_length()-32)
	if digest(bytes)!=checksum: return {}
	# No deserialization of objects, resources or scripts.
	var data=bytes_to_var(bytes)
	return data if valid(data) else {}

func valid(d):
	if not d is Dictionary or d.get("format") not in [FORMAT,CITY_FORMAT] or not d.get("id") is String: return false
	if d.id.length()!=32 or not d.id.is_valid_hex_number(false): return false
	if not d.has_all(SHIFT) or not d.get("book") is Dictionary or not d.book.has_all(BOOK): return false
	if not d.shift is int or d.shift<0 or d.shift>=Ledger.new().data.variants.size(): return false
	if not d.get("chapter",false) is bool: return false
	if not d.get("replaces","") is String: return false
	if d.get("chapter",false) and d.shift!=preload("res://before_noon.gd").VARIANT: return false
	if not d.arrived is int or d.arrived< -1 or d.arrived>2: return false
	if not d.chosen_stop is int or d.chosen_stop<0 or d.chosen_stop>5: return false
	if d.format==FORMAT and "campaign" in d: return false
	if not d.get("profile") is Array or d.profile.size()!=3: return false
	for option in d.profile:
		if not option is int or option<0 or option>2: return false
	for key in ["fuel","yaw","pitch","next_clock"]:
		if typeof(d[key]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(d[key]): return false
	if d.fuel<0 or d.next_clock<0 or d.next_clock>=1: return false
	for key in ["driving","strapped","dolly","overhead"]:
		if not d[key] is bool: return false
	if not d.plan is Array or d.plan.size()!=3 or not d.carried is Array or not d.held_angles is Dictionary: return false
	for n in d.plan:
		if not n is int or n<0 or n>Ledger.CAPACITY: return false
	var b=d.book
	if not b.minutes is int or not b.sites is Array or b.sites.size()!=3 or not b.crates is Dictionary: return false
	if b.entry not in ["Pending","Cleared"] or b.incident not in ["","evacuation"]: return false
	if not b.coordinator is String or not b.meals is bool: return false
	if not b.record is Array or not b.affected is int or b.affected< -1 or b.affected>2: return false
	for report in b.record:
		if not report is String: return false
	if not d.get("cargo") is Dictionary or not valid_pose(d.get("truck")) or not valid_pose(d.get("player")): return false
	var template=Ledger.new(d.shift)
	if template.crates.size()!=b.crates.size() or d.cargo.size()!=b.crates.size(): return false
	var slots=[]
	var receipts=[0,0,0]
	for id in template.crates:
		var item=b.crates.get(id)
		if not item is Dictionary or not item.has_all(["state","site","slot","kind"]) or item.kind!=id[0]: return false
		if not item.slot is int or not item.site is int or not valid_pose(d.cargo.get(id)): return false
		match item.state:
			"truck":
				if item.slot<0 or item.slot>=Ledger.CAPACITY or item.slot in slots: return false
				slots.append(item.slot)
			"received","zone":
				if item.site<0 or item.site>=3 or b.entry!="Cleared": return false
				if item.state=="received": receipts[item.site]+=1
			"yard","held": pass
			_: return false
	for i in 3:
		var site=b.sites[i]
		if not site is Dictionary or not site.has_all(template.sites[i].keys()): return false
		for field in ["name","voice","line","access","time","lead","job"]:
			if not site[field] is String: return false
		if not site.received is int or site.received!=receipts[i] or site.kind!=template.sites[i].kind or typeof(site.need) not in [TYPE_INT,TYPE_FLOAT]: return false
		if not is_finite(site.need) or site.need<site.received or site.km!=template.sites[i].km: return false
	if d.carried.size()!=d.held_angles.size(): return false
	if d.carried.size()>(2 if d.dolly else 1) or (d.driving and d.carried): return false
	for id in d.carried:
		if not id is String or d.carried.count(id)!=1 or id not in b.crates or b.crates[id].state!="held" or not d.held_angles.get(id) is float: return false
		if not is_finite(d.held_angles[id]): return false
	if d.format==CITY_FORMAT and not Drive.valid(d): return false
	return true

func valid_pose(p):
	return p is Transform3D and p.is_finite() and p.origin.length()<12000 and absf(p.basis.determinant()-1.)<.05

func write(game):
	var profile=game.player.identity
	if game.campaign.active: run_id=game.campaign.run_id
	if run_id.is_empty(): run_id=Crypto.new().generate_random_bytes(16).hex_encode()
	var data={"format":FORMAT,"chapter":game.chapter,"id":run_id,"profile":[profile.gender,profile.style,profile.tone],
		"truck":game.truck.transform,"player":game.player.transform,"cargo":{},"book":{}}
	if game.chapter and game.superseded_run:
		data.replaces=game.superseded_run
	elif owned() and saved.has("replaces"):
		data.replaces=saved.replaces
	if game.campaign.active:
		data.format=CITY_FORMAT
		data.campaign=game.campaign.snapshot(game)
	for k in SHIFT: data[k]=game.get(k)
	for k in BOOK: data.book[k]=game.book.get(k)
	for id in game.bodies: data.cargo[id]=game.bodies[id].transform
	if not valid(data): return false
	var payload=var_to_bytes(data)
	var temp=path+".tmp"
	var file=FileAccess.open(temp,FileAccess.WRITE)
	if file==null: return false
	file.store_buffer(digest(payload))
	file.store_buffer(payload)
	file.flush()
	var ok=file.get_error()==OK
	file.close()
	# Leave the previous slot intact on a short write or unsupported data.
	if not ok or read_file(temp).is_empty(): return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(path))!=OK: return false
	refresh()
	return owned()

func clear_finished():
	if run_id.is_empty(): return
	refresh()
	if owned():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		refresh()

func restore_manifest(game):
	# A resumed journey starts stopped, with the dispatch board open. Keep
	# fractional clock progress so resuming can't undo part of a minute.
	var data=saved.duplicate(true)
	run_id=data.id
	game.chapter=data.get("chapter",false)
	for k in SHIFT: game.set(k,data[k])
	for k in BOOK: game.book.set(k,data.book[k])
	game.book.data.sites=game.book.sites
	if data.format==CITY_FORMAT: game.campaign.restore(game,data)
	game.speed=0.
	game.truck.transform=data.truck
	game.player.transform=data.truck if game.driving else data.player
	var profile=game.player.identity
	if [profile.gender,profile.style,profile.tone]!=data.profile:
		profile.gender=data.profile[0]
		profile.style=data.profile[1]
		profile.tone=data.profile[2]
		game.player.rebuild()

func restore_cargo(game):
	game.city.mounted=game.driving
	game.city.drive_yaw=game.truck.rotation.y
	game.city.heading=game.yaw
	game.player.visible=not game.driving
	game.player.collision_layer=0 if game.driving else 4
	game.straps.visible=game.strapped
	game.cart.visible=game.dolly
	for id in game.bodies:
		var item=game.book.crates[id]
		var body=game.bodies[id]
		if item.state=="received" or (item.state=="yard" and game.book.entry=="Cleared"):
			game.hide_crate(id)
		elif item.state=="truck" and game.strapped:
			game.reset_crate(id)
		else:
			body.freeze=item.state=="zone" or id in game.carried
			body.collision_layer=0 if id in game.carried else 2
			body.transform=saved.cargo[id]
			body.linear_velocity=Vector3.ZERO
			body.angular_velocity=Vector3.ZERO
