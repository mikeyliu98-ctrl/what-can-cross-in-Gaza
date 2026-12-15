shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled, fog_disabled;

// One floor pass per room. Soft edges and filtered leadwork give the
// impression of light through panes, at a fraction of a projected shadow.
uniform vec3 sunlight : source_color;
uniform bool roof_light = false;
uniform float strength = 1.;
void fragment() {
	vec2 xy = UV * 2. - 1.;
	vec2 r = abs(xy);
	float edge = 1. - smoothstep(.75,1.,max(r.x,r.y));
	vec2 grid = UV * vec2(3.,4.);
	vec2 delta = abs(fract(grid + .5) - .5);
	vec2 penumbra = max(vec2(.07), fwidth(grid));
	vec2 pane = smoothstep(vec2(.015),vec2(.045)+penumbra,delta);
	float light = mix(.36,1.,pane.x*pane.y);
	if (roof_light) {
		float spoke = min(abs(r.x - r.y) * .707, min(r.x,r.y));
		light = mix(.35,1.,smoothstep(.005,.11,spoke));
		edge *= 1. - smoothstep(.72,1.,length(xy));
	}
	ALBEDO = sunlight * strength;
	ALPHA = edge * light;
}
