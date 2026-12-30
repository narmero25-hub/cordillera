// Superficie de los carros: le da textura real a lo que venía de un solo color.
// Según el tipo: pintura con laca (piel de naranja y desgaste), metal cepillado, cromo, caucho o tela.
// Encima, mugre en las uniones y barro en la parte de abajo, que sube cuando se anda por tierra (instance "barro").
// Las texturas se proyectan desde los tres lados en coordenadas del objeto, así se pegan al carro aunque no tenga UV.
shader_type spatial;
uniform vec4 color : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool usa_tex = false;
uniform float metal = 0.0;
uniform float rugoso = 0.5;
uniform int tipo = 0;          // 0 pintura, 1 metal, 2 cromo, 3 caucho o plástico, 4 tela o cuero
uniform sampler2D det_c : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D det_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float det_esc = 1.5;   // repeticiones por metro
uniform float det_k = 0.5;     // cuánto se nota
uniform sampler2D uso : filter_linear_mipmap, repeat_enable;
uniform sampler2D oxido : source_color, filter_linear_mipmap, repeat_enable;
uniform float viejo = 0.0;
uniform bool usa_vc = false;  // color por vértice (piezas del mapa)
uniform float sucio = 1.0;     // cuánto barro abajo (el mundo se ensucia menos que el carro)     // óxido en el metal y la pintura (carros de trabajo)
uniform sampler2D tierra_c : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tierra_n : hint_normal, filter_linear_mipmap, repeat_enable;
instance uniform float barro = 0.25;
varying vec3 lp; varying vec3 ln; varying vec3 vc;
void vertex() { lp = VERTEX; ln = NORMAL; vc = usa_vc ? COLOR.rgb : vec3(1.0); }
vec3 pesos(vec3 n) { vec3 w = pow(abs(n), vec3(4.0)); return w / (w.x + w.y + w.z); }
vec4 tri(sampler2D t, vec3 p, vec3 w) { return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z; }
void fragment() {
	vec3 w = pesos(ln);
	vec3 p = lp * det_esc;
	vec4 base = color * (usa_tex ? texture(tex, UV) : vec4(1.0));
	vec3 c = base.rgb * vc;
	float ro = rugoso; float me = metal;
	vec3 dc = tri(det_c, p, w).rgb; vec3 dn = tri(det_n, p, w).rgb;
	float u = tri(uso, lp * 0.6, w).r;        // manchas de uso, grandes
	float u2 = tri(uso, lp * 2.7, w).r;       // y pequeñas
	float mugre = smoothstep(0.08, 0.35, u * 0.7 + u2 * 0.5);
	vec3 nm = vec3(0.5, 0.5, 1.0);
	if (tipo == 0) {
		// pintura: casi lisa, con piel de naranja y zonas gastadas más opacas
		nm = mix(nm, dn, det_k * 0.25);
		c *= mix(1.0, 0.86, mugre * 0.6);
		ro = clamp(rugoso + mugre * 0.25 + (u2 - 0.15) * 0.1, 0.05, 1.0);
		CLEARCOAT = (1.0 - mugre * 0.6) * (1.0 - smoothstep(0.35, 0.7, rugoso)); CLEARCOAT_ROUGHNESS = 0.08 + mugre * 0.4;
	} else if (tipo == 1) {
		c *= mix(vec3(1.0), dc * 1.25, det_k);
		nm = mix(nm, dn, det_k * 0.6);
		ro = clamp(rugoso * (0.75 + dot(dc, vec3(0.33)) * 0.5) + mugre * 0.2, 0.08, 1.0);
	} else if (tipo == 2) {
		nm = mix(nm, dn, 0.12);
		ro = clamp(rugoso + mugre * 0.15, 0.03, 1.0);
	} else if (tipo == 3) {
		c *= mix(vec3(1.0), dc * 2.4, det_k);
		nm = mix(nm, dn, det_k);
		ro = clamp(rugoso * (0.85 + dot(dc, vec3(0.33)) * 0.8), 0.3, 1.0);
	} else {
		c *= mix(vec3(1.0), dc * 1.6, det_k * 0.7);
		nm = mix(nm, dn, det_k);
		ro = clamp(rugoso + 0.1, 0.5, 1.0);
	}
	// óxido en carros viejos: en el metal y donde la pintura está gastada
	if (viejo > 0.0 && (tipo == 0 || tipo == 1)) {
		float ox = smoothstep(0.55, 0.8, u * 0.8 + u2 * 0.5 + (1.0 - smoothstep(0.0, 0.8, lp.y)) * 0.25) * viejo;
		c = mix(c, tri(oxido, lp * 1.4, w).rgb * 0.8, ox); ro = mix(ro, 0.9, ox); me = mix(me, 0.15, ox);
		CLEARCOAT *= 1.0 - ox;
	}
	// mugre en uniones y barro abajo (sube con "barro"); lo de arriba se ensucia poco
	float abajo = 1.0 - smoothstep(0.15, 0.35 + barro * 1.1, lp.y + (u2 - 0.2) * 0.25);
	float lodo = clamp(abajo * (0.25 + barro * 1.2) * (0.6 + u * 1.2), 0.0, 1.0) * (tipo == 2 ? 0.6 : 1.0) * sucio;
	// la textura del barro solo se lee donde hay barro (ahorra 6 lecturas en el resto)
	if (lodo > 0.01) {
		vec3 tc = tri(tierra_c, lp * 1.1, w).rgb * 0.75;
		c = mix(c, tc, lodo);
		nm = mix(nm, tri(tierra_n, lp * 1.1, w).rgb, lodo * 0.8);
		ro = mix(ro, 0.92, lodo); me = mix(me, 0.0, lodo);
		CLEARCOAT *= 1.0 - lodo;
	}
	ALBEDO = c; METALLIC = me; ROUGHNESS = ro;
	NORMAL_MAP = nm; NORMAL_MAP_DEPTH = 1.0;
	SPECULAR = 0.5;
}
