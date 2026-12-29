// Huecos de la vía: el mismo cálculo que mapa.gd (func hueco), para que se vean donde la suspensión los siente.
// Devuelve el centro del hueco de esta casilla de 6 m (xy), su radio (z) y f1 (w: si es menor que la probabilidad, hay hueco).
vec4 hueco_casilla(vec2 p) {
	ivec2 c = ivec2(floor(p / 6.0));
	uint h = (uint(c.x) * 73856093u) ^ (uint(c.y) * 19349663u);
	h = h * 1103515245u + 12345u;
	h ^= h >> 16u;
	h *= 73244475u;
	h ^= h >> 13u;
	float f1 = float(h & 255u) / 255.0, f2 = float((h >> 8u) & 255u) / 255.0, f3 = float((h >> 16u) & 255u) / 255.0, f4 = float((h >> 24u) & 255u) / 255.0;
	return vec4((vec2(c) + 0.15 + 0.7 * vec2(f2, f3)) * 6.0, 0.35 + 0.4 * f4, f1);
}
// Forma del hueco: 0 fuera, 1 en el fondo; y hacia dónde se inclina la pared (para la luz).
float hueco_forma(vec2 p, vec4 hc, out vec2 pend) {
	vec2 d = p - hc.xy; float q = dot(d, d) / (hc.z * hc.z);
	pend = vec2(0.0);
	if (q >= 1.0) return 0.0;
	pend = d / hc.z * (1.0 - q) * 4.0;
	return (1.0 - q) * (1.0 - q);
}
