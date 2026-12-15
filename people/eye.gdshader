shader_type spatial;
// Radial fibres behind the glassy surface of the cornea. UV.y is the
// angle away from the pole, in half-turns, on the exported eyeballs.
global uniform vec3 sun_source;
global uniform float night;
uniform vec3 iris : source_color = vec3(.24,.14,.07);
void fragment() {
	float r = UV.y;
	float a = UV.x*6.2831853;
	float aa = max(fwidth(r)*.55,.002);
	float limbus = 1.-smoothstep(.148-aa,.155+aa,r);
	float pupil = 1.-smoothstep(.055-aa,.058+aa,r);
	float fibres = sin(87.*a + sin(15.*a+57.*r))*.23 + sin(33.*a-17.*r)*.26;
	float streak = 1.-smoothstep(.005,.026,aa);
	vec3 pigment = iris*(1.07+fibres*streak*.67);
	pigment *= mix(vec3(1.25,1.08,.94),vec3(.26),smoothstep(.082,.154,r));
	vec3 white = mix(vec3(.38,.332,.295),vec3(.23,.148,.118),smoothstep(.19,.42,r));
	vec3 c = mix(white,pigment,limbus);
	c = mix(c,vec3(.002,.0016,.001),pupil);
	// Lid shadow and a polished clear layer pick up the actual environment.
	float lid = smoothstep(-.05,.46,NORMAL.y);
	ALBEDO = c*(1.-.58*lid);
	AO = .78-.18*lid;
	AO_LIGHT_AFFECT = .58;
	// A broad sky reflection and a small source reflected on the near
	// cornea. Keep catchlights out of the corners of the sclera.
	vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float glint=smoothstep(.985,.999,dot(ray,sun_source));
	float sky=smoothstep(.08,.5,ray.y);
	EMISSION=vec3(.88,.96,1.)*limbus*(glint*.075+sky*.018)*(1.-night*.92);
	// A subpixel corneal highlight otherwise fills most of the eye at
	// conversation distance. Broaden the lobe as the eye recedes.
	ROUGHNESS=mix(.37,.23,limbus)+smoothstep(.012,.065,aa)*.11;
	SPECULAR=mix(.07,.17,limbus);
}
