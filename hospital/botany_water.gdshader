shader_type spatial;
render_mode cull_disabled;
varying vec3 local;
uniform bool planar=false;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
global uniform float night;
global uniform vec3 sun_source;

void vertex() {
	local=VERTEX-vec3(0.,0.,-35.);
	// Vary the neck of a jet as it accelerates away from the spout.
	if (UV.x>.5) {
		float along=length(local.xz)-.48;
		VERTEX+=NORMAL*along*(.0028*sin(43.*along-26.*TIME)-.0036);
	}
}

float grain(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1031,.103,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

void fragment() {
	vec2 p=local.xz;
	float radius=length(p);
	vec3 to_eye=mat3(INV_VIEW_MATRIX)*VIEW;
	vec2 wave=vec2(sin(p.x*19.+sin(p.y*8.)+TIME*1.6),cos(p.y*17.-TIME+sin(p.x*7.)));
	wave+=.46*vec2(cos(dot(p,vec2(29.,14.))+TIME*1.84),sin(p.y*32.+TIME*2.35));
	if (UV.x<.5) {
		// Fold the pool into eight sectors to evaluate only the nearest jet.
		float theta=round(atan(p.x,p.y)*1.273239545)*.785398163;
		vec2 impact=p-1.6*vec2(sin(theta),cos(theta));
		float d=length(impact);
		float rings=sin(d*49.-TIME*12.+theta);
		wave+=impact/max(.03,d)*rings*exp(-d*1.95)*2.65;
		float edge=min(radius-.47,2.087-radius);
		wave*=smoothstep(.0,.11,edge);
		vec3 up=normalize(vec3(wave.x*.045,1.,wave.y*.045));
		// Snell refraction through a 28 cm pool to the mosaic beneath.
		vec3 ray=refract(-to_eye,up,1./1.333);
		vec2 below=p+ray.xz*(.28/max(.38,-ray.y));
		vec2 uv=below*10.;
		float blur=min(.28,length(fwidth(uv))*.3);
		vec2 grout=abs(fract(uv)-.5);
		float seam=smoothstep(.472-blur,.5+blur,max(grout.x,grout.y));
		float seed=grain(floor(uv));
		vec3 tile=mix(vec3(.026,.17,.145),vec3(.066,.295,.266),seed);
		tile=mix(tile,vec3(.24,.39,.33),seam*.67);
		// Crossing wavefronts focus sunlight in narrow bands.
		vec2 pattern=below*13.+wave*.76+TIME*vec2(.31,-.42);
		float caustic=abs(sin(pattern.x+sin(pattern.y))+cos(pattern.y+sin(pattern.x*.77)));
		tile*=.78+.83*(1.-smoothstep(.025,.19+blur,caustic))*sun_source.y;
		// Coin and its shadow are distorted by the same surface.
		vec2 grid=below*1.95;
		float h=grain(floor(grid));
		vec2 c=fract(grid)-.5-vec2(h-.75,fract(h*9.)-.5)*.57;
		float coin=length(c);
		float rim=step(.73,h)*(1.-smoothstep(.032,.047,coin));
		tile*=1.-.41*step(.73,h)*(1.-smoothstep(.035,.05,length(c+vec2(.009))));
		tile=mix(tile,vec3(.68,.45,.18)*(.6+.46*smoothstep(.018,.031,coin)),rim);
		float wall=min(length(below)-.49,2.076-length(below));
		tile*=.46+.54*smoothstep(-.04,.21,min(edge,wall));
		float foam=(1.-smoothstep(.014,.19,d))*(.69+.22*rings+.16*wave.x);
		float fresnel=.022+.978*pow(1.-clamp(dot(up,to_eye),0.,1.),5.);
		NORMAL=normalize(mat3(VIEW_MATRIX)*up);
		ROUGHNESS=.075+foam*.36;
		ALBEDO=mix(tile,vec3(.7,.82,.77),clamp(foam,0.,1.));
		SPECULAR=.32;
		if(planar) {
			vec2 coords=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
			coords=clamp(coords+.0065*wave,vec2(.002),vec2(.998));
			vec3 reflected=texture(reflection,coords).rgb;
			float ratio=(.105+.82*fresnel)*(1.-foam);
			ALBEDO*=1.-ratio;
			EMISSION=reflected*ratio*vec3(.94,.99,1.);
			SPECULAR=.18;
		}
	} else {
		float bead=pow(.5+.5*sin(radius*56.-TIME*20.+wave.x),3.);
		float edge=pow(1.-abs(dot(NORMAL,VIEW)),2.);
		ALBEDO=mix(vec3(.097,.205,.215),vec3(.66,.79,.78),edge);
		EMISSION=vec3(.24,.29,.33)*bead*(1.-night);
		ROUGHNESS=.074;
		METALLIC=.28;
		SPECULAR=.79;
	}
}
