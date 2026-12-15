shader_type spatial;
render_mode cull_disabled;
varying vec3 obj;

void vertex() {
	obj=VERTEX;
}

void fragment() {
	// Narrow twigs share a material with the oranges. The radial shells
	// occupy a separate UV column so both surfaces remain one draw.
	vec3 cell=floor(obj*405.);
	float pores=fract(dot(fract(cell*.114),fract(cell.yzx*.247))*257.);
	vec3 rind=mix(vec3(.81,.248,.017),vec3(.98,.49,.032),1.-UV.y);
	ALBEDO=UV.x<.3 ? vec3(.092,.123,.038) : rind*(.91+.14*pores);
	ROUGHNESS=.42+.17*pores;
	SPECULAR=.32;
}
