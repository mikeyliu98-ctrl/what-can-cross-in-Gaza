shader_type sky;
// CC0 Poly Haven Kloofendal 48d Pure Sky. Use measured radiance for
// reflections as well as the visible sky. Separate the solar disc from
// the skylight so a single bright texel cannot swamp the irradiance map.
uniform sampler2D clouds : filter_linear, repeat_enable;
uniform float evening=0.;
uniform float night=0.;
uniform bool gamma_output=false;

void sky() {
	vec3 d=EYEDIR;
	vec3 sun=LIGHT0_DIRECTION;
	// Align the panorama's measured solar peak with the key light. Remap
	// elevation on either side of the peak, keeping the horizon level.
	float azimuth=atan(d.x,d.z)-atan(sun.x,sun.z);
	float elevation=asin(clamp(d.y,0.,1.));
	float angle=asin(clamp(sun.y,.08,.97));
	float row=elevation<angle ? .5-.26758*elevation/angle :
		.23242*(1.-(elevation-angle)/(PI*.5-angle));
	vec3 radiance=texture(clouds,vec2(.59473+azimuth/TAU,row)).rgb;
	float peak=max(.001,max(radiance.x,max(radiance.y,radiance.z)));
	radiance*=min(1.,1.6/peak);
	float h=smoothstep(.0,.13,d.y);
	float glow=max(0.,dot(d,sun));
	vec3 tint=mix(vec3(.86,.95,1.08),vec3(.99,.52,.33),evening);
	vec3 sky=mix(vec3(.59,.62,.65)*tint,radiance*tint*1.21,h);
	sky+=vec3(.09,.18,.22)*tint*(1.-smoothstep(.0,.68,d.y))*(1.-evening*.72);
	if (gamma_output) sky=pow(sky,vec3(.64));
	sky+=vec3(1.,.79,.51)*pow(glow,42.)*.52;
	if(!AT_CUBEMAP_PASS) sky+=vec3(1.,.82,.64)*4.5*smoothstep(.99991,.99999,glow);
	COLOR=mix(sky,vec3(.29,.24,.18),smoothstep(.0,.36,-d.y))*(1.-night);
}
