shader_type spatial;
render_mode cull_disabled;
varying vec2 world;
void vertex(){ world=VERTEX.xz; }
void fragment(){
	float a=sin(dot(world,vec2(.45,.32))+TIME*1.6+sin(world.x*.19));
	float b=sin(world.x*3.+world.y*3.1+TIME*2.+a);
	ALBEDO=mix(vec3(.085,.20,.205),vec3(.27,.40,.39),a*.35+b*.12+.5);
	ROUGHNESS=.1;
	SPECULAR=.7;
	NORMAL=normalize(NORMAL+vec3(.03*b,0,.07*a));
}
