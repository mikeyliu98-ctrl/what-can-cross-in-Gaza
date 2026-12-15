shader_type spatial;
uniform sampler2D gravel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D organic : source_color, repeat_enable, filter_linear_mipmap;
global uniform float war;
varying vec2 world;
varying flat int kind;

void vertex() {
	world = VERTEX.xz;
	kind = int(round(COLOR.r*4.));
}

void fragment() {
	vec3 sand = texture(gravel,world*.17).rgb;
	vec3 leaf = texture(organic,world*.19).rgb;
	float cloud = texture(organic,world*.023).g;
	if (!OUTPUT_IS_SRGB) {
		sand = sqrt(sand);
		leaf = sqrt(leaf);
		cloud = sqrt(cloud);
	}
	float grain = dot(sand,vec3(.39,.55,.06));
	float green = dot(leaf,vec3(.22,.62,.16));
	float pattern = .68*cloud+.32*green;
	vec3 soil = sand*vec3(.67,.54,.43);
	vec3 cover = mix(vec3(.32,.33,.15), vec3(.55,.53,.26), smoothstep(.34,.69,cloud));
	cover *= .51+.48*grain+.39*green;
	float growth = smoothstep(.31,.60,pattern);
	float furrow = 0.;
	if (kind==0) {
		// Rows follow the long axis of each mapped field. Filter the
		// smaller ridges at grazing angles to prevent crawling lines.
		float x = UV.y+.054*(green-.5);
		float sharp = 1.-smoothstep(.08,.47,fwidth(x));
		furrow = (.26+.74*sharp)*cos(x*5.7);
		growth = smoothstep(.26,.65,pattern+furrow*.12);
		soil *= 1.+.11*furrow;
	} else if (kind==1) {
		growth *= .67;
		cover *= vec3(.86,.95,1.);
	} else if (kind==2) {
		growth = .57+.4*growth;
		cover *= vec3(.78,1.,1.);
	} else {
		// Leave pitches free of trees and shrubs.
		growth = .8+.2*growth;
		cover *= vec3(.72,.94,.92)*(.96+.04*sin(.82*UV.x));
	}
	growth *= 1.-war*.67;
	vec3 tint = mix(soil,cover,growth);
	ALBEDO = OUTPUT_IS_SRGB ? tint : tint*tint;
	ROUGHNESS = .91;
	SPECULAR = .23;
}
