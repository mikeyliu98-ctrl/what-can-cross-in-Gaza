shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A soft pool of light on the paving under each working street lamp.
global uniform float night;
global uniform float war;
void fragment() {
	float r=length(UV-.5)*2.;
	float fall=pow(max(0.,1.-r),2.2);
	ALBEDO=COLOR.rgb*fall*night*.5*(1.-war);
}
