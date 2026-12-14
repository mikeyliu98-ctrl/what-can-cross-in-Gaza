shader_type spatial;
render_mode cull_disabled;
uniform sampler2D plaster : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D damp : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
global uniform float night;
global uniform float dusk;
global uniform float war;
float random(vec2 p) { return fract(sin(dot(p,vec2(23.53,7.17))) * 4321.22); }

void fragment() {
	vec2 cell = fract(UV);
	vec2 local = abs(cell - vec2(.5,.52));
	vec2 id = floor(UV) + floor(COLOR.rg*39.);
	float age = random(id);
	float ground = step(UV.y,1.);
	vec3 wall = mix(texture(plaster,UV*.51).rgb,vec3(.69),.38) * COLOR.rgb * 1.28;
	float rock = step(.65,fract(COLOR.g*37.));
	vec2 tile=vec2(UV.x*4.+.5*mod(floor(UV.y*8.),2.),UV.y*8.);
	float joint=min(fract(tile.x),fract(tile.y));
	wall*=1.-rock*.22*(1.-smoothstep(.0,.046,joint));
	float weather = texture(damp,UV*.41).r;
	wall *= mix(.63,1.09,smoothstep(.04,.96,weather));
	wall *= .68 + .32*smoothstep(0.,.75,UV.y);
	wall *= 1.-.24*step(.948,cell.y);
	wall *= 1.-.23*step(cell.y,.045);
	// A varied grid of recessed windows, shutters, and rolling shop doors.
	vec2 extent = mix(vec2(.21,.245),vec2(.365,.41),ground*step(.32,age));
	if (extent.x>.3) local.y=abs(cell.y-.41);
	vec2 d=local-extent;
	float frame=max(d.x,d.y);
	float glass=0.;
	vec3 glow=vec3(0.);
	if (frame<.03) {
		wall *= .45;
		if (frame<.004) wall=vec3(.17,.18,.17);
		if (frame<-.016) {
			float shutter = step(.58,age);
			wall = mix(vec3(.065,.092,.102)+weather*.085,vec3(.19,.235,.22)*(.87+.13*sin(UV.y*156.)),shutter);
			if (local.x<.012 || abs(cell.y-.59)<.009) wall*=.48;
			if (age>.93) wall=vec3(.40,.305,.173)*(.78+weather*.22);
			// Bare panes are smooth and reflect the sky; the mullions break it up.
			glass=(1.-shutter)*step(age,.93)*step(.012,local.x)*step(.009,abs(cell.y-.59));
			wall*=.56+.44*smoothstep(.0,.13,extent.y-local.y);
			// After dark a share of homes has power or a battery LED lamp.
			float lit=random(id+vec2(3.7,1.3));
			float on=step(lit,mix(.06,.22,night)*dusk*1.8*(1.-war*.85)*(1.-war*COLOR.a));
			vec3 lamp=lit<.1*dusk ? vec3(.78,.9,1.) : vec3(1.,.72,.42);
			float curtain=.55+.45*smoothstep(.1,.0,abs(fract(local.x*7.+age*3.)-.5)-.3);
			glow=lamp*on*(1.-.65*shutter)*curtain*(.6+.4*smoothstep(0.,.2,extent.y-local.y));
			if (ground>.5 && extent.x>.3) glow*=1.15;
		}
	}
	// Wartime: blown-out panes, scorch marks above openings and grey dust.
	float dmg=COLOR.a*war;
	float blown=step(1.-.85*dmg,random(id+vec2(9.1,2.3)))*step(.01,dmg);
	glass*=1.-blown;
	if (frame<-.016 && blown>.5) wall=vec3(.03,.03,.03);
	float scorch=step(.01,dmg)*step(1.-.4*dmg,random(floor(UV*vec2(.5,.34))+5.))*smoothstep(.6,.0,length((fract(UV*vec2(.5,.34))-vec2(.5,.35))*vec2(1.,1.6)))*(.7+.3*weather);
	wall=mix(wall,vec3(.05,.045,.04),scorch*.8);
	wall=mix(wall,vec3(.56,.55,.52)*(.8+.3*weather),war*.15+dmg*.25);
	// Shell holes: jagged dark openings through the plaster and block.
	vec2 hole_cell=floor(UV*vec2(.5,1.));
	float holed=step(1.-.55*dmg,random(hole_cell+11.))*step(.01,dmg);
	vec2 hc=vec2(random(hole_cell+2.),random(hole_cell+4.))*.6+.2;
	float hd=length((fract(UV*vec2(.5,1.))-hc)*vec2(1.,.8))+.12*(texture(damp,UV*1.7).r-.5);
	float hole_r=.08+.14*random(hole_cell+6.);
	wall=mix(wall,vec3(.02),holed*smoothstep(hole_r,hole_r-.02,hd));
	wall=mix(wall,vec3(.3,.29,.27),holed*smoothstep(hole_r+.06,hole_r,hd)*smoothstep(hole_r-.02,hole_r,hd)*.8);
	ALBEDO=mix(wall,wall*.35,glass*(1.-night*.5));
	ROUGHNESS=mix(.9,.06,glass);
	SPECULAR=mix(.5,.9,glass);
	EMISSION=glow*mix(.9,2.4,night);
}
