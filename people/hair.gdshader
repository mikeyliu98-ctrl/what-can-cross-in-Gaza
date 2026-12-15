shader_type spatial;
// Short hair, longer locks and beards share a density-weighted shell.
// The UVs stay fixed to the scalp when characters turn or speak.
render_mode cull_disabled;
uniform vec3 colour : source_color;
uniform vec3 scalp : source_color;
uniform float grey = 0.;
uniform bool beard = false;
uniform bool crop = false;
uniform float sweep = .47;
global uniform float war;
varying float density;
varying float parting;
float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float noise(vec2 q) {
	vec2 i=floor(q), f=fract(q);
	vec2 u=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),u.x),u.y);
}
void vertex() {
	density = COLOR.r;
	// Taper the few rows below the chin on the separate neck island.
	if (beard && UV.x<.56) density *= 1.-smoothstep(.048,.065,UV.y);
	parting = noise(UV*vec2(39.,53.))-.5;
	// Give short uncovered hair some lift in tufts a few millimetres
	// across, leaving capped and covered silhouettes alone.
	if (crop) {
		float wave = noise(UV*vec2(58.,133.));
		VERTEX += NORMAL*density*wave*.004;
	}
}
void fragment() {
	vec2 flow=UV.yx;
	// Part the crown slightly to one side. The beard turns inward at
	// the jaw and fans out below the nose instead of following the scalp.
	float side=smoothstep(.486,.547,flow.x)*2.-1.;
	float wave=sin(flow.y*46.+flow.x*13.+parting*.85);
	if (beard) {
		float turn=mix(-.83,.41,smoothstep(.896,.935,flow.y));
		flow.x+=side*(flow.y-.908)*turn+wave*.003+parting*.0045;
	} else {
		float front=1.-smoothstep(.043,.16,abs(flow.x-.514));
		flow.x+=sweep*front*(flow.y-.767)+wave*.009+.013*sin(23.*flow.y-9.*flow.x);
	}
	float locks=noise(flow*vec2(116.,42.));
	flow.x+=(locks-.5)*.004+sin(flow.x*67.+flow.y*182.)*(beard ? .0011 : .0018);
	vec2 ds=fwidth(flow);
	float near=1.-smoothstep(.00052,.0026,max(ds.x,ds.y));
	float tufts=mix(.5,noise(flow*(beard ? vec2(416.,152.) : vec2(398.,82.))),.37+.63*near);
	float fibre=noise(flow*(beard ? vec2(1100.,330.) : vec2(1010.,119.)));
	// Thin secondary strands follow the larger clumps. Vary their
	// spacing within each lock and fade the individual glints first.
	float ridge=flow.x*634.+.29*tufts+.18*fibre;
	float visible=1.-smoothstep(.28,1.02,fwidth(ridge));
	float glint=smoothstep(.214,.461,abs(fract(ridge)-.5));
	float strand=mix(.5,fibre,near)+(glint-.326)*visible*.345;
	// A soft transition at the roots simulates thin hairs revealing
	// the skin beneath. Retain the opaque pass and depth writes.
	float d=density+(strand-.5)*.31+(locks-.5)*.12+(tufts-.5)*.17;
	if (d<.115 || density<.102) discard;
	float fill=smoothstep(.063,beard ? .926 : .722,d);
	vec3 base=colour;
	// In linear Forward+ the darkest swatches have under one percent
	// reflectance. Preserve the fibre contrast through dusk tonemapping.
	if (!OUTPUT_IS_SRGB) {
		float dark=1.-smoothstep(.012,.087,dot(base,vec3(.21,.72,.07)));
		base+=vec3(.024,.019,.016)*dark;
	}
	if (grey>.0) {
		float silver=smoothstep(.22,.74,.19*locks+.56*strand+.25*tufts);
		// Silver strands need less contrast under direct daylight.
		base=mix(base,colour*.69+silver*vec3(.091,.088,.084),grey);
	}
	float gloss=clamp(.24*tufts+.76*strand,0.,1.);
	float lightness=.24+.42*locks+.39*tufts+.95*strand;
	vec3 c=base*mix(lightness,.97+(lightness-1.)*.39,grey);
	float edge=(1.-fill)*mix(.76,1.,smoothstep(.04,.58,abs(dot(NORMAL,VIEW))));
	vec3 roots=scalp*(beard ? vec3(.686,.633,.618) : vec3(.68,.65,.63));
	c=mix(c,roots,edge*.94);
	ALBEDO=c*(1.+war*vec3(.07,.04,-.01));
	ROUGHNESS=.42+.29*(1.-gloss)+.07*edge;
	SPECULAR=.21;
	ANISOTROPY=.52;
	ANISOTROPY_FLOW=vec2(1.,.11*wave);
	NORMAL_MAP=vec3(.5+.13*(locks-.5),.5+.25*(gloss-.5),1.);
	BACKLIGHT=c*.26;
}
