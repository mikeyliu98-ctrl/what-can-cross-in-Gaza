shader_type spatial;
// The city floor is one flat box. Sample in metres so the exposed soil is
// continuous between blocks, including the ones that only contain plants.
uniform sampler2D gravel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fines : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D aggregate_nr : repeat_enable, filter_linear_mipmap;
uniform float span = 5.;
global uniform float war;
varying vec2 world;
#include "res://detail.gdshaderinc"

void vertex() {
	world = VERTEX.xz;
}

void fragment() {
	vec2 bed = world/vec2(span,span);
	vec2 stones = bed*1.52;
	vec3 sand = texture(gravel,bed).rgb;
	vec3 rubble = texture(aggregate,stones).rgb;
	vec3 relief = texture(aggregate_nr,stones).rgb;
	// Different size drifts break the grid of the gravel scan. Rotating
	// the erosion mask keeps adjacent shoulders from repeating in step.
	vec2 drift = vec2(.8*bed.x-.6*bed.y, .6*bed.x+.8*bed.y);
	float erosion = texture(fines,drift*.084,1.3).g;
	if (!OUTPUT_IS_SRGB) {
		sand = sqrt(sand);
		rubble = sqrt(rubble);
		erosion = sqrt(erosion);
	}
	float grain = sand.g-.64;
	float chips = smoothstep(.47,.67,erosion+grain*.8+war*.09);
	float earth = 1.-smoothstep(.24,.53,erosion+grain*.76);
	vec3 soil = (sand+grain*.69)*mix(vec3(.64,.58,.48),vec3(.41,.37,.31),earth);
	vec3 stones_color = rubble*mix(vec3(.65,.62,.56),vec3(.8,.79,.77),war);
	vec3 tint = mix(soil,stones_color,chips);
	ALBEDO = OUTPUT_IS_SRGB ? tint : tint*tint;
	ROUGHNESS = mix(.94,.56+.42*relief.b,chips);
	SPECULAR = .23;
	NORMAL = scan_relief(NORMAL,VERTEX,stones,relief.rg,(.22+.86*chips)*(1.-smoothstep(12.,38.,length(VERTEX))));
}
