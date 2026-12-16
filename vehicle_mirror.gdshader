shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D camera_image : filter_linear, repeat_disable;
uniform bool feed = false;
uniform bool backing = false;
uniform vec3 clearance = vec3(1.);
uniform float steering = 0.;

void fragment() {
	if(length(VERTEX)>2.0) discard;
	vec2 p=UV*2.-1.;
	float glint=smoothstep(.72,1.4,-p.y+p.x*.18);
	vec3 rgb=mix(vec3(.032,.068,.084),vec3(.118,.18,.21),UV.y);
	if(feed) rgb=texture(camera_image,vec2(1.-UV.x,UV.y)).rgb * vec3(.83,.94,1.);
	if(backing) {
		// The vanishing rails curve towards the driver's actual steering input.
		float t=clamp((UV.y-.21)*1.6,0.,1.);
		float x=abs(p.x+steering*(1.-t)*(1.-t)*.24);
		float edge=.22+t*.41;
		float line=1.-smoothstep(.007,.017,abs(x-edge));
		float rung=abs(fract(t*3.)-.5);
		if(rung<.044 && x>edge-.075 && x<edge) line=1.;
		if(UV.y>=.21 && UV.y<.83)
			rgb=mix(rgb,t>.69 ? vec3(1.,.26,.15) : vec3(.93,.8,.30),line*.85);
	}
	if(backing || !feed) {
		float d=p.x<-.333 ? clearance.x : (p.x>.333 ? clearance.z : clearance.y);
		vec3 led=d<.18 ? vec3(1.,.18,.08) : (d<.44 ? vec3(1.,.72,.24) : vec3(.34,.82,.65));
		if(UV.y>.866) rgb*=.15;
		if(UV.y>.90 && UV.y<.96 && abs(fract(UV.x*3.)-.5)<.44)
			rgb=led*(d>.99 ? .42 : 1.);
	}
	rgb+=vec3(.14,.155,.19)*glint;
	if(!OUTPUT_IS_SRGB) rgb=pow(max(rgb,vec3(0.)),vec3(2.2));
	ALBEDO=rgb;
}
