shader_type spatial;
render_mode cull_disabled;
uniform sampler2D plaster : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D patina : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 plane;
varying float height;
void vertex(){
	vec3 axis=abs(NORMAL);
	plane=axis.y>max(axis.x,axis.z)?VERTEX.xz:vec2(axis.x>axis.z?VERTEX.z:VERTEX.x,VERTEX.y);
	height=VERTEX.y;
}
void fragment(){
	float grain=texture(plaster,plane*.68).r;
	float stain=texture(patina,plane*.195).g;
	// Vertex alpha marks glazed surfaces on cars and solar collectors.
	float glass=1.-step(.25,COLOR.a);
	float light=.71+.31*grain+.27*stain;
	float contact=.60+.40*smoothstep(-.03,.46,height+.055*stain);
	ALBEDO=COLOR.rgb*mix(light*contact,.6,glass);
	ROUGHNESS=mix(.65+.2*stain+.1*grain,.105+.09*stain,glass);
	AO=mix(contact,1.,glass);
	METALLIC=glass*.27;
	SPECULAR=mix(.31,.78,glass);
}
