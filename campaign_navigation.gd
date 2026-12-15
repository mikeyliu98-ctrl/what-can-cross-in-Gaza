extends RefCounted

# A view of the current drive, shared by the road, minimap and atlas.
# Guidance never commits a leg, charges fuel or chooses a destination.
const LABELS=["Y","E","R","S","","H"]
const DISTRICTS=["Staging yard","Cargo entry","Rimal","City centre","","Sheikh Radwan"]
const CLASSIC=[0,1,2,3,4,5]
const ENTRY=[0,1]
const PARTNERS=[2,3,5]
const OFF_ROUTE=14.
const GUIDE=&"campaign_directions"

static func enabled(game):
	var campaign=game.get("campaign")
	return campaign!=null and campaign.active

static func district(i):
	return DISTRICTS[i]

static func pins(game):
	if not enabled(game): return CLASSIC
	return ENTRY if game.target_stop()<2 else PARTNERS

static func pin_label(game,i):
	return LABELS[i] if enabled(game) else str(i+1)

static func active_path(game) -> PackedVector2Array:
	if not enabled(game): return game.route.path
	if game.campaign.path.size()>=2: return game.campaign.path
	# Loading or standing at a desk with no new leg assigned.
	var point=game.route.stop(game.target_stop())
	return PackedVector2Array([point,point])

class Directions:
	var path=PackedVector2Array()
	var meters=PackedFloat32Array()
	var bends=PackedInt32Array()
	var origin=Vector2.INF
	var foot=Vector2.ZERO
	var along=0.
	var away=0.
	var next_bend=-1

	func set_leg(points):
		path=points
		origin=Vector2.INF
		meters.resize(path.size())
		meters[0]=0.
		for i in range(1,path.size()):
			meters[i]=meters[i-1]+path[i-1].distance_to(path[i])
		bends.clear()
		# Compare the two road headings over a truck length on both sides
		# so a rounded intersection produces a single instruction.
		for i in range(1,path.size()-1):
			var angle=absf(turn(i))
			if angle<deg_to_rad(26.): continue
			if bends.size() and meters[i]-meters[bends[-1]]<10. and turn(bends[-1])*turn(i)>0.:
				if angle>absf(turn(bends[-1])): bends[-1]=i
			else: bends.append(i)

	func at(s:float) -> Vector2:
		if s<=0.: return path[0]
		if s>=meters[-1]: return path[-1]
		var i=meters.bsearch(s)
		return path[i-1].lerp(path[i],inverse_lerp(meters[i-1],meters[i],s))

	func turn(i:int) -> float:
		var s=meters[i]
		return (path[i]-at(s-10.)).angle_to(at(s+10.)-path[i])

	func locate(here:Vector2):
		if origin==here: return
		origin=here
		var best=INF
		for i in range(1,path.size()):
			var p=Geometry2D.get_closest_point_to_segment(here,path[i-1],path[i])
			var d=p.distance_squared_to(here)
			if d<best:
				best=d
				foot=p
				along=meters[i-1]+path[i-1].distance_to(p)
		away=sqrt(best)
		next_bend=-1
		for i in bends:
			if meters[i]>along+1.:
				next_bend=i
				break

	func remaining():
		return maxf(meters[-1]-along,0.)

	func steering(game):
		var forward=Vector2.UP.rotated(-game.truck.global_rotation.y)
		return forward.angle_to(at(along+6.)-foot)

# Cache the distance table per playthrough. There is no global truck or
# route reference left behind when the player goes back to free roam.
static func trace(game) -> Directions:
	if not game.has_meta(GUIDE): game.set_meta(GUIDE,Directions.new())
	var cue:Directions=game.get_meta(GUIDE)
	var path=active_path(game)
	if cue.path!=path: cue.set_leg(path)
	var p=game.truck.global_position
	cue.locate(Vector2(p.x,p.z))
	return cue

static func distance(game):
	var cue=trace(game)
	return cue.remaining()+cue.away

static func arrow_point(game):
	if not enabled(game): return game.route.stop(game.target_stop())
	var cue=trace(game)
	if cue.away>OFF_ROUTE: return cue.foot
	var ahead=cue.along+145.
	if cue.next_bend!=-1: ahead=minf(ahead,cue.meters[cue.next_bend])
	return cue.at(ahead)

static func guidance(game) -> String:
	var i=game.target_stop()
	if game.route.parked(i,game.truck.global_position):
		return "Space   Brake" if absf(game.speed)>.6 else "F   Park at "+game.route.STOPS[i]
	var cue=trace(game)
	if cue.away>OFF_ROUTE:
		return "Return to route    ·    %d m"%roundi(cue.away)
	if cue.remaining()<25.:
		return "Gold bay    ·    %d m"%roundi(cue.origin.distance_to(game.route.stop(i)))
	if absf(cue.steering(game))>deg_to_rad(120.): return "Turn around when clear"
	if cue.next_bend!=-1:
		var d=cue.meters[cue.next_bend]-cue.along
		var angle=cue.turn(cue.next_bend)
		var action=("Bear " if absf(angle)<deg_to_rad(40.) else "Turn ")+("right" if angle>0. else "left")
		if d<9.: return action+" now"
		if d<250.: return action+" in %d m"%roundi(d)
	if cue.remaining()<165.: return "Gold bay in %d m"%roundi(cue.remaining())
	return "Follow the route"

# Project a few chevrons onto the road immediately ahead, stopping at the
# next corner. They follow actual turns rather than pointing across blocks.
static func draw_guide(ui):
	var game=ui.game
	if not enabled(game) or not game.driving: return
	draw_road(ui,trace(game),game.cam)

static func draw_road(ui,cue:Directions,cam:Camera3D):
	if cue.away>OFF_ROUTE or cue.remaining()<20.: return
	var end=cue.meters[-1]-5.
	if cue.next_bend!=-1:
		end=minf(end,cue.meters[cue.next_bend]-3.)
		var d=cue.meters[cue.next_bend]-cue.along
		if d<65.: turn_sign(ui,cue,d,cam)
	for i in 3:
		# The cab roof obscures the first twenty metres of centreline.
		var s=cue.along+24.+16.*i
		if s>end: break
		var center=cue.at(s)
		var heading=cue.at(s-3.).direction_to(cue.at(s+3.))
		var side=heading.orthogonal()*1.08
		var chevron=PackedVector2Array()
		for p in [center+side-heading,center+heading*2.7,center-side-heading]:
			var road=Vector3(p.x,.38,p.y)
			if cam.is_position_behind(road): return
			var screen=cam.unproject_position(road)
			if not Rect2(40,120,1360,660).has_point(screen): return
			chevron.append(screen)
		var alpha=.83-.19*i
		ui.draw_polyline(chevron,Color(.07,.14,.12,alpha*.8),6.-i,true)
		ui.draw_polyline(chevron,Color(1.,.79,.4,alpha),3.7-.64*i,true)

# A single silent cue remains at the junction when the last road mark
# disappears under the cab. Keep the driver's view ahead uncluttered.
static func turn_sign(ui,cue,distance_m,cam):
	var point=cue.path[cue.next_bend]
	var world=Vector3(point.x,2.4,point.y)
	if cam.is_position_behind(world): return
	var center=cam.unproject_position(world)
	if not Rect2(46,156,1348,566).has_point(center): return
	var opacity=smoothstep(0.,6.,distance_m)*(1.-smoothstep(48.,65.,distance_m))
	var size=22.-distance_m*.105
	var accent=Color(1.,.79,.4,opacity)
	var side=signf(cue.turn(cue.next_bend))
	ui.draw_circle(center,size,Color(.04,.12,.12,.89*opacity),true,-1.,true)
	ui.draw_arc(center,size,0.,TAU,32,accent,1.65,true)
	var line=PackedVector2Array()
	for p in [Vector2(-.37,.55),Vector2(-.37,-.14),Vector2(.44,-.14),Vector2(.10,-.49),Vector2(.44,-.14),Vector2(.10,.21)]:
		line.append(center+p*Vector2(side,1.)*size)
	ui.draw_polyline(line,accent,3.8,true)
