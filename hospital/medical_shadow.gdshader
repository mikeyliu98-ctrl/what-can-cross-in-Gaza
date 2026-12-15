shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, depth_draw_never, fog_disabled;

// Distance to a footprint in metres. The dark core follows the furniture
// and rolls off outside the edge instead of fading beneath the desk.
void fragment() {
	vec2 d=abs(UV)-UV2;
	float dist=length(max(d,vec2(0.)))+min(max(d.x,d.y),0.);
	ALBEDO=vec3(.039,.032,.018);
	ALPHA=.49*(1.-smoothstep(-.23,.56,dist))*(1.-smoothstep(24.,53.,length(VERTEX)));
}
