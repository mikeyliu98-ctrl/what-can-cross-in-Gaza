shader_type spatial;
render_mode cull_disabled;
#include "res://textures/fabric/weave.gdshaderinc"
#include "res://detail.gdshaderinc"
varying vec3 local;
varying vec2 plane;
varying flat float face_on;

void vertex() {
	local=VERTEX;
	vec3 a=abs(NORMAL);
	face_on=step(.8,NORMAL.z);
	plane=a.z>.8?vec2(VERTEX.x,-VERTEX.y):(a.x>.8?vec2(VERTEX.z,-VERTEX.y):VERTEX.xz);
}

void fragment() {
	vec4 scan=weave_sample(plane,2);
	vec3 c=COLOR.rgb;
	float aa=max(.00025,.5*max(fwidth(plane.x),fwidth(plane.y)));
	float hardware=step(3.5,UV.x);
	float tape=1.-smoothstep(.008-aa,.009+aa,abs(local.y+.074));
	tape*=face_on*step(.024,local.z);
	float cloth=(1.-hardware)*(1.-tape);
	// A pressed edge behind the braid, with light double topstitching.
	float dist=min(.111-abs(local.x),.078-abs(local.y-.018));
	float stitch=1.-smoothstep(.00046-aa,.00068+aa,abs(abs(dist-.005)-.0021));
	float thread=running_stitch(abs(local.x)+abs(local.y),aa);
	c*=1.-.32*face_on*(1.-smoothstep(.0,.004,abs(dist)));
	c=mix(c,vec3(.22,.32,.4),face_on*thread*stitch*.7*cloth);
	// Reflectors carry a fine broken chevron and a narrow bound edge.
	float tooth=smoothstep(.26,.65,fract((local.x-abs(local.y+.074))/.009));
	c*=1.-.21*tooth*tape*(1.-smoothstep(.001,.004,aa));
	float seam=1.-smoothstep(.0,.022,abs(abs(local.x)-.123));
	ALBEDO=c*mix(1.,scan.a*(1.-.24*seam),cloth);
	ROUGHNESS=mix(.29,scan.b,cloth);
	SPECULAR=.36+.23*tape;
	METALLIC=hardware*.79;
	NORMAL=scan_relief(NORMAL,VERTEX,plane,scan.xy+.5,1.7*cloth);
}
