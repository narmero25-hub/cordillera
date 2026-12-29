// Asfalto de las vías pavimentadas (port de la calzada del juego viejo): foto de asfalto, desgaste, huellas de llanta,
// líneas pintadas y charcos cuando llueve. UV.x = metros al centro, UV.y = metros a lo largo; COLOR.r = 1 en autopista.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D lis_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lis_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D agr_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D agr_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rem_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float lluvia = 0.0;
#include "res://huecos.gdshaderinc"
varying vec3 wp; varying float auto;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; auto = COLOR.r; }
void fragment() {
	vec2 uv = wp.xz / 3.2;
	vec4 a1 = texture(ruido, wp.xz * 0.013), a2 = texture(ruido, wp.xz * 0.11);
	float k = smoothstep(0.45, 0.7, a1.r), pa = smoothstep(0.62, 0.7, a2.g * 0.7 + a1.b * 0.5);
	vec3 c = mix(texture(lis_c, uv).rgb, texture(agr_c, uv * 0.8).rgb, k);
	c = mix(c, texture(rem_c, uv * 0.9).rgb, pa * 0.8);
	vec3 nn = mix(texture(lis_n, uv).rgb, texture(agr_n, uv * 0.8).rgb, k);
	float l = abs(UV.x), px = fwidth(UV.x) * 0.6;
	c *= vec3(0.86, 0.87, 0.9) * (0.8 + 0.45 * a1.r);
	float huella, am, bl, tr;
	if (auto > 0.5) {
		huella = exp(-pow((abs(l - 2.6) - 0.75) / 0.32, 2.0)) + exp(-pow((abs(l - 6.2) - 0.75) / 0.32, 2.0));
		am = 1.0 - smoothstep(0.08, 0.08 + px, abs(l - 0.82));
		bl = 1.0 - smoothstep(0.09, 0.09 + px, abs(l - 8.05));
		tr = (1.0 - smoothstep(0.08, 0.08 + px, abs(l - 4.4))) * step(fract(UV.y / 14.0), 0.43);
		bl = max(bl, tr);
	} else {
		huella = exp(-pow((abs(l - 1.8) - 0.72) / 0.30, 2.0));
		am = smoothstep(0.065 + px, 0.055, abs(l - 0.115));
		bl = smoothstep(0.065 + px, 0.055, abs(l - 3.38));
	}
	c *= 1.0 - 0.17 * huella;
	float gasta = smoothstep(0.22, 0.62, a2.r + 0.12 * a1.b) * 0.65 + 0.35;
	c = mix(c, vec3(0.80, 0.50, 0.045), am * gasta * 0.92);
	c = mix(c, vec3(0.78), bl * gasta * 0.88);
	float borde = auto > 0.5 ? smoothstep(8.3, 8.9, l) : smoothstep(3.5, 3.95, l + (a2.g - 0.5) * 0.9);
	c = mix(c, c * vec3(1.15, 0.95, 0.7), borde * 0.6);
	// huecos (no en la autopista): asfalto roto, oscuro y con agua cuando llueve
	vec4 hc = hueco_casilla(wp.xz); vec2 pend; float hu = 0.0;
	if (auto < 0.5 && hc.w < 0.16 && l < 3.2) hu = hueco_forma(wp.xz, hc, pend);
	float roto = smoothstep(0.0, 0.12, hu);
	c = mix(c, texture(rem_c, uv * 1.7).rgb * 0.5, roto); nn = mix(nn, normalize(vec3(0.5 - pend.x * 0.3, 0.5 - pend.y * 0.3, 1.0)), roto);
	float charco_h = smoothstep(0.5, 0.75, hu) * clamp(lluvia * 1.5 + 0.1, 0.0, 1.0);
	float charco = lluvia * smoothstep(0.50, 0.66, a1.g * 0.55 + a2.r * 0.25 + huella * 0.22 + 0.10);
	charco = max(charco, charco_h);
	c *= 1.0 - 0.45 * lluvia; c = mix(c, vec3(0.085, 0.095, 0.108), charco * 0.85);
	ALBEDO = c;
	ROUGHNESS = mix(mix(0.82 + 0.12 * a2.b, 0.34, lluvia * 0.85), 0.045, charco);
	NORMAL_MAP = mix(nn, vec3(0.5, 0.5, 1.0), max(charco, lluvia * 0.4));
}
