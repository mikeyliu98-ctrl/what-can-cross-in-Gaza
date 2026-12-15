shader_type spatial;
// Hair and beards: shells on the head whose vertex colour is a density,
// cut into strands with a fine noise that runs along the hair.
render_mode cull_back, depth_prepass_alpha;
uniform vec3 colour : source_color = vec3(.06, .045, .04);
uniform float grey = 0.;
global uniform float war;
varying vec4 dens;
varying vec3 p;

void vertex() {
	dens = COLOR;
	p = VERTEX;
}

float hash(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	vec2 u = f * f * (3. - 2. * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	// Strands: stretched noise in UV (the body's layout runs roughly along
	// the head), so the hairline breaks up into single hairs.
	vec2 dw = fwidth(UV) * vec2(5200., 900.);
	float near = 1. - smoothstep(.3, 1., max(dw.x, dw.y));
	float strand = mix(.5, noise(UV * vec2(5200., 900.)) * .7 + noise(UV * vec2(1800., 300.)) * .3, near);
	float d = dens.r;
	if (d * (.55 + .9 * strand) < .42) discard;
	vec3 c = mix(colour, vec3(.62, .6, .57), grey * step(.45, hash(floor(UV * 3000.))));
	c *= .75 + .5 * strand;
	c = mix(c, c * vec3(1.15, 1.08, .95), war * .3);
	ALBEDO = c;
	ROUGHNESS = .48;
	SPECULAR = .45;
	ANISOTROPY = .6;
	ANISOTROPY_FLOW = vec2(0., 1.);
	BACKLIGHT = c * .4;
}
