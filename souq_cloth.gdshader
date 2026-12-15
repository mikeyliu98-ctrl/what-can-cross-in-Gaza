shader_type spatial;
render_mode cull_disabled;

// The two clips on the top edge remain still. The breeze travels from
// apron to apron down a washing line, with a tighter wave at each hem.
void vertex() {
	float phase = TIME * 1.65 + dot(MODEL_MATRIX[3].xz, vec2(.31, .45));
	float wave = sin(phase + 2. * UV.x - 1.8 * UV.y);
	float flutter = sin(phase * 2.3 - UV.y * 6. + UV.x * 8.);
	VERTEX.z += UV.y * UV.y * (.12 * wave + .018 * flutter);
	VERTEX.y += UV.y * .022 * wave * wave;
	NORMAL.y += .26 * wave * UV.y;
	NORMAL = normalize(NORMAL);
}

void fragment() {
	vec2 hem = min(UV, 1. - UV);
	float edge = min(hem.x, hem.y);
	float band = (1. - smoothstep(.007, .019, abs(edge - .078))) * .75;
	float stitch = (1. - smoothstep(.003, .011, abs(edge - .042))) * .55;
	float diamond = abs(fract(UV.x * 10.) - .5) + 10. * abs(hem.y - .133);
	float trim = (1. - smoothstep(.27, .39, diamond)) * .64;
	vec3 linen = mix(COLOR.rgb, vec3(.8, .68, .47), max(band, max(stitch, trim)));
	ALBEDO = linen * (.85 + .15 * smoothstep(.0, .45, UV.y));
	ROUGHNESS = .91;
	BACKLIGHT = linen * .34;
}
