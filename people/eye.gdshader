shader_type spatial;
// Polar mapping on each eyeball. Project before interpolation so the
// pupil can cross the UV seam and the pole without stretching the iris.
global uniform vec3 sun_source;
global uniform float night;
uniform vec3 iris : source_color = vec3(.24,.14,.07);
uniform vec2 fixation = vec2(0.);
uniform float phase = 0.;
varying vec2 disc;
varying vec2 offset;

void vertex() {
	float a = UV.x*6.2831853;
	disc = -UV.y*vec2(cos(a),sin(a));
	// Rapid small gaze shifts with irregular holds between them. Both
	// eyes share the fixation and timing. Offsets are fractions of a turn
	// from the forward pole to the back of the globe.
	float t = TIME*1.03+phase;
	float tick = floor(t);
	vec2 phase_a = vec2(1.55,2.7)*tick;
	vec2 rest = mix(sin(phase_a),sin(phase_a+vec2(1.55,2.7)),smoothstep(.0,.066,fract(t)));
	offset = fixation+vec2(.009,-.005)*rest-vec2(0.,.019);
}

void fragment() {
	vec2 q = disc-offset;
	float r = length(q);
	float aa = max(fwidth(r)*.54,.002);
	float limbus = 1.-smoothstep(.128-aa,.138+aa,r);
	float pupil = 1.-smoothstep(.054-aa,.059+aa,r-night*.022);
	float a = atan(q.y,q.x+.00001);
	float fibres = sin(87.*a + sin(15.*a+57.*r))*.24+sin(33.*a-17.*r)*.26;
	float streak = 1.-smoothstep(.004,.023,aa);
	vec3 pigment = iris*(1.15+fibres*streak*.91);
	// Copper inner ring, dark limbus, and light scattered up from below.
	pigment *= mix(vec3(1.14,1.07,1.04),vec3(.18),smoothstep(.078,.132,r));
	pigment *= 1.14-smoothstep(-.11,.105,q.y)*.55;
	float corner = smoothstep(.187,.35,abs(disc.x));
	vec3 white = mix(vec3(.48,.436,.416),vec3(.34,.252,.225),corner);
	vec3 c = mix(white,pigment,limbus);
	c = mix(c,vec3(.003,.002,.0017),pupil);

	// Upper lid occlusion follows the socket, not the gaze or camera.
	float lid = smoothstep(-.018,.102,disc.y+corner*.044);
	ALBEDO = c*(1.-.37*lid);
	AO = .78-.2*lid;
	AO_LIGHT_AFFECT = .58;
	vec3 reflected = reflect(-VIEW,NORMAL);
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflected;
	float glint = smoothstep(.979,.999,dot(ray,sun_source));
	float sky = smoothstep(.03,.46,ray.y);
	// A dim window of sky is also visible in shade. A narrow, softer
	// reflection follows the lower tear meniscus at close range.
	float arc = disc.y+.104-.044*corner;
	float tear = (1.-smoothstep(.002,.011+aa,abs(arc)))*streak;
	float sky_edge = smoothstep(-.012,.013,disc.y-.19*disc.x);
	// A small portion of the sky reflected beside the viewer remains
	// visible under a canopy, even when the sun itself is behind us.
	vec2 pane = disc-vec2(-.047,.015)+.021*NORMAL.xy;
	float catchlight = 1.-smoothstep(.006,.026+aa*.39,length(pane));
	float highlight = glint*.095+sky*.034+sky_edge*.033;
	highlight += catchlight*mix(.22,.41,float(OUTPUT_IS_SRGB))*(1.-smoothstep(.022,.067,aa));
	EMISSION = vec3(.79,.90,1.)*(1.-night*.92)
		*(limbus*highlight*(1.-.49*lid)+tear*.058);
	// Broaden sub-pixel corneal highlights at conversation distance.
	ROUGHNESS = mix(.37,.23,limbus)+smoothstep(.012,.065,aa)*.11;
	SPECULAR = mix(.07,.17,limbus);
}
