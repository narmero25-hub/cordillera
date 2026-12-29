// Globos de papel con vela que suben despacio, cada uno a su ritmo (INSTANCE_CUSTOM = x, z, salida, azar).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float uT = 0.0; uniform float uV = 0.0;
varying float vY; varying float vA; varying float vR;
void vertex() {
	vec4 aO = INSTANCE_CUSTOM;
	float t = max(0.0, uT - aO.z * 26.0), y = t * (1.5 + aO.w * 1.1);
	vY = VERTEX.y + 0.65; vR = aO.w; vA = uV * smoothstep(0.0, 3.0, t);
	vec3 p = (VERTEX + vec3(0.0, 0.65, 0.0)) * (1.5 + aO.w * 0.6) * smoothstep(0.0, 1.5, t);
	p.xz += p.y * 0.10 * vec2(sin(t * 0.9 + aO.w * 40.0), cos(t * 0.7 + aO.z * 40.0));
	p += vec3(aO.x * 150.0 + t * 0.5 + 2.0 * sin(t * 0.25 + aO.w * 30.0), y - 14.0 + 0.10 * length(aO.xy * 150.0), aO.y * 150.0 + 2.0 * cos(t * 0.21 + aO.z * 30.0));
	if (vA < 0.01) p = vec3(0.0, -1e5, 0.0);
	VERTEX = p;
}
void fragment() {
	float f = 0.85 + 0.15 * sin(uT * 9.0 + vR * 90.0);
	ALBEDO = mix(vec3(2.6, 1.15, 0.28), vec3(1.0, 0.24, 0.05), smoothstep(0.0, 1.25, vY)) * f * vA;
}
