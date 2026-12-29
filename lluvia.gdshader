// Lluvia: gotas alargadas que viven en una caja alrededor de la cámara, inclinadas con la velocidad.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, world_vertex_coords, shadows_disabled;
uniform vec3 vel = vec3(0.0);
uniform float cae = 0.0;
uniform float cant = 0.0;
uniform float B = 56.0;
uniform vec3 amb = vec3(0.15, 0.18, 0.22);
varying float vA; varying vec2 v;
void vertex() {
	vec4 aP = INSTANCE_CUSTOM; vec3 cam = CAMERA_POSITION_WORLD;
	vec3 o = aP.xyz * B; o.y -= cae * (0.85 + 0.3 * aP.w);
	vec3 w = mod(o - cam, vec3(B)) - B * 0.5; float d = length(w); v = vec2(VERTEX.x, VERTEX.y);
	vec3 r = vec3(3.0, -42.0, 2.0) - vel; float L = length(r); r /= L;
	w -= r * VERTEX.x * min(0.55 + L * 0.006, 1.9);
	vec3 l = normalize(cross(r, w) + 1e-4); w += l * VERTEX.y * (0.006 + d * 0.0011);
	vA = smoothstep(28.0, 12.0, d) * smoothstep(1.5, 5.0, d) * cant * (0.35 + 0.65 * aP.w);
	VERTEX = cam + w;
}
void fragment() {
	float k = (1.0 - v.y * v.y) * smoothstep(1.0, 0.75, v.x) * (0.35 + 0.65 * (1.0 - v.x));
	ALBEDO = amb * vec3(3.0, 3.1, 3.2) + 0.04; ALPHA = vA * k * 0.5;
}
