shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool radial=false;
void fragment(){
	float end=1.-smoothstep(.42,.5,abs(UV.x-.5));
	float fall=radial ? length((UV-.5)*2.) : UV.y;
	ALBEDO=vec3(.094,.071,.052);
	ALPHA=.46*end*pow(max(0.,1.-fall),2.1)*(1.-smoothstep(27.,67.,length(VERTEX)));
}
