shader_type spatial;
// The four vertex channels describe which clothes cover this patch of
// skin. Facial maps retain their original MakeHuman UV registration.
render_mode cull_back;
uniform vec3 complexion : source_color;
uniform vec4 hide = vec4(0.);
uniform float speech_open = 0.;
uniform float inflection = 0.;
uniform float brow_tint = .12;
uniform float brow_arch = 0.;
uniform float stubble = 0.;
uniform bool hairline = false;
uniform sampler2D masks : hint_default_black, filter_linear_mipmap;
uniform sampler2D portrait : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 reference : source_color;
uniform sampler2D detail : filter_linear_mipmap, repeat_disable;
uniform sampler2D cavities : filter_linear_mipmap, repeat_disable;
global uniform float war;
varying vec4 cover;

void vertex() {
	cover = COLOR;
	// Ease the covered temples under the scarf instead of exposing a
	// hard cutoff as the head turns. Keep the facial silhouette intact.
	VERTEX -= NORMAL*(.004*hide.z*cover.b);
}

float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

float zone(vec2 p, vec2 center, vec2 radius) {
	vec2 d = (p-center)/radius;
	return 1.-smoothstep(.0,1.,dot(d,d));
}

// This atlas runs horizontally from the forehead to the chin. Shape
// the arch in UV space so each brow follows the underlying expression.
float eyebrow(vec2 q,float side,float close,float grain) {
	float x = clamp((q.y-.029)/.182,0.,1.);
	float rise = sin(x*2.7);
	float center = .35-.012*rise+.019*smoothstep(.59,1.,x);
	center -= brow_arch*(.008*rise-.002)+side*.0023;
	center -= inflection*(.011+.004*side)*(1.-.6*x);
	float height = .014*(1.-.59*x)*(1.-.19*brow_arch);
	float y = (q.x-center)/height;
	float taper = smoothstep(.0,.18,x)*(1.-smoothstep(.81,1.,x));
	// Hair direction flattens out toward the tail. Fade fine strands
	// before they start to shimmer while walking.
	float strand = sin(238.*x+2.7*sin(51.*x)+y*(1.+8.*x));
	float fibre = close*(.126*strand+.41*(grain-.5));
	float depth = 1.-smoothstep(.25,1.36,abs(y)-fibre);
	return taper*depth*(.84+fibre*.58);
}

void fragment() {
	if (dot(cover,hide)>.5+.24*hide.z*cover.b) discard;
	vec4 mask = texture(masks,UV);
	vec2 p = (UV*4096.-vec2(2944.,1440.))/vec2(1152.,1344.);
	vec2 edge = smoothstep(vec2(0.),vec2(.13,.04),min(p,1.-p));
	// Fade the portrait before the cut below the jaw. The adjoining
	// neck island continues that shade toward the collar.
	vec2 q = vec2(p.x,abs(p.y-.504));
	float seam = q.x+.65*q.y;
	float face = edge.x*edge.y*(1.-smoothstep(.83,.952,seam));
	float close = 1.-smoothstep(.0016,.009,max(fwidth(p.x),fwidth(p.y)));
	vec3 albedo = texture(portrait,p).rgb;
	vec3 relief = clamp(albedo/reference,vec3(.055),vec3(1.58));
	float cavity = mix(1.,texture(cavities,p).r,face);
	vec2 n = texture(detail,p).rg-.5;
	float rough = .58-.09*mask.b;
	vec3 c = complexion;
	if (face>.0) {
		// Grade the diffusion over the cheeks, the cool orbital hollow
		// and the less vascular lower jaw separately.
		float cheek = zone(q,vec2(.521,.146),vec2(.136,.117));
		float nose = zone(q,vec2(.512,.0),vec2(.134,.069));
		float orbit = zone(q,vec2(.424,.106),vec2(.077,.101));
		float nostril = zone(q,vec2(.569,.025),vec2(.014,.012));
		float jaw = smoothstep(.471,.735,p.x)*(1.-smoothstep(.15,.36,q.y));
		float grain = hash(floor(p*vec2(740.,950.)));
		float pore = close*(grain-.5);
		vec3 pigment = relief*mix(vec3(.33,.21,.18),vec3(1.),cavity);
		pigment *= vec3(.99,1.,1.028)+(.55*cheek+.52*nose)*vec3(.058,-.078,-.057);
		pigment *= vec3(1.)-orbit*vec3(.12,.126,.072);
		pigment *= vec3(1.)-jaw*vec3(.058,.024,.002);
		// Fine hairs continue into the skin beyond the edge of the
		// shell. Use the same UV landmarks on the five heads.
		float shade = 0.;
		if (hairline) {
			float line = .18-.02*smoothstep(.02,.125,q.y)
				+.116*smoothstep(.12,.328,q.y)+.185*smoothstep(.27,.355,q.y);
			shade = (1.-smoothstep(line-.032,line+.061,q.x))
				*(1.-smoothstep(.364,.425,q.y));
		}
		if (stubble>.0) {
			float line = .584+.045*smoothstep(.035,.106,q.y)
				-.095*smoothstep(.11,.228,q.y)-.07*smoothstep(.279,.387,q.y);
			float side = 1.-smoothstep(.352,.444,q.y);
			float whiskers = smoothstep(line-.053,line+.031,q.x)*side;
			float mouth = zone(q,vec2(.687,.0),vec2(.119,.123));
			shade = max(shade,whiskers*(1.-mask.r)*(1.-.84*mouth));
			pigment *= mix(vec3(1.),vec3(.89,.93,.97),jaw*stubble);
		}
		float tuft = hash(floor(p*vec2(192.,463.)+vec2(.0,54.*p.x)));
		float pepper = smoothstep(.62,.95,tuft)*close;
		pigment *= vec3(1.)-shade*(.29+.177*pepper)*vec3(1.,.945,.883);
		pigment *= (1.-.66*nostril)*(1.+.057*pore);
		pigment *= mix(vec3(1.),vec3(.91,.73,.68),mask.g);
		vec3 base = c*mix(vec3(1.),pigment,face);
		// A deeper upper vermilion border and shallow vertical furrows
		// catch light on the moist lower lip.
		float lower = smoothstep(.666,.702,p.x);
		float crease = close*sin(p.y*1230.+47.*abs(p.x-.68)+sin(p.y*357.)*2.7);
		vec3 lip = mix(base,vec3(dot(base,vec3(.36,.43,.21))),.17);
		lip *= vec3(1.,.84,.87)*(.89+.22*lower+.032*crease);
		c = mix(base,lip,mask.r);
		float brow = eyebrow(q,sign(p.y-.504),close,grain);
		c = mix(c,vec3(1.,.77,.62)*max(.017,brow_tint*.21),min(1.,brow));
		rough += face*(.095*pore-.082*nose-.043*cheek+.11*brow);
		rough -= (.13+.067*lower)*mask.r;
		n *= 1.02-.36*mask.g;
		n += vec2(.037*pore,.022*crease*mask.r);
	}
	// Soft occlusion beneath the chin, with a shallower trough on
	// either side of the neck along the sternocleidomastoid.
	float collar = smoothstep(.732,.953,p.x+.65*min(.46,q.y))
		*(1.-smoothstep(.71,.994,q.y));
	float under = smoothstep(.811,.953,seam)*(1.-smoothstep(.232,.467,q.y))
		*(1.-smoothstep(.984,1.016,p.x));
	vec2 neck = vec2(abs(UV.x-.3805),UV.y);
	if (neck.x<.11 && neck.y<.22) {
		collar = (1.-smoothstep(.143,.218,neck.y))*(1.-smoothstep(.076,.11,neck.x));
		float front = 1.-smoothstep(.017,.041,neck.x);
		float tendon = abs(neck.x-.038+.176*neck.y);
		float groove = (1.-smoothstep(.0,.011,tendon))*smoothstep(.055,.108,neck.y);
		under = front*(1.-smoothstep(.047,.154,neck.y));
		collar *= 1.+groove*.51;
		float grain = (hash(floor(UV*2690.))-.5)*close*min(1.,collar);
		c *= 1.+.054*grain;
		rough += .083*grain;
	}
	c *= vec3(1.)-collar*vec3(.095,.12,.128);
	c *= vec3(1.)-under*vec3(.213,.254,.266);
	cavity *= 1.-.228*under;
	c = mix(c,vec3(.56,.39,.33),mask.b*.51);
	// The occluded inside of the cheeks is on its own UV island.
	if (UV.y>.884 && UV.x>.756 && UV.x<.926) {
		c *= vec3(.115,.029,.027);
		cavity = .16;
		rough = .74;
	}
	ALBEDO = c*(vec3(1.)-war*vec3(.055,.078,.096));
	AO = cavity;
	AO_LIGHT_AFFECT = .43;
	ROUGHNESS = clamp(rough,.32,.74);
	SPECULAR = .31;
	SSS_STRENGTH = .19;
	NORMAL_MAP = vec3(.5+n*face,1.);
}
