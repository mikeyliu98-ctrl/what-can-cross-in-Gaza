shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

// Dust transmittance, incident skylight and a low-frequency density field.
// Each of the four tiles comes from a different turbulent volume.
uniform sampler2D fields : filter_linear, repeat_disable;
uniform float age;
uniform float phase;
uniform float size_scale = 1.0;
uniform float drift = 1.0;
uniform bool flash = true;
uniform bool trail = false;
uniform bool dark = false;
varying flat vec4 layer;
varying flat vec4 scatter;

float rand1(float x) {
	return fract(sin(x * 13.371 + phase) * 3171.849);
}

void vertex() {
	float id = float(INSTANCE_ID);
	// Let the residual haze linger when the player pulls over. Avoid
	// constant-speed expansion and keep a thin, slowly drifting tail.
	float t = clamp(age,0.,6.) + 10.*(1.-exp(-.094*max(0.,age-6.)));
	float a = rand1(id+2.52);
	float b = rand1(id+80.34);
	float c = rand1(id+27.14);
	float turn = id * 2.39996 + phase;
	vec2 spoke = vec2(cos(turn),sin(turn));
	vec3 center = vec3(0.);
	vec2 span = vec2(0.);
	float alpha = 0.;
	float kind = 0.;
	float spin = 0.;
	float warmth = 0.;
	// Back-to-front layers. Nothing in this mesh enters the physics world.
	if(id < 22.) {
		// Larger, slower billows high over the roofs. Stagger emergence
		// from the centre so that the crown rolls over the rising column.
		float local = max(0.,t-b*b*1.52);
		float lift = (1.-exp(-local*1.32));
		float height = (7.+17.*(1.-b)+4.*a)*lift + 4.65*sqrt(local);
		float radius = (2.+8.*a)*lift + local*.47;
		center.xz = spoke*radius;
		center.y = height;
		center.x += drift*local*(1.15+.68*c);
		span = vec2(1.,.92+.32*b)*((13.+a*10.)*lift+sqrt(local)*3.3);
		alpha = .96*smoothstep(.0,.32,local)*(1.-smoothstep(5.+3.*a,16.,t));
		spin = (c-.5)*(.85+1.4*lift+local*.17);
		warmth = (1.-smoothstep(.0,.68,t))*(1.-b*.5);
	} else if(id < 35.) {
		// Vertical folds emerging between the crown and the street.
		float lift = 1.-exp(-t*3.);
		float r = lift*(2.+a*9.)+t*.37;
		center.xz = spoke*r;
		center.y = lift*(1.+c*13.) + sqrt(t)*1.48;
		center.x += drift*t*.86;
		span = vec2(10.+a*7.,13.+12.*c)*lift+vec2(sqrt(t)*2.);
		spin = (b-.5)*1.38;
		alpha = .96*lift*(1.-smoothstep(3.+a*5.,15.,t));
		kind = .34;
		warmth = 1.-smoothstep(.055,.74,t);
	} else if(id < 53.) {
		// Tan, heavier dust spreads along the ground and slowly settles.
		float swell = (1.-exp(-t*1.86));
		float radius = (7.+19.*a)*swell + sqrt(t)*3.2;
		center.xz = spoke*radius;
		center.y = (2.+b*4.)*swell - .45*sqrt(t);
		center.x += drift*t*.69;
		span = vec2(16.+a*14.,9.+9.*c)*swell + sqrt(t)*vec2(4.,2.);
		alpha = .84*smoothstep(.0,.46,t)*(1.-smoothstep(3.+b*4.,14.,t));
		kind = .96;
		spin = (b-.5)*(1.+.32*t);
		warmth = .4*(1.-smoothstep(.0,.47,t));
	} else if(id < 63.) {
		// Short-lived fingers of dust break up the first silhouette.
		float lift = 1.-exp(-t*5.);
		center.xz = spoke*(3.+a*10.)*lift;
		center.y = (3.+b*12.)*lift;
		span = vec2(2.4+3.*c+6.*t,11.+b*14.)*lift;
		alpha = lift*(1.-smoothstep(.35,1.8,t));
		kind = .56;
		spin = -.82*spoke.x;
		warmth = .92*(1.-smoothstep(.02,.42,t));
	} else if(id < 64.) {
		// A single localized glow seen through the initial dust.
		kind = 2.;
		center.y = 5.;
		span = vec2(40.,27.)*(.44+smoothstep(.0,.34,t));
		alpha = flash ? smoothstep(-.012,.045,age)*(1.-smoothstep(.06,.48,t)) : 0.;
	} else {
		// An indistinct fading mark in the sky in one of the two edits.
		// No object, collision, hit test, aim or gameplay logic.
		kind = 3.;
		float s = (id-64.)/44.;
		float pass = age + s*.61;
		center = vec3(drift*(-39.*s+sin(s*16.+phase)*.34*t),4.+s*53.,-s*14.);
		span = vec2(.63+s*.64+3.1*max(0.,pass),5.24+max(0.,pass)*2.);
		alpha = trail ? .38*smoothstep(-.033,.0,pass)*(1.-smoothstep(.0,1.32,pass)) : 0.;
		spin = drift*.57;
		warmth = (flash && pass>-.028 && pass<.025 && age<.0) ? 1. : 0.;
	}
	layer = vec4(kind, alpha*(1.-smoothstep(27.,40.,age)), spin, flash ? warmth : 0.);
	scatter = vec4(a,b,c,mod(id,4.));
	vec3 eye_center = (MODELVIEW_MATRIX * vec4(center*size_scale,1.)).xyz;
	// Cancel only the quad's rotation. The individual centres stay fixed
	// in world space with real parallax and depth testing against buildings.
	vec2 p = VERTEX.xy*span*size_scale;
	if (kind>2.5) {
		p = mat2(vec2(cos(spin),sin(spin)),vec2(-sin(spin),cos(spin)))*p;
	}
	VERTEX = eye_center + vec3(p * step(.0005,alpha),0.);
}

void fragment() {
	vec2 p = UV - .5;
	float kind = layer.x;
	float alpha = layer.y;
	vec3 tint;
	if(kind>2.5) {
		float r = dot(p,p);
		tint = mix(vec3(.84,.80,.71),vec3(1.,.92,.75),layer.w);
		alpha *= 1.-smoothstep(.003,.24,r);
	} else if(kind>1.5) {
		float d = length(p);
		float hot = 1.-smoothstep(.06,.26,d);
		tint = mix(vec3(1.,.47,.16),vec3(1.34,1.12,.84),hot);
		alpha *= (1.-smoothstep(.03,.46,d))*(.32+.68*hot);
	} else {
		float co = cos(layer.z);
		float si = sin(layer.z);
		vec2 q = mat2(vec2(co,si),vec2(-si,co))*p;
		float t = sqrt(max(age,0.)+.1)*1.61+scatter.x*6.28;
		// Small, uncorrelated curls as the layers pass through one another.
		q += vec2(sin(q.y*13.+t),cos(q.x*12.-t))*.011;
		vec2 tile = vec2(mod(scatter.w,2.),floor(scatter.w*.5));
		vec3 sample_field = texture(fields,(tile + clamp(q+.5,vec2(.005),vec2(.995)))*.5).rgb;
		float density = mix(sample_field.r,sample_field.b,min(.42,max(0.,age)*.043));
		float sun = sample_field.g;
		float dust = clamp(kind + scatter.y*.16 + (dark ? .0 : .21),0.,1.);
		vec3 shade = mix(vec3(.133,.134,.139), vec3(.438,.389,.325),dust);
		vec3 lit = mix(vec3(.566,.551,.52),vec3(.868,.79,.665),dust);
		tint = mix(shade,lit,clamp(sun*1.11,0.,1.));
		tint += vec3(.70,.33,.13)*layer.w*(.53+density*.47);
		float haze = size_scale>.5 ? .23 : .035;
		tint = mix(tint,vec3(.77,.758,.708),haze);
		alpha *= density;
	}
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(tint,vec3(2.2));
	ALPHA = alpha;
}
