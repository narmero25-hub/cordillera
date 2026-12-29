// Suelo de la prueba: alturas reales de Cordillera, pasto, hojarasca, roca en lo empinado y barro a la orilla de la trocha.
shader_type spatial;
uniform sampler2D alto : filter_nearest;
uniform sampler2D dvia : filter_linear;
uniform float lluvia = 0.0;
uniform bool dv8 = false;
// 0 Mundo abierto, 1 Trocha cafetera, 2 Páramo, 3 Desierto rojo, 4 Pavimentada
uniform int ruta = 0;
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
#include "res://huecos.gdshaderinc"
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
	// Tono de cada ruta: tierra roja de café, turba oscura de páramo, arena roja seca del desierto.
	vec3 tinte = ruta == 1 ? vec3(1.08, 0.86, 0.74) : ruta == 2 ? vec3(0.62, 0.52, 0.42) : ruta == 3 ? vec3(1.22, 0.86, 0.62) : vec3(1.0);
	float seco = ruta == 3 ? 1.0 : 0.0;
	// barro: sólo a la orilla y en hondonadas, no en todo el campo (y nada en el desierto)
	wb *= mix(0.75, 0.15, seco) * (1.0 - smoothstep(5.0, 16.0, dv) * 0.8);
	c = mix(c, sam(barro_c, uv, k).rgb * 0.85 * mix(vec3(1.0), tinte, 0.5), wb); nn = mix(nn, sam(barro_n, uv, k).rgb, wb); ro = mix(ro, 0.45, wb);
	// La trocha: lat = metros desde el centro (la vía de tierra mide 5 m). Dos huellas de llanta, lomo con
	// matas en el medio, orillas de cascajo suelto y un borde irregular contra el pasto.
	float lat = max(dv + 2.5, 0.0);
	float borde = 1.0 - smoothstep(2.2 + (r2 - 0.5) * 0.9, 3.1 + (r1 - 0.5) * 1.2, lat);
	vec3 tierra = sam(trocha_c, uv * 0.8, k).rgb * tinte;
	vec3 tn = sam(trocha_n, uv * 0.8, k).rgb;
	float huella = exp(-pow((lat - 0.95) / 0.34, 2.0)) * (0.8 + r2 * 0.4);
	float lomo = (1.0 - smoothstep(0.18, 0.5, lat)) * (ruta == 3 ? 0.0 : 1.0) * smoothstep(0.35, 0.6, r2 + texture(ruido, wp.xz / 2.3).g * 0.5);
	float cascajo = smoothstep(1.7, 2.4, lat) * borde;
	vec3 piedritas = mix(tierra, vec3(dot(tierra, vec3(0.33))) * vec3(1.05, 1.0, 0.95) * 1.25, 0.55);
	tierra = mix(tierra, piedritas, cascajo * smoothstep(0.4, 0.6, texture(ruido, wp.xz / 0.9).r));
	tierra *= 1.0 - 0.38 * huella;   // la huella está apisonada y más oscura
	float rot = mix(0.88, 0.94, seco);
	rot = mix(rot, mix(0.78, 0.9, seco), huella);
	c = mix(c, tierra, wr * borde); nn = mix(nn, mix(tn, vec3(0.5, 0.5, 1.0), huella * 0.6), wr * borde); ro = mix(ro, rot, wr * borde);
	// matas del lomo del medio
	c = mix(c, sam(pasto_c, uv * 1.3, k).rgb * 0.9, lomo * wr); nn = mix(nn, sam(pasto_n, uv * 1.3, k).rgb, lomo * wr);
	// huecos de la trocha (los mismos que siente la suspensión): tierra oscura y húmeda, borde de tierra suelta, agua si llueve
	vec4 hc = hueco_casilla(wp.xz); vec2 pend; float hu = 0.0;
	if (hc.w < 0.85) {
		vec2 lcc = hc.xy - (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
		float dvc = texture(dvia, ((lcc + R) / P + 0.5) / float(n)).r; if (dv8) dvc = dvc * 255.0 / 8.0 - 5.0;
		if (dvc < -(hc.z + 0.3)) hu = hueco_forma(wp.xz, hc, pend);
	}
	float filo = smoothstep(0.0, 0.15, hu) * (1.0 - smoothstep(0.15, 0.45, hu));
	c = mix(c, c * 0.4, smoothstep(0.05, 0.6, hu)); c = mix(c, c * 1.25, filo * 0.6);
	nn = mix(nn, normalize(vec3(0.5 - pend.x * 0.35, 0.5 - pend.y * 0.35, 1.0)), smoothstep(0.0, 0.2, hu));
	ro = mix(ro, 0.55, smoothstep(0.3, 0.9, hu));
	float charco_h = smoothstep(0.55, 0.75, hu) * clamp(lluvia * 1.5 + 0.15 - seco, 0.0, 1.0);
	// charcos: en las huellas y las hondonadas; crecen con la lluvia; en el desierto casi nunca
	float agua = huella * wr * 0.55 + wb * 0.5;
	float charco = smoothstep(0.86, 0.96, agua * (0.5 + r2 * 0.6) + lluvia * 0.35 - seco * 0.5) * (1.0 - wk) * (1.0 - smoothstep(1.0, 4.0, dv));
	charco = max(charco, charco_h);
	c *= 1.0 - charco * 0.45; ro = mix(ro, 0.05, charco);
	// la lluvia moja todo un poco
	c *= 1.0 - lluvia * 0.25 * (1.0 - seco * 0.5); ro = mix(ro, ro * 0.55, lluvia);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	ALBEDO = c * (0.85 + r2 * 0.3);
	NORMAL_MAP = mix(nn, vec3(0.5, 0.5, 1.0), charco * 0.8); NORMAL_MAP_DEPTH = 2.2; ROUGHNESS = ro;
	AO = clamp(0.35 + lum * 2.2, 0.0, 1.0); AO_LIGHT_AFFECT = 0.45;
}
