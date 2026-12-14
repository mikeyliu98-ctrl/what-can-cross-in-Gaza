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
	ALBEDO = mix(road*1.05, dust, .045+wear);
	ROUGHNESS = .92;
}
