shader_type spatial;
render_mode cull_disabled;
// The drops share one mesh. A complete flight lasts 0.13–0.32 s.
// Keep motion continuous while the camera stops to take a postcard.
void vertex() {
	float t=UV.x;
	float speed=.64+.91*t;
	float age=fract(TIME*(4.905/speed)+UV.y)*(speed/4.905);
	float height=age*(speed-4.905*age);
	VERTEX.y+=height;
	VERTEX.xz+=NORMAL.xz*(.02+age*(.26+.32*t));
}
void fragment() {
	ALBEDO=vec3(.64,.81,.82);
	ROUGHNESS=.105;
	SPECULAR=.87;
	EMISSION=vec3(.12,.14,.15);
}
