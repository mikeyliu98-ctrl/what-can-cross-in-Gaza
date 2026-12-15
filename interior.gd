extends "res://architecture.gd"

# A single room exists only during a visit. The outdoor player, physics,
# streaming queue and saved coordinates stay at the entrance.
const ROOMS={
	"omari":[19.,32.,10.5],"church":[8.9,22.9,9.3],"palace":[12.,14.,6.5],
	"bath":[12.,14.,8.5],"market":[7.4,36.,6.3],"hashim":[26.,26.,6.],
	"lobby":[7.,8.,3.75],"shop":[8.,9.,3.75],"hall":[9.,12.,5.6],
	"home":[10.,12.,2.95]
}
# UNOSAT damage level of the building in wartime (0 before the war).
var damage=0
var hole=null
# People living or working in the room. Each can be spoken to (E), with
# replies chosen by number; the lines change in wartime (data/rooms.json).
static var lines_data={}
var occupants=[]
var near=-1
var speaking=-1
var lines=[]
var line=0
var options=[]
var choosing=false
var ending=false
var reading=0.
var auto_reply=true
# The city supplies a per-building, per-era dictionary from the journal.
# Each resident recalls the last subject they and the player discussed.
var memory={}
const TRAY=Vector3(1.95,1.015,12.58)
var tea
var link
var inspecting=false
var can_search=false
var lift=0.
var focus=0.
var partitions=[]
const TEAL=Color("246059")
const AZURE=Color("214163")
const RED=Color("88392d")
const IVORY=Color("f1e5cc")
var kind
var title
var width
var depth
var height
var blocked=[]
var eye
var yaw=0.
var pitch=.035
var clock=0.
var env
var reflected_view
var mirror_camera
const WATERLINE=.505
var day
var rng=RandomNumberGenerator.new()

func build(key,label,seed_value,lighting,sky,war_level=0):
	kind=key
	damage=war_level
	title=label
	rng.seed=seed_value
	day=lighting
	var size=ROOMS[key]
	width=size[0]
	depth=size[1]
	height=size[2]
	var court=kind=="hashim"
	var modern=kind in ["shop","lobby","hall","home"]
	eye=Vector3(1.84 if court else 0.,1.58,depth*.5-1.42)
	env=sky.duplicate()
	env.fog_density=.006 if kind=="bath" else .00145
	env.fog_sky_affect=.07
	env.fog_light_color=Color("e6c399") if day!=3 else Color("524335")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy=[.52,.62,.48,.32][day] if court else [.34,.42,.31,.2][day]
	# Cool bounced skylight against warmer lamps. A narrow, angled pool of
	# daylight on the floor picks out the rhythm of the windows and vaults.
	env.ambient_light_color=[Color("d4deed"),Color("cddff1"),Color("efd8cf"),Color("acb9db")][day] if not court else sky.ambient_light_color
	if not court:
		env.ambient_light_sky_contribution=0.
	if damage>0 and day==3 and not court:
		# No grid power after dark: a battery lamp is most of the light.
		env.ambient_light_energy=.07
		env.ambient_light_color=Color("b9c3d6")
	env.adjustment_contrast=1.04
	# The street's bounced light, sunlit dust and screen-space passes are
	# tuned for open air: in a closed room they turn it black under Forward+.
	# The room keeps its own reflection probe.
	env.sdfgi_enabled=false
	env.volumetric_fog_enabled=false
	env.ssr_enabled=false
	env.ssao_enabled=false
	begin()
	var wall=Color("ede0c6") if modern or key=="omari" else STONE
	if key=="home": wall=PLASTER
	var stone=0 if modern or key=="omari" else BLOCK
	box(-Y*.145,width+.55,.29,depth+.55,Color("d4c2aa"),TILE)
	if damage>=2 and kind in ["home","shop","hall"]:
		# A strike nearby brought part of the slab down.
		hole=Vector3(rng.randf_range(-width,width)*.2,0,rng.randf_range(-depth*.3,-.5))
		# Keep rubble out of the flat's two doorways and the only path
		# between the shop entrance and the keeper.
		if kind=="home": hole=Vector3(hole.x*.31,0,-.52+hole.z*.078)
		if kind=="shop": hole=Vector3(-1.78+hole.x*.09,0,-.28+hole.z*.21)
		var hw=1.8
		var hd=1.6
		var w0=width+.6
		var d0=depth+.6
		var left=hole.x-hw*.5+w0*.5
		var right=w0*.5-(hole.x+hw*.5)
		box(Vector3(-w0*.5+left*.5,height+.16,0),left,.3,d0,wall,stone)
		box(Vector3(w0*.5-right*.5,height+.16,0),right,.3,d0,wall,stone)
		var front=d0*.5-(hole.z+hd*.5)
		var back=hole.z-hd*.5+d0*.5
		box(Vector3(hole.x,height+.16,d0*.5-front*.5),hw,.3,front,wall,stone)
		box(Vector3(hole.x,height+.16,-d0*.5+back*.5),hw,.3,back,wall,stone)
	elif not court:
		box(Y*(height+.16),width+.6,.3,depth+.6,wall,stone)
	for i in [-1,1]:
		var longwall=X*i*(width*.5+.15)
		var shortwall=Z*i*(depth*.5+.15)
		box(longwall+Y*height*.5,.3,height,depth,wall,stone)
		box(shortwall+Y*height*.5,width+.6,height,.3,wall,stone)
		for y in [.11,1.18,height-.36]:
			box(longwall+Y*y,.46,.13,depth,SHALE if y<.5 else TRIM)
			box(shortwall+Y*y,width,.13,.46,SHALE if y<.5 else TRIM)
		if kind not in ["market","bath","hashim"]:
			var n=maxi(2,roundi(depth/5.))
			for j in n:
				var p=longwall-X*i*.15+Z*depth*((j+.5)/n-.5)
				window(p+Y*minf(height*.53,4.4),1.18,1.54,Z*i,not modern,true)
	if key=="home":
		# Sheet-steel street door of the stairwell, painted and worn.
		box(Z*(depth*.5+.02)+Y*1.05,1.1,2.1,.06,[TEAL,AZURE,Color("6b6f6c")][rng.randi()%3],BRASS)
		box(Z*(depth*.5-.02)+Y*2.4,1.5,.5,.04,IRON,BRASS)
	else:
		portal(Z*depth*.5,1.04,2.1,false,-X)
	match key:
		"omari","hall": prayer_hall()
		"church": church()
		"palace": gallery()
		"bath": bath()
		"market": market()
		"hashim": courtyard()
		"shop": shop()
		"lobby": lobby()
		"home": home()
	local_details()
	cast(key)
	if damage>0:
		match key:
			"home": war_home(damage)
			"shop": war_shop(damage)
			"hall":
				war_room(damage)
				sheltering(damage)
			_: war_room(damage)
	var architecture=bake()
	architecture.material_override=finish.duplicate()
	architecture.material_override.set_shader_parameter("room_size",Vector3(width,height,depth))
	if damage>0: architecture.material_override.set_shader_parameter("scorched",true)
	light_room(modern,court)
	if key=="market":
		display_cases(architecture.material_override)
		tea_service()
	if key=="bath": build_reflection(architecture)
	if day!=3 and not court: daylight_pools()
	contact_shadows()
	preload("res://illumination.gd").capture(self,Y*height*.43,Vector3(width+.6,height+1.,depth+.6),env,not court)

func light_room(modern,court):
	if court:
		var sun=DirectionalLight3D.new()
		sun.rotation_degrees=[Vector3(-36,110,0),Vector3(-67,5,0),Vector3(-18,-92,0),Vector3(-42,160,0)][day]
		sun.light_energy=[.95,1.12,.8,.21][day]
		sun.light_color=[Color("ffdda5"),Color("fff1dc"),Color("ffa268"),Color("b1cdf7")][day]
		sun.shadow_enabled=true
		sun.directional_shadow_max_distance=47.
		add_child(sun)
		return
	var count=3 if depth>20 else 2
	if damage>0:
		# No grid power: a battery lamp after dark, daylight from the windows.
		var lamp_light=OmniLight3D.new()
		lamp_light.position=Vector3(-3.2,.5,.8)
		lamp_light.omni_range=5.5
		lamp_light.light_energy=.9 if day==3 else .25
		lamp_light.light_color=Color("f4f0e6")
		add_child(lamp_light)
		count=0
	for j in count:
		var p=Vector3(0,minf(height*.57,4.15),depth*((j+.5)/count-.5))
		if modern: p.y=height-.76
		var point=OmniLight3D.new()
		# Keep the point source clear of the geometry of the lantern itself.
		if kind=="market":
			p.x=.68 if j%2==0 else -.68
			p.y=2.93
		point.position=p
		point.omni_range=minf(15.,maxf(6.6,width*.84+depth*.16))
		point.omni_attenuation=1.36
		point.light_color=Color("ffd19b") if kind!="bath" else Color("fbdcbc")
		point.light_energy=(.86 if modern else 1.05)*(.95 if day!=3 else 1.22)
		point.light_specular=.48
		if kind=="market":
			point.light_energy*=1.43
			point.light_specular=.87
		# The window already casts a shadow by day. Reserve the high cost of
		# a six-face point shadow for one practical lamp at night.
		point.shadow_enabled=(day==3 and j==count/2 and env.glow_enabled)
		point.shadow_bias=.046
		add_child(point)
	# Cool daylight crossing the warm light of the suspended lamps.
	if day==3: return
	var windows=3 if depth>20 else 2
	for j in windows:
		var spot=SpotLight3D.new()
		var z=depth*((j+.5)/windows-.5)
		var above=kind in ["bath","market"]
		spot.position=Vector3(.32 if above else -width*.46,height*.76 if above else height*.62,z)
		spot.rotation_degrees=Vector3(-78 if above else -34,-78,0)
		spot.spot_angle=29 if above else 32
		spot.spot_range=height+width*.73
		spot.spot_attenuation=1.12
		spot.light_color=[Color("fff2d6"),Color("d7eaff"),Color("ffb176")][day]
		spot.light_energy=2.1 if not modern else 1.6
		spot.shadow_enabled=(j==windows/2 and hole==null)
		add_child(spot)

func obstacle(p,w,d):
	blocked.append(Rect2(p.x-w*.5,p.z-d*.5,w,d).grow(.31))

func walkable(p):
	if absf(p.x)>width*.5-.51 or absf(p.z)>depth*.5-.56: return false
	for rect in blocked:
		if rect.has_point(Vector2(p.x,p.z)): return false
	return true

func turn(dx,dy):
	if speaking>=0 or inspecting: return
	yaw+=dx
	pitch=clampf(pitch+dy,-1.34,1.44)

func walk(city,dt):
	if tea:
		lift=move_toward(lift,1. if inspecting else 0.,dt*2.7)
		var t=smoothstep(.0,1.,lift)
		tea.position=TRAY+Vector3(.022,.14,-.095)*t
		if inspecting:
			var view=TRAY+Vector3(-.25,.285,.10)
			var pose=Transform3D(Basis.looking_at(TRAY-view,Y),position+view)
			var k=1. if not city.shake else 1.-exp(-dt*12.)
			city.camera.transform=city.camera.transform.interpolate_with(pose,k)
			city.camera.fov=lerpf(city.camera.fov,42.,k)
			return
	turn(city.axis(KEY_LEFT,KEY_RIGHT)*dt*1.95,city.axis(KEY_UP,KEY_DOWN)*dt*1.36)
	var movement=Vector3(city.axis(KEY_D,KEY_A),0,city.axis(KEY_S,KEY_W)).normalized().rotated(Y,yaw)
	var step=Vector3.ZERO if speaking>=0 else movement*dt*(3.92 if Input.is_physical_key_pressed(KEY_SHIFT) else 2.25)
	var start=eye
	if walkable(eye+X*step.x): eye.x+=step.x
	if walkable(eye+Z*step.z): eye.z+=step.z
	if eye!=start:
		clock+=eye.distance_to(start)
		if clock>1.04:
			clock=0.
			city.foot.pitch_scale=randf_range(.85,1.03)
			city.foot.play()
	# Bring the speaker into the upper third, clear of the subtitle panel.
	# Keep control angles untouched so the camera eases back on farewell.
	var aimed_yaw=yaw
	var aimed_pitch=pitch
	var reframe=speaking>=0 and city.shake
	if reframe:
		var b=occupants[speaking].body
		var chin=(b.seat+.66 if b.seated else 1.48)*b.scale.y
		var toward=b.position+Y*chin-eye
		aimed_yaw=atan2(-toward.x,-toward.z)
		aimed_pitch=clampf(atan2(toward.y,Vector2(toward.x,toward.z).length())-.13,-1.15,.85)
	focus=lerpf(focus,1. if reframe else 0.,1.-exp(-dt*7.))
	city.camera.fov=lerpf(74.,53.,focus)
	city.camera.position=position+eye
	var pose=Basis(Y,aimed_yaw)*Basis(X,aimed_pitch)
	city.camera.basis=city.camera.basis.slerp(pose,1.-exp(-dt*9.)) if focus>.002 else pose
	tend(city.camera.global_position,-city.camera.global_basis.z,dt)
	can_search=tea!=null and speaking<0 and memory.get("link")==1 and eye.distance_to(TRAY)<1.86 and (-city.camera.basis.z).dot(eye.direction_to(TRAY))>.68
	if mirror_camera:
		var reflect_y=Basis(X,-Y,Z)
		var orientation=reflect_y*city.camera.basis*reflect_y
		var reflected=Transform3D(orientation,reflect_y*eye+Y*(2.*WATERLINE))
		if not reflected.is_equal_approx(mirror_camera.transform):
			mirror_camera.fov=city.camera.fov
			mirror_camera.transform=reflected
			reflected_view.render_target_update_mode=SubViewport.UPDATE_ONCE

func pier(p,h,r=.34):
	column(p,h,r,IVORY)
	obstacle(p,r*2.7,r*2.7)
	partitions.append(AABB(p-Vector3(r,0.,r),Vector3(r*2.,h,r*2.)))

# Intersect two barrel vaults. Their seam follows the diagonals of each bay.
func vault_point(p,span,length_z,rise,x,z):
	var t=minf(absf(x),absf(z))
	return p+Vector3(x*span*.5,rise*sqrt(maxf(0,1.-t*t)),z*length_z*.5)

func vault(p,span,length_z,rise,tint):
	for x in range(-6,6):
		for z in range(-6,6):
			var a=vault_point(p,span,length_z,rise,x/6.,z/6.)
			var b=vault_point(p,span,length_z,rise,(x+1)/6.,z/6.)
			var c=vault_point(p,span,length_z,rise,(x+1)/6.,(z+1)/6.)
			var d=vault_point(p,span,length_z,rise,x/6.,(z+1)/6.)
			face(a,d,c,b,tint)
	for i in [-1,1]:
		for j in [-1,1]:
			var last=p+Y*rise
			for n in range(1,11):
				var t=sin(n*PI/20)
				var q=vault_point(p,span,length_z,rise,i*t,j*t)
				beam(last,q,.124,TRIM)
				last=q

func chandelier(p,drop,r):
	var hub=p-Y*drop
	beam(p,hub,.047,GOLD,BRASS)
	drum(hub-Y*.26,.27,.39,GOLD,BRASS,12,.14)
	for i in 12:
		var a=hub+Z.rotated(Y,i*PI/6.)*r
		var b=hub+Z.rotated(Y,(i+1)*PI/6.)*r
		beam(a,b,.088,GOLD,BRASS)
		if i%3==0:
			beam(a,hub,.052,GOLD,BRASS)
			beam(a,hub+Y*1.48,.022,GOLD,BRASS)
		drum(a,.073,.22,Color("ffde9f"),LIGHT,8,.12)
		drum(a-Y*.12,.063,.12,GOLD,BRASS,8,.136)
		drum(a-Y*.28,.04,.16,IVORY,MARBLE,6,.062)

func prayer_hall():
	var grand=kind=="omari"
	var count=5 if grand else 2
	var carpet=Color("883e33") if grand else TEAL
	box(Y*.022,width-.75,.044,depth-.8,carpet,CARPET)
	for s in [-1,1]:
		box(X*s*(width*.5-.56)+Y*.052,.33,.02,depth-.87,TEAL,INLAY)
		box(Z*s*(depth*.5-.62)+Y*.052,width-1.12,.02,.36,TEAL,INLAY)
	var span=depth/count
	if grand:
		for j in range(count+1):
			var p=Z*(j*span-depth*.5)
			for s in [-1,1]:
				var foot=p+X*3.35*s
				pier(foot,5.08,.51)
				for k in [-1,1]: column(foot+X*.56*k,5.04,.205)
				if j<count:
					arch(foot+Z*span*.5+Y*5.08+X*s*.29,2.84,3.54,.48,.63,IVORY,-Z*s)
					vault(foot+Z*span*.5+X*3.07*s+Y*5.08,6.14,span,3.53,TRIM)
			arch(p+Y*5.08+Z*.26,3.04,4.45,.46,.51,IVORY)
			if j<count:
				vault(p+Z*span*.5+Y*5.08,6.7,span,4.48,IVORY)
				chandelier(p+Z*span*.5+Y*9.52,4.73,1.29)
	else:
		for i in [-1,1]: chandelier(Y*height+Z*i*2.7,2.24,1.04)
	var q=-Z*depth*.5
	box(q+Y*2.32+Z*.1,4.45,4.7,.24,TEAL,INLAY)
	box(q+Y*1.39+Z*.26,2.26,2.82,.16,SHALE,BLOCK)
	arch(q+Y*2.77+Z*.45,1.15,1.29,.29,.26,TRIM,X,SHALE,true)
	for j in [-1,1]: column(q+X*1.34*j+Z*.45,2.77,.17)
	for j in 6:
		var h=.23*(j+1)
		box(q+Vector3(3.21,h*.5,2.6-j*.37),1.21,h,.38,WOOD,TIMBER)
	for s in [-1,1]:
		beam(q+Vector3(3.21+.53*s,.95,2.72),q+Vector3(3.21+.53*s,2.26,.66),.09,WOOD,TIMBER)
	obstacle(q,4.43,1.19)
	obstacle(q+Vector3(3.21,0,1.55),1.33,2.55)

func church():
	var apse=Vector3(0,0,-depth*.5+3.)
	# Curved sanctuary and a half dome behind the carved timber screen.
	for i in 16:
		var a=-Z.rotated(Y,(i-8)*PI/16.)
		var b=-Z.rotated(Y,(i-7)*PI/16.)
		face(apse+a*3.,apse+a*3.+Y*5.,apse+b*3.+Y*5.,apse+b*3.,TRIM,BLOCK)
		for j in 8:
			var lat=j*PI/16.
			var lat2=(j+1)*PI/16.
			var p=apse+Y*(5.+3.*sin(lat))
			var q=apse+Y*(5.+3.*sin(lat2))
			face(p+a*3.*cos(lat),q+a*3.*cos(lat2),q+b*3.*cos(lat2),p+b*3.*cos(lat),AZURE,INLAY)
	for j in 3:
		var p=apse+Z*(j*9.+1.)
		arch(p+Y*4.27+Z*.19,4.08,4.28,.35,.46,TRIM,X,null,false,0,.14)
		for i in [-1,1]:
			pier(p+X*4.11*i,4.27,.33)
		if j<2:
			vault(p+Z*4.5+Y*4.27,8.9,9.,4.28,AZURE)
			chandelier(p+Z*4.5+Y*8.46,4.32,1.36)
	var screen=apse+Z*.86
	box(screen+Y*2.,8.74,4.,.23,WOOD,TIMBER)
	for j in range(-3,4):
		var p=screen+X*1.18*j+Z*.18
		box(p+Y*1.95,.99,3.41,.13,GOLD,INLAY)
		box(p+Y*1.77,.82,2.95,.16,RED if j==0 else AZURE,INLAY)
		arch(p+Y*3.1+Z*.16,.41,.54,.11,.11,GOLD,X,WOOD,false,BRASS)
		for i in [-1,1]: column(p+X*.51*i+Z*.12,3.06,.062,GOLD)
	box(screen+Y*4.05,8.76,.29,.52,GOLD,BRASS)
	box(screen+Y*4.98,.17,1.77,.16,GOLD,BRASS)
	box(screen+Y*5.21,1.2,.17,.16,GOLD,BRASS)
	obstacle(screen-Z*2.,width,4.82)
	box(Y*.022+Z*1.74,2.28,.045,18.3,RED,CARPET)
	for i in [-1,1]:
		for j in 7:
			var p=Vector3(i*2.79,0,j*1.92-3.74)
			box(p+Y*.49,2.24,.12,.48,WOOD,TIMBER)
			box(p+Y*.8+Z*.24,2.24,.57,.11,WOOD,TIMBER)
			for s in [-1,1]: box(p+Y*.28+X*.96*s,.14,.56,.45,WOOD,TIMBER)
			obstacle(p,2.28,.62)

func vessel(p,r,h,color):
	var prev=0.
	var rad=r*.63
	for pair in [[.08,.67],[.35,1.],[.63,.93],[.8,.51],[.92,.47],[1.,.55]]:
		drum(p+Y*prev,rad,h*pair[0]-prev,color,0,14,r*pair[1])
		prev=h*pair[0]
		rad=r*pair[1]
	drum(p+Y*h,r*.395,.006,DARK,0,14)
	drum(p+Y*h*.57,r*.963,h*.05,SHALE,0,14,r*.956,false)

func gallery():
	var accent=Color("ad6443")
	for i in [-1,1]:
		var aisle=X*i*3.
		for j in [-1,1]:
			var p=aisle+Z*j*3.5
			vault(p+Y*3.37,6.,7.,2.95,STONE)
			lamp(p+Y*6.28,3.05)
			var plinth=p+X*i*.4
			box(plinth+Y*.48,2.1,.96,1.62,WOOD,TIMBER)
			box(plinth+Y,2.24,.14,1.74,IVORY,MARBLE)
			obstacle(plinth,2.34,1.83)
			vessel(plinth+Y*1.07,.34,.92,accent if j==1 else Color("89583b"))
			for k in [-1,1]:
				vessel(plinth+Y*1.07+X*.66*k,.19,.42,TRIM if i==1 else TEAL)
				box(plinth+Y*1.09+Z*.56*k,.41,.035,.23,TRIM)
		pier(aisle*.65,3.58)
		for j in [-1,1]:
			arch(X*i*1.95+Z*j*3.46+Y*3.58,3.23,2.45,.31,.52,TRIM,-Z*i,null,true)
	arch(Y*3.58+Z*.31,1.72,2.16,.33,.62,TRIM,X,null,true)
	var end=-Z*(depth*.5-.4)
	for j in 3:
		var rack=end+Y*(.64+j*.95)
		box(rack,8.5,.1,.76,WOOD,TIMBER)
		for i in 9:
			vessel(rack+X*(i-4)*.88+Y*.05,.16+rng.randf()*.12,.34+rng.randf()*.46,[TEAL,accent,IVORY][(i+j)%3])
	obstacle(end,8.5,.94)
	box(Y*.014,2.33,.03,depth-1.,RED,CARPET)

func bath():
	# Polygonal drum, concentric lights and a low octagonal basin.
	var center=Y*4.38
	drum(center,5.77,.46,TRIM,MARBLE,24,5.77,false)
	dome(center+Y*.45,5.77,3.6,STONE,BLOCK,32)
	for k in range(1,5):
		var angle=k*.288
		var radius=5.77*sin(angle)
		for i in k*7:
			var n=Z.rotated(Y,TAU*i/(k*7)+k*.2)
			var p=center+n*radius+Y*(.45+3.6*cos(angle))
			var up=(n*radius*.11+Y*cos(angle)).normalized()
			var tangent=Y.cross(n)
			var axis=tangent.cross(up)
			solid(p-up*.11,tangent*.146,up*.036,axis*.146,SHALE)
			solid(p-up*.16,tangent*.113,up*.025,axis*.113,IVORY,DAYLIGHT)
	for i in [-1,1]:
		for j in [-1,1]:
			pier(Vector3(i*4.01,0,j*4.1),2.6,.33)
		arch(Z*4.1*i+Y*2.6,3.82,1.85,.32,.4,TRIM,X*i,null,true,0,.03)
		arch(X*4.01*i+Y*2.6,3.86,1.85,.32,.4,TRIM,-Z*i,null,true,0,.03)
		for j in range(-2,3):
			var p=X*i*5.45+Z*j*2.09
			box(p+Y*.36,.98,.69,1.96,TRIM,MARBLE)
			drum(p+Y*.71,.39,.18,IVORY,MARBLE,12,.46)
			drum(p+Y*.89,.371,.008,TEAL,WATER,12)
			beam(p+Vector3(i*.5,1.24,0),p+Y*1.24,.052,GOLD,BRASS)
			beam(p+Y*1.24,p+Y*1.13,.052,GOLD,BRASS)
		obstacle(X*i*5.45,1.03,10.48)
		for j in [-1,1]:
			lamp(X*i*3.4+Z*j*3.5+Y*4.56,1.57)
	drum(Vector3.ZERO,2.71,.19,TRIM,MARBLE,8)
	drum(Y*.19,2.46,.21,TEAL,INLAY,8)
	drum(Y*.4,2.52,.092,IVORY,MARBLE,8)
	obstacle(Vector3.ZERO,4.96,4.96)
	for j in 3: box(-Z*6.54+Y*(.15+j*.29),10.,.28,1.43-j*.42,TRIM,MARBLE)
	obstacle(-Z*6.54,10.,1.43)

func jewellery(p,style,facing):
	# Vary the displays between necklace busts, bracelet rolls and ring trays.
	var velvet=Color("2d2429") if style%2 else Color("37403b")
	if style==0:
		box(p+Y*.046,.31,.09,.46,WOOD,TIMBER)
		box(p+Y*.093,.28,.015,.43,velvet)
		for j in 3:
			for k in [-1,1]:
				var ring=p+Vector3(.058*k,.104,(j-1)*.119)
				drum(ring,.039,.028,GOLD,BRASS,8,.039,false)
				drum(ring+X*.032,.017,.041,TRIM,BRASS,6)
	elif style==1:
		box(p+Y*.041,.31,.082,.39,velvet)
		drum(p+Y*.08,.088,.32,velvet,0,10)
		for j in 5:
			drum(p+Y*(.109+j*.054),.1,.031 if j%2 else .018,GOLD,BRASS,10,.1,false)
	else:
		drum(p,.175,.094,velvet,0,12,.161)
		drum(p+Y*.094,.161,.21,velvet,0,12,.076)
		drum(p+Y*.304,.076,.064,velvet,0,12)
		var gold=GOLD if style==2 else Color("eed59b")
		var last
		for j in range(13):
			var t=(j-6)/6.
			var q=p+Vector3(-facing*(.175-.092*t*t),.105+.185*t*t,.093*t)
			if j>0: beam(last,q,.014,gold,BRASS)
			last=q
		drum(p+Vector3(-facing*.181,.073,0),.039,.056,gold,BRASS,8,.026)

func market():
	for j in range(10):
		var z=4.*j-18.
		var p=Z*z
		arch(p+Y*2.66+Z*.25,2.43,2.91,.37,.45,TRIM)
		for s in [-1,1]:
			var post=p+X*s*2.65
			pier(post,2.66,.25)
			if j==9: continue
			var stall=post+Z*2.
			arch(stall+Y*2.66-X*.12*s,1.76,1.5,.27,.39,STONE,-Z*s)
			box(stall+Y*1.6+X*.88*s,.16,3.2,3.6,WOOD,TIMBER)
			for k in 3:
				var ledge=stall+Y*(.93+k*.5)+X*(.5 if k else -.07)*s
				box(ledge,.85 if k==0 else .44,.081,3.58,WOOD,TIMBER)
				if k==0: box(ledge-Y*.45,.8,.93,3.46,TEAL if j%2==0 else RED,INLAY)
			for k in [-1,1]:
				var rail=stall+Z*k*1.67-X*.46*s
				box(rail+Y*1.19,.037,.41,.035,GOLD,BRASS)
			box(stall+Y*1.4-X*.46*s,.041,.045,3.39,GOLD,BRASS)
			box(stall+Y*2.88+X*.74*s,.17,.39,3.25,TEAL if j%2 else AZURE,INLAY)
			lamp(stall+Y*3.72,1.16)
		if j==9: continue
		var center=p+Z*2.
		vault(center+Y*2.66,5.3,4.,3.,STONE)
		box(center+Y*5.43,.93,.12,1.04,IVORY,DAYLIGHT)
		lamp(center+Y*5.35,1.65)
	for s in [-1,1]: obstacle(X*s*2.99,1.84,depth)
	portal(-Z*18.,1.77,2.43,true)

func courtyard():
	for j in 4:
		var n=Z.rotated(Y,j*PI*.5)
		var side=Y.cross(n)
		var span=4.47
		for i in 5:
			var p=n*8.94+side*(i-2)*span
			if i<4: pier(p,3.1,.28)
			if i==4: continue
			var crown=p+Y*3.1+side*span*.5
			arch(crown,2.06,2.14,.36,.56,TRIM,side,null,false,0,.2,TRIM)
			var roof=crown+n*2.08+Y*2.36
			solid(roof,side*2.25,Y*.21,n*2.56,TRIM)
			dome(roof+Y*.18,2.15,1.81,TRIM)
			lamp(roof,1.87)
			window(n*12.98+side*(i-1.5)*span+Y*2.22,1.63,2.38,-side)
		box(n*10.91+side*10.91+Y*5.51,4.4,.42,4.4,TRIM)
		dome(n*10.91+side*10.91+Y*5.69,2.12,1.84,TRIM)
		for offset in [7.6,8.03]:
			solid(n*offset+Y*.014,side*offset,Y*.014,n*.072,SHALE,TILE)
	portal(-Z*13.,1.65,2.75,true)
	for j in [-1,1]:
		var p=Vector3(j*6.8,0,-6.8)
		drum(p,.66,.57,WOOD,0,12,.84)
		var tree=MeshInstance3D.new()
		tree.mesh=preload("res://grove.gd").new().build(false)
		tree.position=p+Y*.41
		add_child(tree)
		obstacle(p,1.48,1.48)

# Shares the exterior board's hash in block.gd. Each trade has a different
# counter, shop fittings and a keeper. Only the current room is built.
const SHOP_COLOURS=[Color("94412b"),AZURE,Color("526548"),TEAL,Color("593046"),Color("345150")]
const BOOKS=[RED,AZURE,TEAL,Color("bb8537"),Color("67644b"),IVORY]
var trade=0
var parcel
var current_talk

func shop():
	if lines_data.is_empty(): load_lines()
	trade=posmod(rng.seed,6)
	var label=preload("res://city_fronts.gd").SHOP_LABELS[trade]
	title=lines_data.shops[trade].title
	var trim=SHOP_COLOURS[trade]
	plaque(label,Vector3(0,2.86,-4.33),3.12)
	trade_wall(trim)
	for side in [-1,1]:
		var base=X*side*3.47
		# Low displays leave the windows and their light wells clear.
		for j in range(-2,3):
			var stand=base+Z*j*1.52
			var levels=2 if abs(j)==1 or trade==2 else (5 if trade==1 else 4)
			var spacing=.46 if trade==1 else .54
			var tall=.23+levels*spacing
			box(stand+Y*.13,.94,.26,1.485,trim,TIMBER)
			box(stand+X*side*.424+Y*tall*.5,.062,tall,1.49,WOOD,TIMBER)
			for s in [-1,1]:
				box(stand+Z*.736*s+Y*tall*.5,.94,tall,.044,WOOD,TIMBER)
			for k in levels+1:
				var p=stand+Y*(.21+k*spacing)
				box(p,.955,.047,1.49,WOOD.lightened(.13),TIMBER)
				box(p-X*side*.48,.023,.05,1.46,trim)
				if k==levels: continue
				if damage>0 and (trade in [0,3] or rng.randf()<.76): continue
				var shelf=p+Y*.025-X*side*.19
				stock(shelf,side,k,j)
			if not damage and abs(j)==1:
				var top=stand+Y*(tall+.006)
				if j==1: planter(top,.44,side==1)
				else: vessel(top,.106,.29,AZURE)
		obstacle(base,.98,7.6)
		lamp(Y*height+Z*side*2.,.38)
		box(Vector3(side*3.79,3.21,0),.35,.17,8.94,trim,TIMBER)
		for j in [-1,0,1]:
			box(Vector3(side*3.73,3.01,j*3.92),.45,.23,.15,WOOD,TIMBER)
	# Paneled service counter and an inset marble top. Keep the centre
	# clear so the keeper and anyone on the other side can see one another.
	var counter=-Z*2.37
	box(counter+Y*.48,4.2,.96,1.06,trim,TIMBER)
	box(counter+Y*.98,4.33,.092,1.2,IVORY,MARBLE)
	for j in 5:
		var front=counter+Vector3((j-2)*.814,.5,.544)
		box(front,.752,.737,.038,WOOD,TIMBER)
		box(front+Z*.021,.685,.657,.042,trim)
		box(front+Z*.05,.326,.32,.017,TRIM,INLAY)
	obstacle(counter,4.33,1.22)
	var top=counter+Y*1.029
	var display=top-X*1.34
	match trade:
		0:
			# A masonry oven, flat wooden paddle and trays of sesame bread.
			var oven=Vector3(-1.91,0,-3.93)
			box(oven+Y*.64,1.75,1.28,1.09,Color("ad6d43"),BLOCK)
			dome(oven+Y*1.28,.866,.78,Color("b67c56"),BLOCK,14)
			drum(oven+Y*1.97,.183,height-1.94,IRON,BRASS,10)
			box(oven+Vector3(0,1.14,.635),1.46,.11,.68,TRIM,MARBLE)
			var mouth=oven+Vector3(0,1.23,.89)
			arch(mouth,.56,.52,.127,.23,STONE,X,DARK,false,BLOCK,0.)
			box(mouth-Y*.038,1.12,.08,.063,DARK)
			if not damage:
				for i in 8:
					drum(mouth+Vector3((i-3.5)*.117,-.027,.007),.078,.081+.062*sin(i*1.41),Color("ff782e"),LIGHT,7,.009)
			obstacle(oven,1.78,1.75)
			box(Vector3(-2.872,1.65,-3.48),.19,.41,.054,WOOD,TIMBER)
			beam(Vector3(-2.872,.01,-3.48),Vector3(-2.872,1.56,-3.48),.058,WOOD,TIMBER)
			bread_tray(display)
		1:
			# A notebook left open at the till with a pencil across the fold.
			open_book(display)
			pen_cup(display+X*.51)
		2:
			# Beam scale with a shallow metal pan and a brass weight set.
			box(display+Y*.055,.64,.11,.52,TEAL,BRASS)
			drum(display+Y*.11,.117,.26,IRON,BRASS,12,.091)
			drum(display+Y*.37,.12,.08,IVORY,BRASS,16,.339)
			mint_glass(top+Vector3(1.793,0,-.223))
			if not damage:
				for k in 5:
					var v=Vector3(.18,0,0).rotated(Y,TAU*k/5.)
					dome(display+v+Y*.45,.09,.143,Color("e5992d"),0,7)
			for k in 3:
				var weight=display+X*(.43+.146*k)
				drum(weight,.076,.081+k*.04,GOLD,BRASS,8,.058)
				drum(weight+Y*(.081+k*.04),.038,.052,IRON,BRASS,8)
		3:
			# Large shallow copper pan of knafeh and a second nested pan.
			drum(display,.42,.074,Color("bb7248"),BRASS,28,.47)
			if not damage:
				drum(display+Y*.074,.449,.037,Color("cc8838"),0,28)
				for j in 41:
					var at=display+Z.rotated(Y,j*2.4)*sqrt(j)*.056+Y*.112
					box(at,.036,.012,.017,Color("797a3b"))
			else: drum(display+Y*.075,.311,.049,Color("bb7248"),BRASS,20,.36)
		4:
			# Enamel sewing machine with flywheel, needle bar and thread.
			box(display+Y*.044,.714,.088,.43,IRON,BRASS)
			box(display+Vector3(-.259,.252,0),.159,.376,.27,TEAL,BRASS)
			box(display+Vector3(-.017,.438,0),.621,.144,.247,TEAL,BRASS)
			box(display+Vector3(.247,.337,0),.127,.251,.189,TEAL,BRASS)
			beam(display+Vector3(.247,.24,0),display+Vector3(.247,.112,0),.015,IRON,BRASS)
			box(display+Vector3(.341,.101,.01),.31,.016,.287,RED,CARPET)
			for k in 3: spool(display+Vector3(.65+k*.145,0,-.045),BOOKS[k])
			spool(display+Vector3(-.13,.51,0),RED)
			sewing_scissors(display+Vector3(.688,0,.198))
			for k in 12:
				var a=Y.rotated(X,k*PI/6.)*.115
				var wheel=display+Vector3(-.374,.402,0)
				beam(wheel+a,wheel+a.rotated(X,PI/6.),.022,GOLD,BRASS)
				if k%3==0: beam(wheel,wheel+a,.014,IRON,BRASS)
		5:
			box(display+Y*.174,.58,.348,.439,IRON,BRASS)
			box(display+Vector3(.0,.234,.226),.412,.124,.019,GLASS,PANE)
			for i in 3:
				box(display+Vector3(0,.15*i,-.023),.667,.021,.5,TEAL,BRASS)
			pen_cup(display+X*.54)
			if not damage:
				open_book(top+Vector3(.657,.022,-.272))
				mint_glass(top+Vector3(1.793,0,-.223))
	if not damage:
		# Face-out displays form a second aisle opposite the customer.
		var island=Vector3(1.47,0,1.25)
		box(island+Y*.415,1.14,.83,1.65,trim,TIMBER)
		box(island+Y*.832,1.22,.065,1.74,WOOD,TIMBER)
		obstacle(island,1.23,1.74)
		for j in [-1,1]:
			stock(island+Y*.868+X*.286*j,j,1,1)
			box(island+Vector3(.584*j,.9,0),.058,.102,1.73,WOOD,TIMBER)
			box(island+Vector3(0,.9,.832*j),1.14,.102,.056,WOOD,TIMBER)
		wrapped_order(top+Vector3(1.25,0,.24))
	else:
		var notebook=top+X*1.4
		box(notebook,.41,.054,.31,TEAL)
		box(notebook+Y*.033,.37,.021,.286,IVORY)
		beam(notebook+Vector3(0,.056,-.08),notebook+Vector3(.146,.056,.087),.019,IRON)

func trade_wall(trim):
	# A work wall behind the counter and, where there's no oven, a
	# noticeboard. The clear space between them frames the shopkeeper.
	if trade!=0:
		var board=Vector3(-1.91,1.795,-4.38)
		box(board,1.33,1.14,.084,WOOD,TIMBER)
		box(board+Z*.047,1.24,1.05,.019,Color("a98157"))
		for i in 4:
			var at=board+Vector3((i-1.5)*.255,.4-.057*(i%3),.067+i*.008)
			box(at-Y*.267,.303,.554,.009,IVORY.darkened(.055*(i%3)))
			box(at-Y*.121+Z*.005,.244,.124,.009,BOOKS[i])
			for j in 4: box(at-Y*(.228+j*.046)+Z*.005,.217-j*.022,.012,.007,IRON)
			box(at-Y*.044+Z*.008,.028,.026,.018,RED)
	var rail=Vector3(1.95,2.247,-4.24)
	for s in [-1,1]:
		box(rail+Vector3(.658*s,-.056,-.12),.065,.194,.278,WOOD,TIMBER)
	box(rail,1.64,.064,.073,GOLD,BRASS)
	box(rail-Y*1.064,1.66,.073,.51,WOOD,TIMBER)
	for i in 3:
		var hook=rail+X*(i-1)*.477+Z*.045
		var tint=BOOKS[(i+trade)%6]
		if trade==4:
			# Lengths of cloth folded over a rail with tasseled edges.
			var drop=.78+.12*sin(2.4*i)
			for k in 6:
				var p=hook+X*(k-2.5)*.061+Z*.016*(k%2)
				box(p-Y*(drop*.5-.036),.063,drop,.034,tint.lightened(.065*(k%2)),CARPET)
				box(p-Y*(drop-.127)+Z*.021,.062,.047,.011,GOLD,INLAY)
				beam(p-Y*(drop-.05),p-Y*(drop+.028),.02,tint)
		else:
			# Hanging bags and stacks of paper for wrapping purchases.
			var bag=hook-Y*(.42+.04*i)
			for s in [-1,1]:
				beam(hook,bag+Vector3(s*.088,.21,0),.014,TRIM)
			box(bag,.285,.443,.111,TRIM.darkened(.045*(i%3)))
			box(bag+Z*.058,.21,.214,.009,trim,INLAY)
			var pile=hook-Y*1.
			for k in (i+2):
				box(pile+X*.017*sin(k*7.)+Y*.055*k,.397,.054,.299,IVORY if k%2 else tint)

func stock(at,side,k,j):
	# A single batch for the whole shop, including the small stock.
	var count=[4,12,5,4,5,6][trade]
	for m in count:
		if rng.randf()<(.61 if damage else .075): continue
		var p=at+Z*((m-(count-1)*.5)*1.334/count)+X*rng.randf_range(-.033,.033)
		var tone=BOOKS[posmod(m+2*k+j+side,BOOKS.size())].darkened(rng.randf_range(.0,.11))
		match trade:
			0:
				for fold in rng.randi_range(1,4):
					var loaf=p+Y*.059*fold+X*rng.randf_range(-.023,.023)
					drum(loaf,.15,.046,Color("ca8940"),0,9,.145,false)
					drum(loaf+Y*.046,.145,.013,Color("e4b464"),0,9,.083)
			1:
				var h=rng.randf_range(.248,.382)
				box(p+Y*h*.5,.285,h,.102,tone,TIMBER)
				box(p+Y*(h-.066),.296,.016,.08,TRIM)
				box(p+Y*(h-.111),.296,.013,.08,IVORY)
			2:
				var colour=[Color("ae3924"),Color("728845"),Color("d48526"),Color("dca140")][posmod(k+j+side,4)]
				for n in ([1] if damage else [-1,1]):
					var item=p+X*n*.113+Z*rng.randf_range(-.021,.021)
					colour=colour.lerp(GOLD,rng.randf_range(-.1,.19))
					drum(item,.063,.099,colour,0,7,.111,false)
					drum(item+Y*.099,.111,.087,colour,0,7,.064)
					box(item+Y*.195,.024,.029,.016,Color("56602a"))
			3:
				box(p+Y*.021,.382,.042,.298,GOLD,BRASS)
				for n in rng.randi_range(3,6):
					var item=p+X*((n%3)-1)*.12+Z*(-.067 if n<3 else .067)
					drum(item+Y*.044,.054,.058,Color("d6a863"),0,7,.036)
					box(item+Y*.104,.027,.008,.02,Color("875631"))
			4:
				if k%2==0:
					drum(p,.112,.44,tone,CARPET,12)
					drum(p+Y*.44,.054,.026,WOOD,TIMBER,8)
				else:
					for fold in rng.randi_range(2,5):
						box(p+Y*(.044+.087*fold),.412,.078,.247,BOOKS[(m+fold)%6],CARPET)
			5:
				if k<2:
					drum(p,.091,.224,tone,0,8)
					drum(p+Y*.069,.094,.087,IVORY,0,8)
					drum(p+Y*.222,.092,.008,IRON,BRASS,8)
				else:
					box(p+Y*.17,.32,.34,.188,tone)
					box(p+Y*.103,.33,.083,.194,IVORY)

func bread_tray(at):
	box(at+Y*.021,.94,.042,.716,WOOD,TIMBER)
	if damage: return
	for s in [-1,1]:
		var centre=at+Y*.091+X*s*.217
		for i in 12:
			var dir=X.rotated(Y,i*PI/6.)
			solid(centre+dir*.145,dir*.055,Y*.047,dir.cross(Y)*.05,Color("ce8e40"))
			box(centre+dir*.145+Y*.052,.024,.01,.014,IVORY)

func mint_glass(base):
	drum(base,.067,.175,Color("79a39a"),PANE,9,.078)
	for i in (1 if damage else 4):
		var right=X.rotated(Y,1.71*i)
		var up=base+Y*.165
		var sprig=right*.059+Y*(.184+.042*sin(i))
		beam(up,up+sprig,.008,Color("47512f"))
		for j in 4:
			var leaf=up+sprig*(.46+.158*j)
			var axis=right.rotated(Y,.95*j)*.049+Y*.018
			for s in [-1,1]:
				var v=Vector3(axis.x*s,axis.y,axis.z*s)
				var w=v.cross(Y)*.421
				face(leaf,leaf+v+w,leaf+v*1.72,leaf+v-w,Color("61733b"))
				face(leaf,leaf+v-w,leaf+v*1.72,leaf+v+w,Color("89984a"))

func sewing_scissors(base):
	for i in 2:
		var tint=RED if i else TEAL
		var pivot=base+Vector3(i*.077,.012,.139*i)
		for s in [-1,1]:
			var ring=pivot+Vector3(-.125,0,.042*s)
			for k in 8:
				var v=X.rotated(Y,k*PI*.25)*.033
				beam(ring+v,ring+v.rotated(Y,PI*.25),.014,tint)
			beam(ring+X*.023,pivot,.014,IRON,BRASS)
			beam(pivot,pivot+Vector3(.158,0,-.013*s),.016,IVORY,BRASS)
		drum(pivot+Y*.009,.019,.009,GOLD,BRASS,8)

func open_book(at):
	box(at,.7,.033,.46,AZURE,TIMBER)
	for s in [-1,1]:
		var sheet=at+X*.167*s+Y*.038
		box(sheet,.321,.071,.427,IVORY)
		for k in 6: box(sheet+Y*.037+Z*(k-2.5)*.053,.237,.002,.006,Color("778c8f"))
	beam(at+Vector3(-.25,.093,.069),at+Vector3(.013,.093,-.064),.016,GOLD)

func pen_cup(at):
	drum(at,.079,.13,TEAL,0,10)
	for j in 5:
		var v=X.rotated(Y,j*TAU/5.)
		beam(at+Y*.124+v*.039,at+Y*(.22+.013*j)+v*.065,.018,BOOKS[j])

func spool(at,tone):
	for h in [.007,.132]: drum(at+Y*h,.054,.013,WOOD,TIMBER,8)
	drum(at+Y*.016,.049,.119,tone,0,9)

func wrapped_order(at):
	# A single movable mesh, visible only while the order awaits pickup.
	parcel=preload("res://architecture.gd").new()
	parcel.begin()
	var size=[.23,.096,.335,.16,.177,.114][trade]
	parcel.box(Y*size*.5,.545,size,.388,Color("bc915d"))
	parcel.box(Y*size*.5,.555,size+.008,.026,SHOP_COLOURS[trade])
	parcel.box(Y*size*.5,.034,size+.009,.398,SHOP_COLOURS[trade])
	parcel.box(Vector3(.141,size+.007,.093),.154,.012,.087,IVORY)
	parcel.bake()
	parcel.position=at
	parcel.visible=memory.get("order",0)==2
	add_child(parcel)

func lobby():
	var color=[TEAL,AZURE,RED][rng.randi()%3]
	for i in [-1,1]:
		var p=X*i*2.97
		box(p+Y*.28,.83,.56,3.94,WOOD,TIMBER)
		box(p+Y*.59,.87,.19,3.86,color,CARPET)
		box(p+Y*.89+X*i*.34,.17,.81,3.96,color,CARPET)
		obstacle(p,.89,4.02)
		for j in [-1,1]:
			var pot=p+Z*j*2.66
			planter(pot,.84,j==1)
			obstacle(pot,.73,.73)
		for j in 3:
			box(Vector3(i*(1.55+j*.62),1.46,-3.78),.54,.48,.26,IRON,BRASS)
			box(Vector3(i*(1.55+j*.62),1.58,-3.63),.39,.06,.02,IVORY)
	box(Y*.025,2.41,.05,6.6,color,CARPET)
	portal(-Z*4.,1.04,2.07)
	lamp(Y*height,.52)

func contact_shadows():
	var shadow=SurfaceTool.new()
	shadow.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rect in blocked:
		var p=rect.get_center()
		var extent=rect.size*.5+Vector2(.37,.37)
		for v in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			var q=p+(v*2.-Vector2.ONE)*extent
			shadow.set_uv(v)
			shadow.add_vertex(Vector3(q.x,.075,q.y))
	var patch=MeshInstance3D.new()
	patch.mesh=shadow.commit()
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.material_override=ShaderMaterial.new()
	patch.material_override.shader=preload("res://contact.gdshader")
	patch.material_override.set_shader_parameter("radial",true)
	add_child(patch)

# A half-resolution, isolated reflected view reuses the room mesh. It
# excludes the water and everything beneath it so there is no feedback.
func build_reflection(architecture):
	reflected_view=SubViewport.new()
	# The Air preset leaves bloom off. Its pool reflection renders 56%
	# fewer pixels, with the same aspect ratio and one-shot updates.
	reflected_view.size=Vector2i(576,360) if env.glow_enabled else Vector2i(384,240)
	reflected_view.own_world_3d=true
	reflected_view.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(reflected_view)
	mirror_camera=Camera3D.new()
	mirror_camera.fov=74
	mirror_camera.far=54
	mirror_camera.environment=env
	reflected_view.add_child(mirror_camera)
	var stone=MeshInstance3D.new()
	stone.mesh=architecture.mesh
	stone.material_override=architecture.material_override.duplicate()
	stone.material_override.set_shader_parameter("mirrored_bath",true)
	reflected_view.add_child(stone)
	for child in get_children():
		if child is Light3D:
			var light=child.duplicate()
			light.shadow_enabled=false
			reflected_view.add_child(light)
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Y)
	for j in 8:
		for q in [Vector3.ZERO,Z.rotated(Y,(j+.5)*PI*.25)*2.17,Z.rotated(Y,(j-.5)*PI*.25)*2.17]:
			surface.add_vertex(q+Y*WATERLINE)
	var pool=MeshInstance3D.new()
	pool.mesh=surface.commit()
	pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.material_override=ShaderMaterial.new()
	pool.material_override.shader=preload("res://basin.gdshader")
	pool.material_override.set_shader_parameter("reflection",reflected_view.get_texture())
	add_child(pool)

# ---------------------------------------------------------------------------
# A ground-floor flat behind a residential entrance, laid out like the
# concrete-frame family homes of Gaza City: the shared stairwell (dar al-darj)
# with the meter box, then the salon with floor cushions and a sofa set,
# a galley kitchen run on bottled gas, a bedroom and a small bathroom.
# In wartime the same flat carries its UNOSAT damage level: no grid power,
# blown-in glass under nylon sheeting, soot, cracked plaster, and at level 2
# a fallen ceiling. Families displaced from destroyed buildings shelter in
# standing ones, so the rooms fill with mattresses, blankets and water.
const PLASTER=Color("e9dfcb")
const CUSHION=[Color("7b2f3a"),Color("2f4e6b"),Color("5c6b3a"),Color("8a5a2b")]

func partition(x0,z0,x1,z1,tint=PLASTER):
	# A block partition between two points, with its footprint blocked.
	var c=Vector3((x0+x1)*.5,height*.5,(z0+z1)*.5)
	var w=maxf(absf(x1-x0),.14)
	var d=maxf(absf(z1-z0),.14)
	box(c,w,height,d,tint)
	box(Vector3(c.x,.06,c.z),w+.02,.12,d+.02,SHALE,TILE)
	obstacle(c,w,d)
	partitions.append(AABB(c-Vector3(w,height,d)*.5,Vector3(w,height,d)))

func scan_prop(name,p,angle=0.,tilt=Vector3.ZERO,size=1.):
	# The street's photo-scanned props, reused indoors.
	for part in preload("res://block.gd").scan_mesh(name):
		var view=MeshInstance3D.new()
		view.mesh=part[0]
		var b=Basis(Y,angle)
		if tilt!=Vector3.ZERO: b=b*Basis.from_euler(tilt)
		view.transform=Transform3D(b.scaled(Vector3.ONE*size),p)*part[1]
		add_child(view)

func sitter(p,facing,sitting=true):
	# A family member, baked from the street walker (no dialogue).
	var block=preload("res://block.gd")
	if block.extras_meshes.is_empty(): block.bake_extras()
	var pick=absi(hash(p))
	var person=MeshInstance3D.new()
	person.mesh=block.extras_meshes[5+pick%3] if sitting else block.extras_meshes[pick%5]
	person.material_override=block.extras_material
	person.position=p
	person.rotation.y=atan2(facing.x,facing.z)+PI
	add_child(person)
	obstacle(p,.6,.6)

func salon_art(profile,tone):
	# A harbour scene, a textile panel or a row of painted ceramics.
	var p=Vector3(3.69,1.63,-1.38)
	match profile:
		0:
			box(p,1.47,.961,.056,WOOD,TIMBER)
			box(p+Z*.032,1.36,.846,.017,Color("eed9b0"))
			box(p+Vector3(0,-.191,.046),1.36,.465,.014,TEAL)
			var boat=p+Vector3(-.055,-.119,.061)
			box(boat,.604,.051,.018,tone)
			box(boat+Y*.206,.021,.432,.019,WOOD)
			for s in [-1,1]:
				var foot=boat+Vector3(s*.024,.06,0)
				var a=foot+X*s*.203
				var b=foot+Y*(.266+.06*s)
				face(foot,b,a,foot,IVORY)
				face(foot,a,b,foot,IVORY)
			for i in 12:
				box(p+Vector3(.51*sin(4.4*i),-.352+.066*(i%3),.059),.136,.012,.008,Color("9fc4b6"))
		1:
			box(p+Y*.541,1.136,.037,.081,WOOD,TIMBER)
			box(p,.945,1.079,.044,tone,CARPET)
			for i in range(-2,3):
				var v=p+X*(i*.182)+Z*.036
				for d in [-1,1]:
					solid(v+Y*.257*d,(X+Y)*.061,(Y-X)*.061,Z*.006,TRIM)
					solid(v+Y*.257*d+Z*.008,(X+Y)*.036,(Y-X)*.036,Z*.006,tone)
				for k in range(-2,3): box(v+Vector3(.035*k,-.566,0),.014,.116,.019,TRIM)
		2:
			for i in [-1,0,1]:
				var at=p+X*i*.508+Y*absf(i)*.275
				for k in 12:
					var v=X.rotated(Z,TAU*k/12.)
					var w=Y.rotated(Z,TAU*k/12.)
					solid(at+v*.149,v*.047,w*.049,Z*.025,TEAL if k%2 else IVORY)
					solid(at+v*.071,v*.073,w*.034,Z*.021,tone)
				box(at+Z*.023,.12,.12,.019,TRIM,INLAY)

func bedroom_corner(profile,tone):
	var corner=Vector3(4.46,0,-2.945)
	match profile:
		0:
			# A writing desk under the window, with a tucked stool.
			var top=corner+Y*.773
			box(top,.723,.062,1.67,WOOD,TIMBER)
			for s in [-1,1]: box(corner+Vector3(0,.37,s*.73),.64,.74,.069,WOOD,TIMBER)
			var stool=corner-X*.504
			drum(stool+Y*.405,.217,.078,tone,CARPET,12)
			for j in 3:
				var v=X.rotated(Y,j*TAU/3.)
				beam(stool+v*.205,stool+v*.138+Y*.411,.047,WOOD,TIMBER)
			obstacle(stool,.414,.42)
			for k in 5: box(top+Vector3(.031,.062+k*.063,-.543),.327,.062,.357,BOOKS[k])
			pen_cup(top+Vector3(.127,.032,.43))
			open_book(top+Vector3(-.119,.036,.034))
		1:
			# A daybed with a turned-down blanket and two cushions.
			box(corner+Y*.127,.843,.254,1.857,WOOD,TIMBER)
			box(corner+Y*.332,.844,.163,1.836,IVORY,CARPET)
			box(corner+Vector3(0,.44,.257),.846,.071,1.332,tone,CARPET)
			for j in 2:
				box(corner+Vector3(.027,.486+j*.126,-.621),.687,.134,.441,IVORY.darkened(.1*j),CARPET)
		2:
			# Linen chest, clasp and a stack of folded quilts.
			box(corner+Y*.3,.746,.58,1.574,WOOD,TIMBER)
			box(corner+Y*.619,.788,.068,1.626,tone,TIMBER)
			for s in [-1,1]:
				box(corner+Vector3(-.379,.31,s*.587),.027,.585,.06,GOLD,BRASS)
				box(corner+Vector3(-.379,.311,s*.281),.029,.412,.398,TRIM,INLAY)
			box(corner+Vector3(-.405,.538,0),.036,.14,.109,GOLD,BRASS)
			for k in 4:
				box(corner+Vector3(.011+.012*k,.717+.128*k,.276),.612,.126,.747,CUSHION[k],CARPET)
			vessel(corner+Vector3(.027,.653,-.426),.127,.37,AZURE)
	obstacle(corner,.861,1.86)

func home():
	var profile=posmod(rng.seed,3)
	var tone=CUSHION[rng.randi()%4]
	# Stairwell: terrazzo steps up to the upper flats, iron rail, meter box.
	for k in 9:
		var z=5.75-k*.27
		box(Vector3(-4.15,(k+1)*.09,z),1.55,(k+1)*.18,.29,Color("bfb39d"))
		box(Vector3(-4.15,(k+1)*.18+.01,z+.02),1.6,.025,.32,Color("cfc6b4"),MARBLE)
	beam(Vector3(-3.32,1.05,5.9),Vector3(-3.32,2.55,3.55),.04,IRON,BRASS)
	for k in 6: beam(Vector3(-3.32,.2+k*.27,5.75-k*.4),Vector3(-3.32,1.1+k*.27,5.75-k*.4),.018,IRON,BRASS)
	obstacle(Vector3(-4.15,0,4.65),1.7,2.6)
	box(Vector3(4.9,1.6,5.2),.12,.5,.7,Color("8d9290"))
	box(Vector3(4.83,1.6,5.2),.02,.36,.5,Color("cfd5d2"))
	for k in 3: beam(Vector3(4.92,2.9,4.9+k*.12),Vector3(4.92,.1,4.9+k*.12),.02,Color("5a5f5d"))
	# Paired shoes on a low bench and a stack of mail near the entry.
	var bench=Vector3(1.766,0,3.712)
	for h in [.084,.401]: box(bench+Y*h,1.786,.046,.428,WOOD,TIMBER)
	for side in [-1,1]: box(bench+Vector3(side*.838,.211,0),.049,.423,.425,WOOD,TIMBER)
	for k in 4:
		for side in [-1,1]:
			var shoe=bench+Vector3((k-1.5)*.381+side*.078,.123,.021*sin(k+side))
			box(shoe,.119,.039,.266,DARK)
			box(shoe+Vector3(0,.048,-.059),.108,.066,.138,CUSHION[(k+profile)%4],CARPET)
	for k in 3: box(bench+Vector3(.493-.025*k,.435+.021*k,0),.338,.02,.236,IVORY.darkened(.067*k))
	obstacle(bench,1.786,.431)
	partition(-5.,3.4,-.6,3.4)
	partition(.6,3.4,5.,3.4)
	box(Vector3(0,2.45,3.4),1.2,.9,.14,PLASTER)
	# Flat door, opened inward against the partition.
	box(Vector3(-.58,1.02,2.95),.06,2.04,.92,Color("6e4a30"),TIMBER)
	box(Vector3(-.52,1.,2.6),.04,.05,.12,GOLD,BRASS)
	# Salon.
	box(Vector3(0,.012,.95),4.4,.02,3.2,tone,CARPET)
	box(Vector3(0,.016,.95),3.7,.02,2.5,[Color("c79a52"),Color("728582"),Color("a74e42")][profile],CARPET)
	for side in [-1,1]:
		for i in 21:
			box(Vector3(side*2.236,.015,.95+.145*(i-10)),.13,.017,.041,TRIM)
	for k in 3:
		var z=-.7+k*1.25
		box(Vector3(-4.55,.1,z),.78,.2,1.2,tone,CARPET)
		box(Vector3(-4.85,.42,z),.2,.5,1.18,tone.lightened(.1),CARPET)
	box(Vector3(-4.6,.25,2.6),.7,.04,.7,Color("e0d6c0"),CARPET)
	obstacle(Vector3(-4.6,0,.55),.9,4.)
	# Sofa set on the opposite wall.
	box(Vector3(4.45,.22,.6),.85,.44,2.4,WOOD,TIMBER)
	box(Vector3(4.42,.5,.6),.78,.14,2.3,tone.lightened(.25),CARPET)
	box(Vector3(4.83,.8,.6),.16,.6,2.3,tone.lightened(.2),CARPET)
	for s in [-1,1]: box(Vector3(4.45,.62,.6+s*1.18),.85,.26,.12,WOOD,TIMBER)
	obstacle(Vector3(4.45,0,.6),.9,2.5)
	# Low table with a tea tray.
	box(Vector3(0,.2,.9),1.1,.04,.65,WOOD,TIMBER)
	for s in [Vector3(-.5,0,-.28),Vector3(.5,0,-.28),Vector3(-.5,0,.28),Vector3(.5,0,.28)]:
		box(Vector3(0,.1,.9)+s,.05,.2,.05,WOOD,TIMBER)
	drum(Vector3(0,.22,.9),.24,.015,Color("c0c3c2"),BRASS,16)
	for k in 5:
		drum(Vector3(-.15+k*.075,.235,.9+.06*sin(k)),.022,.07,Color("e8d9b6"),PANE,8)
	drum(Vector3(.14,.235,.78),.06,.14,Color("b9bcbc"),BRASS,10,.04)
	obstacle(Vector3(0,0,.9),1.1,.65)
	# Television, family photographs, a clock and a framed verse.
	box(Vector3(2.9,.28,3.12),1.5,.56,.42,WOOD,TIMBER)
	if not damage: box(Vector3(2.9,.92,3.2),1.15,.68,.06,DARK,PANE)
	obstacle(Vector3(2.9,0,3.12),1.5,.42)
	for k in 3:
		box(Vector3(-4.93,1.65+.18*(k%2),-.5+k*.9),.03,.36,.28,Color("d9c9a3"),BRASS)
	drum(Vector3(4.92,2.25,-.6),.18,.03,IVORY,0,16)
	plaque("بسم الله الرحمن الرحيم",Vector3(0,2.15,-1.43),2.2)
	# Ceiling fan.
	drum(Vector3(0,height-.25,.9),.12,.18,IVORY,0,10)
	for k in 3:
		var a=Vector3(cos(k*TAU/3),0,sin(k*TAU/3))
		solid(Vector3(0,height-.3,.9)+a*.45,a*.4,Y*.012,a.cross(Y)*.07,IVORY)
	# Back rooms behind a partition with two doorways.
	partition(-5.,-1.5,-2.7,-1.5)
	partition(-1.5,-1.5,1.5,-1.5)
	partition(2.7,-1.5,5.,-1.5)
	partition(0.,-6.,0.,-1.5)
	for x in [-2.1,2.1]:
		box(Vector3(x,2.45,-1.5),1.2,.9,.14,PLASTER)
		box(Vector3(x,2.041,-1.394),1.365,.082,.065,tone,TIMBER)
		for s in [-1,1]: box(Vector3(x+s*.641,1.,-1.401),.082,2.,.062,tone,TIMBER)
	salon_art(profile,tone)
	# Kitchen: tiled splashback, sink, two-ring burner on bottled gas.
	box(Vector3(-2.5,.45,-5.6),4.6,.9,.6,Color("b8b0a0"),TILE)
	box(Vector3(-2.5,.92,-5.6),4.7,.05,.66,Color("d7d1c4"),MARBLE)
	box(Vector3(-2.5,1.35,-5.93),4.6,.8,.02,Color("e7eef0"),TILE)
	box(Vector3(-1.4,.952,-5.6),.648,.018,.438,Color("9aa3a5"),BRASS)
	box(Vector3(-1.4,.967,-5.6),.569,.015,.351,IRON,BRASS)
	for i in 6:
		var door=Vector3(-4.4+.76*i,.443,-5.29)
		box(door,.748,.764,.04,IVORY.darkened(.11),TIMBER)
		box(door+Vector3(.242,.28,.036),.152,.034,.044,GOLD,BRASS)
	box(Vector3(-1.4,1.23,-5.691),.036,.067,.168,Color("c7cbcc"),BRASS)
	beam(Vector3(-1.4,.95,-5.85),Vector3(-1.4,1.25,-5.75),.03,Color("c7cbcc"),BRASS)
	box(Vector3(-3.4,.99,-5.6),.7,.1,.42,Color("3b3d3c"),BRASS)
	for s in [-1,1]: drum(Vector3(-3.4+s*.17,1.05,-5.6),.08,.02,DARK,BRASS,10)
	drum(Vector3(-2.6,.945,-5.55),.14,.2,Color("9fa5a6"),BRASS,12)
	obstacle(Vector3(-2.5,0,-5.6),4.6,.6)
	scan_prop("propane_tank",Vector3(-3.4,0,-5.0),.3)
	box(Vector3(-4.55,.85,-3.2),.68,1.7,.66,Color("eceae4"),BRASS)
	obstacle(Vector3(-4.55,0,-3.2),.68,.66)
	for k in 6:
		drum(Vector3(-4.9,1.795,-5.2+k*.25),.06,.18,[Color("c68a40"),Color("b55835"),Color("677344")][k%3],PANE,8)
	box(Vector3(-4.88,1.78,-4.6),.22,.03,1.6,WOOD,TIMBER)
	box(Vector3(-1.5,.38,-3.2),.9,.04,.7,Color("e6e2d8"))
	obstacle(Vector3(-1.5,0,-3.2),.9,.7)
	if not damage: scan_prop("plastic_monobloc_chair_01",Vector3(-1.5,0,-2.55),PI)
	scan_prop("plastic_jerrycan",Vector3(-.4,0,-5.5),.2)
	# Bedroom.
	box(Vector3(2.6,.22,-4.6),1.7,.44,2.0,WOOD,TIMBER)
	box(Vector3(2.6,.5,-4.55),1.6,.14,1.9,Color("ece4d2"),CARPET)
	box(Vector3(2.6,.58,-4.2),1.62,.04,1.2,tone,CARPET)
	box(Vector3(2.6,.75,-5.65),1.8,1.,.1,WOOD,TIMBER)
	obstacle(Vector3(2.6,0,-4.6),1.7,2.)
	box(Vector3(.45,1.05,-3.2),.6,2.1,1.7,WOOD.lightened(.08),TIMBER)
	obstacle(Vector3(.45,0,-3.2),.6,1.7)
	bedroom_corner(profile,tone)
	# Bathroom in the corner of the bedroom.
	partition(3.75,-6.,3.75,-4.6,Color("dfe7e8"))
	box(Vector3(4.4,.2,-5.5),.45,.4,.55,IVORY,MARBLE)
	drum(Vector3(4.6,.0,-4.9),.17,.32,Color("3e74a0"),0,12)

func ceiling_open(p,w,d):
	# Light through a hole in the slab: rubble beneath and a shaft of day.
	var spot=SpotLight3D.new()
	spot.position=p+Y*(height+1.5)
	spot.rotation_degrees=Vector3(-90,0,0)
	spot.spot_angle=24
	spot.spot_range=height+4
	spot.light_energy=3.2 if day!=3 else .25
	spot.light_color=Color("fff0d8")
	spot.shadow_enabled=true
	add_child(spot)
	# Broken slab edges and hanging reinforcement round the hole.
	for s in [-1,1]:
		box(p+Y*(height-.05)+X*s*w*.5,.3,.22,d,Color("8f8a80"),BLOCK)
		for k in 4:
			beam(p+Y*(height-.1)+X*s*w*.45+Z*(k-1.5)*d*.25,p+Y*(height-.9-.2*k)+X*s*w*.3+Z*(k-1.5)*d*.22,.016,Color("6b3a24"))
	rubble_heap(p,maxf(w,d)*.55,28)

func rubble_heap(p,r,pieces):
	var tones=[Color("8a8478"),Color("a39d90"),Color("6f6a61"),Color("b3a58c"),PLASTER]
	for k in pieces:
		var a=rng.randf()*TAU
		var dist=sqrt(rng.randf())*r
		var at=p+Vector3(cos(a),0,sin(a))*dist
		var s=rng.randf_range(.12,.42)
		var lift=(1.-dist/r)*r*.55
		var dir=Vector3(cos(a*3.),rng.randf_range(-.4,.4),sin(a*3.)).normalized()
		var up=(Y+dir*rng.randf_range(-.5,.5)).normalized()
		solid(at+Y*(lift+s*.3),dir*s,up*s*.35,dir.cross(up).normalized()*s*.7,tones[rng.randi()%5],BLOCK)
	obstacle(p,r*1.4,r*1.4)

func glass_shards(p,w,d,n=26):
	for k in n:
		var at=p+Vector3(rng.randf_range(-w,w)*.5,.01,rng.randf_range(-d,d)*.5)
		var a=rng.randf()*TAU
		solid(at,Vector3(cos(a),0,sin(a))*rng.randf_range(.03,.09),Y*.004,Vector3(-sin(a),0,cos(a))*rng.randf_range(.02,.06),Color("b9cfd0"),PANE)

func war_room(level):
	# Common to every wartime interior: glass blown in under the windows and
	# nylon sheeting over the frames, dust on the floor.
	for i in [-1,1]:
		glass_shards(Vector3(i*(width*.5-.6),0,0),.9,depth*.8,18)
		var n=maxi(2,roundi(depth/5.))
		for j in n:
			var p=Vector3(i*(width*.5-.02),minf(height*.53,4.4),depth*((j+.5)/n-.5))
			if rng.randf()<.6: box(p,.02,1.5,1.25,Color("d9dccf").darkened(rng.randf()*.2),PANE)
	for k in 10:
		var at=Vector3(rng.randf_range(-width,width)*.45,.008,rng.randf_range(-depth,depth)*.45)
		box(at,rng.randf_range(.4,1.4),.012,rng.randf_range(.4,1.4),Color("9c968a"),BLOCK)
	if hole!=null: ceiling_open(hole,1.8,1.6)

func sheltering(level):
	# Families displaced from destroyed buildings: rolled mattresses and
	# blankets along the walls, water and gas, a battery lamp, washing.
	var blankets=[Color("6c3b47"),Color("3c5a7a"),Color("8b7d5a"),Color("4d6b4a"),Color("a24b38")]
	for k in 5:
		var x=-4.55 if k<3 else 4.45
		var z=-1.0+(k%3)*1.3
		box(Vector3(x,.07,z),.9,.14,1.9,blankets[k],CARPET)
		box(Vector3(x,.2,z-.7),.8,.12,.4,blankets[(k+2)%5].lightened(.2),CARPET)
	for k in 6:
		scan_prop("plastic_jerrycan",Vector3(-2.4+k*.32,0,3.05),rng.randf_range(-.4,.4))
	scan_prop("propane_tank",Vector3(2.2,0,2.95),.4)
	scan_prop("plastic_crate_02",Vector3(1.6,0,2.95),.1)
	scan_prop("cement_bag",Vector3(4.2,0,2.9),.3)
	# Washing strung across the salon.
	beam(Vector3(-4.9,2.1,2.2),Vector3(4.9,2.05,2.4),.008,Color("d8d4c8"))
	for k in 7:
		var at=Vector3(-3.8+k*1.1,1.85,2.25+k*.02)
		box(at,.4,.45,.02,blankets[k%5].lightened(.25),CARPET)
	# A child and a grandmother sit by the lamp.
	sitter(Vector3(-3.9,.0,.2),X,true)
	if rng.randf()<.7: sitter(Vector3(-3.9,0,1.4),X.rotated(Y,.4),true)
	box(Vector3(-3.2,.1,.8),.12,.2,.12,Color("d6d2c4"),LIGHT)

func war_home(level):
	war_room(level)
	sheltering(level)
	# The television fell, a chair lies on its back.
	solid(Vector3(2.9,.04,2.6),X*.58,Z*.34,Y*.03,DARK,PANE)
	scan_prop("plastic_monobloc_chair_01",Vector3(-1.2,.33,-.2),.6,Vector3(PI*.5,0,0))

func war_shop(level):
	war_room(level)
	# Stock spilled and trampled. Leave the path to the counter clear.
	for k in 30:
		var at=Vector3(rng.randf_range(-2.6,2.6),.02,rng.randf_range(-3.5,3.5))
		var a=rng.randf()*TAU
		solid(at+Y*.05,Vector3(cos(a),0,sin(a))*.14,Y*.05,Vector3(-sin(a),0,cos(a))*.09,[Color("b55835"),Color("c68a40"),Color("677344"),IVORY][k%4])
	for at in [Vector3(-1.77,0,1.18),Vector3(-2.11,0,1.88),Vector3(1.93,0,2.1)]:
		scan_prop("plastic_crate_02",at,rng.randf()*TAU)
		obstacle(at,.57,.53)

func cast(key):
	# Who is here and what they are doing, before and during the war.
	var war=damage>0
	match key:
		"market":
			occupant(Vector3(1.47,0,11.4),1.85,"jeweller","",8,1,2)
			var browser=occupant(Vector3(-1.44,0,2.),-PI/2,"","browse",9,0,1)
			browser.path=[browser.body.position,Vector3(-1.44,0,-8.)]
		"omari":
			occupant(Vector3(-1.9,0,9.93),-1.95,"binder","",7,1,2)
		"church":
			occupant(Vector3(-1.09,0,6.42),-1.89,"choir","",6,0,2)
		"hashim":
			occupant(Vector3(4.24,0,7.23),2.22,"gardener","",11,1,2)
		"bath":
			occupant(Vector3(-3.09,0,4.78),-2.06,"attendant","",6,1,2)
		"palace":
			occupant(Vector3(1.86,0,4.14),2.34,"potter","",12,0,1)
		"home":
			if war:
				occupant(Vector3(4.05,0,-.55),PI/2,"mother","hug",5,0,1,.14)
				var carrier=occupant(Vector3(-1.2,0,2.45),-PI/2,"father","",10,1,2)
				carrier.path=[Vector3(-1.2,0,2.45),Vector3(2.3,0,1.95)]
				occupant(Vector3(-3.7,0,-.9),-PI/2,"","hug",14,1,2,0.,.62)
			else:
				occupant(Vector3(-2.6,0,-4.92),0.,"mother","cook",5,0,1)
				occupant(Vector3(4.22,0,.3),PI/2,"father","read",3,1,2,.57)
		"shop":
			var role=lines_data.shops[trade].role
			var look=[7,4,10,5,8,11][trade]
			var gender=[1,0,1,0,0,1][trade]
			var style=[2,1,2,1,1,0][trade]
			if war:
				occupant(Vector3(.6,0,-1.1),PI+.4,role,"sweep",look,gender,style)
			else:
				occupant(Vector3(0,0,-3.3),PI,role,"lean",look,gender,style)
				var shopper=occupant(Vector3(-1.99,0,.39),PI/2,"customer","browse",9,0,1)
				shopper.path=[shopper.body.position,Vector3(-1.99,0,-1.)]
		"hall":
			if war:
				occupant(Vector3(3.7,0,-.4),PI/2,"shelter","hug",7,0,1,.14)
				occupant(Vector3(3.6,0,1.),PI/2,"","hug",12,1,2,0.,.6)
			else:
				scan_prop("plastic_monobloc_chair_01",Vector3(-2.4,0,-1.6),-PI/2+.5)
				occupant(Vector3(-2.4,0,-1.6),-PI/2+.5,"elder","read",3,1,2,.44)

func occupant(p,facing,role,activity,look,gender,style,seat=.45,size=1.):
	var b=preload("res://walker.gd").new()
	b.npc=true
	b.indoor=true
	b.crew=false
	b.variant=look
	b.identity.gender=gender
	b.identity.style=style
	b.identity.tone=look%3
	b.activity=activity
	b.seat=seat
	b.seated=activity in ["sit","read","hug"]
	b.carries=damage>0 and activity==""
	b.position=p
	b.rotation.y=facing
	b.base_yaw=facing
	b.scale=Vector3.ONE*size
	add_child(b)
	b.collision_layer=0
	b.collision_mask=0
	var o={"body":b,"role":role,"path":[],"wait":0.,"task":activity}
	occupants.append(o)
	if activity not in ["","browse"]: obstacle(p,.55,.55)
	return o

func tend(eye_at,forward,dt):
	near=-1
	var best=2.8
	for i in occupants.size():
		var o=occupants[i]
		var b=o.body
		var to=b.global_position+Y*1.1*b.scale.y-eye_at
		var d=Vector2(to.x,to.z).length()
		b.attention=eye_at if d<4.6 or i==speaking else null
		if o.task in ["cook","browse"]: b.activity="" if i==speaking else o.task
		b.talking=i==speaking and reading>0 and not choosing and not lines.is_empty() and lines[line][0]==0
		if i==speaking or d<1.1:
			b.walk_speed=0.
		elif o.path.size()==2:
			stroll(o,dt)
		# A cook in the next room should not react through a wall.
		var clear=true
		if d<4.6 and not partitions.is_empty():
			for wall in partitions:
				if wall.intersects_segment(eye,eye+to)!=null:
					clear=false
					b.attention=null
					break
		if i==speaking and not b.seated and b.activity not in ["sweep","lean"]:
			b.rotation.y=lerp_angle(b.rotation.y,atan2(to.x,to.z),1.-exp(-dt*5.))
		elif o.path.is_empty() and not b.seated:
			b.rotation.y=lerp_angle(b.rotation.y,b.base_yaw,1.-exp(-dt*3.))
		if clear and o.role!="" and d<best and forward.dot(to.normalized())>.5:
			best=d
			near=i
	if speaking>=0:
		var b=occupants[speaking].body
		if Vector2(b.global_position.x-eye_at.x,b.global_position.z-eye_at.z).length()>3.8:
			end_talk()
		elif not choosing:
			reading=maxf(0.,reading-dt)
			if auto_reply and reading<=0: advance()

func stroll(o,dt):
	var b=o.body
	if o.wait>0:
		o.wait-=dt
		b.walk_speed=0.
		return
	var goal=o.path[1]
	var flat=goal-b.position
	flat.y=0
	if flat.length()<.1:
		o.path.reverse()
		o.wait=randf_range(2.5,6.)
		return
	var heading=atan2(-flat.x,-flat.z)
	b.rotation.y=lerp_angle(b.rotation.y,heading,minf(1,dt*4))
	if absf(angle_difference(b.rotation.y,heading))<.5:
		b.walk_speed=.95*clampf(flat.length()/.8,.35,1.)
		b.position+=flat.normalized()*minf(flat.length(),maxf(b.gait,.12)*dt)
	else:
		b.walk_speed=0.

static func load_lines():
	lines_data=JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json"))

# Rawan's order has a local, optional sequence in January. The same saved
# building remembers her request, the package and the handoff independently.
func shop_visit(role,data):
	if damage>0: return data
	var order=memory.get("order",0)
	var job=lines_data.shops[trade]
	var visit=data.duplicate(true)
	var text=lines_data.order
	if role=="customer":
		# Keep her two questions about university and life in the city.
		visit.choices.remove_at(0)
		match order:
			0:
				visit.open=text.ask
				visit.choices.push_front({"say":text.offer,"reply":[job.request],"order":1})
			1: visit.open=job.request
			2:
				visit.open=text.find
				visit.choices.push_front({"say":text.ready,"reply":[job.thanks],"order":3})
			3:
				visit.open=job.thanks
				if job.role=="grocer": visit.choices=data.choices
	elif order==1:
		visit.open=text.which
		visit.choices=[
			{"say":job.item,"reply":[text.correct],"order":2},
			{"say":job.other,"reply":[text.other],"order":1}
		]
		if rng.seed%4>=2: visit.choices.reverse()
	elif order==2:
		visit.open=text.remind
	return visit

func talk_data(role):
	if lines_data.is_empty(): load_lines()
	var entry=lines_data.roles[role]
	return entry["war" if damage>0 and entry.has("war") else "peace"]

func speaker_name(i=speaking):
	if i<0: return ""
	if lines_data.is_empty(): talk_data(occupants[i].role)
	return lines_data.roles[occupants[i].role].name

func doing(i):
	return talk_data(occupants[i].role).doing

func interact():
	if speaking>=0:
		advance()
		return
	if near<0: return
	speaking=near
	ending=false
	var role=occupants[speaking].role
	var data=talk_data(role)
	if kind=="shop": data=shop_visit(role,data)
	current_talk=data
	options=range(data.choices.size())
	var last=memory.get(occupants[speaking].role,-1)
	var greeting=data.open
	if last is int and last>=0 and last<data.choices.size():
		greeting=data.choices[last].get("again",greeting)
	if kind=="market":
		var state=memory.get("link",0)
		if state==2:
			memory["link"]=3
			show_lines([[1,data.found],[0,data.thanks]])
			options.erase(0)
			return
		if state==3:
			greeting=data.repaired
			options.erase(0)
		elif state==1 and last==0: greeting=data.looking
	show_lines([[0,greeting]])

func reading_time(row):
	return clampf(maxi(row[1][0].length(),row[1][1].length())*.07+.55,2.7,9.)

func show_lines(rows):
	lines=rows
	line=0
	choosing=false
	reading=reading_time(lines[0])

func advance():
	if speaking<0 or choosing: return
	if line<lines.size()-1:
		line+=1
		reading=reading_time(lines[line])
	elif ending:
		end_talk()
	else:
		choosing=true

func replies():
	# Questions not yet asked, then goodbye.
	var data=current_talk
	var rows=[]
	for k in options: rows.append(data.choices[k].say)
	rows.append(lines_data.say_bye)
	return rows

func pick(k):
	if speaking<0 or not choosing or k<0 or k>options.size(): return
	var data=current_talk
	if k==options.size():
		ending=true
		show_lines([[1,lines_data.say_bye],[0,data.bye]])
		return
	var chosen=data.choices[options[k]]
	if chosen.has("order"):
		memory["order"]=chosen.order
		parcel.visible=chosen.order==2
		ending=true
	if kind=="market" and options[k]==0: memory["link"]=1
	if chosen.has("again"): memory[occupants[speaking].role]=options[k]
	options.remove_at(k)
	var rows=[[1,chosen.say]]
	for r in chosen.reply: rows.append([0,r])
	show_lines(rows)

func end_talk():
	current_talk=null
	speaking=-1
	lines=[]
	choosing=false
	ending=false

func daylight_pools():
	# Match window spacing, avoiding raised furniture and the central basin.
	var overhead=kind in ["market","bath"]
	var n=9 if kind=="market" else (2 if kind=="bath" else maxi(2,roundi(depth/5.)))
	var geo=SurfaceTool.new()
	geo.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n:
		var z=depth*((j+.5)/n-.5)
		var y=.008
		if kind in ["omari","hall"]: y=.047
		if kind=="home" and j==1: y=.032
		var along=Vector3(1.,0.,[.37,.14,-.38][day])
		var anchor=Vector3(-width*.5+minf(4.5,width*.29),y,z)
		var radius=minf(width*.18,2.38)
		if overhead:
			anchor.x=(-3.42 if kind=="bath" else .4)
			radius=.73 if kind=="bath" else 1.25
		elif kind=="shop":
			anchor.x=-1.24
			radius=1.14
		elif kind=="home" and j==1: anchor.x=-2.
		for uv in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.RIGHT]:
			geo.set_uv(uv)
			geo.add_vertex(anchor+along*radius*(2.*uv.x-1.)+Z*.91*(2.*uv.y-1.))
	var shafts=MeshInstance3D.new()
	shafts.mesh=geo.commit()
	shafts.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://interior_sun.gdshader")
	mat.set_shader_parameter("sunlight",[Color("ffcc87"),Color("fff7dc"),Color("f8a959")][day])
	mat.set_shader_parameter("strength",.12 if damage>0 else (.24 if overhead else .28))
	mat.set_shader_parameter("roof_light",overhead)
	shafts.material_override=mat
	add_child(shafts)

func display_cases(mat):
	# Hundreds of tiny objects in the souq. Build the four velvet stands
	# once and share their geometry across the shopfronts. The main wall
	# mesh still owns the rails, frames and stalls.
	var rows=[[],[],[],[]]
	for j in 9:
		for s in [-1,1]:
			for k in 3:
				for m in 5:
					var style=(m+j+k+(1 if s>0 else 0))%4
					var at=Vector3((3.15 if k else 2.58)*s,.98+k*.5,j*4.-16.+(m-2)*.62)
					rows[style].append(Transform3D(Basis(Y,PI if s<0 else 0.),at))
	for style in rows.size():
		begin()
		jewellery(Vector3.ZERO,style,1)
		var repeated=MultiMesh.new()
		repeated.transform_format=MultiMesh.TRANSFORM_3D
		repeated.mesh=mesh_tool.commit()
		mesh_tool.clear()
		repeated.instance_count=rows[style].size()
		for j in rows[style].size():
			repeated.set_instance_transform(j,rows[style][j])
		var display=MultiMeshInstance3D.new()
		display.multimesh=repeated
		display.material_override=mat
		display.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(display)

# Small details tied to each resident's story. These share the architecture
# buffer and material, so they add no scene nodes or per-object draw calls.
func local_details():
	match kind:
		"omari","hall":
			var shelf=Vector3(-width*.31,0,depth*.5-.42)
			for i in [-1,1]:
				box(shelf+X*1.03*i+Y*.64,.09,1.28,.45,WOOD,TIMBER)
			for j in 4:
				box(shelf+Y*(.13+j*.37),2.16,.065,.51,WOOD,TIMBER)
			for j in 3:
				for k in 21:
					if (k+j*5)%13>9: continue
					var h=.23+.08*absf(sin(k*1.47+j*3.13))
					var spine=shelf+Vector3((k-10)*.087,.164+j*.37,.045)
					var tint=[TEAL,RED,AZURE,WOOD][(k+j)%4]
					box(spine+Y*h*.5,.079,h,.26,tint)
					box(spine+Y*(h-.045)+Z*.13,.066,.015,.008,GOLD,BRASS)
			obstacle(shelf,2.13,.53)
		"hashim":
			for j in [-1,1]:
				var p=Vector3(5.43*j,0,7.36)
				planter(p,.85,j<0)
				obstacle(p,.82,.82)
		"church":
			var p=Vector3(2.07,0,6.91)
			drum(p,.37,.09,GOLD,BRASS,12,.21)
			drum(p+Y*.09,.093,.88,GOLD,BRASS,10,.06)
			drum(p+Y*.97,.39,.13,GOLD,BRASS,14,.46)
			drum(p+Y*1.1,.42,.019,TRIM,0,14)
			for j in 13:
				var at=p+Z.rotated(Y,j*2.39)*sqrt(j)*.093+Y*1.11
				var h=.17+.088*sin(j*4.8)
				drum(at,.018,h,IVORY,0,6)
				if j%3!=0: drum(at+Y*h,.015,.042,Color("ffb849"),LIGHT,5,.002)
			obstacle(p,.86,.86)
			var pew=Vector3(-2.87,.556,7.72)
			box(pew,.26,.034,.2,IVORY)
			box(pew+Y*.021,.28,.009,.21,RED,TIMBER)
			box(pew+Y*.03,.027,.009,.146,GOLD,BRASS)
			box(pew+Y*.03-Z*.027,.109,.009,.027,GOLD,BRASS)
		"bath":
			for s in [-1,1]:
				var p=Vector3(3.37*s,0,6.41)
				box(p+Y*.38,1.92,.76,.61,WOOD,TIMBER)
				box(p+Y*.8,1.98,.08,.68,TRIM,MARBLE)
				for k in [-1,0,1]:
					for j in 3+k:
						var at=p+X*(k*.56+.022*sin(j*7.))+Y*(.885+.091*j)
						box(at,.51,.09,.43,[IVORY,TEAL,IVORY,AZURE][j],CARPET)
						box(at-Z*.212,.46,.014,.017,TRIM)
				obstacle(p,1.98,.68)
		"market":
			for j in 9:
				var c=Z*(j*4.-16.)
				# Brass frame, drawer pulls and painted lintels.
				for s in [-1,1]:
					var front=c+X*2.17*s
					var trim=[TEAL,AZURE,RED,WOOD][(j+2+s)%4]
					box(front+Y*.13,.07,.22,3.54,WOOD,TIMBER)
					box(front+Y*.91,.06,.09,3.54,GOLD,BRASS)
					for k in [-1,0,1]:
						var drawer=front+Z*k*1.14+Y*.68
						box(drawer,.062,.27,1.09,WOOD,TIMBER)
						box(drawer-X*.05*s,.08,.049,.26,GOLD,BRASS)
					box(front+Y*2.67,.17,.22,3.48,trim,TIMBER)
					box(front+Y*2.55,.18,.04,3.49,GOLD,BRASS)
			# Tea and ledger on a pull-out shelf next to Marwan.
			var p=Vector3(1.95,.96,12.77)
			box(p,.46,.065,.89,WOOD,TIMBER)
			obstacle(p,.46,.89)
			box(p+Y*.064+Z*.19,.33,.06,.22,IVORY)
			box(p+Y*.1+Z*.19,.35,.017,.24,AZURE)
			drum(p+Y*.031-Z*.19,.121,.023,IVORY,MARBLE,12)
		"palace":
			var p=Vector3(3.4,1.15,4.03)
			box(p,.64,.04,.32,RED,TIMBER)
			box(p+Y*.029,.6,.019,.3,IVORY)
			beam(p+Vector3(-.2,.05,-.08),p+Vector3(.05,.05,.083),.016,WOOD)
		"home":
			for s in [-1,1]:
				var bed=Vector3(2.6+s*.38,.635,-5.18)
				box(bed,.67,.13,.43,IVORY,CARPET)
				box(bed+Y*.07,.57,.047,.35,IVORY,CARPET)
			if not damage:
				# A narrow table beneath the framed inscription. Books, a
				# brass jug and a pot of herbs share its top.
				var at=Vector3(0,.82,-1.23)
				box(at,2.24,.081,.38,WOOD,TIMBER)
				box(at-Y*.14,2.14,.214,.33,TEAL,TIMBER)
				for s in [-1,1]:
					for f in [-1,1]:
						box(at+Vector3(s*.97,-.42,f*.125),.063,.82,.063,WOOD,TIMBER)
					box(at+Vector3(s*.46,-.14,.183),.142,.044,.038,GOLD,BRASS)
				obstacle(at,2.24,.38)
				planter(at-X*.78+Y*.044,.35,true)
				vessel(at+X*.8+Y*.044,.122,.39,AZURE)
				for k in 4:
					box(at+Vector3(.27+k*.03,.077+.065*k,.01),.31,.064,.21,[RED,IVORY,TEAL,AZURE][k])
				planter(Vector3(2.35,.565,3.03),.29,true)
				planter(Vector3(-.66,.946,-5.49),.31)
				for k in 3:
					box(Vector3(3.37,.6+.063*k,3.),.31,.059,.19,[TEAL,AZURE,RED][k])
				for k in [-1,1]:
					for j in 4:
						var c=Vector3(k*4.71,1.49,j*.083-.19)
						box(c,.05+.03*(j%2),1.81,.087,IVORY.darkened(.05*(j%2)),CARPET)

# Marwan's missing necklace link sits beneath a glass on his work shelf.
# This is a local, optional encounter. It never gates either market exit.
func tea_service():
	tea=preload("res://architecture.gd").new()
	add_child(tea)
	tea.position=TRAY
	tea.begin()
	tea.drum(Vector3.ZERO,.043,.104,Color("934a16"),PANE,18,.067)
	tea.drum(Y*.098,.065,.003,Color("7c2d0b"),0,18)
	tea.drum(Y*.104,.068,.004,GOLD,BRASS,18,.068,false)
	tea.drum(Y*.022,.049,.004,GOLD,BRASS,18,.05,false)
	tea.bake()
	link=MeshInstance3D.new()
	var ring=TorusMesh.new()
	ring.inner_radius=.009
	ring.outer_radius=.014
	ring.rings=18
	ring.ring_segments=7
	link.mesh=ring
	link.position=TRAY+Vector3(-.016,.003,.008)
	link.scale.z=.75
	var metal=StandardMaterial3D.new()
	metal.albedo_color=Color("f6c55e")
	metal.metallic=.67
	metal.roughness=.24
	metal.emission_enabled=true
	metal.emission=Color("92511a")
	link.material_override=metal
	link.visible=memory.get("link",0)<2
	add_child(link)

func search_tray():
	if inspecting:
		if lift<.75: return
		link.hide()
		memory["link"]=2
		inspecting=false
		can_search=false
	elif can_search: inspecting=true
