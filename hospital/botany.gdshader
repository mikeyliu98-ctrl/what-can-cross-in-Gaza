shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D sprays : source_color, filter_linear_mipmap, repeat_disable;
global uniform float night;

void vertex() {
	// All stems on the same branch share the slow sway. The outer leaves
	// flutter out of phase. UV.y=1 anchors each spray to the wood.
	float gust = sin(dot(VERTEX.xz, vec2(.5,.3)) + TIME * 1.36);
	float ripple = sin(TIME * 3.2 + VERTEX.x * 2.4 + VERTEX.y * 1.9);
	VERTEX.xz += vec2(1.,.36) * (1.-UV.y) * (.027*gust + .009*ripple);
}

void fragment() {
	vec4 frond=texture(sprays,UV);
	ALPHA=frond.a;
	ALPHA_SCISSOR_THRESHOLD=.36;
	// Vertex normals follow the crown, not the rectangular card plane.
	NORMAL=normalize(NORMAL);
	ALBEDO=frond.rgb*COLOR.rgb;
	ROUGHNESS=.88;
	EMISSION=ALBEDO*(1.-night)*.18;
}
