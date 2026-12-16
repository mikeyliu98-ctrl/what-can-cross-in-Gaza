shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, ambient_light_disabled, specular_disabled, fog_disabled;
uniform float phase;
varying float amount;

void vertex() {
	vec4 seed=INSTANCE_CUSTOM;
	float gust=sin(phase*.43+seed.z*TAU);
	// Air drifts inland. Give the finer particles a little more lift.
	vec2 offset=vec2(phase*.37+gust*.22,phase*.116+sin(phase*.57+seed.x*TAU)*.24);
	vec2 delta=mod(seed.xz*26.+offset-CAMERA_POSITION_WORLD.xz+13.,26.)-13.;
	float height=.35+seed.y*4.85+.22*sin(phase*.76+seed.w*TAU)+.095*gust;
	vec3 p=vec3(delta.x,height-CAMERA_POSITION_WORLD.y,delta.y);
	float dist=length(p);
	amount=smoothstep(1.7,3.8,dist)*(1.-smoothstep(8.,12.8,dist));
	VERTEX=mat3(VIEW_MATRIX)*p+vec3(VERTEX.xy*(.013+.029*seed.w),0.);
	NORMAL=vec3(0.,0.,1.);
}

void fragment() {
	float falloff=max(0.,1.-dot(UV-.5,UV-.5)*4.);
	ALBEDO=vec3(1.,.94,.83);
	ALPHA=falloff*falloff*amount;
}

void light() {
	// Use the existing sun shadow map. The motes catch backlight and
	// disappear under awnings rather than shining through walls.
	if (LIGHT_IS_DIRECTIONAL) {
		float forward=max(0.,dot(-VIEW,LIGHT));
		DIFFUSE_LIGHT+=ATTENUATION*LIGHT_COLOR*(.032+.13*forward*forward*forward);
	}
}
