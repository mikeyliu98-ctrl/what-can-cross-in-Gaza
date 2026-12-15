shader_type spatial;
render_mode cull_disabled;
// Wartime debris: photo-scanned broken concrete projected in world space on
// every heap, slab and wreck, tinted by each piece's vertex colour.
uniform sampler2D photo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D photo_nr : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;
varying vec3 facing;
#include "res://detail.gdshaderinc"
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	facing = abs(NORMAL);
}
void fragment() {
	vec2 uv = facing.y > max(facing.x, facing.z) ? world.xz : (facing.x > facing.z ? world.zy : world.xy);
	uv *= .7;
	vec3 photo_col = texture(photo, uv).rgb;
	vec3 scan = texture(photo_nr, uv).rgb;
	float lum = dot(photo_col, vec3(.3, .55, .15)) / .58;
	vec3 tint = COLOR.rgb;
	// Rust and soot keep their own colour; concrete takes the scan's grain.
	float concrete = smoothstep(.15, .3, tint.b);
	ALBEDO = mix(tint * (.6 + .5 * lum), photo_col * tint / vec3(.63, .57, .53), .55 * concrete);
	ROUGHNESS = .72 + .26 * scan.b;
	float fade = 1. - smoothstep(25., 90., length(VERTEX));
	NORMAL = scan_relief(NORMAL, VERTEX, uv, scan.rg, 1.8 * fade);
}
