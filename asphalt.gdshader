shader_type spatial;
render_mode cull_disabled;
uniform sampler2D asphalt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap;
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
	// Old City lanes: interlocking concrete pavers laid in alternating
	// blocks, sand swept into the joints, oil stains and missing pieces.
	float laid = step(.25, paved) * step(paved, .75);
	if (laid > .5) {
		vec2 block = floor(ground / 1.2);
		bool turn = mod(block.x + block.y, 2.) > .5;
		vec2 q = turn ? ground.yx : ground;
		q /= vec2(.24, .12);
		q.x += .5 * mod(floor(q.y), 2.);
		vec2 brick = floor(q);
		vec2 f = fract(q);
		float aa = fwidth(q.x) * 1.5;
		float joint = min(min(f.x, 1.-f.x) * .24, min(f.y, 1.-f.y) * .12);
		float seam = 1. - smoothstep(.006, .012 + aa * .1, joint);
		float tone = pick2(brick + block * 7.);
		vec3 grey = vec3(.5, .485, .455) * (.78 + .36 * tone);
		vec3 ochre = vec3(.6, .47, .36) * (.8 + .3 * tone);
		vec3 paver = mix(grey, ochre, step(.93, tone) + .25 * smoothstep(.3, .8, texture(sand, ground * .02).r));
		paver *= .88 + .2 * fine;
		vec3 grout = dust * vec3(.8, .74, .64);
		vec3 laidcol = mix(paver, grout, seam * (1. - fade) * .75);
		// Distant pavers read as their average with sand in the joints.
		laidcol = mix(laidcol, mix(paver, grout, .3), fade * .6);
		// Missing pavers, oil and tea stains, drifted sand.
		float gone = step(.985 - damage * .02, pick2(brick * 1.7 + 4.)) * (1. - fade);
		laidcol = mix(laidcol, dirt * .8, gone);
		float stain = smoothstep(.62, .82, texture(asphalt, ground * .045).r) * .35;
		laidcol *= 1. - stain;
		float drift = smoothstep(.62, .9, grit + .25 * fine);
		laidcol = mix(laidcol, dirt, drift * .55);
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
	// Concrete dust from collapsed buildings settles over everything.
	col = mix(col, vec3(.62,.6,.56)*(.85+.3*fine), war*(.35+.3*grit));
	ALBEDO = col;
	ROUGHNESS = .92;
}
