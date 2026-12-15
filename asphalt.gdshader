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
varying flat float road_width;
global uniform float war;
void vertex() {
	ground = VERTEX.xz;
	// block.street raises wider roads at junctions by 1 mm per metre.
	road_width = clamp((VERTEX.y - .008) * 1000., 2., 40.);
}
float pick2(vec2 c) {
	vec3 v = fract(c.xyx * vec3(.1031,.103,.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x+v.y)*v.z);
}
void fragment() {
	// Shared world coordinates keep the surface continuous at bends and junctions.
	vec3 dust = texture(sand, ground * .115).rgb;
	vec2 mask = vec2(texture(sand, ground * .033).g,texture(sand, ground * .41).r);
	// Masks use the same source colour scans on Compatibility and Forward+.
	if (!OUTPUT_IS_SRGB) mask = sqrt(mask);
	float grit = mask.x;
	float fine = mask.y;
	float across = abs(UV.x-.5);
	float war_level = COLOR.b;
	bool apron = COLOR.r>.25 && COLOR.r<.4;
	float damage = mix(COLOR.g, max(COLOR.g*.6, war_level), war);
	float fade = smoothstep(25.,100.,length(VERTEX));
	float verge = (.5-across)*road_width;
	float edge = 1.-smoothstep(.0,1.25,verge);
	// Tyres polish a pair of tracks either side of the centre line. Keep the
	// spacing in metres so side lanes and broad avenues read differently.
	float track = abs((across-.21)*road_width)-min(.78,road_width*.13);
	float rut = (1.-smoothstep(.065,.49,abs(track+.21*(grit-.6))))*(1.-fade);
	vec3 dirt = dust * mix(vec3(1.05,1.,.92),vec3(.72,.67,.59),smoothstep(.46,.79,grit));
	dirt *= (.87+.2*fine)*(1.-rut*.17);
	vec3 col = dirt;
	vec3 scan = vec3(.5,.5,1.);
	float relief_amount = 0.;
	float rough = .91-.085*rut;
	if (COLOR.r>.75) {
		// Desaturate the warm aggregate. Dust settles into the grain and
		// accumulates in irregular drifts at the shoulders.
		vec3 road = texture(asphalt, ground*.174).rgb;
		scan = texture(asphalt_nr, ground*.174).rgb;
		float ash = dot(road,vec3(.29,.57,.14));
		road = mix(road,vec3(ash)*vec3(.92,.99,1.06),.84);
		float drift = damage*.29 + war*war_level*.92 + 1.65*(grit-.62) + .98*(fine-.65);
		float broken = 1.-smoothstep(drift-.24,drift+.24,verge);
		float wear = .045+.06*grit + edge*(.12+.17*grit);
		col = mix(road,dirt,wear*(1.-rut*.54));
		// Patched asphalt. Feather irregular edges, expose darker cracks and
		// let the polished aggregate catch light at grazing angles.
		vec2 repair = ground/vec2(7.,4.);
		vec2 cell = floor(repair);
		float pick = pick2(cell);
		vec2 d = abs(fract(repair)-.5)-vec2(.18+.21*fract(pick*13.),.31);
		float seam = max(d.x,d.y)+.034*(fine-.6);
		float patch = step(.83,pick)*(1.-smoothstep(-.012,.013,seam));
		float crack = abs(fract(grit*5.+fine*.6)-.5);
		float split = (1.-smoothstep(.0,.046,crack))*smoothstep(.45,.75,damage+grit*.4);
		col *= 1.-(.19*patch+.29*split+.08*rut)*(1.-fade);
		float hole_shape = length(fract(ground*.21+pick)-.5)+.19*(fine-.6);
		float hole = (1.-smoothstep(.115,.166,hole_shape))*step(.94-damage*.12,fract(pick*71.));
		float sunk = max(broken,hole)*(1.-fade*.65);
		col = mix(col,dirt*(1.-.44*hole),sunk);
		relief_amount = .76*(1.-fade)*(1.-sunk);
		rough = mix(.45+.4*scan.b-.13*rut-.065*patch,.93,sunk);
	} else if (COLOR.r>.25) {
		scan = texture(pavers_nh, ground/2.4).rgb;
		float lum = scan.b / .236;
		float tone = dust.r;
		vec3 grey = vec3(.33, .315, .295);
		vec3 ochre = vec3(.42, .33, .25);
		vec3 paver = mix(grey, ochre, .12 + .35 * smoothstep(.3, .8, tone)) * clamp(.35 + .7 * lum, .2, 1.4) * (.8 + .4 * fine);
		vec3 grout = dust * vec3(.8, .74, .64);
		vec3 laidcol = mix(paver, grout, (1.-smoothstep(.35, .65, lum)) * .45);
		float stain = (1.-smoothstep(.38,.57,grit))*.29;
		laidcol *= 1. - stain;
		float drift = smoothstep(.8, 1., grit+.2*fine+.085*edge);
		laidcol = mix(laidcol, dirt, drift * .5);
		relief_amount = 1.6 * (1. - fade) * (1. - drift * .6);
		rough = .62 + .3 * smoothstep(.2, 1.2, lum) + .1 * drift - .2 * stain;
		if (apron) {
			// Paving at a doorway. Measure the border across the apron
			// instead of repeating tyre ruts right up to the shopfront.
			float lip = (1.-UV.y)*COLOR.g*4.;
			float border = smoothstep(.015,.05,lip)*(1.-smoothstep(.17,.21,lip));
			laidcol *= 1.-.26*border-.16*(1.-smoothstep(.0,.2,UV.y));
			col = mix(laidcol,dirt*.63,1.-smoothstep(.0,.25,lip+.45*(fine-.68)));
		} else {
			col = laidcol*(1.-.085*rut);
		}
	}
	if (war > .0) {
		// Old strike craters: a scorched pit with a ring of thrown debris.
		vec2 big = floor(ground / 40.);
		float cp = pick2(big + 3.1);
		vec2 crater_at = (big + .2 + .6*vec2(cp, fract(cp*31.))) * 40.;
		float dist = length(ground - crater_at) + 1.2*(fine-.5);
		float crater = step(.93-.5*war_level,fract(cp*17.))*max(damage,.5)*war*step(.01,war_level);
		float pit = (1.-smoothstep(2.4, 3.2, dist)) * crater;
		float rim = (1.-smoothstep(3.6, 4.6, dist)) * smoothstep(2.6, 3.4, dist) * crater;
		col = mix(col, dirt*.45 + vec3(.02), pit*(.6+.4*(1.-smoothstep(.0,2.5,dist))));
		col = mix(col, vec3(.6,.57,.52)*(.75+.5*fine), rim*.7);
		// Concrete dust from collapsed buildings settles over everything, and
		// broken block and plaster lie in drifts along the street.
		col = mix(col, vec3(.5,.48,.45)*(.85+.3*fine), war*(.25+.3*grit));
		vec3 debris = texture(rubble, ground * .5).rgb;
		vec3 debris_nr = texture(rubble_nr, ground * .5).rgb;
		float strewn = war * smoothstep(.56, .74, grit * .75 + .3 * damage + .3 * (fine - .5) + .45 * smoothstep(.3, .5, across)) * (1. - fade * .5);
		col = mix(col, debris * .85, strewn);
		scan = mix(scan, debris_nr, strewn);
		relief_amount = mix(relief_amount, 2. * (1. - fade), strewn);
		rough = mix(rough, .9, strewn);
	}
	col *= .74+.26*smoothstep(.0,.18,verge);
	ALBEDO = col;
	ROUGHNESS = clamp(rough, .4, 1.);
	NORMAL = scan_relief(NORMAL, VERTEX, ground, scan.rg, relief_amount);
}
