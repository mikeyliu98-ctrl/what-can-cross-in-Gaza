shader_type sky;
uniform float evening=0.;
uniform float night=0.;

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
	float cloud=noise_grid(p)*.51+noise_grid(p*2.83)*.26+noise_grid(p*6.86)*.14;
	cloud+=noise_grid(p*14.1)*.063+noise_grid(p*31.7)*.027;
	float rim=1.-smoothstep(.0,.11,abs(cloud-.54));
	cloud=smoothstep(.43,.73,cloud)*smoothstep(.012,.28,height);
	vec3 day=mix(blue,mix(vec3(.97,.89,.76),vec3(.84,.43,.32),evening),cloud*.73)+vec3(1.,.79,.45)*(pow(glow,32.)*.28+pow(glow,960.)*1.25);
	day+=vec3(1.,.864,.606)*rim*pow(glow,5.)*cloud*.64;
	day+=vec3(1.,.882,.62)*smoothstep(.99991,.99998,glow)*4.5;
	day=mix(day,vec3(.39,.355,.31),smoothstep(.01,.17,-EYEDIR.y));
	// Night: a deep blue dome, city haze along the horizon, stars and the moon.
	vec3 dark=mix(vec3(.11,.1,.13),vec3(.012,.02,.045),pow(height,.42));
	vec2 grid=EYEDIR.xz/(height+1.)*260.;
	float star=step(.9965,hash_grid(floor(grid)))*smoothstep(.06,.3,height);
	star*=smoothstep(.5,.0,length(fract(grid)-.5))*(.5+.5*hash_grid(floor(grid)+7.));
	vec3 moon=vec3(.86,.88,.95)*(smoothstep(.9994,.9997,glow)*1.6+pow(glow,90.)*.06);
	dark+=vec3(.75,.8,.95)*star*(1.-cloud)+moon;
	dark=mix(dark,vec3(.05,.055,.07),cloud*.5);
	COLOR=mix(day,dark,night);
}
