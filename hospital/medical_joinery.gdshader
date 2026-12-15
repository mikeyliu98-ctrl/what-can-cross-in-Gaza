shader_type spatial;
render_mode cull_disabled;
#include "res://hospital/transport.gdshaderinc"
#include "res://detail.gdshaderinc"

// Furniture is indexed by finish in the first UV channel. Its second
// coordinate carries local visibility traced against the model in Blender.
// Lamp bounce and structural shadows are shared with the rest of the scene.
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_relief : repeat_enable, filter_linear_mipmap;
varying vec3 world_p;
varying vec3 local_p;
varying vec3 axis;
void vertex() {
	world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	local_p=VERTEX;
	axis=abs(NORMAL);
	if(!OUTPUT_IS_SRGB) COLOR.rgb=pow((COLOR.rgb+.055)/1.055,vec3(2.4));
}

void fragment() {
	vec3 n=dot(NORMAL,VIEW)<0. ? -NORMAL : NORMAL;
	int material=int(UV.x+.5);
	vec3 col=COLOR.rgb;
	vec3 emission=vec3(0.);
	float shine=.52;
	float metal=0.;
	float ao=.34+.66*UV.y;
	vec2 panel=axis.y>max(axis.x,axis.z) ? local_p.xz : vec2(axis.x>axis.z?local_p.z:local_p.x,local_p.y);
	float pore=texture(grain,panel*1.7).r;
	if (material==1) {
		// The upright slats and horizontal edge mouldings follow the grain.
		vec2 uv=panel*.59;
		if (axis.y>.65 || local_p.y>1.13) uv=uv.yx;
		vec3 timber=texture(wood,uv).rgb;
		vec2 map=texture(wood_relief,uv).rg;
		float detail=1.-smoothstep(2.5,12.,length(VERTEX));
		n=scan_relief(n,VERTEX,uv,map,detail*.54);
		// Tinted timber with the original grain, without multiplying the
		// red chroma of the finish a second time.
		float value=dot(timber,vec3(.35,.52,.13));
		col*=OUTPUT_IS_SRGB ? .48+value*1.63 : .31+value*4.29;
		shine=.32+pore*.16;
	} else if (material==2) {
		metal=.73;
		shine=.19+pore*.22;
	} else if (material==3 || material==9) {
		metal=.24;
		shine=.125;
		if(material==9) {
			// A dim sleep indicator on the idle trolley display.
			vec2 pixel=local_p.xy-vec2(-.033,1.336);
			float halo=1.-smoothstep(.001,.003,abs(length(pixel)-.018));
			emission=vec3(.09,.46,.39)*halo;
		}
	} else if (material==4) {
		float fabric=texture(grain,panel*5.).g;
		col*=.84+.16*fabric+.17*pore;
		shine=.63+fabric*.21;
	} else if (material==5) {
		emission=col*2.1;
		shine=.22;
	} else if (material==6) {
		// Fine chips in the edge of the stone counter.
		float stone=texture(grain,panel*3.1).b;
		col*=.78+.24*stone+.18*pore;
		shine=.23+stone*.16;
	} else {
		shine=(material==0 ? .43 : .65)+pore*.14;
		col*=.96+.088*pore;
	}
	vec4 bounce=indirect_light(world_p,mat3(INV_VIEW_MATRIX)*n,false);
	ALBEDO=col*ao;
	EMISSION=emission+col*(bounce.rgb+.052)*ao;
	ROUGHNESS=shine;
	SPECULAR=.46;
	METALLIC=metal;
	AO=bounce.a*ao;
	AO_LIGHT_AFFECT=.16;
	NORMAL=n;
}
