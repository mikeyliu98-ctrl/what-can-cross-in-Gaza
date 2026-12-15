// Photo-scanned surface relief without mesh tangents: a cotangent frame is
// built per pixel from screen-space derivatives of the position and the UV.
// map holds the tangent-space normal in its red and green channels.
vec3 scan_relief(vec3 n, vec3 p, vec2 uv, vec2 map, float strength) {
	vec3 dp1=dFdx(p), dp2=dFdy(p);
	vec2 duv1=dFdx(uv), duv2=dFdy(uv);
	vec3 dp2perp=cross(dp2,n), dp1perp=cross(n,dp1);
	vec3 t=dp2perp*duv1.x+dp1perp*duv2.x;
	vec3 b=dp2perp*duv1.y+dp1perp*duv2.y;
	float scale=inversesqrt(max(1e-12,max(dot(t,t),dot(b,b))));
	vec2 xy=(map*2.-1.)*strength;
	return normalize(t*scale*xy.x-b*scale*xy.y+n);
}
