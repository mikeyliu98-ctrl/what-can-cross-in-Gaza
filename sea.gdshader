shader_type spatial;
render_mode cull_disabled;
varying vec2 world;
global uniform float night;
void vertex(){ world=VERTEX.xz; }
void fragment(){
	float a=sin(dot(world,vec2(.45,.32))+TIME*1.6+sin(world.x*.19));
	float b=sin(world.x*3.+world.y*3.1+TIME*2.+a);
	ALBEDO=mix(vec3(.085,.20,.205),vec3(.27,.40,.39),a*.35+b*.12+.5);
	// Sparkle where small wave facets catch the light.
	float glint=pow(max(0.,sin(world.x*1.7+TIME*2.3)*sin(world.y*2.1-TIME*1.9)),40.);
	SPECULAR=.7;
	EMISSION=vec3(1.,.93,.8)*glint*(.5+.5*b)*.25*(1.-step(.5,night));
	ROUGHNESS=.1;
	NORMAL=normalize(NORMAL+vec3(.03*b,0,.07*a));
}
