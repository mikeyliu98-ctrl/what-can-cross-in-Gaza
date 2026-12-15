extends "res://hospital/palette.gd"
# A civilian high-roof van, modelled in metres. +Z points towards the street.
const ENAMEL=Color("f1f0ea")
const RED=Color("ce2527")
const TRACER=Color("efa841")
const RUBBER=Color("232426")
const TRIM_DARK=Color("34383a")
const LENS=Color("243941")
const SILVER=Color("b8bdbd")
const CHROME=Color("e0e5e2")
const METAL=1
const TYRE=2
const LAMP=3
const TINT=4
const ARCH_R=.422
const AXLE=.359
const WHEELS=[-1.76,1.854]
const SIDE=.954
const REAR=-2.786

# One opaque batch. The material index is constant per face. Road dust
# accumulates low on the sills and at the trailing edge of the wheel arches.
const COATING="""
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D dirt : repeat_enable, filter_linear_mipmap;
varying vec3 p;
varying vec2 plane;
void vertex(){
	p=VERTEX;
	vec3 a=abs(NORMAL);
	plane=a.y>max(a.x,a.z)?p.xz:vec2(a.x>a.z?p.z:p.x,p.y);
}
void fragment(){
	int kind=int(UV.x+.5);
	vec3 c=COLOR.rgb;
	float streak=texture(dirt,plane*vec2(.88,.16)).g;
	float grain=texture(dirt,plane*2.7).r;
	float aft=min(abs(p.z+2.32),abs(p.z-1.29));
	float splash=1.-smoothstep(.0,.56,aft);
	float dust=(1.-smoothstep(.18,.75+splash*.4,p.y))*(.2+.65*grain+.42*streak);
	dust=clamp(dust,0.,1.);
	bool matte=kind==2;
	if(matte) dust*=.45;
	float dirtiness=dust*.38+.04*(1.-streak);
	ALBEDO=mix(c,vec3(.39,.31,.23),dirtiness);
	METALLIC=kind==1?.76:kind==4?.36:.015;
	ROUGHNESS=min(.98,(matte?.68:kind==4?.075:.21)+.33*dust+.09*grain);
	if(kind==4){
		// Darken the upper privacy glass and catch light on its lower lip.
		ALBEDO*=.74+.28*smoothstep(1.33,1.98,p.y);
	}
	SPECULAR=matte?.25:.55;
	if(kind==3){
		float flute=pow(.5+.5*cos(plane.x*510.),2.);
		float close=1.-smoothstep(.003,.012,fwidth(plane.x));
		EMISSION=c*(.2+flute*close*.36);
		ROUGHNESS=.165;
	}
	NORMAL=FRONT_FACING?NORMAL:-NORMAL;
}
"""

func build():
	begin()
	_lower_body()
	_cab()
	_roof()
	_tailgate()
	for s in [-1,1]:
		_panels(s)
		_mirror(s)
		for z in WHEELS:
			_wheel(s,z)
	var coating=ShaderMaterial.new()
	coating.shader=Shader.new()
	coating.shader.code=COATING
	coating.set_shader_parameter("dirt",preload("res://textures/worn_mossy_plasterwall.jpg"))
	_finish_mesh(coating)
	_glazing()
	# The sloped bonnet gives the chase camera room just above the nose.
	_collider(Vector3(0,1.22,-.669),Vector3(1.94,2.38,4.45))
	_collider(Vector3(0,.84,1.87),Vector3(1.94,1.62,.65))
	_collider(Vector3(0,.58,2.52),Vector3(1.94,1.1,.65))

func _finish_mesh(material):
	mesh_tool.index()
	var instance=MeshInstance3D.new()
	instance.mesh=mesh_tool.commit()
	mesh_tool.clear()
	instance.material_override=material
	add_child(instance)
	return instance

func _collider(p,size):
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=size
	shape.position=p
	add_child(shape)

func _letters(p,yaw,label,w,tint,arabic=false,pitch=0.):
	var line=Label3D.new()
	line.text=label
	line.position=p
	line.rotation=Vector3(pitch,yaw,0)
	line.font=preload("res://fonts/NotoSansArabic-Regular.ttf") if arabic else preload("res://fonts/barlow-Barlow-Bold.ttf")
	line.font_size=96
	line.pixel_size=w/line.font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,96).x
	line.outline_size=0
	line.modulate=tint
	line.shaded=true
	line.double_sided=false
	line.visibility_range_end=clampf(w*34.,12.,30.)
	add_child(line)

# Cross-sections for the side panels just below the window line.
func _lower_body():
	box(Y*.43,1.45,.31,5.48,RUBBER,TYRE)
	box(Vector3(0,.94,-.264),1.857,.232,4.84,ENAMEL)
	for s in [-1,1]:
		var side=X*s
		var x=side*SIDE
		for span in [[-2.69,WHEELS[0]-ARCH_R],[WHEELS[0]+ARCH_R,WHEELS[1]-ARCH_R],[WHEELS[1]+ARCH_R,2.64]]:
			var mid=(span[0]+span[1])*.5
			var w=span[1]-span[0]
			box(side*.85+Y*.582+Z*mid,.208,.496,w,ENAMEL)
			box(side*.87+Y*.423+Z*mid,.21,.159,w,TRIM_DARK,TYRE)
			box(side*.885+Y*.49+Z*mid,.19,.018,w,Color("636364"),TYRE)
		for z in WHEELS:
			var c=Z*z+Y*AXLE
			# Cut the arches into the panels, with a folded lip and dark liner.
			var a=Z
			for i in range(1,17):
				var b=Z.rotated(-X,i*PI/16)
				var u=c+x+a*ARCH_R
				var v=c+x+b*ARCH_R
				face(u,v,Vector3(v.x,.83,v.z),Vector3(u.x,.83,u.z),ENAMEL)
				face(u,v,v-side*.26,u-side*.26,TRIM_DARK,TYRE)
				face(u,v,v+b*.04+side*.014,u+a*.04+side*.014,ENAMEL)
				face(u+a*.04+side*.014,v+b*.04+side*.014,v+b*.055,u+a*.055,ENAMEL)
				a=b
			box(side*.83+c-Y*.081,.25,.16,.75,TRIM_DARK,TYRE)
			box(side*.835+c-Z*.427-Y*.098,.21,.283,.024,RUBBER,TYRE)
		face(x+Y*.83-Z*2.69,x+Y*1.36-Z*2.69,x+Y*1.36+Z*2.16,x+Y*.83+Z*2.16,ENAMEL)
		face(x+Y*.83+Z*2.16,x+Y*1.36+Z*2.16,x+Y*1.07+Z*2.64,x+Y*.83+Z*2.64,ENAMEL)
		box(side*.958+Y*.925-Z*.04,.043,.071,5.29,TRIM_DARK,TYRE)
		box(side*.978+Y*.951-Z*.04,.012,.013,5.277,Color("696b6b"),TYRE)
		for span in [[-.24,4.88,1.158,.23,RED],[-.24,4.88,1.309,.026,RED],[-.24,4.88,1.005,.028,TRACER]]:
			box(side*.955+Y*span[2]+Z*span[0],.004,span[3],span[1],span[4])
		for dz in [-2.51,.99,2.48]:
			box(side*.981+Y*.457+Z*dz,.022,.054,.137,RUBBER,TYRE)
			box(side*.996+Y*.457+Z*dz,.01,.04,.109,TRACER,LAMP)
		# Wrap the belt around the rear radius.
		for level in [[.33,.5,TRIM_DARK],[.5,1.043,ENAMEL],[1.043,1.273,RED],[1.273,1.36,ENAMEL]]:
			var a=x-Z*2.69
			var b=side*.859+Z*REAR
			face(a+Y*level[0],a+Y*level[1],b+Y*level[1],b+Y*level[0],level[2])

func _wheel(s,z):
	var side=s*X
	var c=Y*AXLE+Z*z
	# Tire carcass, rolled flange, dished steel wheel and axle cap.
	var sections=[
		[.733,.0,RUBBER],[.733,.31,RUBBER],[.759,.355,RUBBER],[.814,.36,TRIM_DARK],
		[.917,.36,TRIM_DARK],[.955,.35,RUBBER],[.974,.31,TRIM_DARK],
		[.978,.278,RUBBER],[.972,.238,RUBBER],[.965,.217,TRIM_DARK],
		[.972,.217,SILVER],[.971,.202,CHROME],[.944,.191,TRIM_DARK],
		[.950,.178,SILVER],[.969,.109,SILVER],[.983,.086,SILVER],
		[.986,.057,RUBBER],[.999,.051,TRIM_DARK],[.999,.0,TRIM_DARK]]
	var segments=28
	var a=Z
	for j in range(1,segments+1):
		var b=Z.rotated(X,j*TAU/segments)
		for k in range(1,sections.size()):
			var f=sections[k-1]
			var t=sections[k]
			var u=c+side*f[0]
			var v=c+side*t[0]
			face(u+a*f[1],u+b*f[1],v+b*t[1],v+a*t[1],t[2],TYRE if k<10 else METAL)
		for g in [.81,.875,.92]:
			var p=c+side*g
			var h=side*.009
			face(p+a*.362,p+b*.362,p+h+b*.362,p+h+a*.362,RUBBER,TYRE)
		a=b
	for j in 12:
		var r=Z.rotated(X,j*TAU/12)
		var t=r.cross(X)
		var p=c+side*.964+r*.147
		for k in 8:
			var g=r*cos(k*TAU/8)*.023+t*sin(k*TAU/8)*.019
			var h=r*cos((k+1)*TAU/8)*.023+t*sin((k+1)*TAU/8)*.019
			face(p,p+g,p+h,p,RUBBER,TYRE)
		if j%2==0:
			solid(c+side*.984+r*.08,r*.013,t*.013,side*.017,TRIM_DARK,METAL)

# Above the shoulder the bodywork tapers slightly inwards.
func _skin(s,y,z,out=0.):
	return X*s*(SIDE-.09*(y-1.36)+out)+Y*y+Z*z

func _patch(s,lo,hi,left,right,out,tint,material=0):
	face(_skin(s,lo,left,out),_skin(s,hi,left,out),_skin(s,hi,right,out),_skin(s,lo,right,out),tint,material)

func _panels(s):
	var side=s*X
	_patch(s,1.36,2.16,-2.69,.55,0,ENAMEL)
	face(_skin(s,1.36,-2.69),_skin(s,2.16,-2.69),Z*REAR+Y*2.16+side*.787,Z*REAR+Y*1.36+side*.859,ENAMEL)
	for span in [[-2.56,-1.23],[-1.171,.244]]:
		# Two inset privacy windows. The upper panes slide on a narrow channel.
		_patch(s,1.409,2.045,span[0],span[1],.008,RUBBER,TYRE)
		_patch(s,1.443,2.011,span[0]+.034,span[1]-.034,.013,LENS,TINT)
		_patch(s,1.434,1.839,span[0]+.034,span[1]-.034,.016,Color("617880"),TINT)
		_patch(s,1.826,1.848,span[0]+.034,span[1]-.034,.019,RUBBER,TYRE)
		var bar=lerpf(span[0],span[1],.66)
		_patch(s,1.85,2.011,bar,bar+.024,.022,RUBBER,TYRE)
	# Sliding door track, panel joints and recessed latches.
	for z in [-1.198,.448,.536,2.145]:
		box(side*.959+Y*.927+Z*z,.009,.862 if z<1. else .223,.011,Color("635e58"),TYRE)
		if z<1.: _patch(s,1.36,2.107,z-.006,z+.006,.009,Color("736e67"),TYRE)
	beam(_skin(s,2.107,-1.2,.007),_skin(s,2.107,.448,.007),.012,Color("736e67"),TYRE)
	box(side*.967+Y*1.354-Z*1.898,.024,.035,1.459,TRIM_DARK,TYRE)
	box(side*.981+Y*1.368-Z*1.898,.012,.014,1.46,SILVER,METAL)
	for z in [.222,.742]:
		box(side*.966+Y*1.186+Z*z,.025,.089,.215,RED.darkened(.4))
		box(side*.978+Y*1.19+Z*z,.035,.064,.196,RUBBER,TYRE)
		box(side*.999+Y*1.2+Z*z,.022,.035,.183,TRIM_DARK,TYRE)
		for j in [-1,1]:
			box(side*.993+Y*1.19+Z*(z+.082*j),.051,.042,.016,TRIM_DARK,TYRE)
	_letters(_skin(s,1.627,-.463,.027),s*PI/2,"إسعاف",.818,Color.WHITE,true,-.09)
	_letters(side*.962+Y*1.157-Z*1.16,s*PI/2,"AMBULANCE",1.205,Color.WHITE)
	# The cab pillars and window reveal.
	_patch(s,1.36,2.16,.55,.647,0,ENAMEL)
	_patch(s,1.36,1.437,.633,2.1,0,ENAMEL)
	_patch(s,2.075,2.16,.633,1.57,0,ENAMEL)
	face(_skin(s,1.36,2.026),_skin(s,2.16,1.433),_skin(s,2.16,1.57),_skin(s,1.36,2.16),ENAMEL)
	_patch(s,1.429,2.081,.639,.68,.007,RUBBER,TYRE)
	_patch(s,1.416,1.45,.64,2.047,.008,RUBBER,TYRE)
	_patch(s,2.045,2.086,.64,1.53,.008,RUBBER,TYRE)
	_patch(s,1.447,1.75,1.749,1.774,.009,RUBBER,TYRE)
	face(_skin(s,1.443,1.923,.007),_skin(s,2.072,1.459,.007),_skin(s,2.072,1.507,.007),_skin(s,1.443,1.977,.007),RUBBER,TYRE)

func _mirror(s):
	var side=s*X
	beam(_skin(s,1.479,1.927),side*1.096+Y*1.5+Z*1.857,.045,TRIM_DARK,TYRE)
	beam(_skin(s,1.643,1.833),side*1.084+Y*1.628+Z*1.886,.038,TRIM_DARK,TYRE)
	var p=side*1.086+Y*1.596+Z*1.858
	_round_box(p,.168,.291,.102,.027,TRIM_DARK,TYRE)
	box(p-Z*.05+Y*.025,.145,.182,.014,SILVER,TINT)
	box(p-Z*.05-Y*.093,.145,.041,.014,SILVER,TINT)
	box(p+Z*.053,.145,.028,.01,TRACER,LAMP)
	box(p+Z*.059,.139,.006,.003,Color("efc979"),LAMP)

# Bevels on close-up details catch the sky at oblique angles.
func _round_box(p,w,h,d,r,tint,material):
	var a=Vector3(w*.5,h*.5,d*.5)
	var points=[
		Vector3(-a.x+r,-a.y,0),Vector3(-a.x,-a.y+r,0),Vector3(-a.x,a.y-r,0),Vector3(-a.x+r,a.y,0),
		Vector3(a.x-r,a.y,0),Vector3(a.x,a.y-r,0),Vector3(a.x,-a.y+r,0),Vector3(a.x-r,-a.y,0)]
	var bevel=minf(r*.57,a.z*.5)
	var offset=Z*(a.z-bevel)
	for j in 8:
		var u=points[j]
		var v=points[(j+1)%8]
		face(p+u-offset,p+v-offset,p+v+offset,p+u+offset,tint,material)
		for s in [-1,1]:
			var center=p+Z*a.z*s
			var fu=center+u-Vector3(signf(u.x),signf(u.y),0)*bevel
			var fv=center+v-Vector3(signf(v.x),signf(v.y),0)*bevel
			face(p+u+offset*s,p+v+offset*s,fv,fu,tint,material)
			face(center,fu,fv,center,tint,material)

func _roof():
	# Captured cross-sections over the drip edge and rounded roof shoulders.
	var profile=[
		[.882,2.16,1.57,-2.69],[.884,2.185,1.548,-2.69],[.862,2.205,1.521,-2.69],
		[.853,2.353,1.391,-2.69],[.821,2.405,1.31,-2.674],[.766,2.443,1.207,-2.64],
		[.63,2.468,1.115,-2.579],[.0,2.484,1.059,-2.54]]
	for s in [-1,1]:
		# Stop the cap inside the rear chamfer, level with each side section.
		var u=Vector3(s*.787,2.16,REAR)
		for i in range(1,profile.size()):
			var f=profile[i-1]
			var t=profile[i]
			var a=X*s*f[0]+Y*f[1]
			var b=X*s*t[0]+Y*t[1]
			face(a+Z*f[3],a+Z*f[2],b+Z*t[2],b+Z*t[3],ENAMEL if i!=2 else TRIM_DARK)
			var nose_a=Y*f[1]+Z*(f[2]+.08*f[0]/.882)
			var nose_b=Y*t[1]+Z*(t[2]+.08*t[0]/.882)
			face(a+Z*f[2],b+Z*t[2],nose_b,nose_a,ENAMEL)
			var v=b+Z*t[3]-(s*X+Z)*minf(.095,t[0])
			face(a+Z*f[3],u,v,b+Z*t[3],ENAMEL)
			face(u,v,Vector3(0,v.y,v.z),Vector3(0,u.y,u.z),ENAMEL)
			u=v
		for z in [-2.496,-.04,1.115]:
			box(Vector3(.859*s,2.272,z),.035,.112,.232,TRIM_DARK,TYRE)
			box(Vector3(.877*s,2.272,z),.021,.088,.211,RED,LAMP)
			box(Vector3(.889*s,2.272,z),.012,.041,.176,Color("ec6753"),LAMP)
		for j in 3:
			box(Vector3(s*(.154+j*.167),2.483,-1.04),.054,.024,2.813,ENAMEL)
		# Service lightbar with lenses, internal reflectors and central speaker grille.
		box(Vector3(.465*s,2.509,.851),.095,.079,.35,TRIM_DARK,TYRE)
		box(Vector3(.481*s,2.614,.851),.546,.122,.254,RED,LAMP)
		box(Vector3(.759*s,2.614,.851),.035,.109,.21,RED,LAMP)
		for n in 4:
			box(Vector3(s*(.294+.127*n),2.618,.851),.101,.065,.258,Color("f65b44"),LAMP)
		box(Vector3(.212*s,2.614,.851),.107,.119,.253,CHROME,LAMP)
	box(Vector3(0,2.272,-2.788),.626,.092,.028,TRIM_DARK,TYRE)
	box(Vector3(0,2.272,-2.806),.569,.059,.011,RED,LAMP)
	box(Vector3(0,2.55,.851),1.526,.031,.281,TRIM_DARK,TYRE)
	box(Vector3(0,2.677,.851),1.521,.024,.266,RED)
	box(Vector3(0,2.617,.851),.31,.119,.254,RUBBER,TYRE)
	for i in 3: box(Vector3(0,2.587+i*.028,.981),.296,.014,.025,SILVER,METAL)
	box(Vector3(0,2.538,-1.038),.612,.095,.705,TRIM_DARK,TYRE)
	box(Vector3(0,2.59,-1.038),.722,.092,.744,ENAMEL)
	beam(Vector3(.184,2.46,.163),Vector3(.191,2.856,-.27),.012,TRIM_DARK,TYRE)

func _tailgate():
	box(Vector3(0,.841,-2.698),1.718,1.038,.179,ENAMEL)
	face(Vector3(-.859,1.36,REAR),Vector3(-.787,2.16,REAR),Vector3(.787,2.16,REAR),Vector3(.859,1.36,REAR),ENAMEL)
	box(Vector3(0,1.157,REAR),1.72,.23,.012,RED)
	box(Vector3(0,.962,REAR-.013),.013,1.244,.018,TRIM_DARK,TYRE)
	box(Vector3(0,.417,REAR-.012),1.9,.199,.139,TRIM_DARK,TYRE)
	box(Vector3(0,.303,REAR-.053),1.144,.079,.153,RUBBER,TYRE)
	box(Vector3(0,.348,REAR-.066),1.12,.021,.143,SILVER,METAL)
	for s in [-1,1]:
		var x=X*s
		var b=x*.363+Z*REAR
		box(b+Y*1.231-Z*.018,.698,1.501,.044,ENAMEL)
		box(b+Y*1.157-Z*.043,.698,.23,.01,RED)
		box(b+Y*1.006-Z*.043,.698,.035,.01,TRACER)
		box(b+Y*1.684-Z*.044,.657,.623,.021,RUBBER,TYRE)
		box(b+Y*1.684-Z*.06,.592,.551,.015,LENS,TINT)
		box(b+Y*1.54-Z*.07,.592,.264,.009,Color("617880"),TINT)
		box(b+Y*1.368-Z*.072,.585,.026,.031,TRIM_DARK,TYRE)
		box(b+Y*1.111+x*.37,.016,1.62,.023,TRIM_DARK,TYRE)
		for y in [.65,1.61]:
			box(b+x*.357+Y*y-Z*.036,.113,.062,.059,SILVER,METAL)
		for row in range(3):
			var p=b+Y*(.682+row*.108)-Z*.045
			face(p-x*.335,p-x*.335+Y*.072,p+x*.335-Y*.081,p+x*.335-Y*.153,RED if row!=1 else TRACER)
		# Separate stacked rear lenses.
		var tail=x*.807+Z*REAR+Y*1.105
		box(tail,.141,.737,.063,TRIM_DARK,TYRE)
		for i in 4:
			box(tail-Z*.039+Y*(i*.176-.263),.125,.166,.051,[RED,CHROME,TRACER,RED][i],LAMP)
		box(Vector3(s*.774,.396,REAR-.09),.206,.056,.031,RED,LAMP)
	box(Vector3(.121,1.141,REAR-.069),.168,.059,.046,RUBBER,TYRE)
	box(Vector3(-.354,.844,REAR-.053),.431,.142,.046,TRIM_DARK,TYRE)
	box(Vector3(-.354,.844,REAR-.079),.412,.119,.012,Color("dcdac6"))
	_letters(Vector3(-.354,.844,REAR-.09),PI,"A  •  07",.225,RUBBER)
	_letters(Vector3(.365,1.554,REAR-.087),PI,"إسعاف",.506,Color.WHITE,true)
	_letters(Vector3(-.36,1.157,REAR-.058),PI,"AMBULANCE",.61,Color.WHITE)

# Curved windscreen and the bonnet use a common normalized lateral coordinate.
func _screen(u,v):
	return Vector3(u*lerpf(.954,.882,v),1.36+.8*v,2.24-.59*v-.08*u*u)

func _hood(u,v):
	return Vector3(u*SIDE,1.07+.29*v,2.72-.48*v-.08*u*u)

func _cab():
	for i in 16:
		var u=i*.125-1.
		var v=u+.125
		face(_hood(u,0),_hood(u,1),_hood(v,1),_hood(v,0),ENAMEL)
		face(_hood(u,0),_hood(v,0),_hood(v,0)-Y*.66,_hood(u,0)-Y*.66,ENAMEL)
		for strip in [[0.,.042],[.943,1.]]:
			face(_screen(u,strip[0]),_screen(u,strip[1]),_screen(v,strip[1]),_screen(v,strip[0]),RUBBER,TYRE)
	# Charcoal bumper blending toward the side panels around two curved corners.
	var lip=[Vector2(0,2.842),Vector2(.726,2.842),Vector2(.816,2.836),
		Vector2(.901,2.806),Vector2(.953,2.756),Vector2(.98,2.661),Vector2(.98,2.448)]
	for s in [-1,1]:
		for i in range(1,lip.size()):
			var f=lip[i-1]
			var t=lip[i]
			var a=Vector3(s*f.x,.338,f.y)
			var b=Vector3(s*t.x,.338,t.y)
			var rim_a=Vector3(s*f.x*.989,.642,f.y-.026)
			var rim_b=Vector3(s*t.x*.989,.642,t.y-.026)
			face(a,b,b+Y*.262,a+Y*.262,TRIM_DARK,TYRE)
			face(a+Y*.262,b+Y*.262,rim_b,rim_a,TRIM_DARK,TYRE)
			face(rim_a,rim_b,rim_b-X*s*.035-Z*.143,rim_a-X*s*.035-Z*.143,TRIM_DARK,TYRE)
			face(a,b,b-X*s*.16-Z*.18,a-X*s*.16-Z*.18,RUBBER,TYRE)
	box(Vector3(0,.438,2.841),1.014,.131,.044,RUBBER,TYRE)
	for j in 3:
		box(Vector3(0,.399+j*.041,2.862),.997,.013,.024,Color("5d6567"),TYRE)
	for s in [-1,1]:
		face(_screen(s,0),_screen(s,1),_screen(.913*s,1),_screen(.913*s,0),ENAMEL)
		face(_screen(.913*s,0),_screen(.913*s,1),_screen(.869*s,1),_screen(.869*s,0),RUBBER,TYRE)
		beam(_hood(.774*s,.01),_hood(.91*s,.984),.011,Color("807b72"))
		var p=_screen(s*.41,.029)+Z*.025
		beam(p,_screen(s*.414-.29,.127)+Z*.021,.017,RUBBER,TYRE)
		beam(_screen(s*.414-.433,.157)+Z*.04,_screen(s*.414+.39,.079)+Z*.04,.024,RUBBER,TYRE)
		_round_box(Vector3(.687*s,.482,2.841),.232,.132,.029,.024,RUBBER,TYRE)
		box(Vector3(.687*s,.482,2.856),.166,.094,.023,SILVER,TINT)
		box(Vector3(.687*s,.482,2.874),.133,.06,.018,Color("c5d7d2"),LAMP)
		_headlamp(s)
	var c=Z*2.722+Y*.855
	face(c-X*.434-Y*.195,c-X*.547+Y*.194,c+X*.547+Y*.194,c+X*.434-Y*.195,RUBBER,TYRE)
	for i in 4:
		box(c+Z*.018+Y*(.166-i*.082),1.062-i*.047,.031,.034,SILVER,METAL)
		box(c+Z*.035+Y*(.178-i*.082),1.062-i*.047,.007,.014,CHROME,METAL)
	for i in range(-4,5):
		box(c+Z*.006+X*i*.092,.015,.287,.014,TRIM_DARK,TYRE)
	box(Vector3(0,.625,2.84),.497,.146,.039,RUBBER,TYRE)
	box(Vector3(0,.625,2.865),.468,.121,.016,Color("ede6c6"))
	_letters(Vector3(0,.625,2.877),0,"A  •  07",.238,RUBBER)
	_letters(_hood(0,.475)+Y*.011,0,"AMBULANCE",1.206,RED,false,-1.027)
	_dashboard()

func _headlamp(s):
	# A swept lens and segmented reflectors following the bow of the nose.
	var a=X*s*.538+Y*.803+Z*2.712
	var b=X*s*.931+Y*.849+Z*2.669
	var c=X*s*.931+Y*1.053+Z*2.669
	var d=X*s*.583+Y*1.035+Z*2.712
	face(a,b,c,d,TRIM_DARK,TYRE)
	for i in 3:
		var left=[.047,.445,.749][i]
		var right=[.428,.73,.941][i]
		var lo=a.lerp(b,left)+Y*.019+Z*.012
		var hi=d.lerp(c,left)-Y*.019+Z*.012
		var rlo=a.lerp(b,right)+Y*.019+Z*.012
		var rhi=d.lerp(c,right)-Y*.019+Z*.012
		face(lo,hi,rhi,rlo,TRACER if i==2 else Color("afbfbc"),LAMP)
		if i<2:
			var p=lo.lerp(rhi,.5)+Z*.013
			for j in 12:
				var u=X.rotated(Z,j*TAU/12)
				var v=X.rotated(Z,(j+1)*TAU/12)
				face(p+u*.047,p+v*.047,p+v*.054,p+u*.054,SILVER,METAL)
				face(p,p+u*.047,p+v*.047,p,Color("f7eccf"),LAMP)
	beam(a,d,.018,SILVER,METAL)
	beam(c,d,.014,SILVER,METAL)

func _dashboard():
	# Dark cabin, headrests, dashboard, steering rim, sun visors and rear view mirror.
	box(Vector3(0,1.616,.536),1.792,1.115,.048,Color("414747"),TYRE)
	box(Vector3(0,1.747,.558),.657,.344,.024,RUBBER,TYRE)
	box(Vector3(0,1.746,.581),.617,.31,.024,LENS,TINT)
	box(Vector3(0,1.279,1.978),1.827,.188,.469,TRIM_DARK,TYRE)
	box(Vector3(0,1.369,1.987),1.816,.073,.347,RUBBER,TYRE)
	box(Vector3(0,2.082,1.601),.027,.158,.031,RUBBER,TYRE)
	box(Vector3(0,2.009,1.606),.224,.073,.047,TRIM_DARK,TYRE)
	box(Vector3(0,2.135,1.105),1.737,.046,.928,Color("777672"),TYRE)
	for s in [-1,1]:
		box(Vector3(.46*s,2.088,1.498),.614,.051,.172,Color("777672"),TYRE)
		var c=X*s*.501+Z*1.038
		box(c+Y*1.048,.592,.192,.685,TRIM_DARK,TYRE)
		solid(c+Y*1.331-Z*.265,X*.256,Y*.336-Z*.056,Z*.088,Color("545a61"),TYRE)
		for j in [-1,1]:
			box(c+Y*1.715-Z*.328+X*.091*j,.018,.118,.018,SILVER,METAL)
		_round_box(c+Y*1.814-Z*.328,.319,.184,.149,.037,TRIM_DARK,TYRE)
		box(Vector3(.897*s,1.184,1.337),.083,.478,1.499,TRIM_DARK,TYRE)
		box(Vector3(.837*s,1.294,1.216),.079,.077,.466,RUBBER,TYRE)
		box(Vector3(.844*s,1.373,1.387),.039,.042,.18,SILVER,METAL)
	var wheel=Vector3(.514,1.466,1.654)
	var normal=Vector3(0,.631,-.776)
	for j in 20:
		var p=wheel+X.rotated(normal,j*TAU/20)*.177
		var q=wheel+X.rotated(normal,(j+1)*TAU/20)*.177
		beam(p,q,.023,RUBBER,TYRE)
		if j%5==0: beam(p,wheel,.027,TRIM_DARK,TYRE)
	box(wheel,.117,.094,.071,RUBBER,TYRE)

func _glazing():
	begin()
	for i in 16:
		var u=lerpf(-.88,.88,i/16.)
		var v=u+.11
		face(_screen(u,.036),_screen(u,.954),_screen(v,.954),_screen(v,.036),LENS)
	for s in [-1,1]:
		face(_skin(s,1.44,.654),_skin(s,2.068,.654),_skin(s,2.068,1.474),_skin(s,1.44,1.955),LENS)
	var glass=StandardMaterial3D.new()
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	glass.albedo_color=Color(.139,.246,.31,.518)
	glass.metallic=.29
	glass.roughness=.08
	glass.metallic_specular=.91
	_finish_mesh(glass).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
