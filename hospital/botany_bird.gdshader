shader_type spatial;
render_mode cull_disabled, specular_disabled;

void vertex(){
	float t=TIME+MODEL_MATRIX[3].x*2.;
	float peck=pow(max(0.,sin(2.4*t)),6.);
	// Rotate about the feet as a bill dips towards the water.
	float a=peck*.86;
	VERTEX.yz=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*VERTEX.yz;
	float hop=pow(max(0.,cos(t*3.1)),12.)*pow(max(0.,sin(t*1.1)),2.);
	VERTEX.y+=.033*hop;
	VERTEX.x+=.045*sin(t*1.6);
}

void fragment() {
	ALBEDO=COLOR.rgb;
	ROUGHNESS=.82;
}
