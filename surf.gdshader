shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 world;
void vertex(){ world=VERTEX.xz; }
void fragment(){
	float grit=texture(sand,world*.43).r;
	float ripple=texture(sand,world*.092+vec2(TIME*.021,0.)).r;
	float wet=sin(world.y*.29+world.x*.22+TIME*1.27)+sin(world.x*.61+TIME*.83)*.44;
	float reach=.74+.48*wet+.38*ripple+.32*grit;
	float shore=UV.y-reach;
	float edge=1.-smoothstep(-.05,.14,shore);
	float foam=(1.-smoothstep(.0,.48,abs(shore+.25)))*smoothstep(.27,.64,grit+.29*ripple);
	foam+=.28*(1.-smoothstep(.0,.29,abs(shore+1.79+.3*wet)))*grit;
	vec3 shallows=mix(vec3(.066,.216,.233),vec3(.31,.398,.347),ripple);
	vec3 wet_sand=texture(sand,world*.2).rgb*vec3(.48,.39,.33);
	ALBEDO=mix(mix(wet_sand,shallows,edge),vec3(.87,.916,.879),foam);
	SPECULAR=.74;
	ROUGHNESS=mix(.31,.145,edge)+.24*foam;
	ALPHA=smoothstep(-3.,-.16,UV.y)*(1.-smoothstep(.14,1.43,shore))*(.66+.34*edge);
}
