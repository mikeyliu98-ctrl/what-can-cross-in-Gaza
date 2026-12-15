shader_type spatial;
// Short hair, longer locks and beards share a density-weighted shell.
// The UVs stay fixed to the scalp when characters turn or speak.
render_mode cull_disabled;
uniform vec3 colour : source_color;
uniform float grey = 0.;
uniform bool beard = false;
global uniform float war;
varying float density;
void vertex() {
	density = COLOR.r;
}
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
void fragment() {
	vec2 flow=UV.yx;
	flow.x+=sin(35.*flow.y+15.*flow.x)*.003;
	vec2 ds=fwidth(flow);
	float near=1.-smoothstep(.00045,.003,max(ds.x,ds.y));
	float locks=noise(flow*vec2(235.,68.));
	float fine=noise(flow*(beard ? vec2(1870.,540.) : vec2(1630.,193.)));
	float filament=mix(.5,fine,near);
	// Break up the long polygon edges at the roots with smaller clumps.
	// Keep their low frequencies visible when a beard is only pixels wide.
	float tufts=noise(flow*vec2(554.,118.));
	float d=density+(filament-.5)*.35+(locks-.5)*.28+(tufts-.5)*.34;
	if (d<.24) discard;
	vec3 base=colour;
	if (grey>.0) {
		float silver=smoothstep(.35,.68,.5*locks+.5*filament);
		base=mix(base,vec3(.42,.398,.372),silver*grey);
	}
	vec3 c=base*(.53+.66*locks+.53*filament);
	c*=mix(1.42,1.,smoothstep(.24,.80,d));
	ALBEDO=c*(1.+war*vec3(.07,.04,-.01));
	ROUGHNESS=.52+.16*(1.-filament);
	SPECULAR=.23;
	ANISOTROPY=.38;
	ANISOTROPY_FLOW=vec2(1.,0.);
	NORMAL_MAP=vec3(.5+.08*(locks-.5),.5+.18*(filament-.5),1.);
	BACKLIGHT=c*.26;
}
