shader_type spatial;
render_mode cull_disabled;
// Street lamp heads: dull glass by day, sodium or LED light after dark.
global uniform float night;
global uniform float dusk;
void fragment() {
	float on=step(.5,COLOR.a)*dusk;
	ALBEDO=COLOR.rgb*.55;
	ROUGHNESS=.35;
	EMISSION=COLOR.rgb*on*mix(1.2,4.,night);
}
