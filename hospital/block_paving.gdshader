shader_type spatial;
render_mode cull_disabled;
#include "res://hospital/transport.gdshaderinc"
uniform sampler2D road : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D road_nr : repeat_enable, filter_linear_mipmap;
uniform sampler2D pavers : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D patina : source_color, repeat_enable, filter_linear_mipmap;
#include "res://detail.gdshaderinc"
varying vec2 ground;
void vertex() { ground = VERTEX.xz; }

void fragment() {
	vec2 p = ground;
	float shoulder = abs(p.y-23.);
	float across = abs(p.x);
	float near = 1.-smoothstep(17.,62.,length(VERTEX));
	float aa = max(.001, length(fwidth(p))*.48);
	float age = texture(patina,p*.091).g;
	vec3 dust = texture(sand,p*.192).rgb;
	vec2 uv = p/2.42;
	vec3 surface;
	vec3 scan;
	float damp = smoothstep(.5,.83,age+.13*dust.g);
	float finish;
	float strength=1.05;
	if(shoulder<4.) {
		uv=p*.168;
		// Subdue high-frequency pebbles towards the horizon. The road
		// remains cooler than the dusty paving in the warm morning light.
		vec3 asphalt=texture(road,uv).rgb;
		float detail=1.-smoothstep(.007,.041,aa);
		surface=mix(vec3(.103,.109,.116),asphalt,.26+.36*detail);
		surface*=.84+.5*age;
		scan=texture(road_nr,uv).rgb;
		strength=.13+.33*detail;
		float gutter=smoothstep(3.61,4.,shoulder);
		surface*=1.-.33*gutter;
		// Tire wear in the two lanes. The paint flakes at the edges of the crossing.
		float track=abs(abs(shoulder-1.94)-.75);
		surface*=.84+.16*smoothstep(.04,.31,track);
		float dash=step(.49,fract(p.x*.231))*step(3.3,across)*(1.-smoothstep(.043-aa,.056+aa,shoulder));
		float stripe=abs(fract((p.y+.325)/.95)-.5);
		float crossing=(1.-smoothstep(.195-aa,.214+aa,stripe))*(1.-smoothstep(1.72-aa,1.76+aa,across))*step(shoulder,3.73);
		float fleck=texture(sand,p*.87).b;
		float chips=clamp(.27+fleck*.65+age*.51,.21,.76);
		surface=mix(surface,vec3(.63,.61,.53),max(dash,crossing)*chips);
		// Darken the low spots around the gullies and leave patches of
		// glossy water, broken by the measured relief of the road.
		float by_drain=1.-smoothstep(.17,1.31,abs(mod(across-1.15,6.)-3.));
		float run=smoothstep(.22,.91,gutter+by_drain*.46-.47*(1.-age));
		damp=max(damp*(.08+.92*gutter),run*.91);
		finish=.78+.18*scan.b;
	} else {
		scan=texture(pavers,uv).rgb;
		strength=.72-.36*smoothstep(.011,.072,aa);
		float pit=1.-smoothstep(.082,.22,scan.b);
		float apron=step(p.y,16.)*(1.-smoothstep(3.26,3.29,across));
		vec3 sandstone=mix(vec3(.34,.295,.242),vec3(.44,.411,.351),apron);
		float margin=1.-smoothstep(.054-aa,.084+aa,abs(across-2.8));
		sandstone*=1.-.32*margin*step(p.y,16.);
		surface=sandstone*(.76+.55*dust.r+.18*age)*clamp(.36+scan.b*2.86,.24,1.35);
		surface=mix(surface,dust*.72,pit*.54);
		// Grit, moss and darkened joints beneath the long enclosure walls.
		float edge=min(abs(across-39.2),abs(p.y-15.5)+3.*apron);
		surface*=.72+.28*smoothstep(.02,.84,edge+.28*age);
		damp*=.21+.53*pit+.3*smoothstep(3.68,4.85,across);
		float drainage=1.-smoothstep(.17,.61,abs(p.y-18.66));
		float curb=smoothstep(3.,3.4,across)*drainage;
		damp=max(damp,curb*smoothstep(.12,.58,age*.86+dust.g*.66));
		vec3 stain=mix(vec3(.8,.71,.55),vec3(.39,.355,.235),pit);
		surface*=mix(vec3(1.),stain,curb);
		// The worn entrance path picks up fine grit along either edge.
		float lane=1.-smoothstep(.01,.91,abs(across-2.85));
		surface*=1.-lane*step(0.,p.y)*step(p.y,16.)*(.25-.12*dust.g);
		finish=.79+.17*pit;
	}
	vec4 bounce=indirect_light(vec3(p.x,.012,p.y),vec3(0.,1.,0.),true);
	ALBEDO=surface*(1.-.33*damp);
	AO=bounce.a;
	AO_LIGHT_AFFECT=.25;
	EMISSION=ALBEDO*bounce.rgb;
	ROUGHNESS=clamp(finish-.55*damp,.29,.93);
	SPECULAR=.36+.23*damp;
	NORMAL=scan_relief(NORMAL,VERTEX,uv,scan.rg,near*strength*(1.-.24*damp));
}
