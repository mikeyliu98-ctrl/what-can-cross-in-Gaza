extends SceneTree

# Compare the real campaign and ledger state machines over every legal load
# and both calls. Simulate movement between progress markers. Collision,
# rendering, controls and saved checkpoints are covered by the playthrough.
const Ledger=preload("res://ledger.gd")
const Morning=preload("res://before_noon.gd")
const Drive=preload("res://campaign_drive.gd")
const Manifest=preload("res://dispatch_manifest.gd")
const Events=preload("res://campaign_events.gd")

class World:
	var drive_yaw=0.
	func point(p): return Vector2(p.x,p.z)
	func stream(_point,_immediate): pass

class NoSave:
	var unreadable=true
	func refresh(): pass

var city=World.new()
var checkpoint=NoSave.new()
var route=preload("res://dispatch_route.gd").new()
var events=Events.new()
var truck=Node3D.new()
var player={"position":Vector3.ZERO}
var book
var journey
var plan=[]
var page=""
var chosen_stop=0
var arrived=-1
var carried=[]
var fuel=30.
var speed=0.
var driving=false
var strapped=true
var fade=0.
var yaw=0.
var give_count=0
var just_signed=0
var failed=0
var runs=0
var blocked=0

func reset_crate(_id): pass
func camera_pose(): pass
func next_request(_i): pass
func site_here(): return arrived
func drive_toggle(): driving=true

func confirm_crate(i,id):
	return book.confirm(i,id)

func verify(ok,label):
	if not ok:
		failed+=1
		if failed<8: push_error("State run %d / %s / %s"%[runs,label,plan])
	return ok

func travel(ride):
	var dest=journey.to_stop
	var clock=book.minutes
	var initial=fuel
	journey.launch(self,ride)
	if ride:
		verify(page=="passage","Adel took over")
		journey.complete_cut(self)
	else:
		truck.transform=route.frame(route.DISTANCES[dest]).translated_local(Vector3(0,0,Drive.APPROACH))
		journey.tick(self,city.point(truck.position))
	verify(journey.stage==2,"Middle distance paid")
	truck.transform=route.frame(route.DISTANCES[dest])
	journey.tick(self,city.point(truck.position))
	player.position=truck.position
	driving=false
	journey.arrive(self)
	verify(book.minutes==clock+journey.minutes() and is_equal_approx(fuel,initial-journey.cost()),"No double charge on arrival")
	if page=="incident":
		journey.resolve(self,0)
		verify(not events.pending() and page=="arrival","Offer resolves")
	if give_count>0:
		page="handoff"
		Manifest.sign(self)
		verify(page=="signed","Complete the handoff")

func simulate(amounts,north,seed_value,ride):
	runs+=1
	book=Ledger.new(Morning.VARIANT)
	book.minutes=Morning.START
	plan=amounts.duplicate()
	events.setup(seed_value,false)
	journey=Drive.new()
	journey.active=true
	journey.route_to(self,0,1)
	fuel=30.
	for i in 3:
		var ids=book.ids("yard",book.sites[i].kind)
		for j in plan[i]: book.load_crate(ids[j])
	journey.pay(self,3)
	book.present()
	book.transfer()
	page="choice"
	truck.transform=route.frame(route.HANDOVER)
	var forecast=Drive.preview(self,north)
	var before=book.minutes
	if north and amounts[0]+amounts[2]==0:
		blocked+=1
		var stock=book.crates.duplicate(true)
		var log=book.record.duplicate()
		var start_fuel=fuel
		journey.choose(self,true)
		verify(forecast.is_empty() and page=="choice" and chosen_stop==1,"Dry-only north unavailable")
		verify(book.minutes==before and book.crates==stock and book.record==log and fuel==start_fuel,"Blocked call costs nothing")
		verify(book.sites[2].access=="Pending","Blocked call cannot grant movement")
		north=false
		forecast=Drive.preview(self,false)
	verify(not forecast.is_empty() and book.minutes==before and book.sites[2].access=="Pending","Preview does not commit the decision")
	journey.choose(self,north)
	verify(page=="leg" and journey.eta()==forecast.eta and journey.to_stop==forecast.destination,"Quoted first stop and arrival")
	verify(book.minutes==before+(65 if north else 0) and book.sites[2].access==("Open" if north else "Closed"),"Only waiting for movement takes time")
	travel(ride)
	if journey.can_continue(self):
		journey.next(self)
		travel(ride)
	var total=amounts[0]+amounts[1]+amounts[2]
	var signed=book.ids("received").size()
	var count=0
	for site in book.sites:
		count+=site.received
		verify(site.received<=site.need,"A receipt requires unfilled demand")
	verify(count==signed and book.ids("truck").size()+signed==total and book.ids("yard").size()==12-total,"Crate conservation")
	if events.outcome()!="four":
		verify(forecast.suggested==[book.sites[0].received,book.sites[1].received,book.sites[2].received],"Following the preview gets the expected partner receipts")
		verify(forecast.held=={"R":book.ids("truck","R").size(),"D":book.ids("truck","D").size()},"Preview includes unsigned ready and dry stock")
	verify(fuel>0 and page in ["signed","arrival"],"End shift remains available")
	verify(book.sites[1].received==(0 if north else amounts[1]),"Only early departure allows cooking")
	return [book.minutes,fuel,book.crates,book.sites,events.snapshot(),plan]

func delayed_transfer():
	book=Ledger.new(Morning.VARIANT)
	book.minutes=654
	plan=[0,5,0]
	for i in 5: book.load_crate("D%d"%(i+1))
	book.load_crate("R1") # Manually added, despite the old dry-only plan.
	book.present()
	verify(Drive.preview(self,true).is_empty(),"No route on cargo still in crossing storage")
	book.transfer()
	var early=Drive.preview(self,false)
	var north=Drive.preview(self,true)
	verify(early.eta=="11:50" and early.suggested==[1,2,0] and early.held.D==3,"A late departure limits kitchen receipts")
	verify(north.eta=="13:29" and north.suggested==[0,0,1] and north.held.D==5,"The northern option follows actual cargo and includes waiting and travel")
	verify(book.clock()=="11:19" and book.ids("received").is_empty() and plan==[0,5,0],"Comparing routes does not sign or reallocate cargo")

func _initialize():
	route.enable_campaign()
	delayed_transfer()
	for r in 6:
		for d in 6:
			for h in 5:
				if r+h>6 or r+d+h>8 or r+d+h==0: continue
				for wait in [false,true]:
					for n in 100:
						var direct=simulate([r,d,h],wait,n,false)
						var assisted=simulate([r,d,h],wait,n,true)
						verify(direct==assisted,"The same consequences follow both ways of travelling")
	verify(runs==46400,"116 loads across two calls, two travel modes and 100 seeds")
	verify(blocked==1000,"All five dry-only loads reject a northern call and still reach the kitchen")
	truck.free()
	print("Campaign state runs ",runs," dry-only waits rejected ",blocked," failures ",failed)
	quit(1 if failed else 0)
