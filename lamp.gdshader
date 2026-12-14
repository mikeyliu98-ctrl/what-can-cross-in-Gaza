shader_type spatial;
render_mode cull_disabled;
// Street lamp heads: dull glass by day, sodium or LED light after dark.
global uniform float night;
global uniform float dusk;
global uniform float war;
void fragment() {
	// Alpha .6: street and minaret lights after dusk. Alpha 1: indoor lamps.
	float on=(COLOR.a>.8 ? .55+.45*dusk : step(.5,COLOR.a)*dusk)*(1.-war);
	ALBEDO=COLOR.rgb*.55;
	ROUGHNESS=.35;
	EMISSION=COLOR.rgb*on*mix(1.2,4.,night);
}
