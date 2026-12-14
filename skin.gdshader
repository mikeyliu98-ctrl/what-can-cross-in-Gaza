shader_type spatial;
uniform vec3 complexion : source_color;
uniform bool stubble=false;
uniform float speech_open=0.;
varying vec3 p;
void vertex(){
	p=VERTEX;
	float jaw=smoothstep(.071,.084,-p.y)*smoothstep(.02,.092,-p.z);
	VERTEX.y-=.008*speech_open*jaw;
	VERTEX.z+=.002*speech_open*jaw;
}
void fragment(){
	vec3 c=complexion;
	vec2 q=vec2(abs(p.x),p.y);
	float lips=length((q-vec2(.0,-.077))/vec2(.028,.009));
	float shadow=length((q-vec2(.035,.001))/vec2(.029,.019));
	float brow=length((q-vec2(.037,.022-.17*abs(q.x-.036)))/vec2(.025,.0038));
	if(p.z<-.079) {
		float opening=length((q-vec2(0.,-.077))/vec2(.020,.003));
		c*=1.-.32*(1.-smoothstep(.2,1.3,shadow));
		c=mix(c,vec3(.09,.063,.05),1.-smoothstep(.74,1.13,brow));
		c=mix(c,c*vec3(.9,.6,.65),1.-smoothstep(.63,1.12,lips));
		c=mix(c,vec3(.09,.035,.025),speech_open*(1.-smoothstep(.65,1.15,opening)));
	}
	if(stubble && p.z<.02 && lips>1.){
		c*=.55+.45*smoothstep(-.104,-.039,p.y-.34*q.x);
	}
	ALBEDO=c;
	ROUGHNESS=.72;
}
