// Agua de ríos, quebradas y charcos grandes: dos capas de olas que corren en direcciones distintas,
// color de agua de montaña (verdosa, turbia en el fondo), brillo del cielo según el ángulo y espuma en la orilla.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_linear_mipmap;
uniform vec3 hondo : source_color = vec3(0.05, 0.11, 0.10);
uniform vec3 bajito : source_color = vec3(0.20, 0.30, 0.24);
uniform float lluvia = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 ola(vec2 p, vec2 v, float esc) {
	vec2 e = vec2(1.0 / 512.0, 0.0);
	vec2 q = p * esc + v * TIME;
	float a = texture(ruido, q).r, b = texture(ruido, q + e.xy).r, c = texture(ruido, q + e.yx).r;
	return vec3(a - b, a - c, 0.0);
}
void fragment() {
	vec3 d = ola(wp.xz, vec2(0.021, 0.013), 0.045) * 6.0 + ola(wp.xz, vec2(-0.017, 0.029), 0.13) * 3.0 + ola(wp.xz, vec2(0.05, -0.04), 0.5) * (1.0 + lluvia * 3.0);
	NORMAL_MAP = normalize(vec3(0.5 + d.x, 0.5 + d.y, 1.0));
	NORMAL_MAP_DEPTH = 1.0;
	// qué tan hondo: diferencia entre el fondo y la superficie
	float zf = texture(DEPTH_TEXTURE, SCREEN_UV).r;
	vec4 fondo = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, zf, 1.0); fondo.xyz /= fondo.w;
	float hondura = clamp((VERTEX.z - fondo.z), 0.0, 6.0);
	float k = 1.0 - exp(-hondura * 0.9);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float espuma = (1.0 - smoothstep(0.0, 0.35, hondura)) * smoothstep(0.45, 0.7, texture(ruido, wp.xz * 0.6 + TIME * 0.03).r);
	ALBEDO = mix(mix(bajito, hondo, k), vec3(0.85), espuma * 0.7);
	ALPHA = clamp(0.35 + k * 0.6 + fres * 0.3 + espuma, 0.0, 0.97);
	ROUGHNESS = mix(0.03, 0.4, espuma);
	METALLIC = 0.0; SPECULAR = 0.6;
}
