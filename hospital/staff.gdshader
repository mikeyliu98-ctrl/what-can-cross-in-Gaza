shader_type spatial;
render_mode cull_disabled;
#include "res://textures/fabric/weave.gdshaderinc"

// Garment UVs are in metres from the centre of the chest and down from
// the neck. Use them for woven seams and pockets that follow the rig,
// even in front of the camera, with no floating decals or extra draws.
uniform vec3 dye : source_color;
uniform vec3 trim : source_color;
uniform float neck_y;
uniform float belt_y;
uniform int cut; // Reception, pharmacy, nursing, gardening, driving.
varying vec2 cloth;
varying vec2 hem_ao;

void vertex() {
	// Ease the jacket under the scarf, without shrinking the armholes.
	if(cut==0 || cut==2) {
		float drape=1.-smoothstep(.085,.15,UV.y-neck_y);
		VERTEX-=NORMAL*(.006*drape*step(abs(UV.x),1.45));
	}
	cloth = UV;
	hem_ao = COLOR.ga;
}

float rect(vec2 p, vec2 extent, float aa) {
	vec2 delta = abs(p)-extent;
	return 1.0-smoothstep(-aa,aa,max(delta.x,delta.y));
}

float line(float dist, float width, float aa) {
	return 1.0-smoothstep(width-aa,width+aa,abs(dist));
}

void fragment() {
	vec2 p = cloth - vec2(0.,neck_y);
	float aa = max(.0004, .55*max(fwidth(p.x),fwidth(p.y)));
	float x = abs(p.x);
	float y = p.y;
	vec4 scan=weave_sample(cloth,cut>=3?1:0);
	vec2 crease=tailoring(cloth,neck_y,belt_y);
	float near_detail=1.-smoothstep(.003,.013,aa);
	vec2 slope=scan.rg*1.62+vec2(0.,crease.x*.6*near_detail);
	vec3 c = dye;
	float gloss = 0.;
	bool nursing = cut == 2;
	bool work = cut >= 3;
	c *= 1.-hem_ao.x*.13;
	if (p.x < 1.45) {
		// Inset shirt, folded V neckline and the rolled edges of a coat.
		float depth = nursing ? .162 : (work ? .076 : .207);
		float lapel = y-depth+x*(work ? 1.42 : 2.);
		vec3 inside = work ? vec3(.067,.080,.093) : trim*.75;
		c = mix(inside,c,smoothstep(-aa,aa,lapel));
		c = mix(c,nursing ? trim : dye*1.12,line(lapel-.012,.012,aa));
		c *= 1.-.24*line(lapel-.031,.004,aa);
		float seam=line(lapel-.025,.0012,aa);
		c*=1.+.26*seam*running_stitch(x+y,aa);
		slope+=near_detail*.11*line(lapel-.030,.004,aa)*vec2(sign(p.x),1.);
		if (!nursing && y>depth) {
			c *= 1.-.25*line(x,.004,aa);
			c *= 1.+.13*line(x-.009,.003,aa);
			float button = length(vec2(p.x-.009,mod(y-depth,.072)-.036));
			c = mix(c,work ? trim*.55 : vec3(.72),line(button,.006,aa));
			gloss = line(button,.006,aa);
		}
		// Twin pockets, edge binding, pen slots.
		float hip = belt_y-neck_y;
		vec2 pocket = vec2(x-.115,y-hip+.038);
		c *= 1.-.21*rect(pocket,vec2(.068,.063),aa);
		c = mix(c,dye*.93,rect(pocket,vec2(.065,.060),aa));
		c = mix(c,work ? dye*1.19 : trim,rect(pocket+vec2(0.,.057),vec2(.066,.004),aa));
		vec2 q = p-vec2(.108,.203);
		c *= 1.-.29*rect(q,vec2(.052,.047),aa);
		c = mix(c,dye,rect(q,vec2(.049,.044),aa));
		c *= 1.+.20*rect(q+vec2(0.,.04),vec2(.049,.005),aa);
		float binding=max(abs(q.x)-.045,abs(q.y)-.039);
		c*=1.-.34*line(binding,.00095,aa)*running_stitch(q.x+q.y,aa);
		slope.y+=.14*line(q.y+.044,.003,aa)*step(abs(q.x),.05)*near_detail;
		if (cut==1 || nursing) {
			c = mix(c,vec3(.023,.055,.17),rect(q+vec2(.032,.050),vec2(.005,.028),aa));
			c = mix(c,vec3(.48,.052,.054),rect(q+vec2(.016,.043),vec2(.004,.023),aa));
			// Samir jokes about bringing three pens home.
			if (cut==1) c = mix(c,vec3(.024,.135,.108),rect(q+vec2(.001,.049),vec2(.004,.03),aa));
		}
		if (!work) {
			// Plastic ID sleeve and clip on the other side. The marks
			// suggest a portrait and printed lines without real names.
			vec2 card=p-vec2(-.112,cut==1 ? .206 : .314);
			c *= 1.-.34*rect(card,vec2(.054,.039),aa);
			c = mix(c,vec3(.79,.80,.75),rect(card,vec2(.051,.035),aa));
			c = mix(c,vec3(.024,.18,.195),rect(card+vec2(0.,.028),vec2(.051,.007),aa));
			c = mix(c,vec3(.13,.21,.23),rect(card-vec2(.03,.005),vec2(.013,.018),aa));
			c = mix(c,vec3(.17,.24,.25),rect(card+vec2(.014,0.),vec2(.022,.003),aa));
			c = mix(c,vec3(.35,.38,.38),rect(card+vec2(.019,-.012),vec2(.017,.002),aa));
			c = mix(c,vec3(.34),rect(card+vec2(0.,.043),vec2(.009,.013),aa));
			gloss=max(gloss,rect(card,vec2(.05,.035),aa));
		}
		if (cut==4) c=mix(c,trim,line(y-.112,.012,aa));
	} else {
		c = mix(c,trim*.67,hem_ao.x*.55);
		if (cut==4) c = mix(c,trim,line(1.-cloth.y-.18,.014,aa));
	}
	ALBEDO = c*mix(scan.a*mix(1.,crease.y,near_detail),1.,gloss)*mix(.48,1.,hem_ao.y);
	NORMAL_MAP=vec3(.5+slope*(1.-gloss),1.);
	ROUGHNESS = mix(scan.b,.295,gloss);
	SPECULAR = .28+.15*gloss;
	AO=mix(.68,1.,hem_ao.y);
	RIM = .095;
	RIM_TINT = .65;
}
