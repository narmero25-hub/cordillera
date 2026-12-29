// Mar de nubes: dos mantos a media montaña. Desde abajo tapan el cielo; desde arriba quedan como un mar.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
uniform float capa = 0.0;
uniform vec3 luz = vec3(0.8);
uniform float debajo = 1.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz / 2600.0 + vec2(TIME * 0.0015, TIME * 0.0008) + capa * 0.37;
	float n = texture(ruido, p).r * 0.75 + texture(ruido, p * 3.3 + 0.5).r * 0.25;
	float k = smoothstep(0.50 + capa * 0.05, 0.75, n);
	float d = length(wp - CAMERA_POSITION_WORLD);
	ALBEDO = luz * (0.8 + 0.35 * n) * (debajo > 0.5 ? 0.75 : 1.0);
	ALPHA = k * 0.6 * smoothstep(6000.0, 2500.0, d) * smoothstep(5.0, 60.0, d);
}
