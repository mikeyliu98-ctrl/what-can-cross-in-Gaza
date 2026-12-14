shader_type sky;
uniform float evening=0.;

float hash_grid(vec2 p) {
	vec3 u = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	u += dot(u,u.yzx+33.33);
	return fract((u.x+u.y)*u.z);
}
float noise_grid(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash_grid(i),hash_grid(i+vec2(1.,0.)),f.x),
	           mix(hash_grid(i+vec2(0.,1.)),hash_grid(i+vec2(1.)),f.x),f.y);
}
void sky() {
	float height=max(0.,EYEDIR.y);
	float glow=max(0.,dot(EYEDIR,LIGHT0_DIRECTION));
	vec3 horizon=mix(vec3(.71,.74,.72),vec3(.99,.81,.56),pow(glow,6.));
	horizon=mix(horizon,vec3(1.,.51,.27),evening);
	vec3 blue=mix(horizon,mix(vec3(.105,.32,.49),vec3(.115,.108,.26),evening),pow(height,.63));
	vec2 p=EYEDIR.xz*vec2(1.8,3.)/(height+.13);
	float cloud=noise_grid(p)*.57+noise_grid(p*2.83)*.28+noise_grid(p*6.86)*.15;
	cloud=smoothstep(.43,.73,cloud)*smoothstep(.012,.28,height);
	COLOR=mix(blue,mix(vec3(.97,.89,.76),vec3(.84,.43,.32),evening),cloud*.62)+vec3(1.,.79,.45)*(pow(glow,32.)*.28+pow(glow,960.)*1.25);
}
