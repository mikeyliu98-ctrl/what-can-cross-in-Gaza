shader_type spatial;
// Skin of the rigged residents (figure.gd). The body's vertex colour marks
// the skin each kind of garment covers (red tops, green legs, blue the
// hijab or kufiya, alpha shoes); `hide` drops what the outfit hides, so no
// skin can show through cloth as the body moves.
render_mode cull_back;
uniform vec3 complexion : source_color;
uniform vec4 hide = vec4(0.);
uniform float speech_open = 0.;
uniform float flush = .5;
uniform float brow_tint = .12;
uniform sampler2D masks : hint_default_black, filter_linear_mipmap;
global uniform float war;
varying vec4 cover;
varying vec3 local;

void vertex() {
	cover = COLOR;
	local = VERTEX;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3. - 2. * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	if (dot(cover, hide) > .5) discard;
	vec4 m = texture(masks, UV);
	vec3 c = complexion;
	// Mottling and pores, larger blotches across the face and hands.
	float blotch = noise(UV * 90.) * .6 + noise(UV * 260.) * .4;
	float pores = noise(UV * 2400.);
	c *= .94 + .1 * blotch;
	// Warmth on the lips and the thin skin of the lids.
	c = mix(c, c * vec3(.86, .56, .55), m.r * (.55 + .2 * flush));
	c = mix(c, c * vec3(.78, .64, .62), m.g * .5);
	c = mix(c, vec3(.86, .74, .68), m.b * .6);
	c = mix(c, vec3(brow_tint, brow_tint * .78, brow_tint * .62), m.a * .92);
	// Weeks of dust and too little water show on the skin in wartime.
	c = mix(c, c * vec3(.86, .82, .76), war * .35);
	ALBEDO = c;
	ROUGHNESS = mix(.52, .64, pores) + m.b * -.25 + m.r * -.08;
	SPECULAR = .38;
	SSS_STRENGTH = .32;
	NORMAL_MAP = vec3(.5 + (noise(UV * 2400. + 3.) - .5) * .05, .5 + (pores - .5) * .05, 1.);
}
