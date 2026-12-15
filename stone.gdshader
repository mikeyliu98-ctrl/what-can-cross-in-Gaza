shader_type spatial;
render_mode cull_disabled;
// Dressed limestone for landmark buildings: photo-scanned sandstone ashlar in
// world space, with alternating dark and light courses (ablaq) on Mamluk
// buildings.
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D ashlar : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ashlar_nr : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform float war;
varying vec3 world;
#include "res://detail.gdshaderinc"
void vertex() { world = VERTEX; }
void fragment() {
	vec3 n = abs(NORMAL);
	float along = n.x > n.z ? world.z : world.x;
	float vertical = step(.5, 1. - abs(dot(NORMAL, vec3(0, 1, 0))));
	vec2 uv = mix(world.xz, vec2(along, -world.y), vertical) / 3.;
	vec3 photo = texture(ashlar, uv).rgb;
	vec3 scan = texture(ashlar_nr, uv).rgb;
	float lum = dot(photo, vec3(.3, .55, .15));
	vec3 tex = texture(grain, world.xz * .3 + world.y * .2).rgb;
	// The scan's own blocks and joints, re-tinted to each building's stone.
	vec3 c = COLOR.rgb * clamp(lum / .36, .45, 1.4) * mix(vec3(1.), tex * 1.6, .12);
	c = mix(c, photo * COLOR.rgb / vec3(.62, .58, .5), .25);
	float course = floor(world.y / .42);
	float ablaq = step(COLOR.a, .6) * step(.5, mod(course, 2.)) * step(world.y, 6.);
	c = mix(c, c * vec3(.62, .58, .54), ablaq * vertical);
	c = mix(c, vec3(.5, .49, .47), war * .25);
	float fade = 1. - smoothstep(30., 120., length(VERTEX));
	ALBEDO = c;
	ROUGHNESS = .6 + .35 * scan.b;
	NORMAL = scan_relief(NORMAL, VERTEX, uv, scan.rg, 1.7 * fade);
}
