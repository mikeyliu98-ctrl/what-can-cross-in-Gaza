shader_type spatial;
render_mode cull_disabled;
#include "res://hospital/transport.gdshaderinc"
// Dressed limestone for landmark buildings: photo-scanned sandstone ashlar in
// world space, with alternating dark and light courses (ablaq) on Mamluk
// buildings.
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D ashlar : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ashlar_nr : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform float war;
varying vec3 world;
varying vec2 stone_uv;
varying float vertical;
#include "res://detail.gdshaderinc"
void vertex() {
	world = VERTEX;
	// Fragment NORMAL is in view space. Choose the plane in object space
	// so turning the camera never moves the courses across a building.
	vec3 n = abs(NORMAL);
	vertical = step(n.y, max(n.x,n.z));
	float along = n.x > n.z ? VERTEX.z : VERTEX.x;
	stone_uv = mix(VERTEX.xz, vec2(along, -VERTEX.y), vertical) / 3.;
}
void fragment() {
	vec2 uv = stone_uv;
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
	// Darker, salt-stained footings and a narrow, pale tide mark.
	float rise = world.y + .43 * tex.g;
	float damp = (1. - smoothstep(.16, .86, rise)) * vertical;
	float bloom = (1. - smoothstep(.0, .13, abs(rise - .66))) * damp;
	c *= mix(vec3(1.), vec3(.63,.61,.52), damp);
	c += vec3(.075,.067,.053) * bloom;
	c = mix(c, vec3(.5, .49, .47), war * .25);
	float fade = 1. - smoothstep(30., 120., length(VERTEX));
	ALBEDO = c;
	ROUGHNESS = .6 + .35 * scan.b - .12 * damp;
	AO = .78 + .22 * smoothstep(.0, .28, lum);
	if (use_transport) {
		vec3 facing=mat3(INV_VIEW_MATRIX)*(dot(NORMAL,VIEW)<0. ? -NORMAL : NORMAL);
		vec4 bounce=indirect_light(world,facing,false);
		AO *= bounce.a;
		AO_LIGHT_AFFECT=.12;
		EMISSION=c*bounce.rgb;
	}
	NORMAL = scan_relief(NORMAL, VERTEX, uv, scan.rg, 1.7 * fade);
}
