shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Soot licking up a wall from a burnt-out opening (kit.py scorch planes).
// UV.y runs from the opening (0) to the top of the stain (1).
global uniform float war;
varying vec3 world;

float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	float a=fract(sin(dot(i,vec2(127.1,311.7)))*43758.5453);
	float b=fract(sin(dot(i+vec2(1.,0.),vec2(127.1,311.7)))*43758.5453);
	float c=fract(sin(dot(i+vec2(0.,1.),vec2(127.1,311.7)))*43758.5453);
	float d=fract(sin(dot(i+vec2(1.,1.),vec2(127.1,311.7)))*43758.5453);
	return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}

void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	float plume=1.-abs(UV.x-.5)*2.;
	float n=noise(vec2(world.x+world.z,world.y*.6)*3.)*.6+noise(vec2(world.x-world.z,world.y)*9.)*.4;
	float a=smoothstep(.0,.35+.4*n,plume*(1.-UV.y)*1.6)*(1.-UV.y*.8);
	ALBEDO=vec3(.035,.03,.026);
	ROUGHNESS=1.;
	ALPHA=clamp(a*(.7+.3*n),0.,.92);
}
