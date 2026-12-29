// Chispas de la pólvora: puntos que brillan con su color (COLOR) y se apagan al final de su vida (alfa).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying vec4 vC; varying vec2 q;
void vertex() {
	vC = COLOR;
	vec4 v = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	float tam = length(MODEL_MATRIX[0].xyz);
	float d = max(1.0, -v.z), K = VIEWPORT_SIZE.y * PROJECTION_MATRIX[1][1] * 0.5;
	float s = clamp(tam * K / d, 1.5, 22.0) * d / K;
	q = VERTEX.xy * 2.0;
	v.xy += VERTEX.xy * s;
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	float r = length(q); if (r > 1.0) discard;
	float n = smoothstep(0.6, 0.1, r);
	ALBEDO = vC.rgb * vC.a * (n * 2.2 + pow(1.0 - r, 2.0) * 0.6) * 2.5;
}
