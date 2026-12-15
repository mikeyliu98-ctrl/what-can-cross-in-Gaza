shader_type spatial;
render_mode cull_disabled;
uniform sampler2D asphalt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D asphalt_nr : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pavers_nh : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rubble : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rubble_nr : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
#include "res://detail.gdshaderinc"
varying vec2 ground;
global uniform float war;
void vertex() {
	ground = VERTEX.xz;
}
float pick2(vec2 c) { return fract(sin(dot(c, vec2(12.99,78.23))) * 43758.5); }
void fragment() {
	// Shared world coordinates keep cracked paving continuous at bends and junctions.
	vec3 road = texture(asphalt, ground * .174).rgb;
	vec3 dust = texture(sand, ground * .115).rgb;
	float grit = texture(sand, ground * .033).g;
	float fine = texture(sand, ground * .41).r;
	float across = abs(UV.x-.5);
	float paved = COLOR.r;
	float war_level = COLOR.b;
	float damage = mix(COLOR.g, max(COLOR.g*.6, war_level), war);
	float fade = smoothstep(25.,100.,length(VERTEX));
	// Asphalt crumbles from the edges into the sand beneath, more on worn streets.
	float bite = .36 - damage*.12 - war*war_level*.14 + .1*(grit-.5) + .05*(fine-.5);
	float broken = smoothstep(bite, bite+.025, across);
	float edge = smoothstep(.34,.52,across+.07*(grit-.5));
	float wear = (1.-fade)*edge*(.16+.2*grit);
	// Rectangular resurfacing patches and filled potholes from years of repairs.
	vec2 cell = floor(ground / vec2(7.,4.));
	float pick = pick2(cell);
	vec2 inside = fract(ground / vec2(7.,4.));
	float patch = step(.83, pick) * step(.12, inside.x) * step(inside.x, .12+.5*fract(pick*13.)+.25) * step(.2, inside.y) * step(inside.y, .85);
	float hole_shape = length(fract(ground*.21+pick)-.5) + .05*(fine-.5);
	float hole = smoothstep(.16,.12,hole_shape) * step(.94-damage*.12, fract(pick*71.));
	// Branching cracks follow the noise field's contour lines.
	float crack = (1.-smoothstep(.0,.035,abs(fract(grit*5.+fine*.6)-.5)-.0)) * smoothstep(.45,.75,damage+grit*.4) * (1.-fade);
	vec3 fresh = road*.76 + vec3(.01);
	vec3 asphalt_col = mix(road*1.05, dust, .045+wear);
	asphalt_col = mix(asphalt_col, fresh, patch*(1.-fade*.6));
	asphalt_col *= 1.-crack*.45;
	// Unpaved lanes: packed sand with tyre ruts, stones and darker damp patches.
	vec3 dirt = mix(dust*vec3(1.08,1.0,.9), dust*vec3(.78,.7,.6), smoothstep(.35,.7,grit));
	float rut = smoothstep(.07,.0,abs(across-.2)+.03*(fine-.5)) * (1.-fade);
	dirt *= 1.-rut*.2;
	dirt *= .9+.2*fine;
	float stone = step(.82, texture(sand, ground*1.3).b) * (1.-fade);
	dirt = mix(dirt, vec3(.55,.52,.47)*(.8+.4*fine), stone*.6);
	float sunk = max(broken, hole) * (1.-fade*.5);
	vec3 pothole = dirt*mix(.62, .85, smoothstep(.0,.1,hole_shape-.04));
	vec3 col = mix(asphalt_col, mix(dirt, pothole, hole), sunk);
	col = mix(dirt, col, step(.75, paved));
	// Old City lanes: photo-scanned herringbone concrete pavers, tinted to
	// the grey and ochre blocks of Gaza's lanes, sand swept into the joints,
	// oil stains and drifted sand.
	vec2 relief_uv = ground * .174;
	vec3 scan = texture(asphalt_nr, relief_uv).rgb;
	float relief_amount = 1.3 * (1. - fade) * step(.75, paved) * (1. - sunk);
	float rough = .7 + .28 * scan.b;
	float laid = step(.25, paved) * step(paved, .75);
	if (laid > .5) {
		relief_uv = ground / 2.4;
		scan = texture(pavers_nh, relief_uv).rgb;
		float lum = scan.b / .236;
		float tone = texture(sand, ground * .02).r;
		vec3 grey = vec3(.33, .315, .295);
		vec3 ochre = vec3(.42, .33, .25);
		vec3 paver = mix(grey, ochre, .12 + .35 * smoothstep(.3, .8, tone)) * clamp(.35 + .7 * lum, .2, 1.4) * (.8 + .4 * fine);
		vec3 grout = dust * vec3(.8, .74, .64);
		vec3 laidcol = mix(paver, grout, smoothstep(.65, .35, lum) * .45);
		float stain = smoothstep(.62, .82, texture(asphalt, ground * .045).r) * .35;
		laidcol *= 1. - stain;
		float drift = smoothstep(.72, .95, grit + .2 * fine);
		laidcol = mix(laidcol, dirt, drift * .5);
		relief_amount = 1.6 * (1. - fade) * (1. - drift * .6);
		rough = .62 + .3 * smoothstep(.2, 1.2, lum) + .1 * drift - .2 * stain;
		col = laidcol;
	}
	// Old strike craters: a scorched pit with a ring of thrown debris.
	vec2 big = floor(ground / 40.);
	float cp = pick2(big + 3.1);
	vec2 crater_at = (big + .2 + .6*vec2(cp, fract(cp*31.))) * 40.;
	float dist = length(ground - crater_at) + 1.2*(fine-.5);
	float crater = step(.93-war*.5*war_level, fract(cp*17.)) * max(damage, .5);
	float pit = smoothstep(3.2, 2.4, dist) * crater;
	float rim = smoothstep(4.6, 3.6, dist) * smoothstep(2.6, 3.4, dist) * crater;
	col = mix(col, dirt*.45 + vec3(.02), pit*(.6+.4*smoothstep(2.5,.0,dist)));
	col = mix(col, vec3(.6,.57,.52)*(.75+.5*fine), rim*.7);
	// Concrete dust from collapsed buildings settles over everything, and
	// broken block and plaster lie in drifts along the street.
	col = mix(col, vec3(.5,.48,.45)*(.85+.3*fine), war*(.25+.3*grit));
	vec3 debris = texture(rubble, ground * .5).rgb;
	vec3 debris_nr = texture(rubble_nr, ground * .5).rgb;
	float strewn = war * smoothstep(.56, .74, grit * .75 + .3 * damage + .3 * (fine - .5) + .45 * smoothstep(.3, .5, across)) * (1. - fade * .5);
	col = mix(col, debris * .85, strewn);
	relief_uv = mix(relief_uv, ground * .5, step(.5, strewn));
	scan = mix(scan, debris_nr, step(.5, strewn));
	relief_amount = mix(relief_amount, 2. * (1. - fade), strewn);
	rough = mix(rough, .9, strewn);
	ALBEDO = col;
	ROUGHNESS = clamp(rough, .4, 1.);
	NORMAL = scan_relief(NORMAL, VERTEX, relief_uv, scan.rg, relief_amount);
}
