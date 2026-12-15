shader_type spatial;
// The four vertex channels describe which clothes cover this patch of
// skin. Facial maps retain their original MakeHuman UV registration.
render_mode cull_back;
uniform vec3 complexion : source_color;
uniform vec4 hide = vec4(0.);
uniform float speech_open = 0.;
uniform float brow_tint = .12;
uniform float stubble = 0.;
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

void fragment() {
	if (dot(cover,hide)>.5+.24*hide.z*cover.b) discard;
	vec4 mask = texture(masks,UV);
	// A feathered transition restores the player's base tone at the neck.
	vec2 p = (UV*4096.-vec2(2944.,1440.))/vec2(1152.,1344.);
	vec2 edge = smoothstep(vec2(0.),vec2(.13,.04),min(p,1.-p));
	float face = edge.x*edge.y;
	vec3 albedo = texture(portrait,p).rgb;
	vec3 relief = clamp(albedo/reference,vec3(.075),vec3(1.55));
	vec3 c = complexion*mix(vec3(1.),relief,face*.96);
	float cavity = mix(1.,texture(cavities,p).r,face);
	c *= mix(vec3(.44,.30,.27),vec3(1.),cavity);
	// Lash line, vermilion border, and a cooler shadow from shaved hair.
	c *= mix(vec3(1.),vec3(.89,.73,.68),mask.g);
	vec3 lip_rose = mix(c,vec3(dot(c,vec3(.36,.43,.21))),.16);
	c = mix(c,lip_rose*vec3(1.,.86,.88),mask.r);
	c = mix(c,vec3(.56,.39,.33),mask.b*.51);
	float jaw = smoothstep(.47,.71,p.x)*(1.-smoothstep(.15,.36,abs(p.y-.5)));
	c *= mix(vec3(1.),vec3(.7,.74,.78),face*jaw*stubble);
	float footprint = max(fwidth(p.x),fwidth(p.y));
	float close = 1.-smoothstep(.002,.01,footprint);
	float grain = hash(floor(p*vec2(610.,870.)));
	float brow = smoothstep(.18,.92,mask.a)*(.8+close*(grain-.5)*.24);
	c = mix(c,vec3(1.,.72,.59)*max(.017,brow_tint*.21),brow);
	c *= vec3(1.)-war*vec3(.055,.078,.096);
	ALBEDO = c;
	AO = cavity;
	AO_LIGHT_AFFECT = .43;
	ROUGHNESS = clamp(.57 + .08*(grain-.5)*close - .13*mask.r - .08*mask.b,.32,.72);
	SPECULAR = .32;
	SSS_STRENGTH = .19;
	// Shared pore relief stays subtle over the animated lips and eyelids.
	vec2 n = texture(detail,p).rg-.5;
	NORMAL_MAP = vec3(.5+n*face*(.72-.33*mask.g),1.);
}
