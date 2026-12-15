shader_type spatial;
render_mode cull_disabled;

// A single batch per public room. Product surfaces share the courtyard's
// colours, with fine-grained ceramic, beech, powdercoat and matte upholstery.
uniform sampler2D finish_map : source_color, repeat_enable, filter_linear_mipmap;
uniform bool polished_floor=false;
uniform sampler2D reflected_hall : source_color, filter_linear, repeat_disable;
global uniform float dusk;
global uniform float night;
varying vec3 p;
varying vec2 plane;

void vertex() {
	p = VERTEX;
	vec3 n = abs(NORMAL);
	plane = n.y>max(n.x,n.z) ? p.xz : vec2(n.x>n.z?p.z:p.x,p.y);
}

float seam(vec2 q,float width,float aa) {
	vec2 dist = .5-abs(fract(q)-.5);
	return 1.-smoothstep(width-aa,width+aa,min(dist.x,dist.y));
}

// Faint glazing bars in the pools of window light. The wall model and this
// material use the same metre spacing. The shadow-casting sun handles people.
float pane_light(vec2 q) {
	vec2 d = abs(q);
	float frame = 1.-smoothstep(.72,1.,max(d.x,d.y));
	float muntin = smoothstep(.01,.115,min(d.x,abs(d.y-.35)));
	return frame*(.36+.64*muntin);
}

void fragment() {
	int material=int(UV.x+.5);
	vec3 col=COLOR.rgb;
	vec3 glow=vec3(0.);
	float rough=.75;
	float metal=0.;
	float fleck=texture(finish_map,plane*.63).r;
	float blur=max(.0001,length(fwidth(plane))*.51);
	float warm=min(1.,dusk*1.8);
	float light=0.;
	float polished=0.;
	if (material==12) {
		// Honey and chalk terrazzo with a pair of brass stringers running
		// down the centre, and narrow green runners into the public rooms.
		vec2 q=abs(p.xz);
		float edge=abs(q.x-2.03);
		float lane=abs(q.y-13.);
		float side=smoothstep(1.95,2.1,q.x)*(1.-smoothstep(8.7,9.,q.x));
		float stripe=min(edge,mix(4.,abs(lane-1.34),side));
		vec2 tile=plane/.66;
		float line=seam(tile,.005,blur*1.5);
		float grain=texture(finish_map,plane*4.).g;
		float sparkle=1.-smoothstep(.012,.065,blur);
		col*=.91+.18*fleck+sparkle*(grain-.5)*.49;
		col=mix(col,vec3(.043,.185,.153),1.-smoothstep(.073-blur,.078+blur,stripe));
		col=mix(col,vec3(.53,.32,.12),1.-smoothstep(.009-blur,.013+blur,abs(stripe-.12)));
		col*=1.-line*.36;
		rough=.29+fleck*.13+line*.27;
		float wall=min(17.8-q.x,min(q.y,23.8-q.y));
		wall=min(wall,max(abs(q.x-8.)-.1,1.53-lane));
		col*=.63+.37*smoothstep(0.,.86,wall);
		float depth=mix(q.y,24.-q.y,warm);
		float x=q.x+sign(p.x)*depth*.22;
		float offset=min(min(abs(x-5.),abs(x-9.)),min(abs(x-13.),abs(x-16.)));
		light=pane_light(vec2(offset,(depth-3.54)/1.85));
		float along=17.8-q.x;
		float across=mod(q.y-3.+.24*along+2.25,4.5)-2.25;
		light=max(light,pane_light(vec2(across,(along-3.25)*.66)));
		// A soft rectangular glint from the grid of luminous ceiling
		// panels, ray projected onto the horizontal ceiling. No sampling
		// the screen, secondary camera or scene copy required.
		vec2 ceiling=p.xz+(p.xz-CAMERA_POSITION_WORLD.xz)*4.12/max(.5,CAMERA_POSITION_WORLD.y);
		float u=abs(mod(ceiling.x+2.5,5.)-2.5);
		float v=min(min(abs(ceiling.y+1.6),abs(ceiling.y+6.5)),abs(ceiling.y+13.));
		v=min(v,min(abs(ceiling.y+18.5),abs(ceiling.y+22.6)));
		float r=length(vec2(u*.68,v));
		float extent=min(17.8-abs(ceiling.x),min(-ceiling.y,23.8+ceiling.y));
		polished=(1.-smoothstep(.07,1.58,r))*smoothstep(-.02,.92,extent);
		glow+=mix(vec3(.11,.105,.093),vec3(.088,.103,.119),step(8.,abs(p.x)))*polished*(.77+.34*fleck);
		if (polished_floor) {
			// A worn terrazzo glaze spreads the reflected highlights
			// across several pixels. Mortar stays matte.
			vec2 coords=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
			coords+=(fleck-.5)*vec2(.004,.012);
			vec2 d=vec2(.0022,.008)*(.63+fleck);
			vec3 mirror=texture(reflected_hall,coords).rgb*.32;
			mirror+=.17*(texture(reflected_hall,coords+d).rgb+texture(reflected_hall,coords-d).rgb);
			d.x=-d.x;
			mirror+=.17*(texture(reflected_hall,coords+d).rgb+texture(reflected_hall,coords-d).rgb);
			float fresnel=pow(max(0.,1.-abs(dot(NORMAL,VIEW))),3.);
			float film=(.068+.26*fresnel)*(1.-line)*(.86+.25*fleck);
			col*=1.-film*.71;
			glow=glow*.52+mirror*film;
		}
		// Soft spill from the two glazed entrances.
		light+=.27*(1.-smoothstep(0.,6.,length(vec2(q.x,min(q.y,24.-q.y)))));
	} else if (material==1 || material==6) {
		vec2 q=plane*(material==1?vec2(1.46,3.17):vec2(4.,4.));
		if (material==1) q.x+=.5*mod(floor(q.y),2.);
		float line=seam(q,.009,blur*3.);
		col*=(.87+.28*fleck)*(1.-.25*line);
		rough=material==1 ? .78 : .37;
	} else if (material==2) {
		float wood=texture(finish_map,plane*vec2(.36,5.)).r;
		col*=.78+.38*wood+.09*fleck;
		rough=.47;
	} else if (material==3 || material==4) {
		rough=.24+.11*fleck;
		metal=material==4 ? .54 : .16;
	} else if (material==5) {
		glow=col*1.62;
		rough=.33;
	} else if (material==7) {
		col*=.84+.26*fleck;
		rough=.91;
	} else if (material==11) {
		col*=.96+.12*fleck;
		rough=.31;
	} else {
		col*=.95+.1*fleck;
	}
	// A soft indirect fill under warm ceiling panels. Use the same cheap
	// falloff in all three rooms, even with no screen-space effects.
	float edge=min(17.8-abs(p.x),min(-p.z,p.z+23.8));
	float ao=.68+.32*smoothstep(.03,.54,p.y);
	if (material==12) ao=1.;
	float wash=1.-smoothstep(.1,6.,edge);
	// The underside of the timber and stone picks up warm bounce.
	// Keep the glow of the overhead panels separate from daylight.
	if(material!=12 && material!=5) {
		ao*=.79+.21*smoothstep(.04,.77,4.2-p.y);
		glow+=vec3(.024,.014,.006)*(1.-smoothstep(.15,1.26,p.y));
	}
	vec3 daylight=mix(vec3(1.,.86,.65),vec3(1.,.64,.34),warm);
	glow+=col*(vec3(.075,.085,.092)+vec3(.13,.15,.15)*wash+daylight*light*.86)*(1.-night);
	ALBEDO=col*ao;
	EMISSION=glow*ao;
	ROUGHNESS=rough;
	METALLIC=metal;
	NORMAL=FRONT_FACING ? NORMAL : -NORMAL;
}
