// Cielo del juego: cenit, medio y horizonte, disco y halo del sol, nubes en el aguacero y estrellas de noche.
shader_type sky;
uniform vec3 cenit = vec3(0.035, 0.135, 0.40);
uniform vec3 medio = vec3(0.16, 0.36, 0.66);
uniform vec3 horizonte = vec3(0.66, 0.71, 0.74);
uniform vec3 sol_dir = vec3(0.3, 0.6, -0.5);
uniform vec3 sol_col = vec3(3.3, 2.62, 1.85);
uniform float disco = 1.0;
uniform float halo = 1.0;
uniform float nublado = 0.0;
uniform float noche = 0.0;
uniform float rayo = 0.0;
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float ruido(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z); }
void sky() {
	vec3 d = EYEDIR; float y = d.y;
	vec3 c = y > 0.0 ? mix(mix(horizonte, medio, smoothstep(0.0, 0.25, y)), cenit, smoothstep(0.2, 0.9, y)) : horizonte * mix(1.0, 0.55, smoothstep(0.0, -0.3, y));
	vec3 s = normalize(sol_dir); float cs = max(0.0, dot(d, s));
	c += sol_col * (pow(cs, 8.0) * 0.08 + pow(cs, 64.0) * 0.18) * halo * (1.0 - nublado * 0.8);
	c += sol_col * smoothstep(0.9993, 0.9997, cs) * 6.0 * disco * (1.0 - nublado);
	if (noche > 0.3 && y > 0.0 && !AT_CUBEMAP_PASS) {
		vec3 q = d * 420.0; float e = hash(floor(q)); float b = smoothstep(0.9975, 1.0, e) * (0.5 + 0.5 * sin(TIME * 2.0 + e * 60.0));
		c += vec3(b) * (noche - 0.3) * 1.4 * smoothstep(0.0, 0.2, y) * (1.0 - nublado);
	}
	if (nublado > 0.01 && y > -0.05) {
		vec2 uv = d.xz / max(0.06, y + 0.12);
		float n = ruido(vec3(uv * 1.3 + TIME * 0.02, TIME * 0.01)) * 0.6 + ruido(vec3(uv * 3.1 - TIME * 0.03, 1.0)) * 0.4;
		float k = smoothstep(0.35, 0.7, n) * nublado;
		c = mix(c, horizonte * (0.75 + 0.5 * n), k);
	}
	c += vec3(0.5, 0.6, 1.0) * rayo * 0.35;
	COLOR = c;
}
