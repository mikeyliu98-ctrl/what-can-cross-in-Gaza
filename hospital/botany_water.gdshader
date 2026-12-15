shader_type spatial;
render_mode cull_disabled;
varying vec3 local;
uniform bool planar=false;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
global uniform float night;

void vertex() {
	local=VERTEX-vec3(0.,0.,-35.);
}

void fragment() {
	vec2 p=local.xz;
	float radius=length(p);
	vec2 wave=vec2(sin(p.x*19.+sin(p.y*8.)+TIME*1.6),cos(p.y*17.-TIME+sin(p.x*7.)));
	wave+=.46*vec2(cos(dot(p,vec2(29.,14.))+TIME*1.84),sin(p.y*32.+TIME*2.35));
	if (UV.x<.5) {
		// Fold the pool into eight sectors to evaluate only the nearest jet.
		float theta=round(atan(p.x,p.y)*1.273239545)*.785398163;
		vec2 hit=p-1.6*vec2(sin(theta),cos(theta));
		float d=length(hit);
		float rings=sin(d*49.-TIME*12.);
		wave+=hit/max(.03,d)*rings*exp(-d*1.8)*3.;
		vec2 uv=(p+.018*wave)*6.;
		vec2 grout=abs(fract(uv)-.5);
		float seam=smoothstep(.436,.5,max(grout.x,grout.y));
		float caustic=.047*sin(dot(uv,vec2(5.,3.))+wave.x+wave.y);
		float foam=(1.-smoothstep(.0,.17,d))*(.62+.23*rings);
		vec3 tile=mix(vec3(.026,.27,.25),vec3(.11,.35,.34),seam)+caustic;
		// Glints from coins under the ripples, placed per tile.
		vec2 coin_grid=(p+.007*wave)*1.95;
		float seed=fract(sin(dot(floor(coin_grid),vec2(12.93,48.371)))*1504.51);
		float coin=length(fract(coin_grid)-.5-vec2(seed-.75,fract(seed*9.)-.5)*.57);
		tile=mix(tile,vec3(.69,.49,.17),step(.72,seed)*(1.-smoothstep(.032,.053,coin)));
		float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
		ALBEDO=mix(tile,vec3(.77,.96,.91),foam+.13*fresnel);
		ROUGHNESS=.103+foam*.36;
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(wave.x,0.,wave.y)*.055);
		METALLIC=.18;
		if(planar) {
			vec2 coords=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
			coords=clamp(coords+.0055*wave,vec2(.002),vec2(.998));
			vec3 reflected=texture(reflection,coords).rgb;
			float ratio=(.19+.73*fresnel)*(1.-foam);
			ALBEDO*=1.-ratio;
			EMISSION=reflected*ratio*vec3(.86,.97,1.);
			SPECULAR=.38;
		}
		if(!planar) SPECULAR=.83;
	} else {
		// A travelling highlight follows each thin parabolic stream.
		float bead=pow(.5+.5*sin(radius*56.-TIME*20.+wave.x),3.);
		ALBEDO=mix(vec3(.46,.69,.74),vec3(.86,1.,1.),bead);
		EMISSION=vec3(.37,.45,.5)*bead*(1.-night);
		ROUGHNESS=.095;
		METALLIC=.22;
		SPECULAR=.83;
	}
}
