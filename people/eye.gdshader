shader_type spatial;
// Eyeballs: a wet sclera, an iris of radial fibres and a dark pupil, from
// the sphere's latitude (its pole looks straight ahead).
uniform vec3 iris : source_color = vec3(.24, .14, .07);
uniform float pole = 0.;
void fragment() {
	float r = pole > .5 ? 1. - UV.y : UV.y;
	float a = UV.x * 6.2831853;
	float fibres = .75 + .25 * sin(a * 60.) * sin(a * 23. + r * 80.);
	vec3 sclera = vec3(.74, .7, .66) * (1. - .25 * smoothstep(.05, .5, r));
	float ring = smoothstep(.15, .13, r);
	float pupil = smoothstep(.06, .05, r);
	vec3 c = mix(sclera, iris * fibres * (.6 + .6 * smoothstep(.15, .07, r)), ring);
	c = mix(c, vec3(.01), pupil);
	c *= 1. - .35 * smoothstep(.135, .15, r) * smoothstep(.17, .15, r);
	ALBEDO = c;
	ROUGHNESS = .06;
	SPECULAR = .6;
	CLEARCOAT = 1.;
	CLEARCOAT_ROUGHNESS = .03;
}
