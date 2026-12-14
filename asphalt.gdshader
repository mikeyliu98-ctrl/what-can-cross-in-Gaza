shader_type spatial;
render_mode cull_disabled;
uniform sampler2D asphalt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 ground;
void vertex() {
	ground = VERTEX.xz;
}
void fragment() {
	// Shared world coordinates keep cracked paving continuous at bends and junctions.
	vec3 road = texture(asphalt, ground * .174).rgb;
	vec3 dust = texture(sand, ground * .115).rgb;
	float grit = texture(sand, ground * .033).g;
	float edge = smoothstep(.34,.52,abs(UV.x-.5)+.07*(grit-.5));
	float fade = smoothstep(25.,100.,length(VERTEX));
	float wear = (1.-fade)*edge*(.16+.2*grit);
	// Rectangular resurfacing patches and filled potholes from years of repairs.
	vec2 cell = floor(ground / vec2(7.,4.));
	float pick = fract(sin(dot(cell, vec2(12.99,78.23))) * 43758.5);
	vec2 inside = fract(ground / vec2(7.,4.));
	float patch = step(.83, pick) * step(.12, inside.x) * step(inside.x, .12+.5*fract(pick*13.)+.25) * step(.2, inside.y) * step(inside.y, .85);
	float hole = smoothstep(.16,.1,length(fract(ground*.21+pick)-.5)) * step(.94, fract(pick*71.));
	vec3 fresh = road*.76 + vec3(.01);
	ALBEDO = mix(road*1.05, dust, .045+wear);
	ALBEDO = mix(ALBEDO, fresh, max(patch*(1.-fade*.6), hole*.85));
	ROUGHNESS = .92;
}
