shader_type spatial;
render_mode cull_disabled;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
varying vec2 tile;
void vertex() { tile=VERTEX.xz; }
void fragment(){
	vec2 p=tile;
	vec2 slope=vec2(sin(p.x*11.+sin(p.y*9.)+TIME),cos(p.y*18.+sin(p.x*7.)-TIME*.81));
	slope+=.45*vec2(cos(dot(p,vec2(27.,14.))+TIME*1.7),sin(p.y*29.+TIME*1.34));
	vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+slope*.0039;
	vec3 mirror=texture(reflection,clamp(uv,vec2(.004),vec2(.996))).rgb;
	float fresnel=.22+.68*pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	vec2 grout=abs(fract(p*4.+slope*.027)-.5);
	float stone=1.-.21*smoothstep(.43,.5,max(grout.x,grout.y));
	ALBEDO=vec3(.06,.255,.249)*stone*(1.-fresnel);
	EMISSION=mirror*fresnel*vec3(.79,.94,.98);
	ROUGHNESS=.165;
	SPECULAR=.26;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y)*.035);
}
