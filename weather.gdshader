shader_type canvas_item;
render_mode unshaded;
uniform float edge = 0.56;
void fragment() {
	vec2 p=UV-.5;
	float vignette=smoothstep(.05,.58,dot(p,p));
	float grain=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))+floor(TIME*16.)*.01));
	COLOR=vec4(.012,.024,.021,edge*vignette+grain*.052);
}
