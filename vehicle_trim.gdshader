shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
global uniform vec3 sun_source;
global uniform float night;
global uniform float dusk;
varying vec3 lamp;

void vertex(){
	lamp = (VIEW_MATRIX * vec4(sun_source, 0.)).xyz;
}

void fragment(){
	if(length(VERTEX)>2.0) discard;
	vec3 albedo=COLOR.rgb;
	float matte=COLOR.a;
	vec3 n=normalize(NORMAL);
	float dot_sun=dot(n,lamp);
	float light=.71+.26*n.y+.09*n.z+.29*max(0.,dot_sun);
	vec3 sky=mix(vec3(.86,.95,1.08),vec3(1.09,1.,.89),smoothstep(.0,.8,dot_sun));
	vec3 shine=reflect(-VIEW,n);
	float rim=pow(1.-clamp(dot(n,VIEW),0.,1.),3.);
	float gloss=smoothstep(.22,.85,shine.y)*.105+pow(max(0.,dot(shine,lamp)),20.)*.45;
	// The driver's skin scatters the overhead light further than the
	// polished trim. Use softer contrast across the palm and knuckles.
	if(matte>.70 && matte<.88){
		light=.85+.14*n.y+.09*n.z+.125*dot_sun;
		sky=mix(sky,vec3(1.),.55);
		gloss*=.24;
	}
	sky*=mix(vec3(1.),vec3(1.09,.92,.75),dusk*(1.-night));
	float grain=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711,.00583))))-.5;
	float lit=mix(1.,.59,night);
	vec3 bounce=vec3(.11,.18,.19)*night*max(0.,n.y);
	vec3 tint=lit*(albedo*(sky*light+bounce+grain*.045)+(gloss+rim*.07)*(1.12-matte));
	if(matte<.15) tint=albedo;
	if(!OUTPUT_IS_SRGB) tint=pow(max(tint,vec3(0.)),vec3(2.2));
	ALBEDO=tint;
}
