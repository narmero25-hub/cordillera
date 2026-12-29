// Luces del regalo: cada punto viaja de una figura a la otra (posA/posB y colores en la textura "datos").
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D datos : filter_nearest;
uniform float uM = 0.0; uniform float uGa = 0.0; uniform float uGb = 0.0; uniform float uT = 0.0; uniform float uV = 0.0;
uniform float uAa = 0.0; uniform float uAb = 0.0; uniform vec2 uIn = vec2(0.0);
varying vec3 vC; varying vec2 q;
vec3 gira(vec3 p, float a, float i) { float c = cos(a), s = sin(a); p = vec3(c * p.x + s * p.z, p.y, c * p.z - s * p.x); c = cos(i); s = sin(i); return vec3(p.x, c * p.y - s * p.z, s * p.y + c * p.z); }
vec3 ala(vec3 p, float k) { float x = abs(p.x) / 45.0; p.y += k * (sin(uT * 2.1 - x * 1.1) * 17.0 * x * (0.45 + x) + 3.0 * x); return p; }
void vertex() {
	int id = INSTANCE_ID;
	vec4 a4 = texelFetch(datos, ivec2(id, 0), 0); vec3 B = texelFetch(datos, ivec2(id, 1), 0).rgb;
	vec3 cA = texelFetch(datos, ivec2(id, 2), 0).rgb; vec3 cB = texelFetch(datos, ivec2(id, 3), 0).rgb; float aR = a4.a;
	float m = smoothstep(0.0, 1.0, clamp(uM * 1.55 - aR * 0.55, 0.0, 1.0)), e = sin(m * 3.14159);
	vec3 p = mix(gira(ala(a4.rgb, uAa), uGa, uIn.x), gira(ala(B, uAb), uGb, uIn.y), m);
	p += e * 9.0 * vec3(sin(aR * 91.0 + uT), cos(aR * 57.0 + uT * 0.8), sin(aR * 33.0 - uT));
	p += 0.12 * vec3(sin(uT * 1.7 + aR * 60.0), sin(uT * 1.3 + aR * 90.0), 0.0);
	vec4 v = MODELVIEW_MATRIX * vec4(p, 1.0);
	float d = max(1.0, -v.z), K = VIEWPORT_SIZE.y * PROJECTION_MATRIX[1][1] * 0.5;
	float s = clamp(1.75 * K / d, 3.0, 30.0) * d / K;
	q = VERTEX.xy * 2.0;
	v.xy += VERTEX.xy * s;
	POSITION = PROJECTION_MATRIX * v;
	vC = mix(cA, cB, m) * uV * (0.86 + 0.14 * sin(uT * 7.0 + aR * 400.0));
}
void fragment() {
	float r = length(q); if (r > 1.0) discard;
	float n = smoothstep(0.5, 0.15, r);
	ALBEDO = (vC * (n * 4.2 + pow(1.0 - r, 2.0)) + n * 0.35 * max(vC.r, max(vC.g, vC.b))) * 3.0;
}
