shader_type spatial;
// Upstairs is beyond the playable rooms. An opaque, recessed casement
// traces one ray against a small room in metres. No cube cameras or
// transparent room layers. UV2 stores opening height and a stable seed.
uniform sampler2D mottling : repeat_enable, filter_linear_mipmap;
uniform bool gamma_output=false;

void fragment() {
	vec3 up=mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
	vec3 across=cross(up,NORMAL);
	float cosine=max(.025,dot(NORMAL,VIEW));
	vec3 ray=vec3(-dot(VIEW,across),-dot(VIEW,up),cosine);
	float seed=UV2.y;
	vec3 start=vec3((UV.x-.5)*1.56,UV.y*UV2.x,0.);
	vec3 wall=mix(vec3(-1.72,-.29,3.8),vec3(1.72,2.77,3.8),step(vec3(0.),ray));
	vec3 t=(wall-start)/(ray+vec3(.00001));
	float hit=min(min(abs(t.x),abs(t.y)),t.z);
	vec3 at=start+ray*hit;
	// A painted dado, soffit and the warm rectangle of reflected light on
	// the far wall are dimmer than the wind-ruffled sky on the glass.
	float ceiling=step(2.76,at.y);
	vec3 inner=mix(vec3(.016,.029,.028),vec3(.052,.044,.035),smoothstep(.72,.76,at.y));
	inner*=.61+.28*seed+.48*ceiling;
	inner*=.58+.42*smoothstep(.02,.42,min(1.72-abs(at.x),3.8-at.z)+max(.0,2.77-at.y));
	vec2 light=abs(at.xz-vec2(seed-.5,1.76));
	float lit=(1.-smoothstep(.13,.21,light.x))*(1.-smoothstep(.55,.63,light.y));
	inner+=vec3(.72,.65,.49)*lit*ceiling*step(.43,seed);
	// A linen curtain in front of the room, behind the sash. Each side
	// is drawn to a different position. The gap changes with viewing angle.
	vec2 drape=start.xy+.29*ray.xy/ray.z;
	float folds=sin(drape.x*42.+drape.y*.48+seed*9.)*.5+.5;
	float opening=.16+fract(seed*7.9)*.81;
	float fabric=smoothstep(opening-.026,opening+.026,abs(drape.x+.26-seed*.52));
	vec3 linen=mix(vec3(.036,.054,.047),vec3(.145,.116,.085),seed);
	inner=mix(inner,linen*(.6+.58*folds),fabric);
	float edge=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
	float dirt=texture(mottling,UV*vec2(1.58,.26)+seed).r;
	float rim=1.-smoothstep(0.,.11,edge);
	float feather=pow(1.-cosine,4.);
	ROUGHNESS=.12+.14*dirt+.17*rim;
	ALBEDO=vec3(.007,.013,.012)*(.75+dirt+rim);
	EMISSION=inner*(.83-.44*feather)*(1.-.52*rim);
	if(gamma_output) EMISSION=pow(EMISSION,vec3(.69));
	METALLIC=.28;
	SPECULAR=.48+.32*feather;
}
