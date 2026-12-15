shader_type spatial;
// Clothes of the rigged residents (figure.gd). UVs are in metres round the
// body and each arm, so the weave keeps its size on every garment. The
// vertex colour carries a mask (red: embroidered panels or a reflective
// band; green: hems and the kufiya's border) and baked occlusion in alpha.
render_mode cull_disabled;
#include "res://textures/fabric/weave.gdshaderinc"
uniform vec3 dye : source_color = vec3(.5);
uniform vec3 accent : source_color = vec3(.62, .09, .1);
uniform vec3 accent2 : source_color = vec3(.08, .2, .12);
// 0 plain weave, 1 knit, 2 denim twill, 3 kufiya, 4 tatreez, 5 vest
// with a reflective band, 6 leather, 7 canvas, 8 draped scarf, 9 field pack
uniform int pattern = 0;
uniform float sheen = .2;
// Heights on the body as UV.y (which is 1 - height in metres on the trunk):
// the reflective band, the embroidered chest panel and the hem band.
uniform float band_y = -.3;
uniform vec2 chest_panel = vec2(-.5, -.3);
uniform float hem_top = .8;
uniform float waist_y = .1;
// World height of the floor under a seated person: a long skirt that would
// hang through it lies on it instead.
uniform float floor_y = -1e4;
global uniform float war;
varying vec4 mask;

void vertex() {
	mask = COLOR;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	if (w.y < floor_y) {
		w.y = floor_y;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.)).xyz;
	}
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3. - 2. * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

// How much of a pattern of `k` cycles per metre survives at this distance
// (1 up close, 0 once it would alias).
float keep(vec2 uv, float k) {
	vec2 d = fwidth(uv) * k;
	return 1. - smoothstep(.25, .8, max(d.x, d.y));
}

// Cross-stitch: a grid of small X stitches filling cells of a motif.
float stitch(vec2 uv, float cell) {
	vec2 f = fract(uv / cell) - .5;
	float x = min(abs(f.x - f.y), abs(f.x + f.y));
	return 1. - smoothstep(.1, .22, x);
}

// Tatreez motifs on a stitch grid: an eight-pointed star in a diamond,
// repeated in rows, with a border of small triangles.
float motif(vec2 uv) {
	float cell = .0042;
	vec2 g = floor(uv / cell);
	vec2 tile = mod(g, 16.) - 7.5;
	float d = abs(tile.x) + abs(tile.y);
	float star = step(abs(tile.x), 1.5) + step(abs(tile.y), 1.5) + step(abs(abs(tile.x) - abs(tile.y)), .6);
	float ring = step(abs(d - 6.5), .6);
	float on = clamp(step(d, 4.5) * step(.5, star) + ring, 0., 1.);
	return on * stitch(uv, cell);
}

void fragment() {
	vec2 uv = UV;
	int textile=pattern==6?3:((pattern==9 || pattern==7 || pattern==5)?2:(pattern==2?1:0));
	vec4 scan=weave_sample(uv,textile);
	float aa=max(.00028,max(fwidth(uv.x),fwidth(uv.y))*.54);
	float near_detail=1.-smoothstep(.004,.016,aa);
	float ao = mask.a;
	vec3 c = dye;
	float rough = scan.b;
	float spec = .3;
	float metal = 0.;
	vec3 n = vec3(.5+scan.rg*1.35,1.);
	float fold = noise(uv * vec2(9., 3.)) * .5 + noise(uv * vec2(23., 11.)) * .5;
	if (pattern == 1) {
		float k = keep(uv, 240.);
		float rib = sin(uv.x * 900.);
		float loopy = sin(uv.y * 1500. + abs(fract(uv.x * 143.) - .5) * 9.);
		n.x += rib * .18 * keep(uv, 143.);
		n.y += loopy * .08 * k;
		c *= 1. + .08 * rib * keep(uv, 143.);
		rough = mix(scan.b,.94,.55);
	} else if (pattern == 2) {
		// A pressed outseam and twin rows of worn topstitching.
		float edge=abs(abs(uv.x)-.25133);
		float seam=1.-smoothstep(.001-aa,.003+aa,edge);
		float yarn=1.-smoothstep(.00045-aa,.00068+aa,abs(edge-.005));
		c=mix(c*(1.-.25*seam),vec3(.47,.33,.2),yarn*near_detail*running_stitch(uv.y,aa)*.73);
		n.x+=.105*near_detail*seam;
	} else if (pattern == 6) {
		// Smoother burnished toes and a matt rubber sole.
		float sole=smoothstep(.957,.973,uv.y);
		c=mix(c,vec3(.026,.023,.021),sole*.82);
		rough=mix(.17+.51*scan.b,.82,sole);
		spec = .45;
	} else if (pattern == 7) {
		// Rounded bottom reinforcement and upper seam on the daypack.
		float from_top=uv.y-band_y+.08;
		float reinforcement=smoothstep(.316,.323,from_top);
		float trim=1.-smoothstep(.001-aa,.002+aa,abs(abs(from_top-.185)-.126));
		c*=1.-.33*reinforcement;
		c=mix(c,vec3(.14,.213,.269),trim*near_detail*.6);
		rough=mix(scan.b,.47,reinforcement);
	} else if (pattern == 8) {
		// A pressed binding follows the curved face opening. Two rows
		// of pale thread close a folded hem along the shoulder line.
		// Blend the two ends of the weave at the welded crown. The UV
		// cut is necessary for the hem, but the fabric has no centre seam.
		float meeting=smoothstep(.344,.384,abs(uv.x));
		fold=mix(fold,.5,meeting);
		scan.a=mix(scan.a,1.,meeting);
		n.xy=mix(n.xy,vec2(.5),meeting);
		float edge=.325-uv.y;
		float bound=1.-smoothstep(.007-aa,.009+aa,edge);
		float braid=1.-smoothstep(.0008-aa,.0016+aa,abs(edge-.013));
		float thread=1.-smoothstep(.0006-aa,.0012+aa,abs(abs(edge-.005)-.0026));
		float piping=1.-smoothstep(.004-aa,.005+aa,abs(uv.y-.041));
		c=mix(c,accent,.54*max(braid,bound)+.21*piping);
		c*=1.+.42*thread*running_stitch(uv.x,aa)*near_detail;
		c*=.92-.18*mask.g;
		n.y+=.084*(piping-braid)*near_detail;
		rough=mix(rough,.64,bound);
	} else if (pattern == 9) {
		// Sewn pack body, rubberised bottom, zip tape and padded webbing.
		float zip=1.-smoothstep(.006-aa,.008+aa,abs(uv.y-.068));
		float base=smoothstep(.33,.344,uv.y);
		float edge=abs(uv.x);
		float pipe=smoothstep(.021-aa,.024+aa,edge);
		float bar=1.-smoothstep(.002-aa,.003+aa,abs(abs(uv.y-.475)-.012));
		float stitch=1.-smoothstep(.00048-aa,.001+aa,abs(edge-.018));
		float teeth=1.-smoothstep(.0012-aa,.002+aa,abs(uv.y-.068));
		float yarn=running_stitch(uv.y,aa);
		if (mask.b>.5) {
			// The close-fitting underlayer and its ribbed crew neck.
			float collar=1.-smoothstep(.007-aa,.011+aa,uv.y);
			c=mix(accent*.84,dye,collar);
			c*=1.-.12*collar*near_detail*sin(uv.x*1040.);
			rough=.84;
		} else if (mask.r>.5) {
			c=mix(c,dye*.43,pipe);
			c=mix(c,vec3(.27,.29,.27),stitch*yarn*.72*near_detail);
			c*=.77+.09*near_detail*sin(uv.y*1710.);
			c=mix(c,vec3(.039,.042,.049),bar);
			n.x+=.097*sign(uv.x)*pipe;
			rough=mix(rough,.32,bar);
		} else {
			c*=1.-.49*base-.71*zip;
			c=mix(c,vec3(.21,.26,.31),teeth*running_stitch(uv.x,aa)*near_detail);
			rough=mix(rough,.45,max(base,zip));
			n.y+=.16*zip*sign(uv.y-.068);
		}
	}
	if (pattern == 3) {
		// The Palestinian kufiya: a black fishnet of fine lines over white
		// cotton, with olive-leaf rows and fringed bands along the hem.
		vec2 q = uv * 38.;
		vec2 f = abs(fract(q) - .5);
		float net = 1. - smoothstep(.04, .09, min(f.x, f.y));
		vec2 r = abs(fract(q + .5) - .5);
		float knot = 1. - smoothstep(.1, .16, length(r));
		float body = clamp(net * .9 + knot * .6, 0., 1.);
		float band = mask.g;
		float leaves = smoothstep(.55, .62, abs(sin(uv.x * 160.)) * (1. - abs(fract(uv.y * 30.) - .5) * 2.));
		float stripes = step(.5, fract(uv.y * 60.));
		float ink = mix(body, max(leaves, stripes * .8), band);
		// Far off the fine net reads as grey cloth.
		ink = mix(mix(.3, .55, band), ink, keep(uv, 60.));
		c = mix(vec3(.88, .86, .8), vec3(.04, .04, .045), ink);
	}
	bool trunk = uv.x < 1.5;
	float panel = 0.;
	if (pattern == 4) {
		// The thobe's embroidery: a square chest panel (qabbeh), panels down
		// both sides of the skirt, a deep band above the hem and the cuffs.
		float side = abs(abs(uv.x) - 1.5708 * .16);
		float chest = step(abs(uv.x), .075) * step(chest_panel.x, uv.y) * step(uv.y, chest_panel.y);
		float sides = step(side, .02) * step(waist_y, uv.y);
		float hem = step(hem_top, uv.y);
		panel = trunk ? max(chest, max(sides, hem)) : smoothstep(.3, .6, mask.r);
	}
	if (pattern == 4 && panel > 0.) {
		float k = keep(uv, 240.);
		float m = mix(.35, motif(uv), k);
		float border = mix(.3, stitch(uv, .0042) * step(.5, fract(uv.y / .0042 / 3.)), k);
		vec3 thread = mix(accent, accent2, step(.5, fract(floor(uv.y / .0042 / 16.) * .5)));
		c = mix(c, thread, panel * max(m, mask.g * border));
		n.xy += panel * m * vec2(.15);
	}
	float hardware=0.;
	if (pattern==5 && trunk) {
		float edge=abs(uv.y-band_y);
		float teeth=1.-smoothstep(.004-aa,.005+aa,abs(uv.x));
		float tape=1.-smoothstep(.021-aa,.022+aa,edge);
		float bound=1.-smoothstep(.001-aa,.002+aa,abs(edge-.018));
		float thread=running_stitch(uv.x,aa);
		c=mix(c,vec3(.62,.67,.67)*(1.-.35*bound*thread),tape);
		float binding=1.-smoothstep(.011-aa,.014+aa,abs(uv.x));
		c*=1.-.42*binding;
		c=mix(c,vec3(.19,.217,.22)*(.6+running_stitch(uv.y,aa)),teeth);
		hardware=max(teeth,tape);
		rough=mix(rough,.31,hardware);
		spec=mix(spec,.62,hardware);
		metal=.55*teeth;
	}
	if (pattern<6 && pattern!=2 && pattern!=3) {
		vec2 crease=tailoring(uv,chest_panel.x,waist_y);
		n.y+=.59*crease.x*near_detail;
		c*=mix(1.,crease.y,near_detail);
		// Rolled cuff and double sewn hem. G is the artist's edge mask.
		if (pattern!=5) {
			float edge=abs(mask.g-.59);
			float seam=1.-smoothstep(.021,.084,edge);
			c*=1.-.185*mask.g-.225*seam*running_stitch(uv.x,aa)*near_detail;
			n.y+=.061*seam*near_detail;
		}
	}
	// Folds and wear.
	c *= mix(scan.a,1.,hardware)*(.82+.34*fold);
	c *= mix(.45, 1., ao);
	float grime = war * (.14 + .25 * smoothstep(1.1, .2, uv.y)) * (.7 + .3 * noise(uv * 40.));
	c = mix(c, vec3(.47, .43, .37) * (.9 + .1 * fold), clamp(grime, 0., .5));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
	NORMAL_MAP = vec3(mix(n.xy,vec2(.5),hardware*.86),1.);
	AO=mix(.63,1.,ao);
	BACKLIGHT = c * sheen * .3;
	RIM = sheen * .6;
	RIM_TINT = .7;
}
