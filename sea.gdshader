shader_type spatial;
render_mode cull_disabled;
varying vec3 world;
global uniform float night;
global uniform float dusk;
global uniform vec3 sun_source;

void vertex(){ world=VERTEX; }

vec2 slope(vec2 p,vec2 v,float speed,float phase){
	return normalize(v)*cos(dot(p,v)+TIME*speed+phase);
}

void fragment(){
	vec2 p=world.xz;
	float wind=sin(dot(p,vec2(.124,.297))+TIME*.65);
	float crosswind=sin(dot(p,vec2(-.61,.404))-TIME*.93);
	float distance_m=length(VERTEX);
	float fine=1.-smoothstep(26.,140.,distance_m);
	vec2 waves=slope(p,vec2(.85,.46),1.46,wind)*.093;
	waves+=slope(p,vec2(1.7,-.58),1.95,crosswind)*.063;
	waves+=slope(p,vec2(-1.85,2.52),-2.03,wind+crosswind)*.039;
	waves+=slope(p,vec2(5.43,3.8),3.7,wind*2.)*fine*.046;
	waves+=slope(p,vec2(-6.3,9.78),-4.3,crosswind*3.)*fine*.024;
	vec3 n=normalize(vec3(waves.x,1.,waves.y));
	vec3 view=normalize(CAMERA_POSITION_WORLD-world);
	vec3 bounce=reflect(-view,n);
	float facing=clamp(dot(view,n),0.,1.);
	float fresnel=.026+.974*pow(1.-facing,5.);
	float reflected=max(0.,dot(bounce,sun_source));
	float sheen=pow(reflected,83.)*.22+pow(reflected,940.)*1.7;
	vec3 glint=mix(vec3(1.,.867,.656),vec3(1.,.459,.204),dusk);
	glint=mix(glint,vec3(.53,.73,1.)*.48,night);
	float crest=smoothstep(.15,.256,length(waves))*smoothstep(-.05,.34,wind);
	vec3 deep=vec3(.034,.144,.184),shoal=vec3(.089,.337,.325);
	vec3 sea=mix(deep,shoal,.46+.23*crosswind+.16*wind);
	ALBEDO=mix(sea,vec3(.59,.73,.697),crest*.47)*(1.-fresnel*.58);
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	SPECULAR=.76;
	ROUGHNESS=.103+.135*(1.-fine)+crest*.17;
	EMISSION=glint*sheen*(.36+fresnel);
}
