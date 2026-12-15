shader_type spatial;
// Masonry, glass and room backdrops of the modelled building kit (kit.gd).
// Textures are projected in world space so neighbouring bays share one
// continuous render. MultiMesh instance colours carry each building's paint.
uniform int kind=0; // 0 plaster, 1 stone, 2 concrete, 3 glass, 4 room behind a window
uniform sampler2D plaster : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D damp : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plaster_nr : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ashlar : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ashlar_nr : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
#include "res://detail.gdshaderinc"
global uniform float night;
global uniform float dusk;
global uniform float war;
varying vec3 world;
varying vec3 world_normal;
varying vec3 local;
varying flat float lit;

float hash(float n) {
	return fract(sin(n*12.9898)*43758.5453);
}

void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	world_normal=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);
	local=VERTEX;
	// Each bay is its own flat: some of them have the lights on at night.
	// Use the bay origin. A per-vertex seed splits one pane diagonally,
	// and an instance index would change when a block streams back in.
	lit=hash(dot(MODEL_MATRIX[3].xyz,vec3(.113,.271,.087)));
}

vec2 plane(vec3 p, vec3 n) {
	vec3 a=abs(n);
	if(a.y>max(a.x,a.z)) return p.xz;
	return vec2(a.x>a.z?p.z:p.x,p.y);
}

void fragment() {
	vec2 uv=plane(world,world_normal);
	float close=1.-smoothstep(20.,90.,length(VERTEX));
	vec3 lamp=vec3(1.,.67,.35);
	float on=step(lit,mix(.06,.24,night)*dusk*1.8*(1.-war*.9))*smoothstep(.0,.08,dusk);
	if(kind==3) {
		// A shallow recess behind the actual frame. Cloth slides against the
		// mullions as the viewer passes a bay. Keep sky reflection from PBR.
		vec3 view=normalize(CAMERA_POSITION_WORLD-world);
		float facing=abs(dot(view,world_normal));
		float side=dot(view,vec3(world_normal.z,0.,-world_normal.x));
		vec2 room=local.xy-vec2(side,view.y)*.27/max(.33,facing);
		float fold=.81+.19*sin(room.x*29.+lit*17.)*close;
		float shade=smoothstep(.15,.23,abs(room.x)-.48*lit);
		float occlusion=1.-.52*smoothstep(1.86,2.38,room.y);
		float grime=texture(damp,uv*.48).g;
		float grazing=1.-facing;
		vec3 drape=mix(vec3(.21,.22,.21),vec3(.28,.22,.16),lit)*fold;
		vec3 inside=mix(vec3(.035,.045,.05),drape,shade*.72)*occlusion;
		ALBEDO=mix(inside,vec3(.16,.23,.28),grazing*grazing*.74);
		ROUGHNESS=.075+.12*grime;
		METALLIC=.21;
		SPECULAR=.74;
		EMISSION=lamp*on*occlusion*mix(.68,.3*fold,shade);
	} else if(kind==4) {
		ALBEDO=vec3(.028,.025,.022);
		ROUGHNESS=1.;
		EMISSION=lamp*on*.32;
	} else {
		float weather=texture(damp,uv*.41).r;
		vec3 base;
		vec3 relief;
		if(kind==1) {
			vec3 block=texture(ashlar,uv*.5).rgb;
			base=block*mix(vec3(1.),COLOR.rgb,.3)*1.55;
			relief=texture(ashlar_nr,uv*.5).rgb;
		} else {
			vec3 stucco=texture(plaster,uv*.53).rgb;
			base=mix(stucco,vec3(.84,.78,.68),.5)*COLOR.rgb*vec3(1.42,1.33,1.18);
			if(kind==2) base=mix(stucco,vec3(.6,.58,.54),.55)*1.05;
			relief=texture(plaster_nr,uv*.53).rgb;
		}
		// Damp and dust streak down the render below sills and slab edges.
		float streak=texture(damp,vec2(uv.x*3.7,world.y*.21)).g;
		float eave=smoothstep(2.62,3.10,local.y+.09*(weather-.5));
		float runoff=smoothstep(.28,.86,streak)*smoothstep(.2,.95,fract(world.y/3.1))*.32;
		base*=mix(.74,1.06,smoothstep(.05,.9,weather))*(1.-runoff);
		// Darker at street level where hands, splash and exhaust reach.
		float plinth=smoothstep(.0,1.18,world.y+.27*(streak-.5));
		base*=.63+.37*plinth;
		base*=1.-.19*eave*(1.-abs(world_normal.y));
		// Wartime grey dust settles on every ledge and face.
		float up=max(world_normal.y,0.);
		base=mix(base,vec3(.58,.56,.53)*(.85+.25*weather),war*(.18+.35*up));
		ALBEDO=base;
		ROUGHNESS=(kind==1?.65:.71)+.21*relief.b-.09*runoff;
		NORMAL=scan_relief(NORMAL,VERTEX,uv*(kind==1?.5:.53),relief.rg,(kind==1?1.2:1.1)*(.35+.65*close));
		// Reveals and the underside of slabs gather less sky light.
		AO=mix(.62,1.,smoothstep(-.35,.25,dot(world_normal,vec3(0.,1.,0.))+.4));
		AO_LIGHT_AFFECT=.35;
	}
}
