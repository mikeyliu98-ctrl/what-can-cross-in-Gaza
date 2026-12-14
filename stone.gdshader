shader_type spatial;
render_mode cull_disabled;
// Dressed limestone for landmark buildings: coursed blocks in world space,
// with alternating dark and light courses (ablaq) on Mamluk buildings.
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
global uniform float war;
varying vec3 world;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
void vertex() { world = VERTEX; }
void fragment() {
	vec3 n = abs(NORMAL);
	float along = n.x > n.z ? world.z : world.x;
	float course = floor(world.y / .42);
	float stagger = mod(course, 2.) * .45;
	vec2 cell = vec2(floor(along / .9 + stagger), course);
	vec2 f = vec2(fract(along / .9 + stagger), fract(world.y / .42));
	float joint = min(min(f.x, 1. - f.x) * 3.2, min(f.y, 1. - f.y) * 1.6);
	float vertical = step(.5, 1. - abs(dot(NORMAL, vec3(0, 1, 0))));
	vec3 tex = texture(grain, world.xz * .3 + world.y * .2).rgb;
	vec3 c = COLOR.rgb * (.86 + .22 * hash(cell)) * mix(vec3(1.), tex * 1.6, .25);
	float ablaq = step(COLOR.a, .6) * step(.5, mod(course, 2.)) * step(world.y, 6.);
	c = mix(c, c * vec3(.62, .58, .54), ablaq * vertical);
	c *= mix(1., .72 + .28 * smoothstep(.0, .12, joint), vertical);
	c = mix(c, vec3(.5, .49, .47), war * .25);
	ALBEDO = c;
	ROUGHNESS = .85;
}
