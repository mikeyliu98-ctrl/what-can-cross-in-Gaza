extends RefCounted

# Geography belongs to DispatchRoute. Only the campaign pays for story
# legs. Legacy saves and the eight single shifts still use the odometer.
const IDS=["yard","entry","cedar","olive","inland","north"]
const LEGS={
	"yard/entry":[19,2.0], "entry/olive":[31,8.0], "entry/north":[65,10.0],
	"entry/cedar":[54,12.0], "olive/cedar":[27,7.0], "north/cedar":[36,9.0]
}
const FRACTIONS=[0.,.25,.75,1.]
const Events=preload("res://campaign_events.gd")
const Morning=preload("res://before_noon.gd")
const CALL_DELAY=40
const APPROACH=66.
const CUT_SECONDS=2.8
var active=false
var from_stop=0
var to_stop=1
var path=PackedVector2Array()
var run_id=""
var stage=0
var detour=false
var verified=false
var witnessed=false
var remaining_cut=0.
var saved_flash=0.
var start_minutes=590
var yielding=false
var hood_view=false
var assist_used=false
var steer=0.
var once_parked=false

# Keep the truck cameras identical on both mornings. The caller places
# its own chase camera if neither alternative is active.
static func cab_view(cam,truck,hood:bool,rear:bool)->bool:
	if rear:
		cam.fov=78.
		cam.position=truck.to_global(Vector3(0,2.99,-1.4))
		cam.look_at(truck.to_global(Vector3(0,.35,11.)))
	elif hood:
		cam.fov=71.
		cam.position=truck.to_global(Vector3(0,2.52,-3.69))
		cam.look_at(truck.to_global(Vector3(0,.92,-17)))
	return rear or hood

func begin(g):
	active=true
	g.route.enable_campaign()
	run_id=Crypto.new().generate_random_bytes(16).hex_encode()
	g.events.setup(Crypto.new().generate_random_bytes(4).decode_u32(0),g.options["Quiet drive"],g.journal.recent())
	route_to(g,0,1)
	start_minutes=Morning.START

static func pair(a,b):
	return IDS[a]+"/"+IDS[b]

func route_to(g,origin,destination):
	from_stop=origin
	to_stop=destination
	g.chosen_stop=destination
	path=g.route.leg(origin,destination)
	start_minutes=g.book.minutes
	stage=0
	steer=0.
	detour=false
	assist_used=false
	once_parked=false
	g.arrived=-1

func minutes():
	return LEGS[pair(from_stop,to_stop)][0]+(CALL_DELAY if detour else 0)

static func clock(t):
	return "%02d:%02d"%[t/60,t%60]

func eta():
	return clock(start_minutes+minutes())

func cost():
	return LEGS[pair(from_stop,to_stop)][1]

func pay(g,next):
	if next<=stage: return
	var old=FRACTIONS[stage]
	var now=FRACTIONS[next]
	g.book.advance(floori(minutes()*now)-floori(minutes()*old))
	g.fuel=maxf(0.,g.fuel-cost()*(now-old))
	stage=next

func tick(g,p,cue=null):
	if stage>=3: return
	if stage<1 and p.distance_squared_to(path[0])>4.: pay(g,1)
	if stage<2:
		var halfway=cue.along>=cue.meters[-1]*.5 if cue else p.distance_squared_to(path[-1])<=p.distance_squared_to(path[0])
		if halfway: pay(g,2)
	if g.route.parked(to_stop,g.truck.position): pay(g,3)

# Return to the road just behind the nearest point, facing forward. Do
# not skip an active crossing, reset cargo, or accept a receipt here.
func recover(g):
	if not active or not g.driving or g.page!="" or yielding or g.events.chase_lift()>0.: return
	if absf(g.speed)>.3:
		g.tell("Stop first to rejoin the road.")
		return
	if not g.strapped and g.book.ids("truck"):
		g.tell("Secure the load first.")
		return
	var cue=preload("res://campaign_navigation.gd").trace(g)
	g.city.stream(cue.foot,true)
	for back in [5.,10.,18.,26.]:
		var d=maxf(0.,cue.along-back)
		var point=cue.at(d)
		var f=cue.at(d+1.)-cue.at(d-1.)
		var pos=Vector3(point.x,0.,point.y)
		var heading=atan2(-f.x,-f.y)
		if not g.city.clear_at(pos,1.35,3.7,heading,true): continue
		g.truck.transform=Transform3D(Basis(Vector3.UP,heading),pos)
		g.player.position=pos
		g.yaw=heading
		g.city.drive_yaw=heading
		g.speed=0.
		steer=0.
		for id in g.book.ids("truck"): g.reset_crate(id)
		g.fade=0.
		g.camera_pose()
		return
	g.city.stream(g.city.point(g.truck.position),true)
	g.tell("Road occupied. Try again in a moment.")

func arrive(g):
	pay(g,3)
	once_parked=true
	if detour: verified=true
	if to_stop==1:
		g.page="border"
		return
	g.arrived=g.route.SITES.find(to_stop)
	prepare_offer(g)
	g.page="arrival"
	if g.events.offer(g):
		g.page="incident"
		autosave(g)

func prepare_offer(g):
	var i=g.arrived
	g.give_count=offer(g,i,g.Manifest.available(g,i))

static func offer(g,i,available):
	if available<=0: return 0
	var reserved=g.plan[i]-g.book.sites[i].received
	return available if i==0 or reserved<=0 else mini(reserved,available)

# What the partners could sign if we keep the suggested quantities and
# continue to Cedar. The call, encounters and receipts are still uncommitted.
static func preview(g,wait):
	var b=g.book
	if b.entry!="Cleared" or b.sites[2].access!="Pending": return {}
	if wait and not Morning.can_wait(b): return {}
	var ready=b.ids("truck","R").size()
	var dry=b.ids("truck","D").size()
	var destination=5 if wait else (3 if dry else 2)
	var delay=(b.INLAND_DELAY if wait else 0)+LEGS[pair(1,destination)][0]
	var sami=offer(g,1,Events.kitchen_limit(b,delay)) if destination==3 else 0
	var hala=offer(g,2,mini(ready,b.sites[2].need-b.sites[2].received)) if wait else 0
	var rana=mini(ready-hala,b.sites[0].need-b.sites[0].received)
	return {"destination":destination,"eta":clock(b.minutes+delay),"suggested":[rana,sami,hala],
		"held":{"R":ready-hala-rana,"D":dry-sami}}

func choose(g,wait):
	if g.page!="choice": return
	var choice=preview(g,wait)
	if choice.is_empty(): return
	if wait:
		g.book.inland()
	else:
		Morning.leave_now(g.book)
	route_to(g,1,choice.destination)
	g.page="leg"

func can_continue(g):
	return active and once_parked and to_stop in [3,5] and not g.book.ids("truck","R").is_empty()

func next(g):
	if not can_continue(g) or g.page not in ["signed","board","arrival","complete",""]: return
	if g.carried or g.book.ids("zone") or g.book.ids("held"):
		g.page=""
		g.tell("Finish the handoff first.")
		return
	if not g.driving and g.player.position.distance_to(g.truck.position)>5.:
		g.page=""
		g.tell("Walk back to your truck.")
		return
	route_to(g,to_stop,2)
	g.page="leg"

func launch(g,ride):
	if g.page!="leg": return
	if not g.driving:
		g.page=""
		g.drive_toggle()
	if not g.driving: return
	g.fade=0.
	pay(g,1)
	g.page=""
	if ride: ride_with_adel(g)

func can_ride(g):
	if not active or not g.driving or to_stop==1 or stage>=3 or assist_used or yielding: return false
	if g.events.chase_lift()>0.: return false
	return g.city.point(g.truck.position).distance_to(path[-1])>APPROACH

func ride_with_adel(g):
	if not can_ride(g): return
	if g.book.ids("truck") and not g.strapped:
		g.tell("Secure the load first.")
		return
	g.speed=0.
	steer=0.
	remaining_cut=CUT_SECONDS
	g.page="passage"

func complete_cut(g):
	if g.page!="passage": return
	# Both ways of travelling pay exactly the same instalments. Hand the
	# driver the wheel before the destination rather than auto-delivering.
	var pose=g.route.frame(g.route.DISTANCES[to_stop]).translated_local(Vector3(0,0,APPROACH))
	g.city.stream(g.city.point(pose.origin),true)
	g.truck.transform=pose
	g.player.position=pose.origin
	g.yaw=g.truck.rotation.y
	g.city.drive_yaw=g.yaw
	for id in g.book.ids("truck"): g.reset_crate(id)
	pay(g,2)
	assist_used=true
	g.speed=0.
	g.fade=0.
	g.page=""
	g.camera_pose()

func autosave(g):
	# A fresh run may never displace another slot without confirmation.
	g.checkpoint.refresh()
	if g.checkpoint.unreadable or (g.checkpoint.saved and not g.checkpoint.owned()): return false
	return g.checkpoint.write(g)

func resolve(g,index):
	if g.page!="incident" or not g.events.resolve(g,index): return
	prepare_offer(g)
	g.page="arrival"
	autosave(g)

func snapshot(g):
	return {"from":IDS[from_stop],"to":IDS[to_stop],"start":start_minutes,"paid":stage,
		"detour":detour,"verified":verified,"witnessed":witnessed,"assist":assist_used,"parked":once_parked,"events":g.events.snapshot()}

static func valid(data):
	if not data.get("chapter",false) or not data.get("campaign") is Dictionary: return false
	var d=data.campaign
	if not d.has_all(["from","to","start","paid","detour","assist","parked","events"]): return false
	if not d.from is String or not d.to is String or d.from not in IDS or d.to not in IDS: return false
	var key=d.from+"/"+d.to
	if not key in LEGS or data.chosen_stop!=IDS.find(d.to): return false
	if not d.start is int or d.start<590 or not d.paid is int or d.paid<0 or d.paid>3: return false
	if not d.parked is bool or not d.detour is bool or not d.assist is bool: return false
	if not d.get("witnessed",false) is bool: return false
	if not d.get("verified",false) is bool: return false
	if d.get("verified",false) and not (d.from=="olive" or (d.to=="olive" and d.detour and d.parked)): return false
	if d.parked and d.paid!=3 or d.detour and d.to!="olive" or d.assist and d.paid<2: return false
	if data.book.minutes<d.start+floori((LEGS[key][0]+(CALL_DELAY if d.detour else 0))*FRACTIONS[d.paid]): return false
	if (d.to=="entry")!=(data.book.entry=="Pending"): return false
	if not Events.valid_pending(data): return false
	if d.events.event!="" and d.events.outcome=="":
		if not d.parked or data.driving or data.arrived!=d.events.visited.back(): return false
		if [2,3,5][data.arrived]!=data.chosen_stop: return false
	return true

func restore(g,data):
	var d=data.campaign
	active=true
	g.route.enable_campaign()
	run_id=data.id
	from_stop=IDS.find(d.from)
	to_stop=IDS.find(d.to)
	stage=d.paid
	detour=d.detour
	verified=d.get("verified",false)
	witnessed=d.get("witnessed",false)
	assist_used=d.assist
	once_parked=d.parked
	start_minutes=d.start
	g.events.restore(d.events)
	path=g.route.leg(from_stop,to_stop)
