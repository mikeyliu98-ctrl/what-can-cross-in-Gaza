shader_type spatial;
render_mode cull_disabled;
#include "res://hospital/transport.gdshaderinc"
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D patina : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plaster_nr : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
#include "res://detail.gdshaderinc"
uniform vec3 room_size=vec3(0.);
uniform bool mirrored_bath=false;
// Wartime: walls broken off along a ragged line near this height (metres),
// soot above openings and grey dust over everything.
uniform float ruin=0.;
uniform float ruin_seed=0.;
uniform bool scorched=false;
global uniform float night;
global uniform float dusk;
global uniform float war;
varying vec3 local;
varying vec2 plane;

float hash(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1031,.103,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

void vertex(){
	local=VERTEX;
	vec3 axis=abs(NORMAL);
	plane=axis.y>max(axis.x,axis.z)?VERTEX.xz:vec2(axis.x>axis.z?VERTEX.z:VERTEX.x,VERTEX.y);
}

float edge(vec2 p) {
	vec2 f=abs(fract(p)-.5);
	return .5-max(f.x,f.y);
}

void fragment(){
	if(mirrored_bath && local.y<.51) discard;
	float broken_top=1e6;
	if(ruin>0.){
		// Ragged courses: coarse slumps along the wall with blocky steps.
		float u=(abs(local.x)>abs(local.z)?local.z*.7+local.x*.3:local.x*.7+local.z*.3)+ruin_seed*7.;
		float slump=hash(vec2(floor(u/3.1),ruin_seed));
		float next=hash(vec2(floor(u/3.1)+1.,ruin_seed));
		float coarse=mix(slump,next,smoothstep(.2,.8,fract(u/3.1)));
		float fine=hash(vec2(floor(u/(.45+.5*coarse)),ruin_seed+3.));
		float grit=texture(grain,vec2(u*.35,ruin_seed*.13)).r;
		broken_top=ruin*(.35+1.1*coarse)+.32*fine+.35*(grit-.5);
		broken_top=mix(broken_top,floor(broken_top/.42)*.42+.2,.6);
		if(local.y>broken_top) discard;
	}
	int kind=int(UV.x+.5);
	vec3 c=COLOR.rgb;
	vec3 norm=dot(NORMAL,VIEW)<0. ? -NORMAL : NORMAL;
	float rough=.87;
	float metal=0.;
	float surface=texture(grain,plane*.28).r;
	float wear=texture(patina,plane*.15).r;
	float relief=.004*surface;
	float ao=.8+.2*smoothstep(.02,.85,local.y);
	if(room_size.x>0.){
		vec2 edge_distance=room_size.xz*.5-abs(local.xz);
		float corner=max(edge_distance.x,edge_distance.y);
		float border=min(edge_distance.x,edge_distance.y);
		float ground=1.-smoothstep(.06,.68,local.y);
		ao*=1.-ground*.37*exp(-abs(border)*2.1);
		ao*=.7+.3*smoothstep(.0,1.8,corner);
		ao*=.76+.24*smoothstep(.0,2.,room_size.y-local.y);
	}
	vec3 glow=vec3(0.);
	float close=1.-smoothstep(20.,72.,length(VERTEX));
	float aa=max(.001,length(fwidth(plane))*.42);
	vec2 grain_uv=plane*vec2(4.,.23);
	float wood_tex=texture(grain,grain_uv).r;
	if(kind==1){
		// Irregular, staggered courses of local sandstone.
		vec2 stones=plane*vec2(1.46,3.17);
		stones.x+=hash(vec2(floor(stones.y),2.))*.62;
		stones+=.024*(surface-.5);
		vec2 dist=(.5-abs(fract(stones)-.5))*vec2(.685,.315);
		float gap=min(dist.x,dist.y);
		float mortar=smoothstep(.006-aa,.012+aa,gap);
		float block=hash(floor(stones));
		float runoff=texture(patina,plane*vec2(.73,.076)).g;
		float grime=(1.-smoothstep(.14,.66,runoff))*(.36+.64*wear);
		c*=mix(.86,1.08,block)*(.78+.34*surface)*(.75+.34*wear)*vec3(1.05,1.,.9);
		c*=vec3(1.,.951+.061*block,.914+.115*block)*(1.-.2*grime);
		c=mix(c,vec3(.31,.345,.19),.29*grime*(1.-smoothstep(.04,1.21,local.y)));
		c=mix(c,vec3(.39,.335,.28),close*(1.-mortar)*.71);
		relief+=close*(smoothstep(.0,.028,gap)*.009+.003*block);
		ao*=.78+.22*smoothstep(.1,2.1,local.y+.44*wear);
	} else if(kind==2){
		float fibre=sin(plane.x*111.+wood_tex*15.);
		c*=.77+.34*wood_tex+.075*fibre*close;
		c*=.73+.27*smoothstep(0.,.016+aa,edge(plane*vec2(6.,.27)));
		relief+=wood_tex*.004;
		rough=.53;
	} else if(kind==3 || kind==9){
		rough=.105+.13*wear;
		c*=.45;
		metal=.28;
		relief=0.;
		if(kind==9) glow=mix(vec3(1.1,.94,.71),vec3(.045,.07,.14),night)*(.72+.5*wear);
	} else if(kind==4){
		rough=.21+surface*.18;
		metal=.63;
		c*=.88+.23*wear;
		relief*=.09;
	} else if(kind==5){
		rough=.24;
		glow=c*mix(.95,2.65,dusk)*(1.-war);
	} else if(kind==6 || kind==11){
		vec2 grid=plane*1.72;
		float line=smoothstep(.002-aa,.009+aa,edge(grid));
		float veins=smoothstep(.89,.99,sin(plane.y*6.+plane.x*3.+wear*7.+surface*4.));
		c*=(.86+.15*surface-.09*veins)*(.92+.11*hash(floor(grid)));
		if(kind==6){
			c*=.55+.45*line;
			relief=line*.002;
		} else {
			relief*=.22;
		}
		rough=.25+wear*.15;
	} else if(kind==7 || kind==10){
		// Interlocking eight-point stars. Larger bands run across the rugs.
		vec2 t=fract(plane*(kind==7?2.45:3.3))-.5;
		float star=min(max(abs(t.x),abs(t.y)),max(abs(t.x+t.y),abs(t.x-t.y))*.7071);
		float outline=1.-smoothstep(.012,.024+aa,abs(star-.29));
		c=mix(c,vec3(.82,.6,.32),outline*(kind==7?.46:.96)*close);
		c*=.83+.24*surface;
		if(kind==7){
			float border=abs(fract(plane.y/1.26)-.5);
			c=mix(c,vec3(.8,.65,.41),.67*step(.435,border)*step(border,.464));
		} else rough=.39;
	} else if(kind==8){
		vec2 ripple=vec2(sin(local.x*19.+TIME*.9+sin(local.z*8.)),cos(local.z*15.-TIME+sin(local.x*7.)));
		norm=normalize(norm+mat3(VIEW_MATRIX)*vec3(ripple.x,0.,ripple.y)*.035);
		rough=.075;
		metal=.24;
		relief=0.;
	} else c*=.81+.25*surface+.095*wear;
	// Photo-scanned relief from the cracked render scan, finer on stone.
	if(kind!=3 && kind!=8){
		// Stone takes the scan at a finer scale so it reads as tooled grain
		// inside the drawn courses rather than as a second set of joints.
		vec2 scan_uv=plane*(kind==1?.9:.55);
		vec3 scan=texture(plaster_nr,scan_uv).rgb;
		norm=scan_relief(norm,VERTEX,scan_uv,scan.rg,(kind==1?1.4:1.1)*(.3+.7*close));
		if(rough>.6) rough=.62+.34*scan.b;
	}
	if(scorched){
		// Burnt edges along the break, soot streaks and settled dust.
		float burn=ruin>0.?smoothstep(broken_top-2.2,broken_top,local.y):0.;
		float soot=smoothstep(.45,.8,texture(patina,plane*vec2(.31,.09)+ruin_seed).r);
		c*=1.-.55*max(burn*(.5+.5*soot),soot*.35);
		c=mix(c,vec3(.55,.53,.5)*(.8+.4*surface),.22+.2*wear);
		glow=vec3(0.);
	}
	vec3 dx=dFdx(VERTEX), dy=dFdy(VERTEX);
	vec3 u=cross(dy,norm), v=cross(norm,dx);
	float det=dot(dx,u);
	vec3 slope=u*dFdx(relief)+v*dFdy(relief);
	NORMAL=normalize(norm-close*clamp(sign(det)*slope/max(.0000001,abs(det)),vec3(-.26),vec3(.26)));
	ALBEDO=c*ao;
	ROUGHNESS=rough;
	METALLIC=metal;
	SPECULAR=kind==3 || kind==8?.85:.38;
	EMISSION=glow;
	if (use_transport) {
		vec3 facing=mat3(INV_VIEW_MATRIX)*norm;
		bool paving=local.y<.046 && facing.y>.90;
		vec4 bounce=indirect_light(local,facing,paving);
		AO=bounce.a;
		AO_LIGHT_AFFECT=.16;
		EMISSION+=c*bounce.rgb;
	}
}
