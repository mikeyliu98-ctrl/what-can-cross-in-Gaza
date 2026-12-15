shader_type spatial;
// The four MakeHuman strips share an atlas. Split their ends into
// tapered lashes, retaining a soft continuous rim at distance.
render_mode cull_disabled;
uniform float blink = 0.;
void fragment() {
	float upper = step(.044,UV.y);
	float x = (abs(UV.x-.70825)-.026)*42.;
	float edge = x*x;
	float s = mix(UV.y-.024,.063-UV.y,upper)+edge*.006;
	float tip = smoothstep(-.001,.009,s);
	float id = x*28.-tip*(.65+x*.5)+.19*sin(203.*x);
	float crisp = 1.-smoothstep(.23,.94,fwidth(id));
	float fibre = smoothstep(.08+.27*tip,.49,abs(fract(id)-.5));
	float density = mix(.37,fibre,crisp);
	float taper = 1.-smoothstep(.71,1.,abs(x));
	ALBEDO = vec3(.021,.014,.011);
	ROUGHNESS = .78;
	SPECULAR = .12;
	ALPHA = mix(.36,.79,upper)*mix(.89,density*.6,tip)*taper*(1.-blink);
}
