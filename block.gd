extends StaticBody3D

# The street and facade meshes share one batch per tile. Entrances are
# indexed in eight-metre squares so checking a door costs no scene nodes.
const Landmark=preload("res://landmark.gd")
const Kit=preload("res://kit.gd")
const Greenery=preload("res://greenery.gd")
const Souq=preload("res://souq.gd")
const Fronts=preload("res://city_fronts.gd")
var ornaments=Souq.new()
# Modelled facade bays for street walls near the player (kit.gd).
var kit=null
static var mosques=load_mosques()

# JSON numbers load as floats. Array membership in GDScript is typed, so
# normalize the footprint indices before comparing them to building_index.
static func load_mosques():
	var tags=JSON.parse_string(FileAccess.get_file_as_string("res://data/mosques.json"))
	for key in tags:
		tags[key]=tags[key].map(func(value): return int(value))
	return tags
var tile_key=""
var replaced=[]
var doors={}
var lamps_near=[]
var wall=SurfaceTool.new()
var roads=SurfaceTool.new()
var props=SurfaceTool.new()
var lamps=SurfaceTool.new()
var pools=SurfaceTool.new()
var ruin=SurfaceTool.new()
var contact=SurfaceTool.new()
static var contact_material
static var wartime=false
static var damage_db
var tile_damage={}
var level=0
static var lamp_material
static var pool_material
var collision=PackedVector3Array()
var rng=RandomNumberGenerator.new()
const UP=Vector3.UP
const palette=["aa997c","857c6c","d5c3a9","a19e8e","9d887c","b08d74","8c8d7e"]
const CONCRETE=Color("726b5e")
const METAL=Color("3b403b")
var trees=[]
var signs=0
var distant=false
var building_index=0
# Houses added where the map had no footprints (tools/infill.py).
static var infill_db
var infill_level=-1
var blade_signs=0
# Only streets whose padded bounds overlap a tile cell can face a wall.
# The padding includes the original verge test, even across a cell seam.
const DETAIL_CELL=40.
var lane_cells={}
var detail_cells={}
var uploads=[]
var finish_stage=0
var ground_index=0
# Photo-scanned CC0 props from Poly Haven (models/), drawn as one multimesh
# per kind and tile. Wartime pieces sit in their own layer.
static var scan_meshes={}
var scans={}
var scans_war={}

func index_lanes(rows):
	for row in rows:
		var a=Vector2(row[1],row[2])
		var b=Vector2(row[3],row[4])
		var radius=row[0]*.5+5.5
		var first=Vector2i(((a.min(b)-Vector2.ONE*radius)/DETAIL_CELL).floor())
		var last=Vector2i(((a.max(b)+Vector2.ONE*radius)/DETAIL_CELL).floor())
		var lane=[a,b,radius]
		for x in range(first.x,last.x+1):
			for y in range(first.y,last.y+1):
				var key=Vector2i(x,y)
				if not lane_cells.has(key): lane_cells[key]=[]
				lane_cells[key].append(lane)

func facing_street(p,outward):
	var front=Vector2(p.x+outward.x*2.0,p.z+outward.z*2.0)
	var key=Vector2i((front/DETAIL_CELL).floor())
	for lane in lane_cells.get(key,[]):
		var q=Geometry2D.get_closest_point_to_segment(front,lane[0],lane[1])
		if q.distance_to(front)<lane[2]: return true
	return false

# Keep large walls and road surfaces together. Small fittings and debris
# dominate vertex count, so give each cluster its own frustum and shadow
# bounds. No geometry is clipped when a building straddles the boundary.
func detail_at(at):
	if distant: return
	var key=Vector2i((at/DETAIL_CELL).floor())
	if not detail_cells.has(key):
		if not detail_cells.is_empty():
			props=SurfaceTool.new()
			ruin=SurfaceTool.new()
			props.begin(Mesh.PRIMITIVE_TRIANGLES)
			ruin.begin(Mesh.PRIMITIVE_TRIANGLES)
		detail_cells[key]=[props,ruin]
	else:
		props=detail_cells[key][0]
		ruin=detail_cells[key][1]

var street_index=0

func vertex(st,p,u,v):
	if st!=props and st!=ruin: st.set_uv(Vector2(u,v))
	st.add_vertex(p)

func quad(st,a,b,c,d,tint,w=1.0,h=1.0,normal=Vector3.UP):
	st.set_color(tint)
	st.set_normal(normal)
	# Godot reads clockwise triangles as front faces. Match both sides of the street.
	var reverse=(b-a).cross(c-a).dot(normal)>0
	# Street fixtures and fragment meshes are textured in world space.
	# Avoid calculating, storing and uploading redundant UVs for them.
	if st==props or st==ruin:
		st.add_vertex(a)
		st.add_vertex(d if reverse else b)
		st.add_vertex(c)
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b if reverse else d)
		return
	if reverse:
		vertex(st,a,0,0)
		vertex(st,d,0,h)
		vertex(st,c,w,h)
		vertex(st,a,0,0)
		vertex(st,c,w,h)
		vertex(st,b,w,0)
	else:
		vertex(st,a,0,0)
		vertex(st,b,w,0)
		vertex(st,c,w,h)
		vertex(st,a,0,0)
		vertex(st,c,w,h)
		vertex(st,d,0,h)

func slab(center,x,y,z,tint,st=null):
	if st==null: st=props
	var n=z.normalized()
	var r=x.normalized()
	var top=center+y
	var base=center-y
	quad(st,top-x-z,top+x-z,top+x+z,top-x+z,tint)
	quad(st,base-x+z,base+x+z,top+x+z,top-x+z,tint,.8,.8,n)
	quad(st,base+x-z,base-x-z,top-x-z,top+x-z,tint,.8,.8,-n)
	quad(st,base+x+z,base+x-z,top+x-z,top+x+z,tint,.8,.8,r)
	quad(st,base-x-z,base-x+z,top-x+z,top-x-z,tint,.8,.8,-r)

func add_door(p,n,kind,seed_value,war_level=0,width=0.0):
	var key=Vector2i((Vector2(p.x,p.z)/8.).floor())
	if not doors.has(key): doors[key]=[]
	doors[key].append([p,n,kind,seed_value,war_level,width])

func building(row):
	if building_index in replaced: return
	# A facade has the same height and colour at both detail levels.
	var row_hash=hash(row)
	rng.seed=row_hash
	var ring=PackedVector2Array()
	for i in range(1,row.size(),2):
		ring.append(Vector2(row[i],row[i+1]))
	var centroid=Vector2.ZERO
	for pt in ring:
		centroid+=pt
	centroid/=ring.size()
	detail_at(centroid)
	var floors=int(row[0])
	if floors==0:
		floors=1+rng.randi_range(0,4)
		if rng.randf()<.045: floors+=4
	var district=Fronts.style_at(centroid)
	var tone=Color(palette[rng.randi()%palette.size()]).lerp(district[0],.22+.048*(row_hash%6))
	# Wartime: about a third of buildings stand damaged, a third have lost
	# their upper floors and a third are flattened to a low shell.
	var ruin_state=0
	level=0
	var tops=[]
	if wartime:
		var war_rng=RandomNumberGenerator.new()
		war_rng.seed=row_hash+53
		# UNOSAT, 11 October 2025: 4 destroyed, 3 severe, 2 moderate, 1 possible.
		level=int(tile_damage.get("b",{}).get(str(building_index),0)) if infill_level<0 else infill_level
		tone.a=level/4.0
		if level==4:
			ruin_state=2
			floors=1
		elif level==3 and floors>1:
			ruin_state=1
			floors=maxi(1,floors-war_rng.randi_range(1,floors-1))
		if ruin_state>0:
			for i in ring.size():
				var drop=war_rng.randf_range(.3,2.6) if ruin_state==2 else war_rng.randf_range(-1.4,1.2)
				tops.append(maxf(.5,floors*3.1-drop))
	if landmark_buildings==null: load_places()
	var mark=landmark_buildings.get("%s:%d"%[tile_key,building_index])
	# A severely damaged single-storey building may still have its roof,
	# but should not draw a fully furnished, walk-through landmark.
	if mark!=null and level<3:
		landmark_building(ring,centroid,mark,floors)
		return
	var height=UP*(floors*3.1)
	var points=PackedVector3Array()
	for pt in ring:
		var v=pt.move_toward(centroid,.22)
		points.append(Vector3(v.x,-.08,v.y))
	var center=Vector3(centroid.x,0,centroid.y)
	var mosque=building_index in mosques.get(tile_key,[])
	var style=row_hash%7
	for i in ring.size():
		var a=points[i-1]
		var b=points[i]
		var dir=(b-a).normalized()
		var outward=dir.cross(UP)
		if outward.dot(a-center)<0: outward=-outward
		var length=a.distance_to(b)
		if length<.1: continue
		var ha=height if ruin_state==0 else UP*tops[i-1]
		var hb=height if ruin_state==0 else UP*tops[i]
		var bays=maxi(1,roundi(length/3.3))
		var entry=floori(bays*.5)+.5 if length>=2.4 and level<3 else -1.
		# Street walls near the player are rebuilt from the modelled kit; the
		# flat facade hands over to it up close (style flag +16).
		var historic=old_city(a)
		var frontage=not distant and (mosque or facing_street((a+b)*.5,outward))
		var kitted=frontage and kit!=null and ruin_state==0 and not mosque and length>=2.4 and floors<=12 and not historic
		wall.set_uv2(Vector2(entry,style+(16 if kitted else 0)))
		quad(wall,a,b,b+hb,a+ha,tone,bays,floors,outward)
		if distant: continue
		collision.append_array(PackedVector3Array([a,b,b+hb,a,b+hb,a+ha]))
		# The dense infill has shared party walls. Keep all entry points,
		# window and door shaders, roofs and collision, but generate the
		# expensive furnishings on street-facing elevations only.
		# Include homes set back beyond a courtyard or a wide pavement.
		# These keep lighter window and balcony geometry than the near kit.
		if not frontage and not historic and length>=5.:
			frontage=facing_street((a+b)*.5+outward*6.5,outward)
		if frontage and length>1.8 and level<3:
			var pad=UP*.134
			quad(contact,a+pad,b+pad,b+pad+outward*.98,a+pad+outward*.98,Color.WHITE)
		if entry>0:
			# Every standing building can be entered, in wartime too: only
			# those UNOSAT rates severely damaged or destroyed are shut.
			var threshold=a.lerp(b,entry/bays)+UP*.08
			var kind="hall" if mosque else ("shop" if style in [0,2,6] else "home")
			add_door(threshold,outward,kind,row_hash,maxi(1,level) if wartime else 0,length/bays*.494)
			if frontage and not historic and ruin_state==0:
				# The worn apron sits above the earth but below every street
				# and kerb. Existing geometry clips it naturally at junctions.
				var depth=2.65 if kind=="shop" else 1.65
				var left=a+UP*.079
				var right=b+UP*.079
				var reach=outward*depth-UP*.009
				quad(roads,left,right,right+reach,left+reach,Color(.33,depth*.25,0))
		if not frontage and ruin_state==0 and level<2:
			continue
		if kitted:
			# The kit models its own sills, frames, balconies, air
			# conditioners and parapet; only signs and awnings stay below.
			kit.facade(a,b,outward,floors,bays,entry,style,tone,level,"shop" if style in [0,2,6] else "home",row_hash+i,wartime)
		elif entry>0:
			var threshold=a.lerp(b,entry/bays)+UP*.08
			var span=dir*length/bays*.247
			slab(threshold+UP*.025+outward*.12,span*1.18,UP*.045,outward*.26,Color("c3ad92"))
			slab(threshold+UP*2.52+outward*.07,span*1.12,UP*.071,outward*.15,Color("d4c6ab"))
			var trim=Color("ccb896") if style%2 else Color("968b7c")
			for side in [-1,1]:
				var foot=threshold+span*side+outward*.119
				quad(props,foot-dir*.069,foot+dir*.069,foot+dir*.069+UP*2.49,foot-dir*.069+UP*2.49,trim,1,1,outward)
				var edge=foot-dir*.069*side
				quad(props,edge,edge-outward*.124,edge-outward*.124+UP*2.49,edge+UP*2.49,trim*.73,1,1,-dir*side)
			if historic and not wartime:
				# Weathered bronze lintel grille. Leave the leaves below the
				# transom free for the player's opening animation.
				var head=threshold+UP*2.17+outward*.082
				var brass=Color("957448")
				var rail=span*.90
				for h in [-.212,.212]:
					var at=head+UP*h
					quad(props,at-rail,at+rail,at+rail+UP*.025,at-rail+UP*.025,brass,1,1,outward)
				for s in [-1,1]:
					var end=head+rail*s
					var point=head-UP*.19
					quad(props,point,end+UP*.19,end+UP*.216,point+UP*.026,brass,1,1,outward)
				# Planters sit beside, never in front of, the opening.
				if not mosque and (row_hash+i)%3==0:
					var pot=threshold-dir*(span.length()+.39)+outward*.36+UP*.03
					ornaments.place(Souq.CLAY_POT,pot,outward)
			if length>6. and style in [0,1,3,4,5]:
				# Projecting stone sills catch the sun below street windows.
				var cell_width=length/bays
				for j in bays:
					if absf(j+.5-entry)<.1: continue
					var sill=a+dir*cell_width*(j+.5)+UP*(.73 if style==1 else .798)
					var r=dir*cell_width*(.229 if style==1 else .261)
					var edge=sill+outward*.23
					quad(props,sill-r,sill+r,edge+r,edge-r,trim)
					quad(props,edge-r,edge+r,edge+r-UP*.095,edge-r-UP*.095,trim,1,1,outward)
		# Display stock belongs in a non-entry bay. The Old City has its
		# own souq geometry and wartime shutters must remain visible.
		var shop=style in [0,2,6]
		# Story and Explore share the grocer's full-depth awning, shutters
		# and display. Leave just this street-facing bay to TicketTrip.
		var grocery=tile_key=="2_3" and building_index==0 and i==0
		var accent=district[1] if (row_hash+i)%3 else district[2]
		if not grocery and not historic and not wartime and not mosque and entry>0:
			var cell=length/bays
			var door=a+dir*entry*cell+UP*.08
			if shop and kitted: Fronts.shop_door(self,door,dir,outward,cell)
			if shop and bays>=2:
				var adjacent=-1 if entry+1>=bays or (row_hash+i)%2 else 1
				Fronts.display(self,door+dir*adjacent*cell,dir,outward,accent,row_hash%6)
			elif not shop:
				Fronts.house(self,door,dir,outward,cell,accent,row_hash+i)
		if length<5 or grocery: continue
		var mid=(a+b)*.5
		var lip=mid+height
		if ruin_state==0 and not kitted: slab(lip,dir*(length*.5),UP*.12,outward*.19,CONCRETE)
		if floors>1 and length>7 and not kitted:
			var sunshade=mid+UP*3.13
			slab(sunshade,dir*(length*.5),UP*.088,outward*.26,Color("968978"))
		if length>6 and not mosque and level<2 and rng.randf()<(.81 if shop else .31):
			var shade=accent.lerp(Color("bfaa87"),rng.randf_range(.0,.28))
			var label=-1
			if shop and signs<6 and length>=7 and not wartime:
				signs+=1
				label=row_hash%6
			Fronts.canopy(self,mid,dir,outward,length,shade.darkened(.32) if wartime else shade,label)
		if floors>1 and rng.randf()<.61 and not kitted:
			for f in range(1,mini(5,floors)):
				var origin=mid+UP*(3.1*f+.05)
				var span=dir*minf(3.2,length*.4)
				slab(origin+outward*.52,span,UP*.115,outward*.65,CONCRETE)
				quad(props,origin-span+outward*1.14,origin+span+outward*1.14,origin+span+outward*1.14+UP*.83,origin-span+outward*1.14+UP*.83,tone*.68,1,1,outward)
				var railing=origin+outward*1.14
				slab(railing+UP*1.02,span,UP*.026,outward*.031,METAL)
				for s in [-1,0,1]:
					slab(railing+span*s+UP*.89,dir*.023,UP*.151,outward*.028,METAL)
				if f<=2 and rng.randf()<.47:
					var planter=railing+span*.43+UP*.96
					slab(planter,dir*.58,UP*.109,outward*.19,Color("975435"))
					if not wartime:
						ornaments.place(Souq.JASMINE,planter+UP*.11,outward)
				if rng.randf()<.27:
					var v=origin+outward*1.18
					ornaments.place(Souq.CLOTH,v-dir*.2+UP*.86,outward,accent,Vector3(1.6,1.24,1.))
		if not kitted: wall_life(a,dir,outward,length,floors,i)
		if historic and level<2 and entry>0 and not mosque and style in [0,2,6]:
			souq_front(a,dir,outward,length,bays,entry,row_hash+i)
		if wartime and level>=2: war_wall(a,b,dir,outward,length,floors)
		if rng.randf()<.28 and not kitted:
			var drain=a+dir*.43+height*.5+outward*.12
			slab(drain,dir*.048,height*.5,outward*.052,Color("64675e"))
		if rng.randf()<.24 and not kitted:
			slab(mid+outward*.18+UP*3.76,dir*.44,UP*.31,outward*.27,Color("998e74"))
	if ruin_state>0:
		collapsed(ring,centroid,floors,ruin_state,tone)
		return
	if mosque: minaret(ring,centroid,height)
	var triangles=Geometry2D.triangulate_polygon(ring)
	props.set_color(CONCRETE)
	props.set_normal(UP)
	for j in triangles:
		props.add_vertex(points[j]+height)
	if not distant and rng.randf()<.58:
		slab(Vector3(centroid.x,.62,centroid.y)+height,Vector3.RIGHT*.66,UP*.66,Vector3.BACK*.69,METAL)
	if not distant: rooftop(ring,points,centroid,height,floors,tone)

func ring_band(center,radius,y0,y1,tint,sides=8,r1=-1.0):
	if r1<0: r1=radius
	for k in sides:
		var a=Vector3(cos(k*TAU/sides),0,sin(k*TAU/sides))
		var b=Vector3(cos((k+1)*TAU/sides),0,sin((k+1)*TAU/sides))
		quad(props,center+a*radius+UP*y0,center+b*radius+UP*y0,center+b*r1+UP*y1,center+a*r1+UP*y1,tint*(.84+.16*a.x),1,1,(a+b).normalized())

func minaret(ring,centroid,height):
	# Only footprints with a matching historical place-of-worship tag.
	var roll=hash(ring)%1000
	var radius=INF
	for pt in ring:
		radius=minf(radius,pt.distance_to(centroid))
	if radius<2.6: return
	var stone=Color("e3dccb")
	var top=height.y-.08
	var corner=ring[0].move_toward(centroid,2.2)
	var base=Vector3(corner.x,top,corner.y)
	var tall=18.0+float(roll%7)*1.6
	ring_band(base,1.05,0,1.2,stone)
	ring_band(base,.82,1.2,tall,stone)
	ring_band(base,1.25,tall,tall+.25,Color("bfb6a2"))
	ring_band(base,1.25,tall+.25,tall+1.0,stone*.9,8,1.25)
	ring_band(base,.66,tall+1.0,tall+3.4,stone)
	ring_band(base,.8,tall+3.4,tall+3.6,Color("bfb6a2"))
	ring_band(base,.8,tall+3.6,tall+5.6,Color("4c7a5d"),8,.02)
	slab(base+UP*(tall+6.1),Vector3.RIGHT*.02,UP*.5,Vector3.BACK*.02,Color("c9a74a"))
	# Green light rings on the balconies.
	for y in [tall+.95,tall+3.55]:
		var r=1.27 if y<tall+2 else .82
		lamps.set_color(Color(.4,1.,.5,.6))
		for k in 8:
			var a=Vector3(cos(k*TAU/8),0,sin(k*TAU/8))*r
			var b=Vector3(cos((k+1)*TAU/8),0,sin((k+1)*TAU/8))*r
			var n=(a+b).normalized()
			lamps.set_normal(n)
			for v in [base+a+UP*y,base+b+UP*y,base+b+UP*(y+.15),base+a+UP*y,base+b+UP*(y+.15),base+a+UP*(y+.15)]:
				lamps.add_vertex(v)
	# A low dome over the prayer hall.
	var dome=Vector3(centroid.x,top,centroid.y)
	var dr=minf(radius*.7,6.0)
	ring_band(dome,dr,0,.6,stone)
	var prev=dr
	for k in range(1,5):
		var r=dr*cos(k*PI/9)
		ring_band(dome,prev,.6+dr*sin((k-1)*PI/9)*.9,.6+dr*sin(k*PI/9)*.9,Color("8fa3a8") if roll%2 else Color("c8b27a"),12,r)
		prev=r
	ring_band(dome,prev,.6+dr*sin(4*PI/9)*.9,.6+dr*.9,Color("8fa3a8") if roll%2 else Color("c8b27a"),12,0.0)
	slab(dome+UP*(.6+dr*.9+.5),Vector3.RIGHT*.02,UP*.5,Vector3.BACK*.02,Color("c9a74a"))

func wall_life(a,dir,outward,length,floors,face):
	# Split air conditioners and laundry racks under the windows. Their own
	# seed keeps the rest of the facade unchanged.
	if floors<2 or length<4: return
	var local_rng=RandomNumberGenerator.new()
	local_rng.seed=hash(a)+face
	var columns=maxi(1,roundi(length/3.3))
	var cell=length/columns
	for f in range(1,mini(floors,7)):
		for c in columns:
			var roll=local_rng.randf()
			if roll>.24: continue
			var u=a+dir*cell*(c+.5)+UP*3.1*f
			if roll<.11:
				var unit=u+dir*cell*.36+UP*.72+outward*.2
				slab(unit,dir*.4,UP*.27,outward*.17,Color("dedbd2"))
				var fan=unit+outward*.175
				quad(props,fan-dir*.15-UP*.15,fan+dir*.15-UP*.15,fan+dir*.15+UP*.15,fan-dir*.15+UP*.15,Color("5d605e"),1,1,outward)
			elif roll<.17:
				var rack=u+UP*.78+outward*.32
				slab(rack,dir*cell*.28,UP*.015,outward*.3,METAL)
				for k in 3:
					var hang=rack+dir*cell*.28*(k-1)*.8+outward*local_rng.randf_range(-.15,.15)
					var cloth=[Color("b23a48"),Color("e6e1d3"),Color("3a5f8f"),Color("d9a441"),Color("40403e")][local_rng.randi()%5]
					quad(props,hang-dir*.16,hang+dir*.16,hang+dir*.16-UP*local_rng.randf_range(.4,.75),hang-dir*.16-UP*.55,cloth,1,1,outward)
			else:
				# Metal window grille.
				var g=u+UP*1.6+outward*.06
				for k in 5:
					var bar=g+dir*(k-2)*cell*.09
					quad(props,bar-dir*.014-UP*.72,bar+dir*.014-UP*.72,bar+dir*.014+UP*.72,bar-dir*.014+UP*.72,METAL,1,1,outward)
				quad(props,g-dir*cell*.2-UP*.014,g+dir*cell*.2-UP*.014,g+dir*cell*.2+UP*.014,g-dir*cell*.2+UP*.014,METAL,1,1,outward)

func drum(base,radius,tall,tint,sides=6):
	# An upright tank. Black plastic and white steel tanks crowd Gaza roofs.
	for k in sides:
		var a=Vector3(cos(k*TAU/sides),0,sin(k*TAU/sides))
		var b=Vector3(cos((k+1)*TAU/sides),0,sin((k+1)*TAU/sides))
		var shade=tint*(.82+.18*a.x)
		quad(props,base+a*radius,base+b*radius,base+b*radius+UP*tall,base+a*radius+UP*tall,shade,1,1,(a+b).normalized())
		props.set_color(tint*1.08)
		props.set_normal(UP)
		props.add_vertex(base+UP*(tall+.1))
		props.add_vertex(base+b*radius+UP*tall)
		props.add_vertex(base+a*radius+UP*tall)

func roof_spot(ring,centroid,local_rng,margin):
	for attempt in 6:
		var p=centroid+Vector2(local_rng.randf_range(-1,1),local_rng.randf_range(-1,1))*margin
		if Geometry2D.is_point_in_polygon(p,ring):
			var ok=true
			for pt in ring:
				if pt.distance_to(p)<1.2: ok=false
			if ok: return p
	return null

func rooftop(ring,points,centroid,height,floors,tone):
	# Rooftop life: water tanks, solar heaters, dishes, a stair hut and,
	# on many homes, columns with exposed rebar left for the next floor.
	if kit!=null:
		kit.rooftop(self,ring,points,centroid,height.y-.08,floors,tone,hash(ring)+17)
		return
	var local_rng=RandomNumberGenerator.new()
	local_rng.seed=hash(ring)+17
	var radius=0.0
	for pt in ring:
		radius=maxf(radius,pt.distance_to(centroid))
	var top=height.y-.08
	var margin=minf(radius*.55,9.0)
	if radius<2.5: return
	for t in local_rng.randi_range(1,2+mini(4,int(radius/4))):
		var spot=roof_spot(ring,centroid,local_rng,margin)
		if spot==null: continue
		var base=Vector3(spot.x,top,spot.y)
		var kind=local_rng.randf()
		if kind<.5:
			# Plastic tanks on a little steel stand.
			# Each flat keeps its own tank, so they stand in rows.
			var count=local_rng.randi_range(1,4)
			var row=Vector3.RIGHT if local_rng.randf()<.5 else Vector3.BACK
			slab(base+row*(count-1)*.6+UP*.3,row*(count*.6+.05)+Vector3.ZERO,UP*.3,row.cross(UP)*.62,METAL)
			for k in count:
				var colour=[Color("1d1f22"),Color("2a2d33"),Color("d9d6cc"),Color("4f6f8f")][local_rng.randi()%4]
				drum(base+row*k*1.2+UP*.6,.55,1.05,colour)
		elif kind<.78:
			# Solar water heater: tilted panel towards the south and a white tank.
			var panel=base+UP*.5
			var back=panel-Vector3.BACK*.9+UP*.45
			var front=panel+Vector3.BACK*.9-UP*.35
			quad(props,back-Vector3.RIGHT*.95,back+Vector3.RIGHT*.95,front+Vector3.RIGHT*.95,front-Vector3.RIGHT*.95,Color("1f2c3d00"),1,1,(UP+Vector3.BACK*.5).normalized())
			slab(back+UP*.28,Vector3.RIGHT*.98,UP*.24,Vector3.BACK*.24,Color("e2ded3"))
			for side in [-1,1]:
				slab(panel+Vector3.RIGHT*.9*side,Vector3.RIGHT*.03,UP*.5,Vector3.BACK*.03,METAL)
		elif kind<.9:
			# Satellite dish on a short mast.
			slab(base+UP*.45,Vector3.RIGHT*.03,UP*.45,Vector3.BACK*.03,METAL)
			var yaw=local_rng.randf()*TAU
			var face=Vector3(sin(yaw),.55,cos(yaw)).normalized()
			var r=face.cross(UP).normalized()*.42
			var u=r.cross(face).normalized()*.42
			var c=base+UP*.95
			for k in 8:
				var a=r*cos(k*TAU/8)+u*sin(k*TAU/8)
				var b=r*cos((k+1)*TAU/8)+u*sin((k+1)*TAU/8)
				quad(props,c,c,c+b-face*.08,c+a-face*.08,Color("cfccc4"),1,1,face)
		else:
			# Clothes line strung across the roof.
			var dir=Vector3(local_rng.randf_range(-1,1),0,local_rng.randf_range(-1,1)).normalized()
			for e in [-1,1]:
				slab(base+dir*1.4*e+UP*.8,dir*.025,UP*.8,dir.cross(UP)*.025,METAL)
			for k in 6:
				var hang=base+dir*(-1.1+k*.44)+UP*1.55
				var cloth=[Color("b23a48"),Color("e6e1d3"),Color("3a5f8f"),Color("d9a441"),Color("6b8f5a")][local_rng.randi()%5]
				quad(props,hang-dir*.17,hang+dir*.17,hang+dir*.17-UP*local_rng.randf_range(.35,.7),hang-dir*.17-UP*.5,cloth,1,1,dir.cross(UP))
	if floors>1 and local_rng.randf()<.55:
		# Stairwell hut with a door.
		var spot=roof_spot(ring,centroid,local_rng,margin*.5)
		if spot!=null:
			var hut=Vector3(spot.x,top,spot.y)
			slab(hut+UP*1.2,Vector3.RIGHT*1.25,UP*1.2,Vector3.BACK*1.1,tone*.92)
			slab(hut+UP*2.44,Vector3.RIGHT*1.35,UP*.06,Vector3.BACK*1.2,CONCRETE)
			slab(hut+Vector3.BACK*1.11+UP*1.0,Vector3.RIGHT*.45,UP*1.0,Vector3.BACK*.02,Color("4a4a45"))
	if local_rng.randf()<.38:
		# Unfinished next floor: column stubs at the corners with rusty rebar.
		var stub=local_rng.randf_range(.4,1.3)
		for i in points.size():
			var a=points[i-1]
			var b=points[i]
			var corner=Vector3(b.x,top,b.z)
			var inward=(Vector3(centroid.x,top,centroid.y)-corner).normalized()*.25
			if a.distance_to(b)<2.5: continue
			slab(corner+inward+UP*stub*.5,Vector3.RIGHT*.17,UP*stub*.5,Vector3.BACK*.17,Color("8a8478"))
			for k in 4:
				var off=Vector3([-.1,.1][k%2],0,[-.1,.1][k/2])
				var tip=corner+inward+off+UP*(stub+local_rng.randf_range(.5,1.1))
				var bend=Vector3(local_rng.randf_range(-.15,.15),0,local_rng.randf_range(-.15,.15))
				slab((corner+inward+off+UP*stub+tip+bend)*.5,Vector3.RIGHT*.012,(tip-corner-inward-off-UP*stub)*.5,Vector3.BACK*.012,Color("6b3a24"))

static var burnt_material
static var ruin_material

func add_tree(p,palm,angle,size):
	var fate=3
	if wartime:
		var war_rng=RandomNumberGenerator.new()
		war_rng.seed=hash(p)+61
		fate=int(war_rng.randf()*4.0)
		if fate==0:
			# A stump left after shelling or cutting for firewood.
			slab(p+UP*.35*size,Vector3.RIGHT*.2*size,UP*.35*size,Vector3.BACK*.2*size,Color("4a3a2c"))
			return
	var tree=MeshInstance3D.new()
	var pick=absi(hash(p))
	tree.mesh=trees[1 if palm else 0]
	if trees.size()>=5:
		tree.mesh=trees[[1,4][pick%2]] if palm else trees[[0,2,3][pick%3]]
	tree.position=p
	tree.rotation.y=angle
	tree.scale=Vector3.ONE*size
	tree.visibility_range_end=156
	if fate<3:
		if burnt_material==null:
			burnt_material=StandardMaterial3D.new()
			burnt_material.vertex_color_use_as_albedo=true
			burnt_material.albedo_color=Color(.28,.24,.2)
			burnt_material.cull_mode=BaseMaterial3D.CULL_DISABLED
		tree.material_override=burnt_material
	if fate==2:
		# Snapped and lying across the pavement.
		tree.rotation=Vector3(1.45,angle,0)
		tree.position=p+UP*.25*size
		add_child(tree)
		return
	add_child(tree)
	var trunk=CollisionShape3D.new()
	trunk.shape=CylinderShape3D.new()
	trunk.shape.radius=.22*size
	trunk.shape.height=3.0
	trunk.position=p+UP*1.5
	add_child(trunk)

func prop_collider(p,d,w,h,depth):
	var col=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=Vector3(w,h,depth)
	col.position=p+UP*h*.5
	col.rotation.y=atan2(d.x,d.z)
	add_child(col)
	return col

func garden(center,d,side,kind):
	# A separate RNG keeps street placements stable when small details change.
	var local_rng=RandomNumberGenerator.new()
	local_rng.seed=hash(center)
	var wood=Color("805332")
	var stone=Color("ac9878")
	var soil=Color("5b4938")
	quad(props,center-d*4-side*2.35,center+d*4-side*2.35,center+d*4+side*2.35,center-d*4+side*2.35,Color("a08e70"))
	if kind==0:
		# Market stand with folded fabric, timber legs and shallow fruit crates.
		var district=Fronts.style_at(Vector2(center.x,center.z))
		var cloth=district[1] if local_rng.randf()>.5 else district[2]
		for i in [-1,1]:
			for j in [-1,1]:
				slab(center+d*i*1.75+side*j*.98+UP*1.34,d*.045,UP*1.34,side*.045,wood)
		for j in 13:
			var a=center+d*(j-6.5)*.34+side*1.36+UP*2.93
			var b=a-side*2.85-UP*.46
			var stripe=cloth if j%2==0 else Color("cfb98e")
			quad(props,b,b+d*.34,a+d*.34,a,stripe)
			quad(props,b,b+d*.34,b+d*.34-UP*.24,b-UP*.24,stripe*.81,1,1,-side)
		slab(center+UP*.66,d*1.85,UP*.66,side*.92,wood)
		prop_collider(center,d,1.94,1.31,3.8)
		for j in 4:
			var tray=center+d*(j-1.5)*.9+UP*1.35-side*.4
			slab(tray,d*.424,UP*.1,side*.51,Color("bb9052"))
			var fruit=[Color("b45631"),Color("ba8134"),Color("809045"),Color("c89e4a")][j]
			if not wartime:
				ornaments.place(Souq.FRUIT,tray+UP*.112,side,fruit,Vector3(1.36,1.37,1.75))
		return
	if kind==1:
		# A timber bench and stone ends.
		for i in [-1,1]:
			slab(center+d*i*1.22+UP*.28,d*.16,UP*.28,side*.39,stone)
		for j in 4:
			slab(center+UP*.495+side*(j-1.5)*.16,d*1.21,UP*.044,side*.073,wood)
		for j in 3:
			slab(center+UP*(.67+j*.143)+side*.29,d*1.32,UP*.061,side*.049,wood)
		prop_collider(center,d,.75,1,2.7)
		add_tree(center+d*2.4+side*.4,false,1.1,.85)
		return
	# Low courtyard beds with ground cover and an uneven tree line.
	var base=center+side*.42
	slab(base+UP*.16,d*3.53,UP*.16,side*.88,stone)
	slab(base+UP*.324,d*3.39,UP*.024,side*.76,soil)
	prop_collider(base,d,1.76,.35,7.06)
	for j in [-1,1]:
		var place=base+d*j*2.06
		add_tree(place,kind==2,local_rng.randf()*TAU,local_rng.randf_range(.72,1.07))
	for j in 58:
		var root=base+UP*.32+d*local_rng.randf_range(-3.31,3.31)+side*local_rng.randf_range(-.71,.71)
		var leaf=root+UP*local_rng.randf_range(.16,.68)+d*local_rng.randf_range(-.18,.18)
		var tint=Color("61733f")*local_rng.randf_range(.68,1.38)
		quad(props,root-d*.1,root+d*.1,leaf+d*.025,leaf,tint)
		quad(props,root-side*.1,root+side*.1,leaf+side*.04+d*.13,leaf+d*.13,tint*.87)
		if j%8==0: slab(leaf,d*.052,UP*.054,side*.05,Color("cb7862"))

func pavement_life(start,end,dir,out,width):
	# Painted kerbs on main roads and everyday pavement clutter: shop
	# generators for the power cuts, plastic chairs, gas bottles and bins.
	var local_rng=RandomNumberGenerator.new()
	local_rng.seed=hash(start)
	var span=start.distance_to(end)
	var kerb=-out*.88
	# A narrow occlusion band beds the kerb in the road. Fade from the
	# vertical face toward the road, clear of the painted kerb top.
	var lip=-out*1.001+UP*.009
	quad(contact,start+lip,end+lip,end+lip-out*.38,start+lip-out*.38,Color.WHITE)
	if span>6.:
		Fronts.verge(self,start,end,dir,out,span,wartime)
	if width>=8:
		var paint=Color("d8c24a") if local_rng.randf()<.5 else Color("e8e4da")
		var c=start+kerb+UP*.098
		quad(props,c-out*.12,c+out*.12,c+out*.12+dir*span,c-out*.12+dir*span,Color("26282a"))
		var t=.0
		while t+1<span:
			c=start+dir*t+kerb+UP*.101
			quad(props,c-out*.121,c+out*.121,c+out*.121+dir,c-out*.121+dir,paint)
			t+=2
	if span<6: return
	if width>=8:
		# Metal storm drain, inset just off the kerb.
		var grate=start+dir*1.72-out*1.22+UP*.012
		Fronts.panel(self,grate,dir*.41,out*.195,UP,Color("282825"))
		for k in 9:
			Fronts.panel(self,grate+dir*(k-4)*.095+UP*.009,dir*.019,out*.193,UP,Color("736856"))
	for n in mini(3,int(span/14)+1):
		if local_rng.randf()>.75: continue
		var slot=start+dir*local_rng.randf_range(1.5,span-1.5)+out*.55+UP*.096
		# Meshes stand on the paving, not on the top of the kerb.
		var p=slot-UP*.096
		var kind=local_rng.randi()%5
		if kind==0:
			# Diesel generator with an exhaust stub.
			var shell=[Color("4f6a3c"),Color("c9a531"),Color("8c3a2c")][local_rng.randi()%3]
			slab(p+UP*.38,dir*.55,UP*.38,out*.36,shell)
			slab(p+UP*.78,dir*.5,UP*.03,out*.32,shell*.8)
			slab(p+UP*.95+dir*.38,dir*.04,UP*.2,out*.04,METAL)
			slab(p+UP*.42+out*.365,dir*.3,UP*.16,out*.005,Color("2b2d2c"))
			prop_collider(slot,dir,.75,.8,1.12)
		elif kind==1:
			# Plastic table and chairs outside a shop.
			var plastic=[Color("e9e6df"),Color("b8352f"),Color("2f5f8a")][local_rng.randi()%3]
			slab(p+UP*.7,dir*.38,UP*.02,out*.38,plastic)
			if not wartime: Fronts.tea(self,p+UP*.726,dir,out)
			slab(p+UP*.35,dir*.03,UP*.35,out*.03,plastic*.9)
			for k in [-1,1]:
				scan("plastic_monobloc_chair_01",p+dir*k*.75,(-dir*k).rotated(UP,local_rng.randf_range(-.4,.4)))
			prop_collider(slot,dir,.8,.75,2.0)
		elif kind==2:
			# Cooking gas bottles waiting for a refill.
			for k in local_rng.randi_range(2,5):
				scan("propane_tank",p+dir*(k*.42-.8)+out*local_rng.randf_range(-.1,.1),dir.rotated(UP,local_rng.randf()*TAU))
			prop_collider(slot,dir,.4,.7,2.2)
		elif kind==3:
			# Municipal bin.
			slab(p+UP*.55,dir*.75,UP*.5,out*.5,Color("3f5a43"))
			slab(p+UP*1.08,dir*.78,UP*.04,out*.53,Color("344a37"))
			for k in local_rng.randi_range(2,5):
				var bag=p+dir*local_rng.randf_range(-1.3,1.3)+out*local_rng.randf_range(-.2,.35)
				scan("trashbag",bag,dir.rotated(UP,local_rng.randf()*TAU),local_rng.randf_range(.8,1.15))
			prop_collider(slot,dir,1.05,1.1,1.6)
		else:
			# Crates of produce stacked outside a grocer.
			for k in 3:
				var crate=p+dir*(k-1)*.56
				var rows=local_rng.randi_range(1,3)
				for h in rows:
					scan("plastic_crate_02",crate+UP*.25*h,dir.rotated(UP,local_rng.randf_range(-.08,.08)))
				if not wartime:
					var hue=[Color("d3973d"),Color("899443"),Color("b6402c")][k]
					ornaments.place(Souq.FRUIT,crate+UP*(.25*rows-.052),dir,hue,Vector3(.74,.87,.91))
			prop_collider(slot,dir,.5,.4,1.9)

func bunting(a,b,dir,side,width):
	# Strings of pennants across narrow streets, in the flag's four colours.
	var local_rng=RandomNumberGenerator.new()
	local_rng.seed=hash(a)+3
	if local_rng.randf()>.3: return
	var colours=[Color("b3262e"),Color("1f7a43"),Color("ece8dc"),Color("1b1b1b")]
	var reach=width*.5+1.9
	for line in local_rng.randi_range(1,2):
		var mid=a.lerp(b,local_rng.randf_range(.3,.7))
		var h=5.2+line*.6
		var count=int(reach*2/.55)
		for k in count:
			var t=float(k)/count
			var p=mid+side*(t*2-1)*reach+UP*(h-sin(t*PI)*.7)
			var q=mid+side*((t+.6/count)*2-1)*reach+UP*(h-sin((t+.6/count)*PI)*.7)
			var tip=(p+q)*.5-UP*.36
			var tint=colours[k%4]
			props.set_color(tint)
			props.set_normal(dir)
			for v in [p,q,tip]:
				props.add_vertex(v)
		var s0=mid-side*reach+UP*h
		var s1=mid+side*reach+UP*h
		# Give the rope an anchor even across vacant lots.
		for end in [s0,s1]:
			slab(end-UP*(h*.5),dir*.026,UP*(h*.5+.054),side*.026,METAL)
		for k in 6:
			var e0=s0.lerp(s1,k/6.0)-UP*sin(k/6.0*PI)*.7
			var e1=s0.lerp(s1,(k+1)/6.0)-UP*sin((k+1)/6.0*PI)*.7
			quad(props,e0,e1,e1+UP*.02,e0+UP*.02,Color("2a2a2a"),1,1,dir)

func rubble(p,dir,side,local_rng,st=null,size=1.0,chunks=16,sandstone=false):
	# A heap of broken concrete pushed aside, with bent rebar.
	if st==null: st=props
	var heap=local_rng.randf_range(1.2,2.4)*size
	if size>1.2:
		# A low mound under the loose pieces so big heaps read as one pile.
		for k in int(6*size):
			var t=local_rng.randf_range(-1,1)
			var w=local_rng.randf_range(.5,1.1)*sqrt(size)
			var piece=dir.rotated(UP,local_rng.randf()*TAU)
			var tilt=(UP+piece*local_rng.randf_range(-.9,.9)+side*local_rng.randf_range(-.5,.5)).normalized()
			var across=tilt.cross(piece).normalized()
			var at=p+dir*t*heap*.8+side*local_rng.randf_range(-.5,.5)*size+UP*(1.-absf(t))*.45*size
			slab(at,(piece-tilt*piece.dot(tilt)).normalized()*w,tilt*.09,across*w*.6,(Color("a8957a") if sandstone else Color("8f897d"))*local_rng.randf_range(.8,1.08),st)
	for k in int(chunks*sqrt(size)):
		var r=local_rng.randf_range(.07,.36)
		var off=dir*local_rng.randf_range(-heap,heap)+side*local_rng.randf_range(-.7,.7)*size
		var lift=maxf(0,(1-off.length()/heap))*.6*size
		var chunk_dir=dir.rotated(UP,local_rng.randf()*TAU)
		var flat=local_rng.randf_range(.25,.7)
		var tone=([Color("b9a27e"),Color("a48d6a"),Color("cdb995"),Color("8f7b5e")] if sandstone else [Color("8a8478"),Color("a39d90"),Color("6f6a61"),Color("b3a58c")])[local_rng.randi()%4]
		slab(p+off+UP*(r*flat+lift),chunk_dir*r,(UP+chunk_dir*local_rng.randf_range(-.4,.4)).normalized()*r*flat,chunk_dir.cross(UP)*r*local_rng.randf_range(.5,1.1),tone*local_rng.randf_range(.8,1.1),st)
	for k in 4:
		var base=p+dir*local_rng.randf_range(-heap*.6,heap*.6)+UP*.4*size
		var tip=base+Vector3(local_rng.randf_range(-.6,.6),local_rng.randf_range(.3,.9),local_rng.randf_range(-.6,.6))
		slab((base+tip)*.5,dir*.014,(tip-base)*.5,side*.014,Color("6b3a24"),st)
	if st==ruin:
		# Belongings and street furniture buried in the heap.
		for k in local_rng.randi_range(1,4):
			var at=p+dir*local_rng.randf_range(-heap,heap)*1.1+side*local_rng.randf_range(-1.,1.)*size
			var pick=["old_tyre","rusted_wheel_rim_01","plastic_jerrycan","trashbag","plastic_crate_02","plastic_monobloc_chair_01","cement_bag"][local_rng.randi()%7]
			var tilt=Vector3(local_rng.randf_range(-.5,.5),0,local_rng.randf_range(-.5,.5))
			if pick=="old_tyre" or pick=="rusted_wheel_rim_01": tilt=Vector3(PI*.5+local_rng.randf_range(-.3,.3),0,0)
			if pick=="plastic_monobloc_chair_01" and local_rng.randf()<.6: tilt=Vector3(local_rng.randf_range(1.2,1.6),0,0)
			scan(pick,at+UP*.06,dir.rotated(UP,local_rng.randf()*TAU),1.0,true,tilt)
	var col=prop_collider(p,dir,.9*size,.6*size,heap*1.3)
	if st==ruin:
		col.add_to_group("war_collider")
		col.disabled=not wartime

func collapsed(ring,centroid,floors,state,tone):
	# Debris inside the broken shell, a pancaked floor slab and a spill outside.
	if distant: return
	var war_rng=RandomNumberGenerator.new()
	war_rng.seed=hash(ring)+71
	var radius=INF
	for pt in ring:
		radius=minf(radius,pt.distance_to(centroid))
	var c=Vector3(centroid.x,0,centroid.y)
	var dir=Vector3.RIGHT.rotated(UP,war_rng.randf()*TAU)
	var size=clampf(radius*.45+(1.2 if state==2 else 0.0),1.2,3.6)
	rubble(c,dir,dir.cross(UP),war_rng,ruin,size,18)
	if state==1 and radius>2.5:
		var top=floors*3.1
		var tilt=(UP*top*.8+dir*radius*1.6).normalized()
		var across=dir.cross(UP)
		slab(c+UP*top*.45,tilt*minf(radius*1.1,top*.55),tilt.cross(across).normalized()*.13,across*minf(radius*.8,4.0),Color("7d776c"),ruin)
		for k in 6:
			var tip=c+UP*top*.9+dir*war_rng.randf_range(-radius,radius)*.6+across*war_rng.randf_range(-1,1)
			slab(tip-UP*.3,dir*.012,UP*.5,across*.012,Color("6b3a24"),ruin)

func war_wall(a,b,dir,outward,length,floors):
	# Collapsed frontage: a slope of concrete and slabs against the wall.
	if length<5: return
	var local_rng=RandomNumberGenerator.new()
	local_rng.seed=hash(b)+41
	if local_rng.randf()>.4: return
	var p=a.lerp(b,local_rng.randf_range(.3,.7))+outward*1.2
	p.y=0
	var size=clampf(floors*.6,1.2,3.4)
	rubble(p,dir,outward,local_rng,ruin,size,16)
	# A fallen floor slab leaning on the heap.
	var slab_dir=dir.rotated(UP,local_rng.randf_range(-.3,.3))
	var tilt=(UP*1.4*size+outward*1.6).normalized()
	slab(p+UP*.7*size+outward*.3,slab_dir*minf(2.6,length*.3),tilt*.12,tilt.cross(slab_dir).normalized()*1.4,Color("7d776c"),ruin)

func burnt_car(p,d,s,local_rng):
	var shell=Color("2b2724")
	var rust=Color("6a3a22")
	slab(p+UP*.55,d*2.0,UP*.25,s*.82,rust.lerp(shell,local_rng.randf()),ruin)
	slab(p+UP*1.05,d*.9,UP*.26,s*.7,shell,ruin)
	slab(p+UP*.16,d*1.9,UP*.16,s*.7,Color("1a1a1a"),ruin)
	var col=prop_collider(p,d,1.7,1.3,4.0)
	col.add_to_group("war_collider")
	col.disabled=not wartime

func war_street(a,b,dir,side,width,length,road_level):
	# Wartime layer, hidden in January 2023: debris across the carriageway,
	# collapsed frontage spilling into the road and burnt-out cars.
	var local_rng=RandomNumberGenerator.new()
	local_rng.seed=hash(a)+29
	for n in mini(5,int(length/9)+1):
		if local_rng.randf()>[0,0,.25,.55,.85][road_level]: continue
		var t=local_rng.randf_range(.1,.9)
		var p=a.lerp(b,t)+side*(width*.5+local_rng.randf_range(-1.2,2.2))*(1 if local_rng.randf()<.5 else -1)
		p.y=0
		rubble(p,dir,side,local_rng,ruin,local_rng.randf_range(1.3,2.8),18)
	if length>14 and local_rng.randf()<.3:
		var p=a.lerp(b,local_rng.randf_range(.2,.8))+side*(width*.5-1.2)*(1 if local_rng.randf()<.5 else -1)
		p.y=0
		burnt_car(p,dir.rotated(UP,local_rng.randf_range(-.4,.4)),side,local_rng)
	if distant: return
	if length>12 and local_rng.randf()<.35:
		# Families displaced from the ruins shelter under tarps on the verge.
		var sgn=1 if local_rng.randf()<.5 else -1
		var p=a.lerp(b,local_rng.randf_range(.2,.8))+side*sgn*(width*.5-1.7)
		p.y=0
		shelter(p,dir,side*sgn,local_rng)
	if length>16 and local_rng.randf()<.25:
		# A line of empty jerrycans waiting for the water truck.
		var sgn=1 if local_rng.randf()<.5 else -1
		var start=a.lerp(b,local_rng.randf_range(.15,.5))+side*sgn*(width*.5-.6)
		start.y=0
		for k in local_rng.randi_range(8,16):
			var at=start+dir*k*.34+side*local_rng.randf_range(-.06,.06)
			scan("plastic_jerrycan",at,side.rotated(UP,local_rng.randf_range(-.4,.4)),1.0,true)

func shelter(p,dir,out,local_rng):
	# A lean-to of plastic sheeting over a timber frame, weighted with
	# blocks, with water and cooking gas beside it.
	var tarp=[Color("2f6fb0"),Color("d9d6cc"),Color("3d7d5a"),Color("b8b0a0")][local_rng.randi()%4]
	var span=local_rng.randf_range(2.4,3.6)
	var deep=local_rng.randf_range(1.6,2.2)
	var back=p+out*deep
	var front=p
	var high=UP*local_rng.randf_range(1.7,2.1)
	var low=UP*local_rng.randf_range(.9,1.2)
	var sag=UP*.12
	for k in 4:
		var u0=-span*.5+span*k/4.0
		var u1=-span*.5+span*(k+1)/4.0
		var t=tarp*(1.0 if k%2==0 else .9)
		quad(ruin,front+dir*u0+low,front+dir*u1+low,back+dir*u1+high-sag*(k%2),back+dir*u0+high-sag*((k+1)%2),t)
	# Side sheets and the frame.
	for sgn in [-1,1]:
		var e=dir*span*.5*sgn
		quad(ruin,front+e,back+e,back+e+high,front+e+low,tarp*.82,1,1,dir*sgn)
		slab(front+e+low*.5,dir*.03,low*.5,out*.03,Color("6b5236"),ruin)
	for k in 3:
		slab(front+dir*(k-1)*span*.45+low+UP*.08,dir*.12,UP*.08,out*.1,Color("8a8478"),ruin)
	scan("plastic_jerrycan",front-out*.35+dir*span*.3,out,1.0,true)
	scan("propane_tank",front-out*.3-dir*span*.35,out,1.0,true)
	if local_rng.randf()<.5: scan("plastic_monobloc_chair_01",front-out*.7,-out.rotated(UP,.4),1.0,true)
	var col=prop_collider(p+out*deep*.5,dir,deep,1.0,span)
	col.add_to_group("war_collider")
	col.disabled=not wartime

func street(row,index,scenery):
	var width=row[0]
	var y=.008+width*.001
	var a=Vector3(row[1],y,row[2])
	var b=Vector3(row[3],y,row[4])
	var dir=(b-a).normalized()
	var side=dir.cross(UP)
	var crossway=side*(width*.5)
	var along=dir*minf(width*.44,1.9)
	# Most lanes off the main roads were packed sand in 2023. Damage and
	# paving come from their own seed so existing street details stay put.
	var surface_rng=RandomNumberGenerator.new()
	surface_rng.seed=hash(row)+11
	var paved=width>=8 or (width>=6 and surface_rng.randf()<.7) or (width>4 and surface_rng.randf()<.5)
	var damage=surface_rng.randf()*(.7 if width>=8 else 1.0)
	var historic=old_city((a+b)*.5) and width<8
	# UNOSAT and UN-Habitat road assessment, May 2024.
	var road_level=int(tile_damage.get("r",{}).get(index,0)) if wartime else 0
	quad(roads,a-crossway-along,a+crossway-along,b+crossway+along,b-crossway+along,Color(.5 if historic else (1.0 if paved else 0.0),damage,road_level/4.0))
	if distant: return
	detail_at(Vector2(a.x+b.x,a.z+b.z)*.5)
	var length=a.distance_to(b)
	if historic and length>8: cable_bundle(a,b,dir,side,width,length)
	if historic and length>8: lane_life(a,b,dir,side,width,length)
	if old_city((a+b)*.5) and length>12 and width<6: old_city_traffic(a,dir,side,width,length)
	if length>8 and wartime and road_level>0: war_street(a,b,dir,side,width,length,road_level)
	if length>8 and surface_rng.randf()<.05+damage*.08: rubble((a+b)*.5+side*(width*.5-.4)*(1 if surface_rng.randf()<.5 else -1),dir,side,surface_rng)
	if width>=8:
		for i in range(1,int(length)-1,6):
			var c=a+dir*i+UP*.023
			quad(props,c-side*.07,c+side*.07,c+side*.07+dir*2,c-side*.07+dir*2,Color("bcaa83"))
	if length>10 and width<=6 and not wartime and not Fronts.quiet_road(a,b):
		bunting(a,b,dir,side,width)
	# Reserve the first section of the right verge for parked vehicles.
	if length<7: return
	var district=Fronts.style_at(Vector2(a.x+b.x,a.z+b.z)*.5)
	var edge=(a+b)*.5+crossway*(1 if rng.randi()%2 else -1)
	if width>=6 and length>12:
		for s in [-1,1]:
			var key=index+"_"+str(s)
			var shoulder=side*(width*.5+1)*s
			var spans=scenery.walk.get(key,[[1.1,length-1.1]])
			for span in spans:
				var start=a+shoulder+dir*span[0]
				var end=a+shoulder+dir*span[1]
				quad(props,start-side,start+side,end+side,end-side,Color("897d69"))
				slab((start+end)*.5-side*.88*s,dir*((span[1]-span[0])*.5),UP*.096,side*.12,Color("948771"))
				pavement_life(start,end,dir,side*s,width)
			if length>18 and rng.randf()<.75:
				var offset=1.1+rng.randf_range(8.7 if s>0 else 3.0,length-5)
				var palm=rng.randf()<district[3]
				var angle=rng.randf()*TAU
				var size=rng.randf_range(.72,1.34)
				for span in spans:
					if offset>span[0]+.28 and offset<span[1]-.28:
						var foot=a+shoulder+dir*offset
						add_tree(foot,palm,angle,size)
						if offset>span[0]+.56 and offset<span[1]-.56:
							Fronts.tree_bed(self,foot,dir,side*s,wartime)
						break
			if scenery.garden.has(key):
				garden((a+b)*.5+side*s*(width*.5+5.25),dir,side*s,scenery.garden[key])
		if rng.randf()<.46:
			var parking_distance=scenery.parking.get(index,5.25)
			var parked=a+dir*parking_distance+side*(width*.5+1)
			car(parked,dir,side,parking_distance>0 and Fronts.can_park(doors,parked,dir,side))
	if width>=6 and rng.randf()<.68:
		slab(edge+UP*3.3,dir*.068,UP*3.3,side*.07,METAL)
		slab(edge+UP*6,dir*.1,UP*.065,side*.78,METAL)
		var inward=((a+b)*.5-edge).normalized()
		street_lamp(edge,inward,dir)
		if width>=8 and length>=14 and not wartime and not Fronts.quiet_road(a,b):
			Fronts.pennant(self,edge,dir,-inward,district[1])
		for j in 2:
			var start=a+crossway+UP*(5.6+j*.4)
			for k in 6:
				var end=a+crossway+dir*length*(k+1)/6+UP*(5.6+j*.4-sin(PI*(k+1)/6)*.67)
				quad(props,start,end,end+UP*.033,start+UP*.033,Color("272927"))
				start=end
	if rng.randf()<.71:
		# Low broken masonry and verge vegetation.
		for k in 9:
			var rock=edge+dir*rng.randf_range(-2.2,2.2)+side*rng.randf_range(-.72,.72)
			var radius=rng.randf_range(.04,.31)
			slab(rock,dir*radius,UP*radius*.65,side*radius*.66,CONCRETE*rng.randf_range(.56,1.1))
		for k in 28:
			var v=edge+dir*rng.randf_range(-2.7,2.7)+side*rng.randf_range(-.82,.82)
			var tip=v+UP*rng.randf_range(.19,.86)+side*rng.randf_range(-.33,.33)
			Fronts.blade(props,v,dir*.034,tip,Color("656338"))
			var bend=(tip-v)*.68+side*sin(k*2.7)*.23
			Fronts.blade(props,v,side*.037,v+bend,Color("788044"))

func street_lamp(base,inward,dir):
	# A curved arm on the utility pole. Not every lamp works during outages,
	# and the lamp roll comes from its own seed so the street stays stable.
	var local_rng=RandomNumberGenerator.new()
	local_rng.seed=hash(base)
	var reach=local_rng.randf_range(1.2,1.9)
	var head=base+inward*reach+UP*6.55
	slab(base+inward*reach*.5+UP*6.62,inward*reach*.5,UP*.035,dir*.035,METAL)
	slab(head+UP*.05,inward*.3,UP*.05,dir*.16,METAL)
	var working=local_rng.randf()<.62
	var tone=Color("ffc27a") if local_rng.randf()<.55 else Color("e9f1ff")
	tone.a=0.6 if working else 0.0
	var h=head-UP*.02
	lamps.set_color(tone)
	lamps.set_normal(-UP)
	for v in [h-inward*.26-dir*.12,h+inward*.26-dir*.12,h+inward*.26+dir*.12,h-inward*.26-dir*.12,h+inward*.26+dir*.12,h-inward*.26+dir*.12]:
		lamps.add_vertex(v)
	if not working: return
	if not distant: lamps_near.append([head,tone])
	var spot=base+inward*(reach+.6)
	spot.y=.06
	var r=6.5
	pools.set_color(tone)
	pools.set_normal(UP)
	var corners=[spot+(-inward-dir)*r,spot+(inward-dir)*r,spot+(inward+dir)*r,spot+(-inward+dir)*r]
	var uvs=[Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]
	for i in [0,1,2,0,2,3]:
		pools.set_uv(uvs[i])
		pools.add_vertex(corners[i])

func prepare(tree_meshes,low_detail):
	trees=tree_meshes
	distant=low_detail
	var ruins=[]
	for site in Landmark.sites:
		if site.tile!=tile_key: continue
		if site.has("replace"): replaced.append(int(site.replace))
		var model=Landmark.new()
		model.build(site,distant,trees,wartime)
		add_child(model)
		if wartime:
			# Landmarks are shown as they stood after the bombardment, without
			# doors, lamps or signs.
			ruins.append(site)
			continue
		if not distant:
			var p=Landmark.approach(site,.3)
			var door_pos=Vector3(p.x,0,p.y)
			add_door(door_pos,model.basis.z,site.id,0)
			if site.id=="market":
				var other=model.position-model.basis.z*(site.depth*.5+.3)
				add_door(other,-model.basis.z,site.id,1)
				lamps_near.append([other-model.basis.z*1.65+UP*3.48,Color("ffdaa2")])
			lamps_near.append([door_pos+model.basis.z*1.65+UP*3.48,Color("ffd6a2")])
	kit=Kit.new() if not distant and Kit.available() else null
	for st in [wall,roads,props,lamps,pools,ruin,contact,stone_st]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A landmark can be the first footprint. SurfaceTool locks the format
	# with the first vertex, so initialise UV2 even for an unflagged bay.
	wall.set_uv2(Vector2(-1,1))
	for site in ruins:
		detail_at(Vector2(site.x,site.z))
		landmark_rubble(site)

func landmark_rubble(site):
	# Fallen sandstone spills from the broken walls and fills the halls.
	if distant: return
	var height=Landmark.RUIN_HEIGHT[site.id]
	var rng_ruin=RandomNumberGenerator.new()
	rng_ruin.seed=hash(site.id)+5
	var yaw=deg_to_rad(site.yaw)
	var along=Vector3(cos(yaw),0,-sin(yaw))
	var outward=Vector3(sin(yaw),0,cos(yaw))
	var center=Vector3(site.x,0,site.z)
	var heaps=3 if height<=0. else int(clampf(site.width*site.depth/30.,6,22))
	for k in heaps:
		var inside=rng_ruin.randf()<.7
		var reach=Vector2(site.width,site.depth)*(.42 if inside else .62)
		var at=center+along*rng_ruin.randf_range(-reach.x,reach.x)+outward*rng_ruin.randf_range(-reach.y,reach.y)
		if height<=0.: at=center+outward*(site.depth*.5+rng_ruin.randf_range(1.,3.))+along*rng_ruin.randf_range(-site.width*.4,site.width*.4)
		var size=rng_ruin.randf_range(2.6,4.0) if height>0. else rng_ruin.randf_range(1.2,1.8)
		rubble(at,along.rotated(UP,rng_ruin.randf_range(-.6,.6)),outward,rng_ruin,ruin,size,22,true)

func build_slice(data,materials,scenery,deadline):
	if building_index==0 and street_index==0 and tile_damage.is_empty() and wartime:
		if damage_db==null:
			damage_db=JSON.parse_string(FileAccess.get_file_as_string("res://data/damage.json"))
		tile_damage=damage_db.get(tile_key,{})
	if not distant and building_index==0 and street_index==0 and finish_stage==0 and lane_cells.is_empty():
		index_lanes(data[0])
	while building_index<data[1].size():
		building(data[1][building_index])
		building_index+=1
		if deadline and Time.get_ticks_usec()>=deadline: return false
	if infill_db==null:
		infill_db=JSON.parse_string(FileAccess.get_file_as_string("res://data/infill.json"))
	var extra=infill_db.get(tile_key,[])
	var mapped=data[1].size()
	while building_index<mapped+extra.size():
		var lot=extra[building_index-mapped]
		infill_level=int(lot[1])
		building([lot[0]]+lot.slice(2))
		infill_level=-1
		building_index+=1
		if deadline and Time.get_ticks_usec()>=deadline: return false
	while street_index<data[0].size():
		var row=data[0][street_index]
		rng.seed=hash(row)
		street(row,str(street_index),scenery)
		street_index+=1
		if deadline and Time.get_ticks_usec()>=deadline: return false
	if landmark_grounds==null: load_places()
	var grounds=landmark_grounds.get(tile_key,[])
	while ground_index<grounds.size():
		var mark=grounds[ground_index]
		detail_at(Vector2(mark.x,mark.z))
		landmark_ground(mark,data[0])
		ground_index+=1
		if deadline and Time.get_ticks_usec()>=deadline: return false
	# Upload a bounded group of surfaces at a time. The city still swaps
	# the entire block atomically, including all its doors and colliders.
	if finish_stage==0:
		Greenery.build(self)
		old_city_ground()
		lane_cells.clear()
		uploads=detail_cells.values()
		detail_cells.clear()
		finish_base(materials)
		finish_stage=1
		if deadline and Time.get_ticks_usec()>=deadline: return false
	while not uploads.is_empty():
		var chunk=uploads.pop_back()
		finish_detail(chunk[0],materials[2],false)
		finish_detail(chunk[1],null,true)
		if deadline and Time.get_ticks_usec()>=deadline: return false
	if finish_stage==1:
		if kit!=null: kit.build(self)
		ornaments.build(self)
		finish_stage=2
		if deadline and Time.get_ticks_usec()>=deadline: return false
	if not finish_scans(deadline): return false
	finish_collision()
	return true

func finish_detail(surface,material,damaged):
	var arrays=surface.commit_to_arrays()
	surface.clear()
	if arrays[Mesh.ARRAY_VERTEX]==null: return
	if damaged:
		if ruin_material==null:
			ruin_material=ShaderMaterial.new()
			ruin_material.shader=preload("res://rubble.gdshader")
			ruin_material.set_shader_parameter("photo",preload("res://textures/rubble.jpg"))
			ruin_material.set_shader_parameter("photo_nr",preload("res://textures/rubble_nr.jpg"))
		material=ruin_material
	var view=MeshInstance3D.new()
	view.mesh=ArrayMesh.new()
	view.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	view.mesh.surface_set_material(0,material)
	if damaged:
		view.visible=wartime
		view.add_to_group("war_detail")
	add_child(view)

func finish_base(materials):
	var mesh=ArrayMesh.new()
	var idx=0
	for st in ([wall,roads,props] if distant else [wall,roads]):
		var arrays=st.commit_to_arrays()
		if arrays[Mesh.ARRAY_VERTEX]!=null:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mesh.surface_set_material(mesh.get_surface_count()-1,materials[idx])
		st.clear()
		idx+=1
	if stone_material==null:
		stone_material=ShaderMaterial.new()
		stone_material.shader=preload("res://stone.gdshader")
		stone_material.set_shader_parameter("grain",preload("res://textures/worn_cracked_plaster.jpg"))
		stone_material.set_shader_parameter("ashlar",preload("res://textures/ashlar.jpg"))
		stone_material.set_shader_parameter("ashlar_nr",preload("res://textures/ashlar_nr.jpg"))
	var stone_arrays=stone_st.commit_to_arrays()
	if stone_arrays[Mesh.ARRAY_VERTEX]!=null:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,stone_arrays)
		mesh.surface_set_material(mesh.get_surface_count()-1,stone_material)
	stone_st.clear()
	if lamp_material==null:
		lamp_material=ShaderMaterial.new()
		lamp_material.shader=preload("res://lamp.gdshader")
		pool_material=ShaderMaterial.new()
		pool_material.shader=preload("res://pool.gdshader")
		contact_material=ShaderMaterial.new()
		contact_material.shader=preload("res://contact.gdshader")
	for pair in [[lamps,lamp_material],[pools,pool_material],[contact,contact_material]]:
		var arrays=pair[0].commit_to_arrays()
		if arrays[Mesh.ARRAY_VERTEX]!=null:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mesh.surface_set_material(mesh.get_surface_count()-1,pair[1])
		pair[0].clear()
	if mesh.get_surface_count():
		var view=MeshInstance3D.new()
		view.mesh=mesh
		add_child(view)
	if distant: finish_detail(ruin,null,true)

func finish_scans(deadline):
	# A first visit may load several unique scanned models. Yield safely
	# between kinds while retaining every transform in the pending block.
	for damaged in [false,true]:
		var layer=scans_war if damaged else scans
		for kind in layer.keys():
			for part in scan_mesh(kind):
				var mm=MultiMesh.new()
				mm.transform_format=MultiMesh.TRANSFORM_3D
				mm.mesh=part[0]
				mm.instance_count=layer[kind].size()
				for k in layer[kind].size():
					mm.set_instance_transform(k,layer[kind][k]*part[1])
				var view_mm=MultiMeshInstance3D.new()
				view_mm.multimesh=mm
				view_mm.visibility_range_end=75
				view_mm.visibility_range_end_margin=8
				view_mm.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				if damaged:
					view_mm.visible=wartime
					view_mm.add_to_group("war_detail")
				add_child(view_mm)
			layer.erase(kind)
			if deadline and Time.get_ticks_usec()>=deadline: return false
	return true

func finish_collision():
	if collision.size():
		var shape=ConcavePolygonShape3D.new()
		shape.backface_collision=true
		shape.set_faces(collision)
		collision.clear()
		var c=CollisionShape3D.new()
		c.shape=shape
		add_child(c)


func car(p,d,s,place):
	var paint=[Color("aa9d82"),Color("535d5f"),Color("734539")][rng.randi()%3]
	# Consume the paint roll even for a blocked slot so the rest of the block stays stable.
	if not place: return
	# Fleet mix: many white and silver cars, yellow shared taxis, vans
	# and pickups, picked from the position so the street stays stable.
	var pick=absi(hash(p+Vector3(.3,0,.7)))
	var tone=pick%20
	if tone<5: paint=Color("d9d6cc")
	elif tone<8: paint=Color("d8b23a")
	elif tone<10: paint=Color("9ea2a2")
	var model=(pick/20)%10
	if model<2:
		van(p,d,s,paint)
		return
	if model<4:
		pickup(p,d,s,paint)
		return
	slab(p+UP*.59,d*2.03,UP*.27,s*.84,paint)
	var trim=Color("2a302f")
	var glass=Color("34465000")
	var chrome=Color("b1ac99")
	var roof=p+UP*1.41-d*.14
	slab(roof,d*.91,UP*.041,s*.69,paint)
	slab(p+UP*.88,d*1.97,UP*.029,s*.815,paint.lightened(.08))
	slab(p+UP*.34,d*1.92,UP*.06,s*.86,trim)
	for sign_side in [-1,1]:
		var edge=p+UP*.9+d*(1.46*sign_side-.14)
		var upper=roof+d*.91*sign_side
		quad(props,edge-s*.79,edge+s*.79,upper+s*.689,upper-s*.689,glass,1,1,(d*sign_side+UP).normalized())
		var base=p+UP*.9+s*.79*sign_side-d*.14
		var lip=roof+s*.69*sign_side
		quad(props,base-d*1.46,base+d*1.46,lip+d*.91,lip-d*.91,glass*.72,1,1,s*sign_side)
		quad(props,base-d*.1,base+d*.02,lip+d*.02,lip-d*.1,trim,1,1,s*sign_side)
		for j in [-1,1]:
			var sill=base+d*1.46*j
			var pillar=lip+d*.91*j
			quad(props,sill-d*.16*j,sill+s*.012*sign_side,pillar+s*.012*sign_side,pillar-d*.13*j,paint,1,1,s*sign_side)
			slab(p+UP*.794+s*.842*sign_side+d*(j*.62-.44),d*.088,UP*.021,s*.023,chrome)
		slab(base+s*.055*sign_side,d*1.46,UP*.017,s*.014,chrome)
		slab(base+d*.95+UP*.078+s*.12*sign_side,d*.079,UP*.06,s*.116,trim)
		slab(p+UP*.566+d*2.035*sign_side,s*.34,UP*.118,d*.018,trim)
		slab(p+UP*.48+d*2.061*sign_side,s*.225,UP*.059,d*.015,Color("ddc694"))
		slab(p+UP*.625+s*.841*sign_side,d*1.9,UP*.02,s*.013,trim)
	for i in [-1,1]:
		slab(p+d*2.01*i+UP*.39,d*.11,UP*.088,s*.87,METAL)
		slab(p+s*.76*i+UP*1.11,d*.061,UP*.30,s*.034,paint)
		for j in [-1,1]:
			var hub=p+d*i*1.28+s*j*.78+UP*.356
			for k in 10:
				var a=d*cos(k*TAU/10)+UP*sin(k*TAU/10)
				var b=d*cos((k+1)*TAU/10)+UP*sin((k+1)*TAU/10)
				var center=hub+s*j*.155
				quad(props,hub+a*.344,hub+b*.344,center+b*.344,center+a*.344,Color("252627"),1,1,a)
				quad(props,center+a*.344,center+b*.344,center+b*.18,center+a*.18,Color("252627"),1,1,s*j)
				quad(props,center+a*.18,center+b*.18,center+b*.038,center+a*.038,Color("706f68"),1,1,s*j)
			slab(hub+s*j*.159,d*.067,UP*.067,s*.018,trim)
			slab(p+d*i*2.04+s*j*.57+UP*.716,d*.027,UP*.091,s*.205,Color("e2d7b6") if i>0 else Color("9b3024"))
			slab(p+d*i*2.044+s*j*.765+UP*.716,d*.028,UP*.091,s*.039,Color("d68c40"))
	var col=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=Vector3(1.75,1.4,4.14)
	col.position=p+UP*.7
	col.rotation.y=atan2(d.x,d.z)
	add_child(col)

# --- Landmarks -------------------------------------------------------------
# data/places.json places named buildings, squares and grounds (see
# tools/places.py). Their buildings get distinct stone or civic models
# with a real doorway, a floor, furnishings and lamps so they can be entered.

static var landmark_buildings
static var landmark_grounds
static var stone_material
var stone_st=SurfaceTool.new()
const QIBLA=Vector3(.41,0,.91)
const LANDMARK_STYLE={
	"great_mosque":{"height":9.5,"tone":"e2d6bc","ablaq":true,"floor":"8c2f2f","stone":true},
	"mosque":{"height":6.8,"tone":"e6dcc6","ablaq":true,"floor":"2f6b4f","stone":true},
	"church":{"height":8.4,"tone":"d9cdb4","ablaq":false,"floor":"9c8c74","stone":true},
	"palace":{"height":8.8,"tone":"d8c7a4","ablaq":true,"floor":"b9a684","stone":true},
	"hammam":{"height":4.6,"tone":"d3c6ab","ablaq":false,"floor":"d9d4c8","stone":true},
	"house":{"height":6.6,"tone":"dacdaf","ablaq":false,"floor":"a8443a","stone":true},
	"civic":{"height":9.0,"tone":"ddd3c0","ablaq":false,"floor":"9a958a","stone":true},
	"hospital":{"tone":"e9e7e1","floor":"c9ccc8","stone":false},
	"university":{"tone":"d9d2c2","floor":"a9a39a","stone":false},
	"cultural":{"tone":"cfc6b4","floor":"8f7b62","stone":false},
}

static func load_places():
	landmark_buildings={}
	landmark_grounds={}
	var rows=JSON.parse_string(FileAccess.get_file_as_string("res://data/places.json"))
	if rows==null: return
	for row in rows:
		if row.has("tile"):
			landmark_buildings["%s:%d"%[row.tile,int(row.building)]]=row
		else:
			# The harbour pin is offshore. Its walkable pier owns the mesh.
			var at=Vector2(row.entrance[0],row.entrance[1]) if row.kind=="port" else Vector2(row.x,row.z)
			var key="%d_%d"%[floori(at.x/160.0),floori(at.y/160.0)]
			if not landmark_grounds.has(key): landmark_grounds[key]=[]
			landmark_grounds[key].append(row)

const PublicPlaces=preload("res://public_places.gd")

func sign_label(p,facing,mark,height):
	if distant: return
	var dir=UP.cross(facing)
	var freestanding=not mark.has("tile")
	var half=1.72 if freestanding else 2.03
	var plate=p+UP*height
	var shade=Color("244844") if mark.kind!="hospital" else Color("286174")
	slab(plate,dir*half,UP*.388,facing*.068,shade)
	slab(plate+UP*.386,dir*(half+.014),UP*.022,facing*.08,Color("c5a867"))
	if freestanding:
		for s in [-1,1]:
			slab(p+dir*s*(half-.24)+UP*height*.5,dir*.045,UP*height*.5,facing*.048,METAL)
			prop_collider(p+dir*s*(half-.24),dir,.1,height,.1)
	for line in 2:
		var label=Label3D.new()
		label.font=preload("res://fonts/barlowcondensed-BarlowCondensed-Bold.ttf") if line==0 else preload("res://fonts/NotoSansArabic-Regular.ttf")
		label.text=mark.name.to_upper() if line==0 else mark.ar
		label.font_size=64 if line==0 else 58
		var text_width=label.font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size).x
		label.pixel_size=minf(.0056,(half*2-.25)/maxf(1.,text_width))
		label.outline_size=4
		label.outline_modulate=Color(.06,.07,.06,.85)
		label.modulate=Color("f3ead2")
		label.double_sided=false
		label.position=plate+UP*(.17-line*.34)+facing*.082
		label.rotation.y=atan2(facing.x,facing.z)
		label.visibility_range_end=70
		add_child(label)

func arch_panel(st,center,dir,out,w,h,tint):
	# A recessed opening with a pointed arch: two posts and a fan on top.
	var base=center+out*.03
	quad(st,base-dir*w*.5,base+dir*w*.5,base+dir*w*.5+UP*h,base-dir*w*.5+UP*h,tint,1,1,out)
	var top=base+UP*h
	var apex=top+UP*w*.6
	for k in 6:
		var t0=k/6.0
		var t1=(k+1)/6.0
		var p0=top-dir*w*.5*cos(t0*PI*.5)*1.0+UP*w*.6*sin(t0*PI*.5)-UP*0
		var p1=top-dir*w*.5*cos(t1*PI*.5)+UP*w*.6*sin(t1*PI*.5)
		var q0=top+dir*w*.5*cos(t0*PI*.5)+UP*w*.6*sin(t0*PI*.5)
		var q1=top+dir*w*.5*cos(t1*PI*.5)+UP*w*.6*sin(t1*PI*.5)
		quad(st,p0,q0,q1,p1,tint,1,1,out)
	var _unused=apex

func dome(center,radius,tint,rise=1.0,sides=14):
	var prev=radius
	for k in range(1,6):
		var r=radius*cos(k*PI/12)
		ring_band(center,prev,radius*sin((k-1)*PI/12)*rise,radius*sin(k*PI/12)*rise,tint,sides,r)
		prev=r
	ring_band(center,prev,radius*sin(5*PI/12)*rise,radius*rise,tint,sides,0.0)

func stone_minaret(base,tall,tint):
	# Mamluk form: a square shaft, an octagonal stage, a balcony and a lantern.
	var shaft=tall*.45
	slab(base+UP*shaft*.5,Vector3.RIGHT*1.6,UP*shaft*.5,Vector3.BACK*1.6,tint)
	slab(base+UP*(shaft+.15),Vector3.RIGHT*1.8,UP*.15,Vector3.BACK*1.8,tint*.9)
	ring_band(base,1.45,shaft+.3,tall*.82,tint)
	ring_band(base,1.75,tall*.82,tall*.82+.3,tint*.88)
	ring_band(base,1.75,tall*.82+.3,tall*.82+1.1,tint*.95,8,1.75)
	ring_band(base,1.0,tall*.82+1.1,tall*.95,tint)
	ring_band(base,1.1,tall*.95,tall*.95+.2,tint*.88)
	ring_band(base,1.1,tall*.95+.2,tall+1.6,Color("4c7a5d"),8,.02)
	slab(base+UP*(tall+2.0),Vector3.RIGHT*.03,UP*.4,Vector3.BACK*.03,Color("c9a74a"))
	lamps.set_color(Color(.4,1.,.5,.6))
	for y in [tall*.82+1.05,tall*.95+.15]:
		var r=1.78 if y<tall*.9 else 1.13
		for k in 8:
			var a=Vector3(cos(k*TAU/8),0,sin(k*TAU/8))*r
			var b=Vector3(cos((k+1)*TAU/8),0,sin((k+1)*TAU/8))*r
			lamps.set_normal((a+b).normalized())
			for v in [base+a+UP*y,base+b+UP*y,base+b+UP*(y+.15),base+a+UP*y,base+b+UP*(y+.15),base+a+UP*(y+.15)]:
				lamps.add_vertex(v)
	prop_collider(base,Vector3.FORWARD,3.2,shaft,3.2)

func indoor_lamp(p,tint=Color("ffd9a0")):
	tint.a=1.0
	lamps.set_color(tint)
	lamps.set_normal(-UP)
	for v in [p-Vector3.RIGHT*.3-Vector3.BACK*.3,p+Vector3.RIGHT*.3-Vector3.BACK*.3,p+Vector3.RIGHT*.3+Vector3.BACK*.3,p-Vector3.RIGHT*.3-Vector3.BACK*.3,p+Vector3.RIGHT*.3+Vector3.BACK*.3,p-Vector3.RIGHT*.3+Vector3.BACK*.3]:
		lamps.add_vertex(v)
	slab(p+UP*.5,Vector3.RIGHT*.01,UP*.5,Vector3.BACK*.01,METAL)

func landmark_building(ring,centroid,mark,generic_floors):
	var style=LANDMARK_STYLE.get(mark.kind,LANDMARK_STYLE.civic)
	var is_stone=style.stone
	var height=style.get("height",clampf(generic_floors,2,5)*3.4)
	var tone=Color(style.tone)
	tone.a=.5 if style.get("ablaq",false) else 1.0
	var st=stone_st if is_stone else wall
	var builder=PublicPlaces.new(self,wartime)
	var winding=1 if Geometry2D.is_polygon_clockwise(ring) else -1
	# Never inherit the previous building's kit bit (which hides walls
	# close to the camera) or paint another door over this walk-through.
	if not is_stone: wall.set_uv2(Vector2(-1,1))
	var door_edge=int(mark.get("door",0))
	var points=PackedVector3Array()
	for pt in ring:
		var v=pt.move_toward(centroid,.22)
		points.append(Vector3(v.x,-.08,v.y))
	var center=Vector3(centroid.x,0,centroid.y)
	var door_mid=Vector3.ZERO
	var door_out=Vector3.FORWARD
	var door_dir=Vector3.RIGHT
	var qibla_edge=-1
	var qibla_best=-2.0
	var door_w=2.4 if is_stone else 3.2
	var door_h=3.0
	for i in ring.size():
		var a=points[i-1]
		var b=points[i]
		var length=a.distance_to(b)
		if length<.1: continue
		var dir=(b-a).normalized()
		# Winding also works on the inward-facing walls of concave wings.
		var outward=dir.cross(UP)*winding
		var cols=maxi(1,roundi(length/3.3))
		var h=UP*height
		if i==door_edge and length>door_w+1.0:
			# Split the wall around a walk-through doorway.
			var mid=(a+b)*.5
			door_mid=mid
			door_out=outward
			door_dir=dir
			var l=mid-dir*door_w*.5
			var r=mid+dir*door_w*.5
			var top=UP*door_h
			quad(st,a,l,l+h,a+h,tone,cols*.5,generic_floors,outward)
			quad(st,r,b,b+h,r+h,tone,cols*.5,generic_floors,outward)
			quad(st,l+top,r+top,r+h,l+h,tone,1,generic_floors,outward)
			collision.append_array(PackedVector3Array([a,l,l+h,a,l+h,a+h, r,b,b+h,r,b+h,r+h, l+top,r+top,r+h,l+top,r+h,l+h]))
			# Door reveal and frame.
			for s in [-1,1]:
				var post=mid+dir*s*door_w*.5
				quad(props,post,post-outward*.5,post-outward*.5+top,post+top,tone*.8,1,1,-dir*s)
			quad(props,mid-dir*door_w*.5+top,mid+dir*door_w*.5+top,mid+dir*door_w*.5+top-outward*.5,mid-dir*door_w*.5+top-outward*.5,tone*.75,1,1,-UP)
			if is_stone:
				slab(mid+top+UP*.35+outward*.08,dir*(door_w*.5+.35),UP*.35,outward*.1,tone*.92)
			elif not distant:
				builder.lining(a,l,dir,-outward,mark)
				builder.lining(r,b,dir,-outward,mark)
				builder.panel(mid-outward*.026+UP*3.64,dir*door_w*.5,UP*.65,Color("ece5cf"),-outward)
		else:
			quad(st,a,b,b+h,a+h,tone,cols,generic_floors,outward)
			collision.append_array(PackedVector3Array([a,b,b+h,a,b+h,a+h]))
			if not is_stone and not distant: builder.lining(a,b,dir,-outward,mark)
		if not is_stone:
			builder.frontage(a,b,dir,outward,height,mark,i==door_edge)
		elif length>4:
			# Arched windows and a moulded cornice.
			var n=maxi(1,int(length/3.6))
			for k in n:
				var c=a+dir*length*(k+.5)/n+UP*2.1
				if i==door_edge and c.distance_to(door_mid+UP*2.1)<door_w: continue
				arch_panel(props,c,dir,outward,.9,1.5,Color("243331"))
				if not distant:
					for side in [-1,1]:
						var face=outward*side
						if side==-1: arch_panel(props,c,dir,face,.9,1.5,Color("324742"))
						slab(c+face*.067,dir*.546,UP*.073,face*.107,Color("bdab89"))
						builder.panel(c+face*.045+UP*.845,dir*.028,UP*.839,Color("a98b59"),face)
						builder.panel(c+face*.047+UP*1.47,dir*.45,UP*.029,Color("a98b59"),face)
				if height>8: arch_panel(props,c+UP*3.6,dir,outward,.8,1.2,Color("22211e"))
			slab((a+b)*.5+h-UP*.2+outward*.1,dir*length*.5,UP*.18,outward*.14,tone*.9)
			if mark.kind in ["palace","great_mosque"]:
				# Crenellations along the parapet.
				for k in int(length/1.2):
					slab(a+dir*(k*1.2+.6)+h+UP*.35+outward*.05,dir*.3,UP*.35,outward*.18,tone)
		var facing=outward.dot(QIBLA)
		if facing>qibla_best:
			qibla_best=facing
			qibla_edge=i
	# Floor and roof.
	var triangles=Geometry2D.triangulate_polygon(ring)
	props.set_color(Color(style.floor))
	props.set_normal(UP)
	for j in triangles:
		vertex(props,points[j]+UP*.11,0,0)
	var roof=stone_st if is_stone else props
	roof.set_color(tone*.95 if is_stone else CONCRETE)
	roof.set_normal(UP)
	for j in triangles:
		vertex(roof,points[j]+UP*height,0,0)
	if distant:
		if mark.kind in ["great_mosque","mosque"]: stone_minaret(points[0].move_toward(center,2.6)+UP*height,clampf(height*2.4,16,26),tone)
		return
	if door_mid!=Vector3.ZERO: builder.portal(door_mid,door_dir,door_out,door_w,mark,is_stone)
	interior(ring,points,center,mark,height,door_mid,door_out,door_dir,qibla_edge,builder,triangles)
	var radius=INF
	for pt in ring:
		radius=minf(radius,pt.distance_to(centroid))
	# Roof features by kind.
	match mark.kind:
		"great_mosque","mosque":
			var dr=clampf(radius*.45,2.0,7.0 if mark.kind=="great_mosque" else 4.0)
			ring_band(center+UP*height,dr,0,.8,tone)
			dome(center+UP*(height+.8),dr,Color("b9c2bf") if mark.kind=="great_mosque" else tone)
			var corner=points[(door_edge+1)%points.size()].move_toward(center,2.4)
			stone_minaret(corner+UP*0.0,height+clampf(height*2.2,14,24),tone)
		"church":
			var corner=points[door_edge].move_toward(center,2.2)
			var tower=height+7.5
			slab(corner+UP*tower*.5,Vector3.RIGHT*1.5,UP*tower*.5,Vector3.BACK*1.5,tone)
			for s in [Vector3.RIGHT,Vector3.BACK,-Vector3.RIGHT,-Vector3.BACK]:
				arch_panel(props,corner+s*1.52+UP*(tower-2.6),s.cross(UP),s,.7,1.2,Color("201f1c"))
			ring_band(corner+UP*tower,1.6,0,2.2,tone*.85,4,.05)
			slab(corner+UP*(tower+2.9),Vector3.RIGHT*.06,UP*.7,Vector3.BACK*.06,Color("c9a74a"))
			slab(corner+UP*(tower+3.1),Vector3.RIGHT*.38,UP*.06,Vector3.BACK*.06,Color("c9a74a"))
			dome(center+UP*height,clampf(radius*.35,1.8,4.0),tone*.95)
			prop_collider(corner,Vector3.FORWARD,3,tower,3)
		"hammam":
			# Small domes pierced with glass oculi that light the steam rooms.
			for k in 5:
				var p=center+Vector3(cos(k*1.7),0,sin(k*1.7))*minf(radius*.5,4.0)*(0.0 if k==0 else 1.0)+UP*height
				var r=1.9 if k==0 else 1.2
				dome(p,r,tone*.97,.8,10)
				for o in 5:
					indoor_lamp(p+Vector3(cos(o*1.26),0,sin(o*1.26))*r*.55+UP*r*.68,Color("dfe9ff"))
		"palace":
			slab(center+UP*(height+.1),Vector3.RIGHT*.05,UP*.1,Vector3.BACK*.05,tone)
		"hospital":
			var ambulance=door_mid+door_out*4.5-door_dir*3.5
			ambulance.y=0
			van(ambulance,door_dir,door_out,Color("f3f1ea"))
			for s in [-1,1]:
				builder.panel(ambulance+UP*.818+door_out*.966*s,door_dir*2.29,UP*.084,Color("bf352a"),door_out*s)
				slab(ambulance+UP*1.979+door_dir*.9+door_out*.34*s,door_dir*.109,UP*.062,door_out*.335,Color("37669a") if s==1 else Color("ad2920"))
			var red=door_mid+UP*(height-1.2)+door_out*.06
			for k in 7:
				var a0=PI*.35+k*PI*1.3/7
				var a1=PI*.35+(k+1)*PI*1.3/7
				var c0=red+door_dir*cos(a0)*1.1+UP*sin(a0)*1.1
				var c1=red+door_dir*cos(a1)*1.1+UP*sin(a1)*1.1
				var i0=red+door_dir*(cos(a0)*.75+.32)+UP*sin(a0)*.75
				var i1=red+door_dir*(cos(a1)*.75+.32)+UP*sin(a1)*.75
				quad(props,c0,c1,i1,i0,Color("c8352b"),1,1,door_out)

func interior(ring,points,center,mark,height,door_mid,door_out,door_dir,qibla_edge,builder,triangles):
	# Furnish the ground floor and light it.
	var inside=func(p):
		var q=Vector2(p.x,p.z)
		if not Geometry2D.is_point_in_polygon(q,ring): return false
		for i in ring.size():
			if Geometry2D.get_closest_point_to_segment(q,ring[i-1],ring[i]).distance_to(q)<1.3: return false
		return door_mid==Vector3.ZERO or Vector2(door_mid.x,door_mid.z).distance_to(q)>2.6
	var columns=0
	if mark.kind in ["great_mosque","mosque","church","palace"]:
		var step=4.2
		for gx in range(-12,13):
			for gz in range(-12,13):
				var p=center+Vector3(gx*step,0,gz*step)
				if columns>=36 or not inside.call(p): continue
				var aisle=4.8 if mark.kind=="church" else 1.5
				if absf(door_dir.dot(p-door_mid))<aisle: continue
				var tint=Color(LANDMARK_STYLE[mark.kind].tone).darkened(.07)
				slab(p+UP*height*.5,door_dir*.24,UP*height*.5,door_out*.24,tint)
				for y in [.224,height-.343]:
					slab(p+UP*y,door_dir*.346,UP*.226,door_out*.346,tint.darkened(.139))
					slab(p+UP*(y+.17),door_dir*.383,UP*.061,door_out*.383,Color("b29a6e"))
				prop_collider(p,door_dir,.65,height,.65)
				columns+=1
	if qibla_edge>=0 and mark.kind in ["great_mosque","mosque"]:
		var a=points[qibla_edge-1]
		var b=points[qibla_edge]
		var dir=(b-a).normalized()
		var inward=dir.cross(UP)*(-1 if Geometry2D.is_polygon_clockwise(ring) else 1)
		var m=(a+b)*.5+inward*.06
		if m.distance_to(door_mid)<2.: m-=dir*2.5
		arch_panel(props,m+UP*.1,dir,inward,1.3,2.1,Color("b8954b"))
		arch_panel(props,m+UP*.4+inward*.01,dir,inward,.9,1.6,Color("2d4a3e"))
		var stair=m+dir*1.8
		if inside.call(stair+inward*1.74) and absf(door_dir.dot(stair-door_mid))>1.8:
			for s in 5:
				slab(stair+inward*(.35+s*.32)+UP*(.15+s*.3)*.5,dir*.45,UP*(.15+s*.3)*.5,inward*.16,Color("6e4a2c"))
			prop_collider(stair+inward*.99,dir,1.6,1.35,.9)
		builder.carpets(points,m,dir,inward)
	if mark.kind=="church":
		builder.pews(door_mid,door_dir,door_out,inside)
	if mark.kind=="civic":
		for row in 4:
			for s in [-1,1]:
				var p=door_mid+door_dir*s*3.71-door_out*(4.24+row*4.2)
				p.y=.03
				if not inside.call(p) or not inside.call(p+door_dir*s*1.54): continue
				if row==0: builder.study(p,door_dir,door_out)
				else: builder.stacks(p,door_dir,door_out,Color("556a63"))
	if mark.kind=="palace":
		for k in 8:
			var p=center+Vector3(cos(k*.8),0,sin(k*.8))*(2.0+k*.4)
			if not inside.call(p): continue
			slab(p+UP*.5,Vector3.RIGHT*.5,UP*.5,Vector3.BACK*.35,Color("5a4630"))
			slab(p+UP*1.25,Vector3.RIGHT*.48,UP*.25,Vector3.BACK*.33,Color("9fc0c4"))
			prop_collider(p,Vector3.FORWARD,1.0,1.5,.7)
	if mark.kind=="hammam":
		drum(center,2.2,.55,Color("e4ded2"),8)
		drum(center+UP*.55,.5,.6,Color("c8bfae"),8)
		var c=CollisionShape3D.new()
		c.shape=CylinderShape3D.new()
		c.shape.radius=2.2
		c.shape.height=.6
		c.position=center+UP*.3
		add_child(c)
	if mark.kind=="house":
		builder.courtyard(center,door_dir,door_out,inside)
	var lamp_at=center+UP*minf(height-1.0,4.5)
	if mark.kind in ["hospital","university","cultural"]:
		if door_mid!=Vector3.ZERO:
			builder.hall(points,triangles,mark,door_mid,door_dir,door_out,inside)
			lamp_at=door_mid-door_out*8.0+UP*3.87
	else:
		for k in 6:
			var p=center+Vector3(cos(k*1.05),0,sin(k*1.05))*3.2*(0.0 if k==0 else 1.0)+UP*(height-1.2)
			if inside.call(Vector3(p.x,0,p.z)): indoor_lamp(p)
	# Keep one point light per landmark, below the occupied floor's ceiling.
	var light=OmniLight3D.new()
	light.position=lamp_at
	light.omni_range=clampf(sqrt(float(mark.get("area",200))),8,22)
	light.light_energy=1.1
	light.light_color=Color("ffe2b8")
	light.shadow_enabled=false
	light.distance_fade_enabled=true
	light.distance_fade_begin=40
	light.distance_fade_length=20
	add_child(light)

func landmark_ground(mark,streets):
	# Open landmarks: squares, stadiums, the harbour and a cemetery.
	var at=Vector3(mark.x,0,mark.z)
	var along=Vector3.RIGHT
	var best=INF
	for row in streets:
		var a=Vector2(row[1],row[2])
		var b=Vector2(row[3],row[4])
		var d=Geometry2D.get_closest_point_to_segment(Vector2(at.x,at.z),a,b).distance_to(Vector2(at.x,at.z))
		if d<best and a.distance_to(b)>4:
			best=d
			along=Vector3(b.x-a.x,0,b.y-a.y).normalized()
	var builder=PublicPlaces.new(self,wartime)
	var across=along.cross(UP)
	var facing=-across
	var sign_at
	match mark.kind:
		"square": sign_at=builder.square(at,along,across,mark)
		"stadium":
			# The nearest road at Yarmouk follows the short end of the field.
			if mark.name.begins_with("Yarmouk"):
				along=across
				across=along.cross(UP)
				facing=-across
			sign_at=builder.stadium(at,along,across,mark)
		"cemetery":
			sign_at=builder.cemetery(at,along,across)
			facing=along
		"port":
			var land=Vector3(mark.entrance[0],0,mark.entrance[1])
			across=(land-at).normalized()
			along=UP.cross(across)
			builder.harbour(land,along,across)
			sign_at=land-along*3.15-across*3.78
			facing=across
		_: return
	sign_label(sign_at,facing,mark,1.62)

# --- Old City street life ------------------------------------------------------
# The historic core around the Great Omari Mosque: paved lanes, souq shopfronts
# with roll-up shutters, and the cable bundles strung between houses.
const OLD_CENTER=Vector2(420,520)
const OLD_RADII=Vector2(390,440)

static func scan_mesh(kind):
	# Every mesh in the scanned model with its node transform.
	if not scan_meshes.has(kind):
		var parts=[]
		var scene=load("res://models/%s/%s_1k.gltf"%[kind,kind]).instantiate()
		var stack=[scene]
		while stack.size():
			var n=stack.pop_back()
			if n is MeshInstance3D:
				parts.append([n.mesh,relative(scene,n)])
			stack.append_array(n.get_children())
		scene.free()
		scan_meshes[kind]=parts
	return scan_meshes[kind]

static func relative(root,n):
	var xf=Transform3D.IDENTITY
	while n!=root and n!=null:
		xf=n.transform*xf
		n=n.get_parent()
	return xf

func scan(kind,p,facing,size=1.0,war=false,tilt=Vector3.ZERO):
	# Place a scanned prop standing at p, turned to face along facing.
	if distant: return
	var layer=scans_war if war else scans
	if not layer.has(kind): layer[kind]=[]
	var b=Basis(UP,atan2(facing.x,facing.z))
	if tilt!=Vector3.ZERO: b=b*Basis.from_euler(tilt)
	layer[kind].append(Transform3D(b.scaled(Vector3.ONE*size),p))

static func old_city(p):
	var q=(Vector2(p.x,p.z) if p is Vector3 else p)-OLD_CENTER
	return (q/OLD_RADII).length_squared()<1.0

func old_city_ground():
	# Interlocking pavers under the lanes and squares of the historic core.
	var parts=tile_key.split("_")
	if parts.size()!=2: return
	var origin=Vector2(int(parts[0]),int(parts[1]))*160.0
	# Keep the original ten metre boundary samples and horizontal UVs.
	# Paver shading uses world coordinates, so a contiguous strip can be
	# drawn with one quad rather than sixteen coplanar patches.
	var step=10.0
	for i in 16:
		var start=-1
		for j in 17:
			var c=origin+Vector2(i+.5,j+.5)*step
			if j<16 and old_city(c):
				if start<0: start=j
				continue
			if start<0: continue
			var p=Vector3(origin.x+i*step,.004,origin.y+start*step)
			var q=Vector3(step,0,0)
			var r=Vector3(0,0,step*(j-start))
			quad(roads,p,p+q,p+q+r,p+r,Color(.5,.3,0),1,j-start,UP)
			start=-1

func souq_front(a,dir,outward,length,bays,entry,local_seed):
	# Ground floor bays become shops: a shutter box over each opening, some
	# shutters rolled down and painted, others open with goods on the step.
	var local_rng=RandomNumberGenerator.new()
	local_rng.seed=local_seed
	var cell=length/bays
	var shades=[Color("3f6b58"),Color("2f5674"),Color("6d7174"),Color("8a8f8c"),Color("7b4a33"),Color("3d4d3f")]
	for j in bays:
		if absf(j+.5-entry)<.1: continue
		if cell<2.2: continue
		var mid=a+dir*cell*(j+.5)
		var half=dir*cell*.4
		var face=mid+outward*.07
		# Rolled shutter housing and guide rails.
		var box_front=face+outward*.22
		quad(props,box_front-half*1.02+UP*2.56,box_front+half*1.02+UP*2.56,box_front+half*1.02+UP*2.88,box_front-half*1.02+UP*2.88,Color("5a5e5b"),1,1,outward)
		quad(props,face-half*1.02+UP*2.56,face+half*1.02+UP*2.56,box_front+half*1.02+UP*2.56,box_front-half*1.02+UP*2.56,Color("3c3f3d"),1,1,-UP)
		for s in [-1,1]:
			var rail=face+half*s+outward*.05
			quad(props,rail-dir*.035,rail+dir*.035,rail+dir*.035+UP*2.56,rail-dir*.035+UP*2.56,Color("4b4f4d"),1,1,outward)
		var roll=local_rng.randf()
		var paint=shades[local_rng.randi()%shades.size()]
		if wartime:
			# The souq is shut: shutters down and scorched, or blown in to
			# leave a dark empty bay.
			roll=local_rng.randf()*.37 if roll<.65 else .9
			paint=paint.lerp(Color("2b2622"),local_rng.randf_range(.2,.6))
		if roll<.38:
			# Shutter down: ribbed steel with a faded paint band.
			var bottom=face+UP*.05
			if local_rng.randf()<.3: paint=paint.lerp(Color("8a5a3a"),.3)
			quad(props,bottom-half,bottom+half,bottom+half+UP*2.52,bottom-half+UP*2.52,paint,1,1,outward)
			var lip=bottom+outward*.008
			for k in range(1,12):
				var y=UP*(2.52*k/12)
				quad(props,lip-half+y,lip+half+y,lip+half+y+UP*.035,lip-half+y+UP*.035,paint*.62,1,1,outward)
			var lock=lip+UP*.1
			quad(props,lock-dir*.06,lock+dir*.06,lock+dir*.06+UP*.06,lock-dir*.06+UP*.06,Color("c9b27a"),1,1,outward)
			# Closed shops still use the step: bags of cement, a gas bottle.
			if local_rng.randf()<.35:
				var spot=face+outward*.45+half*local_rng.randf_range(-.7,.7)
				var pick=["cement_bag","propane_tank","plastic_jerrycan","trashbag","wooden_crate_02"][local_rng.randi()%5]
				scan(pick,spot,dir.rotated(UP,local_rng.randf_range(-.3,.3)))
				if pick=="cement_bag": scan(pick,spot+UP*.17,dir.rotated(UP,local_rng.randf_range(-.4,.4)))
		elif roll<.82:
			# Shutter up, goods spilling onto the pavement.
			var kind=local_rng.randi()%5
			var step_out=mid+outward*.55
			if kind==0:
				# Grocer: tilted crates of produce on a trestle.
				slab(step_out+UP*.42,half*.9,UP*.03,outward*.42,Color("8a6a45"))
				for k in 3:
					var crate=step_out+half*(k-1)*.62+UP*.6
					slab(crate,dir*cell*.12,UP*.13,outward*.32,Color("a77a45"))
					var fruit=[Color("c4572d"),Color("d6a13c"),Color("7d9442"),Color("932e3a"),Color("e2c35a")][local_rng.randi()%5]
					var top=crate+UP*.15
					quad(props,top-dir*cell*.11-outward*.3,top+dir*cell*.11-outward*.3,top+dir*cell*.11+outward*.3,top-dir*cell*.11+outward*.3,fruit*.58)
					ornaments.place(Souq.FRUIT,top,outward,fruit,Vector3(cell*.375,1.,1.16))
				for k in 2:
					slab(step_out+half*(k*2-1)*.86+UP*.21,dir*.03,UP*.21,outward*.03,METAL)
			elif kind==1:
				# Spice and grain sacks with rolled-down tops.
				for k in local_rng.randi_range(3,5):
					var sack=step_out+half*local_rng.randf_range(-.85,.85)+outward*local_rng.randf_range(-.15,.2)
					var grain=[Color("c2562c"),Color("d8b04a"),Color("8b5a2b"),Color("e8dcc0"),Color("6f7a36")][local_rng.randi()%5]
					slab(sack+UP*.22,dir*.19,UP*.22,outward*.17,Color("cdbb93"))
					quad(props,sack+UP*.45-dir*.17-outward*.15,sack+UP*.45+dir*.17-outward*.15,sack+UP*.45+dir*.17+outward*.15,sack+UP*.45-dir*.17+outward*.15,grain)
			elif kind==2:
				# Clothes and bags hung from the shutter box.
				for k in 4:
					var hook=face+half*(k/1.5-1.0)*.85+UP*2.5+outward*.22
					var cloth=[Color("b23a48"),Color("e6e1d3"),Color("3a5f8f"),Color("1e1f22"),Color("d9a441"),Color("5b7d4e")][local_rng.randi()%6]
					var drop=local_rng.randf_range(.7,1.2)
					quad(props,hook-dir*.2,hook+dir*.2,hook+dir*.24-UP*drop,hook-dir*.24-UP*drop,cloth,1,1,outward)
			elif kind==3:
				# Household goods: water jerrycans, crates and gas bottles.
				for k in 4:
					var spot=step_out+half*(k-1.5)*.6+outward*local_rng.randf_range(-.15,.15)
					var pick=["plastic_jerrycan","plastic_jerrycan","plastic_crate_02","propane_tank"][local_rng.randi()%4]
					scan(pick,spot,outward.rotated(UP,local_rng.randf_range(-.6,.6)))
					if pick=="plastic_crate_02" and local_rng.randf()<.5: scan("plastic_jerrycan",spot+UP*.25,dir)
			else:
				# A chair by the door for the shopkeeper.
				var seat=step_out+half*.5
				scan("plastic_monobloc_chair_01",seat,outward)
				passerby(seat,outward,true)
			prop_collider(step_out,dir,.6,.8,cell*.85)
			if kind!=4 and local_rng.randf()<.18:
				# The shopkeeper waits in the doorway.
				passerby(mid+outward*.35+half*.7,outward,false)
		if roll>=.38 and roll<.82 and local_rng.randf()<.45:
			# Canvas awning over the open shop, cranked down on its arms.
			var canvas=[Color("2d6a4f"),Color("9b2226"),Color("1d4e89"),Color("c9a227"),Color("6c757d")][local_rng.randi()%5]
			var top=face+UP*2.62
			var lip=top+outward*1.25-UP*.42
			for k in 4:
				var s0=-half+half*(k/2.0)
				var s1=-half+half*((k+1)/2.0)
				var tint=canvas if k%2 else canvas.lerp(Color("efe6d0"),.55)
				quad(props,top+s0,top+s1,lip+s1,lip+s0,tint)
				quad(props,lip+s0,lip+s1,lip+s1-UP*.16,lip+s0-UP*.16,tint*.85,1,1,outward)
			for sgn in [-1,1]:
				var arm=face+half*sgn*.95+UP*1.95
				var tip=lip+half*sgn*.95
				quad(props,arm,tip,tip+UP*.03,arm+UP*.03,METAL)
		if blade_signs<14 and not wartime and local_rng.randf()<.12:
			# A sign hung at right angles so it reads from along the lane.
			blade_signs+=1
			var board_tone=[Color("f2ead3"),Color("1f4f3a"),Color("7a1f22"),Color("1d3d63")][local_rng.randi()%4]
			var hang=face+half*.9+UP*3.35+outward*.72
			slab(hang,outward*.55,UP*.3,dir*.035,board_tone)
			slab(hang+UP*.36-outward*.1,outward*.62,UP*.018,dir*.018,METAL)
			var label=Label3D.new()
			label.font=preload("res://fonts/NotoSansArabic-Regular.ttf")
			label.font_size=56
			label.pixel_size=.0062
			label.outline_size=0
			label.modulate=Color("1d1d1b") if board_tone.v>.7 else Color("f1e7c7")
			label.text=["صيدلية","حلاق","عطارة","ذهب","أحذية","اتصالات","مطعم","كهرباء","ملابس","فلافل"][local_rng.randi()%10]
			for sgn in [-1,1]:
				var side_label=label.duplicate() if sgn>0 else label
				side_label.position=hang+dir*(.04*sgn)
				side_label.rotation.y=atan2(dir.x*sgn,dir.z*sgn)
				side_label.double_sided=false
				side_label.visibility_range_end=60
				add_child(side_label)
		# Painted shop board above the shutter on some bays.
		if local_rng.randf()<.3:
			var board_tone=[Color("1f4f3a"),Color("7a1f22"),Color("1d3d63"),Color("e3d6b0")][local_rng.randi()%4]
			slab(face+UP*3.02+outward*.06,half,UP*.2,outward*.04,board_tone)

func cable_bundle(a,b,dir,side,width,length):
	# Low-voltage and phone lines zig-zag across the lanes between houses.
	var local_rng=RandomNumberGenerator.new()
	local_rng.seed=hash(a)+7
	var count=mini(5,int(length/7))
	var half=side*(width*.5+1.6)
	for n in count:
		var t0=local_rng.randf_range(.05,.95)*length
		var t1=clampf(t0+local_rng.randf_range(-6,6),0,length)
		var h0=local_rng.randf_range(4.2,6.4)
		var h1=local_rng.randf_range(4.2,6.4)
		var start=a+dir*t0-half+UP*h0
		var end=a+dir*t1+half+UP*h1
		var sag=local_rng.randf_range(.35,.9)
		var tone=Color("1f2021") if local_rng.randf()<.8 else Color("3b3b35")
		var lines=local_rng.randi_range(1,2)
		for l in lines:
			var off=UP*(l*.07)+dir*(l*.05)
			var prev=start+off
			for k in 4:
				var t=(k+1)/4.0
				var p=start.lerp(end,t)+off-UP*sag*sin(PI*t)
				quad(props,prev,p,p+UP*.028,prev+UP*.028,tone)
				prev=p

func lane_life(a,b,dir,side,width,length):
	# Handcarts with produce under a faded umbrella, and washing strung
	# across the lane between upper windows.
	var local_rng=RandomNumberGenerator.new()
	local_rng.seed=hash(b)+29
	if length>14 and local_rng.randf()<.55:
		var s=1 if local_rng.randf()<.5 else -1
		var p=a+dir*local_rng.randf_range(4,length-4)+side*s*(width*.5-.9)
		var wood=Color("8a6142")
		slab(p+UP*.78,dir*.8,UP*.04,side*.45,wood)
		for k in [-1,1]:
			slab(p+dir*.85*k+UP*.86,dir*.03,UP*.08,side*.45,wood*.85)
		for k in 3:
			var heap=p+dir*(k-1)*.52+UP*.86
			var fruit=[Color("c4572d"),Color("d6a13c"),Color("7d9442"),Color("932e3a"),Color("e2c35a"),Color("5f7f2e")][local_rng.randi()%6]
			slab(heap,dir*.24,UP*.07,side*.38,wood)
			ornaments.place(Souq.FRUIT,heap+UP*.075,dir,fruit,Vector3(1.2,1.0,1.0))
		# Wheels and handles.
		for k in [-1,1]:
			var hub=p+side*.48*k+UP*.34
			wheel(hub,side,k)
		for k in [-1,1]:
			var grip=p-dir*.8+side*.38*k+UP*.78
			quad(props,grip,grip-dir*.9-UP*.12,grip-dir*.9-UP*.08,grip+UP*.04,wood*.8)
		# Umbrella.
		var pole=p+dir*.2+UP*.86
		slab(pole+UP*.85,dir*.02,UP*.85,side*.02,METAL)
		var crown=pole+UP*1.85
		var canvas=[Color("d9cfb5"),Color("2d6a4f"),Color("9b2226"),Color("1d4e89")][local_rng.randi()%4]
		for k in 6:
			var e0=Vector3(cos(k*TAU/6),0,sin(k*TAU/6))*1.25-UP*.35
			var e1=Vector3(cos((k+1)*TAU/6),0,sin((k+1)*TAU/6))*1.25-UP*.35
			var tint=canvas if k%2 else canvas.lerp(Color("efe6d0"),.5)
			quad(props,crown,crown,crown+e1,crown+e0,tint)
		prop_collider(p,dir,.6,1.0,1.8)
	if local_rng.randf()<.7:
		# Neighbours stopped to talk at the side of the lane.
		var s=1 if local_rng.randf()<.5 else -1
		var spot=a+dir*local_rng.randf_range(3,length-3)+side*s*(width*.5-.5)
		if local_rng.randf()<.5:
			passerby(spot,-side*s,false)
		else:
			passerby(spot-dir*.45,dir,false)
			passerby(spot+dir*.45,-dir,false)
	if local_rng.randf()<.45:
		# Washing line from one side of the lane to the other.
		var t=local_rng.randf_range(.2,.8)*length
		var h=local_rng.randf_range(3.6,7.0)
		var half=side*(width*.5+1.4)
		var start=a+dir*t-half+UP*h
		var end=a+dir*(t+local_rng.randf_range(-2,2))+half+UP*h
		var pieces=local_rng.randi_range(3,6)
		var prev=start
		var across=(end-start).normalized()
		for k in pieces:
			var u=(k+1.0)/(pieces+1)
			var hang=start.lerp(end,u)-UP*.25*sin(PI*u)
			var cloth=[Color("b23a48"),Color("e6e1d3"),Color("3a5f8f"),Color("d9a441"),Color("40403e"),Color("7aa37a")][local_rng.randi()%6]
			var w=minf(local_rng.randf_range(.25,.42),start.distance_to(end)*.44/(pieces+1))
			var drop=local_rng.randf_range(.45,.85)
			var left=hang-across*w
			var right=hang+across*w
			quad(props,prev,left,left+UP*.015,prev+UP*.015,Color("d8d4c8"))
			quad(props,left,right,right+UP*.015,left+UP*.015,Color("d8d4c8"))
			ornaments.place(Souq.CLOTH,hang,across.cross(UP),cloth,Vector3(w*2.,drop,1.))
			prev=right
		quad(props,prev,end,end+UP*.015,prev+UP*.015,Color("d8d4c8"))

func old_city_traffic(a,dir,side,width,length):
	# Handcarts and three-wheeled tuk-tuks parked along Old City streets.
	var local_rng=RandomNumberGenerator.new()
	local_rng.seed=hash(a)+41
	if length<12 or local_rng.randf()>.4: return
	local_rng.randf()
	# Parked cars take the right-hand verge, so these keep to the left.
	var s=-1
	var p=a+dir*local_rng.randf_range(3,length-3)+side*s*(width*.5-.8)
	var d=dir if local_rng.randf()<.5 else -dir
	var x=d.cross(UP)
	if local_rng.randf()<.6:
		# Flatbed cart behind a donkey.
		var wood=Color("7d5a3c")
		slab(p+UP*.72,d*1.0,UP*.05,x*.65,wood)
		for k in [-1,1]:
			slab(p+x*.66*k+UP*.85,d*1.0,UP*.12,x*.03,wood*.8)
			var hub=p+x*.72*k+UP*.38
			wheel(hub,x,k)
		var load_kind=local_rng.randi()%3
		if load_kind==0:
			for k in 4:
				slab(p+d*(k*.45-.7)+UP*.95,d*.2,UP*.18,x*.5,Color("c9b48a"))
		elif load_kind==1:
			for k in 3:
				drum(p+d*(k*.6-.6)+UP*.77,.22,.5,[Color("3e6c9a"),Color("8a8f93"),Color("a64532")][local_rng.randi()%3],6)
		# Unhitched for the day: the shafts rest on the ground.
		for k in [-1,1]:
			var shaft=p+d*1.0+x*.32*k+UP*.74
			quad(props,shaft,shaft+d*1.4-UP*.72,shaft+d*1.4-UP*.66,shaft+UP*.06,wood*.7)
		prop_collider(p+d*.4,d,1.0,1.2,2.6)
	else:
		# Tuk-tuk: cab, cargo bed and canopy.
		var paint=[Color("b8322a"),Color("2f5f8a"),Color("d9a72e"),Color("3d7a4f")][local_rng.randi()%4]
		slab(p+d*.9+UP*.62,d*.5,UP*.32,x*.5,paint)
		# Sloped windscreen, open sides and a roof on thin posts.
		var sill=p+d*1.4+UP*.94
		quad(props,sill-x*.48,sill+x*.48,sill+x*.44-d*.22+UP*.55,sill-x*.44-d*.22+UP*.55,Color("37474d"),1,1,d)
		slab(p+d*.95+UP*1.55,d*.6,UP*.04,x*.56,paint*.8)
		for k in [-1,1]:
			slab(p+d*.42+x*.5*k+UP*1.25,d*.025,UP*.3,x*.025,METAL)
		slab(p+d*.7+UP*1.0,d*.15,UP*.06,x*.42,Color("2b2b2b"))
		slab(p-d*.35+UP*.75,d*.8,UP*.05,x*.65,Color("4a4c4a"))
		for k in [-1,1]:
			slab(p-d*.35+x*.64*k+UP*.95,d*.8,UP*.2,x*.02,paint*.85)
			var hub=p-d*.5+x*.62*k+UP*.3
			wheel(hub,x,k)
		var front=p+d*1.55+UP*.3
		wheel(front-x*.06,x,1)
		prop_collider(p+d*.3,d,1.0,1.4,2.6)


func wheel(hub,s,j):
	var tyre=Color("252627")
	for k in 8:
		var a=Vector3(0,sin(k*TAU/8),0)+s.cross(UP).normalized()*cos(k*TAU/8)
		var b=Vector3(0,sin((k+1)*TAU/8),0)+s.cross(UP).normalized()*cos((k+1)*TAU/8)
		var outer=hub+s*j*.12
		quad(props,hub+a*.34,hub+b*.34,outer+b*.34,outer+a*.34,tyre,1,1,a)
		quad(props,outer+a*.34,outer+b*.34,outer+b*.16,outer+a*.16,tyre,1,1,s*j)
		quad(props,outer+a*.16,outer+b*.16,outer,outer,Color("8a8a84"),1,1,s*j)

func van(p,d,s,paint):
	# High-roof minibus of the kind used for shared rides and deliveries.
	var trim=Color("2a302f")
	slab(p+UP*.72,d*2.30,UP*.38,s*.95,paint)
	slab(p+UP*.42,d*2.32,UP*.1,s*.97,trim)
	Fronts.cab(self,p+UP*1.10-d*.09,d,s,paint,2.18,.928,.74,.39,4)
	var rear=p-d*2.31
	var nose=p+d*2.31
	Fronts.grille(self,nose+UP*.813,d,s,.45)
	slab(rear+UP*.85,s*.116,UP*.028,d*.038,trim)
	Fronts.panel(self,rear+UP*1.08,s*.016,UP*.586,-d,trim)
	Fronts.panel(self,rear+UP*1.46+d*.037,s*.034,UP*.37,-d,paint)
	for side in [-1,1]:
		var face=p+s*.958*side
		Fronts.panel(self,face+UP*.69,d*2.28,UP*.037,s*side,trim)
		for offset in [-1.12,-.07,1.01]:
			Fronts.panel(self,face+UP*.809+d*offset,d*.008,UP*.271,s*side,paint.darkened(.42))
			slab(face+UP*.966+d*(offset+.18),d*.088,UP*.019,s*.024,trim)
		slab(p+d*2.31*side+UP*.59,s*.918,UP*.087,d*.045,trim)
		Fronts.panel(self,p+d*2.36*side+UP*.57,s*.204,UP*.058,d*side,Color("d6c6a9"))
		slab(nose+s*.685*side+UP*.884,d*.028,UP*.088,s*.183,Color("d9d4b8"))
		slab(rear+s*.805*side+UP*.792,d*.024,UP*.17,s*.075,Color("932f23"))
		Fronts.panel(self,rear+s*.805*side+UP*.868-d*.027,s*.07,UP*.024,-d,Color("eaaf54"))
		for j in [-1,1]:
			Fronts.vehicle_wheel(self,p+d*1.5*side+s*.86*j+UP*.34,d,s*j)
	var col=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=Vector3(1.95,1.95,4.7)
	col.position=p+UP*.98
	col.rotation.y=atan2(d.x,d.z)
	add_child(col)

func pickup(p,d,s,paint):
	# Small pickup with a load of crates or gas bottles in the bed.
	var trim=Color("2a302f")
	var cab=p+d
	slab(cab+UP*.62,d*1.05,UP*.3,s*.85,paint)
	Fronts.cab(self,cab+UP*.92-d*.216,d,s,paint,.743,.808,.53,.287,1)
	Fronts.grille(self,p+d*2.056+UP*.722,d,s,.434)
	var bed=p-d*1.05
	slab(bed+UP*.62,d*1.05,UP*.06,s*.85,trim)
	for side in [-1,1]:
		slab(bed+s*.83*side+UP*.85,d*1.05,UP*.2,s*.03,paint)
	slab(bed-d*1.05+UP*.85,d*.03,UP*.2,s*.85,paint)
	var tail=bed-d*1.086
	Fronts.panel(self,tail+UP*.836,s*.648,UP*.142,-d,paint.darkened(.15))
	Fronts.panel(self,tail+UP*.875-d*.008,s*.122,UP*.031,-d,trim)
	for j in [-1,1]:
		slab(cab+s*.857*j+UP*.776-d*.698,d*.083,UP*.02,s*.028,trim)
		slab(tail+s*.748*j+UP*.812,d*.015,UP*.132,s*.065,Color("9e2922"))
		slab(bed+s*.83*j+UP*1.048,d*1.083,UP*.024,s*.044,trim)
		Fronts.panel(self,bed+s*.865*j+UP*.805,d*.989,UP*.028,s*j,paint.darkened(.29))
		Fronts.panel(self,p+d*2.137*j+UP*.456,s*.194,UP*.055,d*j,Color("d6c6a9"))
	var load_rng=absi(hash(p))%3
	if load_rng==0:
		for k in 4:
			slab(bed+d*(k*.5-.75)+UP*.86,d*.22,UP*.18,s*.6,Color("a77a45"))
	elif load_rng==1:
		for k in 5:
			drum(bed+d*(k*.4-.8)+s*(.3 if k%2 else -.3)+UP*.68,.16,.6,[Color("3e6c9a"),Color("8a8f93"),Color("a64532")][k%3],6)
	for side in [-1,1]:
		slab(p+d*2.08*side+UP*.45,d*.05,UP*.09,s*.86,METAL)
		slab(p+d*2.1+s*.62*side+UP*.7,d*.02,UP*.07,s*.13,Color("e2d7b6"))
		for j in [-1,1]:
			Fronts.vehicle_wheel(self,p+d*1.35*side+s*.8*j+UP*.34,d,s*j)
	var col=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=Vector3(1.8,1.5,4.3)
	col.position=p+UP*.75
	col.rotation.y=atan2(d.x,d.z)
	add_child(col)

# --- Passers-by ------------------------------------------------------------------
# Residents who are not part of a conversation: shopkeepers on their chairs
# and neighbours standing in the lanes. Each is the conversation walker baked
# once into a single static mesh, so a street of them costs a few draw calls.
static var extras_meshes=[]
static var extras_material
var extras_here=0

const EXTRA_LIBRARY="res://models/people/street_extras.res"

static func bake_extras(rebuild=false):
	# tools/bake_people.gd freezes the exact outfits and poses once offline.
	# Avoid constructing eight rigs and CPU skinning on the first city visit.
	extras_meshes.clear()
	extras_material=StandardMaterial3D.new()
	extras_material.vertex_color_use_as_albedo=true
	extras_material.roughness=.9
	if not rebuild and ResourceLoader.exists(EXTRA_LIBRARY):
		var library=load(EXTRA_LIBRARY) as MeshLibrary
		if library!=null and library.get_item_list().size()==8:
			for id in library.get_item_list():
				extras_meshes.append(library.get_item_mesh(id))
			return
	# Background people: the rigged street figures, posed once (standing at
	# rest or sitting on a chair) and frozen into plain vertex-coloured
	# meshes from their low-detail copies, so a street can hold dozens.
	# gender (1 man), style (0 cap, 1 headscarf, 2 uncovered), tone, sitting
	var looks=[[1,2,0,false],[0,1,1,false],[1,0,2,false],[0,1,0,false],[1,2,1,false],[1,2,2,true],[0,1,2,true],[1,0,1,true]]
	for n in looks.size():
		var w=preload("res://walker.gd").new()
		w.npc=true
		w.crew=false
		w.variant=n+1
		w.identity.gender=looks[n][0]
		w.identity.style=looks[n][1]
		w.identity.tone=looks[n][2]
		w.carries=false
		w.seated=looks[n][3]
		w.activity="sit" if looks[n][3] else ""
		w.rebuild()
		w.pose_still("sit" if looks[n][3] else "idle")
		extras_meshes.append(w.figure.bake_static())
		w.free()

func passerby(p,facing,sitting):
	if distant or extras_here>=16: return
	if extras_meshes.is_empty(): bake_extras()
	extras_here+=1
	var pick=absi(hash(p))
	var person=MeshInstance3D.new()
	person.mesh=extras_meshes[5+pick%3] if sitting else extras_meshes[pick%5]
	person.material_override=extras_material
	person.position=p
	person.rotation.y=atan2(facing.x,facing.z)+PI
	person.scale=Vector3.ONE*(.94+.08*((pick/7)%5)/4.0)
	person.visibility_range_end=60
	add_child(person)
