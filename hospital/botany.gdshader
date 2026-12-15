shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

uniform sampler2D sprays : source_color, filter_linear_mipmap, repeat_disable;
global uniform float night;
// Sprays generated in world space carry atlas coordinates. The instanced
// Blender canopy supplies full-range UVs reused across two species.
uniform int canopy=-1;
varying float exposure;
varying float species;
varying vec3 tint;

void vertex() {
	vec3 pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	float gust = sin(dot(pos.xz,vec2(.52,.39)) + TIME * 1.41);
	float ripple = sin(TIME * 3.04 + pos.x * 2.71 + pos.y * 1.91);
	species = floor(UV.x*4.) + step(.5,UV.y)*4.;
	float flex = 1.-fract(UV.y*2.);
	tint = COLOR.rgb;
	exposure = .61 + .44*flex;
	if (canopy >= 0) {
		species=float(canopy);
		flex=1.-UV.y;
		UV = (vec2(species,0.)+.01+.98*UV)*vec2(.25,.5);
		vec3 centre=vec3(.03,1.9,1.);
		vec3 radial = normalize(VERTEX-centre);
		// Blend toward the rounded crown. Preserve the angle of each fold,
		// but avoid a patchwork of completely black back-facing cards.
		NORMAL=normalize(vec3(0.,.95,0.)+radial*.63+NORMAL*.38);
		exposure=.55+.23*radial.y+.29*flex+.18*smoothstep(.6,1.8,length(VERTEX-centre));
		tint = canopy==0 ? vec3(.89,1.,.98) : vec3(.95,1.02,.92);
	}
	float movement = species==6. ? 0. : (species==4. ? .099 : .035);
	VERTEX.xz += vec2(1.,.36)*movement*flex*(gust+.32*ripple);
	VERTEX.y += .25*movement*flex*ripple;
}

void fragment() {
	vec4 frond = texture(sprays,UV);
	ALPHA = frond.a;
	ALPHA_SCISSOR_THRESHOLD = mix(.43,.26,smoothstep(4.,23.,length(VERTEX)));
	vec3 hue = frond.rgb;
	if (species==5.) {
		float petals=dot(hue,vec3(.67,.3,.03));
		hue=mix(hue,vec3(petals),.88);
	}
	ALBEDO=hue*tint*exposure;
	if (species==5.) ALBEDO=mix(ALBEDO,tint*1.38,hue.r);
	if (species==6.) ALBEDO=vec3(.49,.29,.12)*tint*dot(hue,vec3(.95,1.31,.25));
	if (species==3.) ALBEDO*=1.33;
	ROUGHNESS=.72;
	SPECULAR=.26;
	BACKLIGHT=ALBEDO*vec3(.45,.55,.24)*(1.-night);
}
