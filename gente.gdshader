// Telas de la gente (port de ropa.js): el tipo viaja en el rojo del vértice (rojo + 2 x tipo).
shader_type spatial;
render_mode cull_disabled;
uniform sampler2DArray ropa : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying flat float ti;
varying vec3 pr;
varying vec3 nr;
varying vec3 col;
void vertex() {
	ti = floor(COLOR.a * 16.0 + 0.5);
	col = COLOR.rgb;
	pr = VERTEX; nr = NORMAL;
}
void fragment() {
	vec3 a = abs(nr); vec2 p;
	if (a.y > a.x && a.y > a.z) p = pr.xz; else if (a.x > a.z) p = pr.zy; else p = pr.xy;
	int t = int(ti + 0.5); vec3 c = col; float ro = 0.9; vec2 nn = vec2(0.0);
	if (t == 1) { float m = texture(ruido, p * 3.1).r, f = texture(ruido, p * 17.0).g; c *= mix(vec3(0.90, 0.86, 0.84), vec3(1.09, 1.05, 1.02), m) * (0.95 + 0.10 * f); ro = 0.52 + 0.16 * f; }
	else if (t == 2) { vec2 q = vec2(atan(pr.x, pr.z) * 2.6 + pr.y * 0.6, pr.y * 1.3); float h = texture(ruido, q).r * 0.55 + texture(ruido, q * vec2(2.7, 1.4)).g * 0.45; c *= 0.50 + 1.05 * h; ro = 0.42 + 0.35 * h; }
	else if (t > 2) {
		float es = t == 14 ? 9.0 : t == 11 ? 2.6 : t == 6 ? 3.4 : t == 9 ? 5.0 : 4.0; int ca = t == 14 ? 4 : t - 3;
		vec4 tx = texture(ropa, vec3(p * es, float(ca))); float l = tx.r * 2.0; nn = (tx.gb * 2.0 - 1.0) * (t == 13 ? 0.9 : 1.5);
		if (t == 6) c = mix(c, mix(vec3(0.62, 0.58, 0.50), c, 0.12), smoothstep(0.70, 1.45, l));
		else if (t == 11) c = mix(c * 0.62, mix(vec3(0.50, 0.45, 0.37), c, 0.35), smoothstep(0.55, 1.5, l));
		else c *= mix(1.0, l, t == 8 ? 0.75 : (t == 3 || t == 4) ? 1.0 : 0.85);
		if (t < 5) { float ga = texture(ruido, p * 1.7 + 0.2).r; c = mix(c, c * 1.55 + 0.012, smoothstep(0.50, 0.72, ga) * 0.55); }
		ro = t == 13 ? 0.46 + 0.1 * l : 0.93;
	}
	ALBEDO = c; ROUGHNESS = ro;
	NORMAL_MAP = vec3(nn * 0.5 + 0.5, 1.0); NORMAL_MAP_DEPTH = 0.6;
	BACKLIGHT = c * 0.2;
}
