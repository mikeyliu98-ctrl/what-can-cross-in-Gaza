shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;

// Ground-floor casements and sliding doors are transparent from both sides.
// Leave the sky and probe reflections to the engine. A faint rolled ripple
// breaks their hard edges and a buffed centre leaves traces along the seal.
uniform sampler2D mottling : repeat_enable, filter_linear_mipmap;

void fragment() {
	vec3 n=dot(NORMAL,VIEW)<0. ? -NORMAL : NORMAL;
	vec3 up=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
	vec3 side=cross(up,n);
	float facing=clamp(dot(n,VIEW),0.,1.);
	float fresnel=pow(1.-facing,4.);
	float edge=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
	float seal=1.-smoothstep(.003,.084,edge);
	vec3 streak=texture(mottling,UV*vec2(2.1,.212)).rgb;
	float wipe=texture(mottling,UV*vec2(.34,.81)).r;
	float film=.48*wipe+.52*streak.g;
	float roll=sin(UV.y*26.+UV.x*2.7)*.0019;
	NORMAL=normalize(n+up*((wipe-.5)*.021+roll)+side*((streak.r-.5)*.014));
	ALBEDO=mix(vec3(.012,.036,.032),vec3(.077,.109,.10),film+.24*seal);
	ROUGHNESS=.044+.11*film+.23*seal;
	METALLIC=.24;
	SPECULAR=.66;
	ALPHA=.19+.53*fresnel+.13*film+.17*seal;
}
