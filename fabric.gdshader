shader_type spatial;
render_mode cull_disabled;
uniform vec3 dye : source_color;
global uniform float war;
void fragment() {
	float around=UV.x*6.2831853;
	float ripple=sin(around*3.+UV.y*12.)*.55+sin(around*7.-UV.y*4.)*.24;
	float y=UV.y*70.+ripple*3.1;
	float wrinkle=smoothstep(.35,1.,sin(y))*(.5+.5*sin(around*2.+y*.08));
	float crease=abs(cos(around));
	float seam=1.-smoothstep(.012,.036,crease);
	float thread=step(.49,fract(UV.y*73.));
	float fade=1.-smoothstep(1.3,4.5,length(VERTEX));
	float weave=sin(around*72.)*sin(UV.y*810.);
	vec3 shade=dye*(.9+.08*ripple-.13*wrinkle);
	vec3 cloth=shade*(1.+fade*(.033*weave+seam*(.35*thread-.22)));
	// Wartime: plaster dust and grime from months without washing water,
	// heaviest low on the garment.
	float grime=war*(.16+.22*smoothstep(.1,-.5,UV.y))*(.75+.25*sin(around*5.+UV.y*31.));
	ALBEDO=mix(cloth,vec3(.47,.43,.37)*(.9+.1*ripple),clamp(grime,0.,.45));
	ROUGHNESS=.88;
}
