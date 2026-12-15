// Light field baked from this scene with tools/lighting/transport.cpp.
// Treat all four channels as linear data. Adjacent slices are half a texel
// inset at their edges, so a filter tap never blends across atlas regions.
uniform sampler2D diffuse_field : hint_default_white, repeat_disable, filter_linear;
uniform bool use_transport = false;
global uniform vec3 sun_source;
const vec2 transport_size = vec2(1984.,1408.);

vec4 read_slice(vec2 uv, float k) {
	vec2 slice = vec2(1280.,0.) + vec2(mod(k,4.),floor(k*.25))*176.;
	return texture(diffuse_field, (slice+uv)/transport_size);
}

vec4 indirect_light(vec3 position, vec3 world_normal, bool ground) {
	vec4 field;
	if (ground) {
		vec2 uv = (position.xz+vec2(40.,46.))*16.;
		field=texture(diffuse_field,clamp(uv,vec2(.5),vec2(1279.5,1407.5))/transport_size);
	} else {
		// Interpolate the irradiance on the lit side of the surface.
		vec3 sample_p=position+world_normal*vec3(.30,.20,.30);
		vec2 uv=clamp((sample_p.xz+vec2(44.,46.))*2.,vec2(.5),vec2(175.5));
		float slice=clamp(sample_p.y/.32-.5,0.,30.999);
		field=mix(read_slice(uv,floor(slice)),read_slice(uv,ceil(slice)),fract(slice));
	}
	float sun=sun_source.z<0.?field.a:(sun_source.y>.8?field.b:field.g);
	vec3 tint=sun_source.z<0.?vec3(1.,.51,.22):vec3(1.,.79,.54);
	float ambient=ground?smoothstep(.04,.93,field.r):smoothstep(.045,.76,field.r);
	float indirect=sun*sun*(ground?1.12:.87);
	return vec4(tint*indirect,mix(.26,1.,ambient));
}
