// Suelo de la prueba: alturas reales de Cordillera, pasto, hojarasca, roca en lo empinado y barro a la orilla de la trocha.
shader_type spatial;
uniform sampler2D alto : filter_nearest;
uniform sampler2D dvia : filter_linear;
uniform float lluvia = 0.0;
uniform bool dv8 = false;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float R; uniform float P; uniform int n;
uniform sampler2D pasto_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pasto_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hojas_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D hojas_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roca_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roca_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D barro_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D barro_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D trocha_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D trocha_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp; varying vec3 wn;
float h(ivec2 c) { c = clamp(c, ivec2(0), ivec2(n - 1)); return texelFetch(alto, c, 0).r; }
void vertex() {
	ivec2 c = ivec2(round((VERTEX.xz + R) / P));
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX.y = h(c);
	float hx = h(c + ivec2(1, 0)) - h(c - ivec2(1, 0)), hz = h(c + ivec2(0, 1)) - h(c - ivec2(0, 1));
	NORMAL = normalize(vec3(-hx, 2.0 * P, -hz));
	TANGENT = normalize(vec3(2.0 * P, hx, 0.0)); BINORMAL = normalize(vec3(0.0, hz, 2.0 * P));
	wp = VERTEX + o; wn = NORMAL;
}
// dos tomas de cada foto a escalas distintas, mezcladas con ruido: así no se nota el mosaico
vec4 sam(sampler2D t, vec2 uv, float k) { return mix(texture(t, uv), texture(t, uv * 0.27 + 0.31), k); }
vec3 nfina(vec2 lc) {
	vec2 g = (lc + R) / P; ivec2 c = ivec2(floor(g)); vec2 f = fract(g);
	float a = h(c), b = h(c + ivec2(1, 0)), d = h(c + ivec2(0, 1)), e = h(c + ivec2(1, 1));
	float hx = mix(b - a, e - d, f.y), hz = mix(d - a, e - b, f.x);
	return normalize(vec3(-hx, P, -hz));
}
void fragment() {
	vec2 uv = wp.xz / 3.5;
	float r1 = texture(ruido, wp.xz / 90.0).r, r2 = texture(ruido, wp.xz / 13.0).r, k = smoothstep(0.35, 0.65, r1);
	vec2 lc = wp.xz - (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	vec3 nf = nfina(lc);
	NORMAL = normalize((VIEW_MATRIX * vec4(nf, 0.0)).xyz);
	TANGENT = normalize((VIEW_MATRIX * vec4(normalize(vec3(nf.y, -nf.x, 0.0)), 0.0)).xyz);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
	float dv = texture(dvia, ((lc + R) / P + 0.5) / float(n)).r; if (dv8) dv = dv * 255.0 / 8.0 - 5.0;
	float empina = 1.0 - nf.y;
	float wr = 1.0 - smoothstep(-0.4, 0.5 + r2 * 0.8, dv);
	float wb = (1.0 - smoothstep(0.3, 2.5 + r2 * 3.0, dv)) * (1.0 - wr) + smoothstep(0.62, 0.75, r1 * 0.7 + r2 * 0.5) * 0.8;
	float wk = smoothstep(0.28, 0.42, empina + (r2 - 0.5) * 0.15);
	float wh = smoothstep(0.45, 0.6, r1 + r2 * 0.25) * (1.0 - wk);
	vec3 c = sam(pasto_c, uv, k).rgb; vec3 nn = sam(pasto_n, uv, k).rgb; float ro = 0.92;
	c = mix(c, sam(hojas_c, uv, k).rgb, wh); nn = mix(nn, sam(hojas_n, uv, k).rgb, wh);
	vec2 uvr = vec2(wp.x + wp.z, wp.y) / 6.0 * (abs(wn.x) > abs(wn.z) ? 1.0 : 1.0);
	vec2 uvk = abs(wn.x) > abs(wn.z) ? wp.zy / 6.0 : wp.xy / 6.0;
	c = mix(c, texture(roca_c, uvk).rgb, wk); nn = mix(nn, texture(roca_n, uvk).rgb, wk); ro = mix(ro, 0.8, wk);
	wb = clamp(wb, 0.0, 1.0) * (1.0 - wk * 0.7);
	float hp = dot(c, vec3(0.33));
	wb = smoothstep(0.0, 0.25, wb * 1.25 - hp * 0.35);
	c = mix(c, sam(barro_c, uv, k).rgb * 0.85, wb); nn = mix(nn, sam(barro_n, uv, k).rgb, wb); ro = mix(ro, 0.45, wb);
	c = mix(c, sam(trocha_c, uv * 0.8, k).rgb, wr); nn = mix(nn, sam(trocha_n, uv * 0.8, k).rgb, wr); ro = mix(ro, 0.62, wr);
	// charcos: el barro más hondo brilla mojado y oscuro
	float charco = smoothstep(0.82, 0.95, wb * (0.45 + r2 * 0.6) + lluvia * 0.3) * (1.0 - wk) * (1.0 - smoothstep(1.0, 4.0, dv));
	c *= 1.0 - charco * 0.35; ro = mix(ro, 0.12, charco);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	ALBEDO = c * (0.85 + r2 * 0.3);
	NORMAL_MAP = mix(nn, vec3(0.5, 0.5, 1.0), charco * 0.8); NORMAL_MAP_DEPTH = 2.2; ROUGHNESS = ro;
	AO = clamp(0.35 + lum * 2.2, 0.0, 1.0); AO_LIGHT_AFFECT = 0.45;
}
