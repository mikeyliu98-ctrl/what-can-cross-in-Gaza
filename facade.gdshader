shader_type spatial;
render_mode cull_disabled;
uniform sampler2D plaster : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D damp : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D plaster_nr : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
#include "res://detail.gdshaderinc"
global uniform float night;
global uniform float dusk;
global uniform float war;
varying vec3 world;
varying vec3 outward;

void vertex(){
	world=VERTEX;
	outward=NORMAL;
}

float random(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1031,.103,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

// Walls flagged by block.gd (style +16) are rebuilt from the modelled
// building kit (kit.gd) within its draw range, so the flat wall steps aside.
const float KIT_NEAR=82.;

void fragment() {
	if(UV2.y>15.5 && length(VERTEX)<KIT_NEAR) discard;
	vec2 cell=fract(UV);
	vec2 local=abs(cell-vec2(.5,.52));
	vec2 id=floor(UV)+floor(COLOR.rg*39.);
	float age=random(id);
	float ground=1.-step(1.,UV.y);
	float close=1.-smoothstep(24.,94.,length(VERTEX));
	float aa=max(.0006,length(fwidth(UV))*.37);
	int style=int(UV2.y+.5)%16;
	float weather=texture(damp,UV*.41).r;
	vec3 stucco=texture(plaster,UV*.53).rgb;
	vec3 wall=mix(stucco,vec3(.72),.4)*COLOR.rgb*1.25;
	// Long walls are rows of attached houses built at different times:
	// each run of bays gets its own render tone and window proportions.
	float run_id=floor((UV.x+3.*random(floor(COLOR.rg*39.)))/(3.+2.*random(floor(COLOR.gb*41.))));
	float run=random(vec2(run_id,floor(COLOR.r*53.)));
	wall*=mix(vec3(.86,.87,.9),vec3(1.14,1.06,.95),run);
	float height=stucco.r*.002;
	// Stone, buff brick or rendered concrete. Keep the bond continuous
	// across floors, with a damp plinth at street level.
	if(style==1 || style==4 || style==6 || UV.y<.24){
		vec2 stones=UV*(style==4?vec2(8.,16.):vec2(4.3,9.));
		stones.x+=.5*mod(floor(stones.y),2.);
		stones+=.032*(stucco.r-.5);
		vec2 joint=(.5-abs(fract(stones)-.5))*vec2(.69,.34);
		float gap=min(joint.x,joint.y);
		float mortar=smoothstep(.002-aa*2.,.012+aa*2.,gap);
		float tone=random(floor(stones));
		wall=mix(wall,vec3(.77,.71,.61),.18)*(.84+.27*tone);
		if(style==4) wall*=vec3(1.,.89,.8);
		wall=mix(wall,vec3(.36,.315,.274),.68*close*(1.-mortar));
		height+=.008*smoothstep(0.,.031,gap);
	}
	wall*=mix(.67,1.08,smoothstep(.03,.89,weather));
	wall*=.54+.46*smoothstep(.0,.73,UV.y+.13*weather);
	float streak=texture(damp,vec2(UV.x*4.,UV.y*.39)).g;
	wall*=1.-.26*smoothstep(.61,.97,cell.y)*(.7+.6*streak);
	float belt=smoothstep(.928-aa,.929+aa,cell.y);
	wall*=1.-.18*belt;
	wall+=.118*step(.977,cell.y);
	if(style==3 || style==5) {
		float pier=1.-smoothstep(.046,.051+aa,min(cell.x,1.-cell.x));
		wall=mix(wall,wall*.68+vec3(.22,.19,.16),pier);
	}
	bool door=abs(UV.x-UV2.x)<.5 && ground>.5;
	bool shop=ground>.5 && (style==0 || style==2 || style==6);
	vec2 extent=shop?vec2(.366,.327):vec2(.227,.248)*vec2(.85+.3*run,.9+.22*fract(run*7.));
	if(style==1 && !shop) extent=vec2(.192,.271);
	if(shop) local.y=abs(cell.y-.48);
	if(door){
		extent=vec2(.247,.416);
		local.y=abs(cell.y-.416);
	}
	vec2 d=local-extent;
	float frame=max(d.x,d.y);
	// Some upper bays were never opened up: blank wall, a vent or a bricked-in window.
	float shut=step(.84,fract(sin(dot(id,vec2(12.9898,78.233))+COLOR.b*17.)*43758.5453))*(1.-ground);
	if(!door && shut>.5){
		frame=1.;
		d=vec2(1.);
		if(random(id+vec2(1.9,8.2))>.6 && max(local.x-.2,local.y-.22)<0.) wall*=.82+.1*stucco.g;
	}
	float glass=0.;
	vec3 glow=vec3(0.);
	vec3 trim=mix(vec3(.77,.701,.588),vec3(.52,.46,.39),step(.7,age));
	vec3 paint=style==3?vec3(.24,.34,.33):(style==4?vec3(.34,.22,.15):vec3(.18,.22,.215));
	float sill=max(d.x-.048,abs(d.y-.038)-.013);
	float groove=1.-smoothstep(.025,.057,frame);
	wall*=1.-.38*groove;
	if(sill<0.) wall=trim*(cell.y<.5?.96:.81);
	if(frame<.031){
		height+=.032;
		wall=trim*(.85+.2*stucco.r);
		if(frame<.002) wall=paint;
		if(frame<-.014) {
			height-=.051;
			vec3 view=normalize(CAMERA_POSITION_WORLD-world);
			vec3 bounce=reflect(-view,outward);
			float lateral=dot(view,vec3(outward.z,0.,-outward.x));
			vec2 room=cell-.5-vec2(lateral,view.y)*.19/max(.37,abs(dot(view,outward)));
			float dark=1.-smoothstep(.015,.12,-frame);
			float warm=random(id+vec2(3.7,1.3));
			float on=step(warm,mix(.06,.22,night)*dusk*1.8*(1.-war*.85)*(1.-war*COLOR.a));
			vec3 lamp=warm<.1*dusk?vec3(.78,.89,1.):vec3(1.,.67,.35);
			float curtain=.79+.2*close*sin(room.x*89.+age*13.);
			float upper=step(.628,cell.y);
			if(door && upper<.5){
				// Twin panelled doors with inset panels, grain, rails and latch.
				float u=local.x/.216;
				float v=cell.y/.63;
				vec3 timber=style==1 || style==3?vec3(.165,.291,.26):vec3(.37,.222,.135);
				wall=timber*(.7+.45*streak+.1*sin(u*52.+weather*9.));
				float recess=max(abs(u-.51)-.376,abs(fract(v*2.)-.5)-.393);
				if(recess<.0) wall*=recess>-.046?1.31:.84;
				if(u<.056 || u>.985 || v<.102 || v>.965) wall*=.61;
				if(abs(u-.21)<.048 && abs(v-.545)<.078) wall=vec3(.93,.722,.35);
				if(shop && v>.35 && recess<-.048) {
					wall=vec3(.071,.107,.099);
					glass=.83;
					glow=lamp*on*.62;
				}
			} else if(!door && age>(shop?.79:.73)) {
				float slat=fract(cell.y*(shop?38.:22.));
				wall=mix(paint,trim,.26)*(.76+.35*slat*close);
				if(shop && cell.y<.24) wall*=.62;
				if(!shop && local.x<.012) wall*=.55;
			} else {
				float bars=door?.071:(shop?.245:.5);
				float mullion=1.-smoothstep(.005,.009+aa,abs(fract(local.x/bars+.5)-.5)*bars);
				if(abs(cell.y-(door?.65:.617))<.009) mullion=1.;
				if(ground>.5 && !shop && !door && mod(local.x,.077)<.007) mullion=1.;
				glass=1.-mullion;
				// Parallax curtains and an opposite roofline in the pane.
				float drape=smoothstep(.086+.082*age-aa,.099+.082*age+aa,abs(room.x));
				float transom=step(.138,room.y);
				float skyline=.025+.22*random(vec2(floor(bounce.x*9.),floor(bounce.z*9.)));
				float horizon=smoothstep(skyline-.016-aa,skyline+.016+aa,bounce.y);
				vec3 inside=mix(vec3(.068,.086,.093),vec3(.34,.31,.26)*curtain,drape*.67);
				inside*=.86+.25*transom;
				wall=mix(inside,vec3(.34,.48,.56),horizon*.54*(1.-night));
				wall=mix(wall,paint,mullion);
				glow=lamp*on*glass*(1.-.62*drape)*curtain*(.8+.35*upper);
			}
			wall*=1.-.5*dark;
			glow*=1.-.48*dark;
		}
	}
	// Street level: pasted posters and spray-painted writing between openings.
	if(ground>.5 && frame>.05 && !door){
		vec2 pid=floor(UV*vec2(2.,1.));
		float pr=random(pid+vec2(31.,17.)+floor(COLOR.rg*23.));
		vec2 pc=vec2(fract(UV.x*2.),cell.y);
		vec2 pp=abs(pc-vec2(.5+.25*(fract(pr*7.)-.5),.5))-vec2(.11,.15);
		if(pr>.62 && max(pp.x,pp.y)<0.){
			vec3 ink=pr>.86?vec3(.62,.16,.14):(pr>.76?vec3(.16,.36,.22):vec3(.82,.79,.7));
			float faded=.55+.35*texture(damp,UV*2.3).r;
			vec3 paper=mix(vec3(.86,.83,.74),ink,step(.45,fract(pc.y*9.+pr*3.))*.8);
			if(abs(pp.y+.075)<.03) paper=vec3(.15,.15,.14);
			wall=mix(wall,paper*faded,.85*close+.4);
		}
		float tag=random(pid+vec2(3.,91.)+floor(COLOR.gb*17.));
		if(tag>.8 && cell.y>.18 && cell.y<.42){
			vec2 g=vec2(fract(UV.x*2.)*6.,cell.y*24.);
			float stroke=abs(sin(g.x*3.1+sin(g.y*1.7+tag*20.)*1.4)+cos(g.y*2.3+tag*9.)*.6);
			float pen=1.-smoothstep(.12,.22,stroke);
			vec3 spray=tag>.93?vec3(.12,.45,.2):(tag>.87?vec3(.6,.1,.1):vec3(.08));
			wall=mix(wall,spray,pen*.75*close);
		}
	}
	// Photo-scanned render: cracks, chips and trowel marks catch the sun.
	vec3 scan=texture(plaster_nr,UV*.53).rgb;
	NORMAL=scan_relief(NORMAL,VERTEX,UV*.53,scan.rg,1.5*(1.-glass)*(.35+.65*close));
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
	vec3 u=cross(dy,NORMAL), v=cross(NORMAL,dx);
	float det=dot(dx,u);
	vec3 gradient=u*dFdx(height)+v*dFdy(height);
	NORMAL=normalize(NORMAL-close*(1.-glass)*clamp(sign(det)*gradient/max(.0000001,abs(det)),vec3(-.25),vec3(.25)));
	// Wartime: blown-out panes, scorch marks above openings and grey dust.
	float dmg=COLOR.a*war;
	if (dmg>=.01) {
		float blown=step(1.-.85*dmg,random(id+vec2(9.1,2.3)));
		glow*=1.-blown;
		glass*=1.-blown;
		if (frame<-.016 && blown>.5) wall=vec3(.03,.03,.03);
		float scorch=step(1.-.4*dmg,random(floor(UV*vec2(.5,.34))+5.))*(1.-smoothstep(.0,.6,length((fract(UV*vec2(.5,.34))-vec2(.5,.35))*vec2(1.,1.6))))*(.7+.3*weather);
		wall=mix(wall,vec3(.05,.045,.04),scorch*.8);
		wall=mix(wall,vec3(.56,.55,.52)*(.8+.3*weather),war*.15+dmg*.25);
		// Shell holes: jagged dark openings through the plaster and block.
		vec2 hole_cell=floor(UV*vec2(.5,1.));
		float holed=step(1.-.55*dmg,random(hole_cell+11.));
		vec2 hc=vec2(random(hole_cell+2.),random(hole_cell+4.))*.6+.2;
		float hd=length((fract(UV*vec2(.5,1.))-hc)*vec2(1.,.8))+.2*(texture(damp,UV*1.7).r-.5)+.08*(scan.b-.85);
		float hole_r=.08+.14*random(hole_cell+6.);
		// Spalled render around the opening shows the grey hollow block beneath.
		float spall=holed*(1.-smoothstep(hole_r+.04,hole_r+.16,hd+.1*(stucco.g-.5)));
		wall=mix(wall,vec3(.36,.35,.33)*(.75+.5*stucco.r),spall*.85);
		wall=mix(wall,vec3(.028,.024,.02),holed*(1.-smoothstep(hole_r-.008,hole_r,hd)));
		// Shrapnel pockmarks spray across damaged walls.
		float pock=smoothstep(.8,.86,texture(damp,UV*7.3+.37).r)*smoothstep(.2,.7,dmg+.3*weather);
		wall=mix(wall,vec3(.26,.25,.23),pock*.8);
	} else {
		wall=mix(wall,vec3(.56,.55,.52)*(.8+.3*weather),war*.15);
	}
	ALBEDO=mix(wall,wall*.65,glass*(1.-night*.5));
	ROUGHNESS=mix(.68+.3*scan.b,.105+.11*weather,glass);
	SPECULAR=mix(.34,.84,glass);
	EMISSION=glow*mix(.9,2.4,night);
}
