shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;

uniform sampler2D mottling : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec3 n=FRONT_FACING ? NORMAL : -NORMAL;
	float rim=pow(1.-clamp(dot(n,VIEW),0.,1.),3.);
	vec2 uv=UV*vec2(.34,.8);
	float wipe=texture(mottling,uv).r;
	float streak=texture(mottling,uv*vec2(7.,.32)).r;
	float film=.48*wipe+.52*streak;
	ALBEDO=mix(vec3(.045,.15,.145),vec3(.39,.55,.49),film);
	ROUGHNESS=.046+.21*film;
	METALLIC=.41;
	ALPHA=.14+.46*rim+film*.16;
	NORMAL=n;
}
