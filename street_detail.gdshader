shader_type spatial;
render_mode cull_disabled;
uniform sampler2D plaster : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D patina : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 plane;
varying float height;
varying flat int surface_kind;

void vertex(){
	vec3 axis=abs(NORMAL);
	plane=axis.y>max(axis.x,axis.z)?VERTEX.xz:vec2(axis.x>axis.z?VERTEX.z:VERTEX.x,VERTEX.y);
	height=VERTEX.y;
	// Street props have no UVs. Reuse block.street's vertex palette so that
	// prebuilt blocks and live streets can share the same paving treatment.
	surface_kind=0;
	if (height<.16 && axis.y>.99) {
		vec3 tint=round(COLOR.rgb*255.);
		if (tint==vec3(137.,125.,105.)) surface_kind=1;
		if (tint==vec3(148.,135.,113.)) surface_kind=2;
		if (tint==vec3(188.,170.,131.)) surface_kind=3;
	}
}
void fragment(){
	float grain=texture(plaster,plane*.68).r;
	float stain=texture(patina,plane*.195).g;
	// Vertex alpha marks glazed surfaces on cars and solar collectors.
	float glass=1.-step(.25,COLOR.a);
	float light=.71+.31*grain+.27*stain;
	float contact=.60+.40*smoothstep(-.03,.46,height+.055*stain);
	vec3 tint=COLOR.rgb;
	float rough=.65+.2*stain+.1*grain;
	if (surface_kind==1 || surface_kind==2) {
		// Cast slabs of slightly different ages. Let subpixel joints fade
		// at oblique angles so that the pavement doesn't crawl in motion.
		float pitch=surface_kind==1?.47:.94;
		vec2 slab=plane/pitch;
		vec2 gap=(.5-abs(fract(slab)-.5))*pitch;
		vec2 footprint=max(fwidth(plane)*.55,vec2(.001));
		vec2 joints=(1.-smoothstep(.004-footprint,.012+footprint,gap))*
			(1.-smoothstep(vec2(.012),vec2(.07),footprint));
		float seam=max(joints.x,joints.y);
		float age=fract(dot(fract(floor(slab)*vec2(.614,.827)),vec2(4.21,6.14)));
		tint*=mix(vec3(.86,.86,.89),vec3(1.11,1.08,1.02),age);
		contact=.84-.44*seam;
		light*=.68+.46*grain+.27*stain;
		rough=clamp(.65+.25*grain+.12*seam,.5,1.);
	} else if (surface_kind==3) {
		// Old paint has been rubbed away where aggregate is exposed.
		contact=1.;
		tint=mix(vec3(.21,.21,.2),tint,smoothstep(.22,.62,.75*grain+.25*stain));
	}
	float grazing=1.-abs(dot(NORMAL,VIEW));
	ALBEDO=tint*mix(light*contact,.63+.6*grazing*grazing,glass);
	ROUGHNESS=mix(rough,.092+.09*stain,glass);
	AO=mix(contact,1.,glass);
	METALLIC=glass*.27;
	SPECULAR=mix(.31,.78,glass);
}
