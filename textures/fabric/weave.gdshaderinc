// Four registered swatches of scanned fabric. This is data, never sRGB.
// RG: normal XY, B: roughness, A: equal parts occlusion and red albedo.
uniform sampler2D fabric_scan : repeat_disable, filter_linear_mipmap;

// UVs are garment metres. Mirror the edges (including tangent direction)
// and reserve eight guard pixels around each swatch at every magnification.
// Explicit LOD uses continuous UVs, unaffected by mirrors or atlas offsets.
vec4 weave_sample(vec2 uv, int textile) {
	vec2 cell=vec2(0.);
	vec4 mean=vec4(.5003,.5042,.802,.840);
	float repeat_rate=20.;
	if(textile==1) {
		cell.x=1.;
		mean=vec4(.500,.500,.690,.582);
		repeat_rate=18.;
	} else if(textile==2) {
		cell.y=1.;
		mean=vec4(.5,.5,.719,.671);
		repeat_rate=13.;
	} else if(textile==3) {
		cell=vec2(1.);
		mean=vec4(.4903,.4942,.670,.599);
		repeat_rate=15.;
	}
	vec2 sample_uv=uv*repeat_rate;
	vec2 footprint=fwidth(sample_uv)*144.;
	float pixels=max(footprint.x,footprint.y);
	float lod=clamp(log2(max(1.,pixels)),0.,3.);
	vec2 folded=fract(.5*sample_uv)*2.-1.;
	vec2 at=(cell+.05+.9*abs(folded))*.5;
	vec4 scan=textureLod(fabric_scan,at,lod);
	vec4 d=(scan-mean)*(1.-smoothstep(8.,21.,pixels));
	vec2 slope=d.rg*sign(folded);
	float fibre=clamp(1.+d.a*(textile==2?1.95:3.3),.65,1.35);
	return vec4(slope,clamp(mean.b+d.b,.28,.99),fibre);
}

// Soft paired folds radiating from an underarm or bending at the elbow.
// The normal belongs to the garment, so the creases remain on the cloth
// through the arm swing. Fade on UV transitions at the sleeve attachment.
vec2 tailoring(vec2 uv,float neck,float belt) {
	float y=uv.y-neck;
	float x=min(abs(uv.x),abs(abs(uv.x)-1.0053));
	float side=min(x,abs(.50265-x));
	float yoke=y-.117-.65*(.23-side);
	float tuck=uv.y-belt+.103+.36*side;
	float fit=smoothstep(.04,.185,side);
	if(uv.x>1.45) {
		x=abs(uv.x-round(uv.x));
		// The arm wraps around 2 or 3. V runs from the shoulder to
		// the cuff with the same vertical flip as the torso.
		y=1.-uv.y;
		yoke=.271+(.072*x)-y;
		tuck=y-.345-.27*x;
		fit=.83;
	}
	vec2 q=vec2(yoke,tuck)*vec2(57.,42.);
	vec2 falloff=exp(-q*q);
	float crease=dot(falloff*q,vec2(.55,-.42))*fit;
	return vec2(crease,1.-dot(falloff,vec2(.16,.12))*fit);
}

float running_stitch(float along,float aa) {
	float visible=1.-smoothstep(.0012,.0045,aa);
	return mix(.57,smoothstep(.19,.28,abs(fract(along*152.)-.5)),visible);
}
