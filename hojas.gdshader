// Hojas, pasto y matas: se mecen con el viento (más arriba, más se mueven; cada mata a su ritmo),
// dejan pasar la luz del sol por detrás y se ven por las dos caras.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform vec4 color : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool con_tex = true;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool con_n = false;
uniform vec2 uv_esc = vec2(1.0); uniform vec2 uv_off = vec2(0.0);
uniform float corte = 0.5;
uniform float rugoso = 0.85;
uniform float viento = 1.0;     // la lluvia y la tormenta lo suben
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float alto = max(VERTEX.y, 0.0);
	float fase = o.x * 0.37 + o.z * 0.23;
	// el tronco o la mata se dobla entera, despacio; las puntas tiemblan rápido
	float dobla = sin(TIME * 1.1 + fase) * 0.6 + sin(TIME * 2.3 + fase * 1.7) * 0.3;
	float tiembla = sin(TIME * 7.0 + VERTEX.x * 3.1 + VERTEX.z * 2.7 + fase) * 0.5;
	float k = min(alto, 12.0);
	vec3 d = vec3(0.7, 0.0, 0.45) * (dobla * 0.012 * k * k / (1.0 + k * 0.35)) + vec3(0.3, 0.25, 0.3) * tiembla * 0.035 * min(alto, 3.0);
	VERTEX += d * viento;
}
void fragment() {
	vec2 uv = UV * uv_esc + uv_off;
	vec4 t = con_tex ? texture(tex, uv) : vec4(1.0);
	vec4 c = t * color * COLOR;
	ALBEDO = c.rgb;
	ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = corte;
	if (con_n) { NORMAL_MAP = texture(tex_n, uv).rgb; NORMAL_MAP_DEPTH = 1.2; }
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ROUGHNESS = rugoso; SPECULAR = 0.3;
	// luz que atraviesa la hoja: verde amarillento cuando el sol está detrás
	BACKLIGHT = c.rgb * vec3(0.75, 0.85, 0.45);
}
