# Cordillera en Godot: el mapa completo horneado desde el juego, cargado por pedazos de 512 m alrededor del carro.
# Lo pesado (leer y ordenar cada pedazo) se hace en otro hilo; el cuadro solo arma lo que ya está listo.
extends Node3D

var RUTA := "cordillera"
var BASE := "res://mapa/cordillera/"
# Mapas que trae el juego (solo se ofrecen los que estén horneados).
const MAPAS = [["cordillera", "Mundo abierto"], ["trocha", "Trocha cafetera"], ["paramo", "Páramo"], ["desierto", "Desierto rojo"], ["pista", "Carretera pavimentada"]]
const RADIO_COSAS := 2   # pedazos alrededor con casas, plantas y piedras (unos 1,3 km)
const RADIO_SUELO := 5   # pedazos alrededor con relieve (unos 2,8 km)
const N := 257           # alturas por lado en cada pedazo (cada 2 m)
var MAP: Dictionary
var L = 512.0
var X0 = 0.0
var Z0 = 0.0
var nx = 0
var nz = 0
var via = PackedFloat32Array()
var nvia = 0
var formas = {}
var mats = {}
var combos = {}
var texs = {}
var cosas = {}          # Vector2i -> Node3D ya armado
var suelos = {}         # Vector2i -> {nodo, alto, lod}
var pedidos = {}        # lo que ya se mandó al hilo
var listos: Array = []   # resultados del hilo esperando armarse
var cerrojo = Mutex.new()
var plano_fino: PlaneMesh
var plano_grueso: PlaneMesh
var sombra_suelo: Shader
var tex_suelo = {}
var ruido: NoiseTexture2D
var cam: Camera3D
var prueba = false
var salida = ""
var sin_fx: PackedStringArray = []
var dur = 33.0
var t = 0.0
var cuadros: Array = []
var fotos = [4.0, 10.0, 20.0, 30.0]
var foto_via = false
var foto_bajos = false
var cursor = 0
var arranque = 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--prueba": prueba = true
		if a.begins_with("--salida="): salida = a.substr(9)
		if a.begins_with("--sin="): sin_fx = a.substr(6).split(",")
		if a.begins_with("--dur="): dur = float(a.substr(6))
	var aj0 = Menu.lee()
	# Un solo mapa abierto: el juego siempre arranca en Mundo abierto. Las otras rutas quedan solo para las pruebas (--mapa=).
	RUTA = "cordillera"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mapa="): RUTA = a.substr(7)
	BASE = "res://mapa/" + RUTA + "/"
	arranque = Time.get_ticks_msec()
	MAP = JSON.parse_string(FileAccess.get_file_as_string(BASE + "mapa.json"))
	L = float(MAP.L); X0 = float(MAP.caja[0]); Z0 = float(MAP.caja[2]); nx = int(MAP.nx); nz = int(MAP.nz)
	via = FileAccess.get_file_as_bytes(BASE + "via.bin").to_float32_array(); nvia = via.size() / 6
	_entorno()
	_prepara_suelo()
	for b in int(MAP.lotes): _carga_lote(b)
	print("formas ", formas.size(), " en ", Time.get_ticks_msec() - arranque, " ms")
	son = Sonido.new(); add_child(son)
	trafico = Trafico.new(); add_child(trafico)
	clima = Clima.new(); add_child(clima)
	if not "clima" in sin_fx: clima.arma(sol_luz, env, son)
	if prueba:
		grabador = AudioEffectRecord.new(); AudioServer.add_bus_effect(0, grabador); grabador.set_recording_active(true)
	_carro()
	# primer anillo de una vez, para no arrancar en el vacío
	_pide_alrededor(true)
	if RUTA == "cordillera": sorpresa.arma(self)
	while pedidos.size() > 0 and listos.size() < pedidos.size(): OS.delay_msec(5)
	while listos.size(): _arma_uno()
	print("listo para manejar en ", Time.get_ticks_msec() - arranque, " ms")
	if prueba: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

# ---------- cielo, luz y cámara ----------
func _entorno() -> void:
	var sol = DirectionalLight3D.new(); sol_luz = sol
	sol.rotation_degrees = Vector3(-38, -40, 0)
	sol.light_energy = 1.25
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 130.0
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sol.directional_shadow_split_1 = 0.22
	sol.shadow_bias = 0.04
	sol.directional_shadow_blend_splits = false
	add_child(sol)
	var cm = ProceduralSkyMaterial.new()
	cm.sky_top_color = Color(0.16, 0.36, 0.72)
	cm.sky_horizon_color = Color(0.62, 0.74, 0.86)
	cm.ground_horizon_color = Color(0.55, 0.6, 0.62)
	cm.ground_bottom_color = Color(0.2, 0.22, 0.2)
	cm.sun_angle_max = 20.0
	cm.energy_multiplier = 1.1
	var sky = Sky.new(); sky.sky_material = cm
	env = Environment.new()
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.15
	env.ssao_enabled = true; env.ssil_enabled = false; env.glow_enabled = true
	# Neblina a lo lejos: tapa lo que no se dibuja (las cosas llegan hasta 1200 m y la cámara hasta 2600 m)
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_density = 0.0009
	env.fog_light_color = Color(0.66, 0.74, 0.84); env.fog_aerial_perspective = 0.7; env.fog_sky_affect = 0.25
	env.volumetric_fog_enabled = false; env.volumetric_fog_density = 0.0015; env.volumetric_fog_length = 120.0
	if "ssil" in sin_fx: env.ssil_enabled = false
	if "ssao" in sin_fx: env.ssao_enabled = false
	if "vol" in sin_fx: env.volumetric_fog_enabled = false
	if "glow" in sin_fx: env.glow_enabled = false
	if "taa" in sin_fx: get_viewport().use_taa = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--escala="):
			get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2; get_viewport().scaling_3d_scale = float(a.substr(9)); get_viewport().use_taa = false
	if "sombra" in sin_fx: sol.shadow_enabled = false
	var we = WorldEnvironment.new(); we.environment = env; add_child(we)
	cam = Camera3D.new(); cam.fov = 66.0; cam.far = 2600.0; add_child(cam)

# ---------- materiales y formas ----------
func textura(nombre: String) -> Texture2D:
	if texs.has(nombre): return texs[nombre]
	var r: Texture2D = null
	# Primero las texturas nuevas de Poly Haven (bajar_texturas.command las pone en tex/ph/); si no están, las de siempre.
	for c in ["res://tex/ph/%s.jpg" % nombre, "res://tex/juego/%s.jpg" % nombre, "res://tex/juego/%s.png" % nombre, BASE + "img/%s.png" % nombre]:
		if ResourceLoader.exists(c):
			r = load(c)
			# Las imágenes pintadas por el juego (letreros, avisos) vienen de cabeza: se enderezan.
			if c.begins_with(BASE + "img/"):
				var im: Image = r.get_image()
				if im.is_compressed(): im.decompress()
				im.flip_y(); im.generate_mipmaps(); r = ImageTexture.create_from_image(im)
			break
	texs[nombre] = r
	return r

var aguas: Array = []
var hojas: Array = []
var _ruido_agua: NoiseTexture2D
func ruido_agua() -> NoiseTexture2D:
	if _ruido_agua == null:
		_ruido_agua = NoiseTexture2D.new(); _ruido_agua.seamless = true; _ruido_agua.generate_mipmaps = true
		_ruido_agua.width = 512; _ruido_agua.height = 512
		var f = FastNoiseLite.new(); f.frequency = 0.02; f.fractal_octaves = 4; _ruido_agua.noise = f
	return _ruido_agua

func material(i: int) -> Material:
	if mats.has(i): return mats[i]
	var d: Dictionary = MAP.mats[i]
	var m = StandardMaterial3D.new()
	var c: Array = d.c
	m.albedo_color = Color(c[0], c[1], c[2], float(d.op))
	m.roughness = float(d.ro); m.metallic = float(d.me)
	m.vertex_color_use_as_albedo = true
	if d.tr and float(d.op) < 0.99: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if float(d.at) > 0.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = float(d.at)
	if d.ds: m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if d.e != null and float(d.e[0]) + float(d.e[1]) + float(d.e[2]) > 0.01:
		m.emission_enabled = true
		m.emission = Color(d.e[0], d.e[1], d.e[2])
		m.emission_energy_multiplier = float(d.e[3])
	if d.piel != null:
		var tx = textura(d.piel)
		if tx: m.albedo_texture = tx; m.albedo_color = m.albedo_color * 1.7
		var tn = textura(String(d.piel) + "-n")
		if tn: m.normal_enabled = true; m.normal_texture = tn; m.normal_scale = 1.7
		# rugosidad por zonas (texturas 2K de Poly Haven): lo gastado brilla distinto que lo nuevo
		var trg = textura(String(d.piel) + "-r")
		if trg: m.roughness_texture = trg; m.roughness = clamp(float(d.ro) + 0.25, 0.6, 1.0)
		var esc = 1.0
		var pm = false
		if d.pp != null: esc = float(d.pp.esc); pm = bool(d.pp.pm)
		m.uv1_triplanar = not pm
		m.uv1_scale = Vector3(esc, esc, esc)
	elif d.map != null:
		var tx = textura(d.map)
		if tx: m.albedo_texture = tx
		if d.rep != null:
			m.uv1_scale = Vector3(d.rep[0], d.rep[1], 1); m.uv1_offset = Vector3(d.rep[2], d.rep[3], 0)
		if d.nmap != null:
			var tn = textura(d.nmap)
			if tn: m.normal_enabled = true; m.normal_texture = tn; m.normal_scale = 1.5
	if float(d.at) > 0.0 and d.map != null and not d.sh:
		# hojas, pasto y matas: sombreado propio con viento y luz que las atraviesa (hojas.gdshader)
		var h = ShaderMaterial.new(); h.shader = load("res://hojas.gdshader")
		var tx = textura(d.map)
		h.set_shader_parameter("tex", tx); h.set_shader_parameter("con_tex", tx != null)
		h.set_shader_parameter("color", Color(c[0], c[1], c[2], float(d.op)))
		h.set_shader_parameter("corte", float(d.at)); h.set_shader_parameter("rugoso", float(d.ro))
		if d.rep != null: h.set_shader_parameter("uv_esc", Vector2(d.rep[0], d.rep[1])); h.set_shader_parameter("uv_off", Vector2(d.rep[2], d.rep[3]))
		if d.nmap != null:
			var tn = textura(d.nmap)
			if tn: h.set_shader_parameter("tex_n", tn); h.set_shader_parameter("con_n", true)
		mats[i] = h; hojas.append(h)
		return h
	# Piezas del mapa de un solo color (sin textura): se visten con superficie.gdshader para que no se vean lisas.
	if d.piel == null and d.map == null and not d.sh and not d.ds and float(d.at) <= 0.0 and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not m.emission_enabled and float(d.get("tm", 0.0)) <= 0.0:
		var v = _nuevo_vestido(m, 0.0, true)
		mats[i] = v
		return v
	if d.sh:
		# agua: sombreado propio con olas, hondura y espuma (agua.gdshader)
		var w = ShaderMaterial.new(); w.shader = load("res://agua.gdshader")
		w.set_shader_parameter("ruido", ruido_agua())
		mats[i] = w; aguas.append(w)
		return w
	if d.tm > 0.0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color.a = 0.35; m.roughness = 0.05
	mats[i] = m
	return m

func _carga_lote(b: int) -> void:
	var p = BASE + "formas/f_%d.glb" % b
	if not ResourceLoader.exists(p): print("falta ", p); return
	var esc: Node = load(p).instantiate()
	for mi in esc.find_children("*", "MeshInstance3D", true, false):
		var nm = String(mi.name)
		if nm.begins_with("g"): formas[int(nm.substr(1))] = mi.mesh
	esc.free()

# Una forma con sus materiales: si tiene una sola parte basta el material encima; si tiene varias, una copia con cada parte vestida.
func vestida(gi: int, ci: int, espejo: bool = false) -> Array:
	var k = (gi * 100000 + ci) * (-1 if espejo else 1)
	if combos.has(k): return combos[k]
	var mesh: Mesh = formas.get(gi)
	var r = [null, null]
	if mesh != null:
		var ms: Array = MAP.combos[ci]
		# La calzada vieja (asfalto pintado por el juego viejo) la reemplaza asfalto.gd.
		# La marca "ca" del horneado no es fiable (en Desierto marcó todo); la calzada es siempre el material 0.
		if ms.all(func(q): return int(q) == 0): combos[k] = r; return r
		# Rocas: se cambian por rocas escaneadas de Poly Haven del mismo tamaño (r[2] encaja la roca en la caja de la vieja).
		if ms.all(func(q): return MAP.mats[int(q)].get("piel") in ["roc", "pen"]):
			var roca = _roca_escaneada(gi)
			if roca != null:
				combos[k] = [roca[0], null, _encaja(mesh.get_aabb(), roca[0].get_aabb(), roca[1])]
				return combos[k]
		if mesh.get_surface_count() <= 1 or ms.size() <= 1: r = [mesh, _volteado(material(int(ms[0])), espejo)]
		else:
			var copia: Mesh = mesh.duplicate()
			for s in copia.get_surface_count(): copia.surface_set_material(s, _volteado(material(int(ms[min(s, ms.size() - 1)])), espejo))
			r = [copia, null]
	combos[k] = r
	return r

const ROCAS = ["rock_09", "rock_face_01", "rock_face_02", "namaqualand_boulder_04", "namaqualand_boulder_05"]
var rocas_cargadas := {}
func _roca_escaneada(gi: int):
	var id = ROCAS[(gi * 7919) % ROCAS.size()]
	if rocas_cargadas.has(id): return rocas_cargadas[id]
	# Rocas escaneadas de Poly Haven, simplificadas a unos 2000 triángulos; el detalle queda en la textura de relieve.
	var r = null
	var dir = "res://modelos/rocas/%s/" % id
	var mesh = load(dir + id + ".obj")
	if mesh:
		var m = ORMMaterial3D.new()
		m.albedo_texture = load(dir + "textures/%s_diff_2k.jpg" % id)
		m.orm_texture = load(dir + "textures/%s_arm_2k.jpg" % id)
		m.normal_enabled = true; m.normal_texture = load(dir + "textures/%s_nor_gl_2k.jpg" % id)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mesh = mesh.duplicate()
		for i in mesh.get_surface_count(): mesh.surface_set_material(i, m)
		r = [mesh, Transform3D()]
	rocas_cargadas[id] = r
	return r
# Transformación que pone la roca nueva (caja b, con su transformación t) en la caja a de la roca vieja.
func _encaja(a: AABB, b: AABB, t: Transform3D) -> Transform3D:
	var bb = t * b
	var s = a.size / bb.size.max(Vector3(0.001, 0.001, 0.001))
	var u = pow(s.x * s.y * s.z, 1.0 / 3.0)
	s = s.clamp(Vector3.ONE * u * 0.6, Vector3.ONE * u * 1.6)
	return Transform3D(Basis.from_scale(s), a.get_center()) * Transform3D(Basis(), -bb.get_center()) * t
# Las piezas reflejadas (escala negativa) se ven por dentro en Godot: su material dibuja la otra cara.
var volteados = {}
var sombra_espejo: Shader
func _volteado(m: Material, espejo: bool) -> Material:
	if not espejo: return m
	if m is ShaderMaterial and m.shader == sombra_carro:
		# superficie.gdshader con las caras al revés para las piezas reflejadas
		if volteados.has(m): return volteados[m]
		if sombra_espejo == null:
			sombra_espejo = Shader.new(); sombra_espejo.code = sombra_carro.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_front;")
		var e: ShaderMaterial = m.duplicate(); e.shader = sombra_espejo
		volteados[m] = e
		return e
	if not (m is BaseMaterial3D) or m.cull_mode == BaseMaterial3D.CULL_DISABLED: return m
	if volteados.has(m): return volteados[m]
	var c: BaseMaterial3D = m.duplicate(); c.cull_mode = BaseMaterial3D.CULL_FRONT
	volteados[m] = c
	return c

# ---------- suelo ----------
func _prepara_suelo() -> void:
	plano_fino = PlaneMesh.new(); plano_fino.size = Vector2(L, L); plano_fino.subdivide_width = (N - 1) / 2 - 1; plano_fino.subdivide_depth = (N - 1) / 2 - 1
	plano_grueso = PlaneMesh.new(); plano_grueso.size = Vector2(L, L); plano_grueso.subdivide_width = 63; plano_grueso.subdivide_depth = 63
	sombra_suelo = load("res://suelo.gdshader")
	ruido = NoiseTexture2D.new(); ruido.seamless = true; ruido.generate_mipmaps = true; ruido.width = 512; ruido.height = 512; ruido.noise = FastNoiseLite.new()
	var tx = {"pasto": "leafy_grass", "hojas": "leaves_forest_ground", "roca": "rock_face_03", "barro": "muddy_tracks", "trocha": "red_dirt_mud_01"}
	for k in tx:
		tex_suelo[k + "_c"] = load("res://tex/%s-Diffuse.jpg" % tx[k])
		tex_suelo[k + "_n"] = load("res://tex/%s-nor_gl.jpg" % tx[k])

# ---------- huecos ----------
# Los huecos de la vía están en el mismo sitio para la física (aquí) y para el dibujo (suelo.gdshader y asfalto.gdshader):
# una casilla de 6 m tiene a lo sumo un hueco, y el número de la casilla decide si hay, dónde, qué tan ancho y qué tan hondo.
# En la tierra sólo cuentan los que quedan dentro de la trocha; en el asfalto, los de calles y carreteras (no la autopista).
const CASILLA = 6.0
const M32 = 0xffffffff
var huecos := {}
var pisadas_hueco = 0
func _num(ix: int, iz: int) -> int:
	var h = ((ix * 73856093) & M32) ^ ((iz * 19349663) & M32)
	h = (h * 1103515245 + 12345) & M32
	h ^= h >> 16
	h = (h * 73244475) & M32
	h ^= h >> 13
	return h
func _via_en(x: float, z: float) -> float:
	var k = Vector2i(int(floor((x - X0) / L)), int(floor((z - Z0) / L)))
	var s = suelos.get(k)
	if s == null or s.via == null: return 99.0
	var i: int = clamp(int(round((x - X0 - k.x * L) / 2.0)), 0, N - 1); var j: int = clamp(int(round((z - Z0 - k.y * L) / 2.0)), 0, N - 1)
	return s.via[j * N + i] / 8.0 - 5.0
func hueco(x: float, z: float, tipo: String) -> float:
	var asf = tipo == "asfalto"
	if not asf and tipo != "tierra": return 0.0
	var ix = int(floor(x / CASILLA)); var iz = int(floor(z / CASILLA))
	var clave = Vector3i(ix, iz, 1 if asf else 0)
	var hc = huecos.get(clave)
	if hc == null:
		var h = _num(ix, iz)
		var f1 = (h & 255) / 255.0; var f2 = ((h >> 8) & 255) / 255.0; var f3 = ((h >> 16) & 255) / 255.0; var f4 = ((h >> 24) & 255) / 255.0
		hc = []
		var cx = (ix + 0.15 + 0.7 * f2) * CASILLA; var cz = (iz + 0.15 + 0.7 * f3) * CASILLA
		var r = 0.35 + 0.4 * f4
		if asf:
			if f1 < 0.16:
				var c = cerca(cx, cz)
				if c[0] >= 0 and trafico.tipo[c[0]] != 0:
					var hv = via[c[0] * 6 + 3]
					var lat = abs((cx - via[c[0] * 6]) * cos(hv) + (cz - via[c[0] * 6 + 2]) * sin(hv))
					if lat < 3.2 - r: hc = [cx, cz, r, r * 0.1]
		elif f1 < 0.85:
			var dv = _via_en(cx, cz)
			if dv < 90.0 and dv < -(r + 0.3): hc = [cx, cz, r, r * 0.22]
			elif dv >= 90.0: return 0.0   # el suelo de ahí todavía no llegó: se vuelve a mirar después
		huecos[clave] = hc
	if hc.is_empty(): return 0.0
	var q = (Vector2(x - hc[0], z - hc[1]).length_squared()) / (hc[2] * hc[2])
	if q >= 1.0: return 0.0
	if prueba: pisadas_hueco += 1
	return -hc[3] * (1.0 - q) * (1.0 - q)

func altura(x: float, z: float) -> float:
	var k = Vector2i(int(floor((x - X0) / L)), int(floor((z - Z0) / L)))
	if not suelos.has(k): return -1e9
	var A: PackedFloat32Array = suelos[k].alto
	var u: float = clamp((x - X0 - k.x * L) / 2.0, 0.0, N - 1.001); var v: float = clamp((z - Z0 - k.y * L) / 2.0, 0.0, N - 1.001)
	var a = int(u); var b = int(v); var fu = u - a; var fv = v - b
	return lerp(lerp(A[b * N + a], A[b * N + a + 1], fu), lerp(A[(b + 1) * N + a], A[(b + 1) * N + a + 1], fu), fv)

# ---------- pedidos al hilo ----------
func _pide_alrededor(todo := false) -> void:
	var p = coche.p if coche else Vector3.ZERO
	var a = int(floor((p.x - X0) / L)); var b = int(floor((p.z - Z0) / L))
	var lista: Array = []
	for j in range(-RADIO_SUELO, RADIO_SUELO + 1):
		for i in range(-RADIO_SUELO, RADIO_SUELO + 1):
			var k = Vector2i(a + i, b + j)
			if k.x < 0 or k.y < 0 or k.x >= nx or k.y >= nz: continue
			var d: int = max(abs(i), abs(j))
			if todo and d > 1: continue
			var quiere_cosas = d <= RADIO_COSAS
			var lod = 0 if d <= 1 else 1
			var hay_s: bool = suelos.has(k) and suelos[k].lod == lod
			var hay_c = cosas.has(k) or not quiere_cosas
			if (not hay_s or not hay_c) and not pedidos.has(k): lista.append([d, k, not hay_s, not hay_c, lod])
	lista.sort_custom(func(x, y): return x[0] < y[0])
	for q in lista.slice(0, 3 if not todo else 99):
		pedidos[q[1]] = true
		WorkerThreadPool.add_task(_lee.bind(q[1], q[2], q[3], q[4]))
	# soltar lo que quedó lejos
	for k in cosas.keys():
		if max(abs(k.x - a), abs(k.y - b)) > RADIO_COSAS + 1: cosas[k].queue_free(); cosas.erase(k)
	for k in suelos.keys():
		if max(abs(k.x - a), abs(k.y - b)) > RADIO_SUELO + 1: suelos[k].nodo.queue_free(); suelos.erase(k)

# En el hilo: lee los archivos del pedazo y deja cada grupo listo para pasarlo de una a la tarjeta.
func _lee(k: Vector2i, con_suelo: bool, con_cosas: bool, lod: int) -> void:
	var r = {"k": k, "lod": lod}
	if con_suelo:
		var f = BASE + "suelo/t_%d_%d.bin" % [k.x, k.y]
		if FileAccess.file_exists(f):
			var bytes = FileAccess.get_file_as_bytes(f)
			r.alto = bytes.slice(0, N * N * 4).to_float32_array()
			r.img_alto = Image.create_from_data(N, N, false, Image.FORMAT_RF, bytes.slice(0, N * N * 4))
			r.img_via = Image.create_from_data(N, N, false, Image.FORMAT_R8, bytes.slice(N * N * 4, N * N * 5))
			r.via = bytes.slice(N * N * 4, N * N * 5)
			var fp = BASE + "piso/p_%d_%d.bin" % [k.x, k.y]
			if lod == 0 and FileAccess.file_exists(fp): r.piso = FileAccess.get_file_as_bytes(fp)
	if con_cosas:
		var g = {}
		var f = BASE + "cosas/c_%d_%d.bin" % [k.x, k.y]
		if FileAccess.file_exists(f):
			var a = FileAccess.get_file_as_bytes(f).to_float32_array()
			var idx = {}
			for i in a.size() / 17:
				var key = int(a[i * 17]) * 100000 + int(a[i * 17 + 1])
				var o0 = i * 17
				var det = a[o0 + 2] * (a[o0 + 6] * a[o0 + 10] - a[o0 + 7] * a[o0 + 9]) - a[o0 + 3] * (a[o0 + 5] * a[o0 + 10] - a[o0 + 7] * a[o0 + 8]) + a[o0 + 4] * (a[o0 + 5] * a[o0 + 9] - a[o0 + 6] * a[o0 + 8])
				if det < 0.0: key = -key - 1
				if not idx.has(key): idx[key] = []
				idx[key].append(i * 17)
			for key in idx:
				var L2: Array = idx[key]
				var buf = PackedFloat32Array(); buf.resize(L2.size() * 16)
				var w = 0
				for o in L2:
					buf[w] = a[o + 2]; buf[w + 1] = a[o + 5]; buf[w + 2] = a[o + 8]; buf[w + 3] = a[o + 11]
					buf[w + 4] = a[o + 3]; buf[w + 5] = a[o + 6]; buf[w + 6] = a[o + 9]; buf[w + 7] = a[o + 12]
					buf[w + 8] = a[o + 4]; buf[w + 9] = a[o + 7]; buf[w + 10] = a[o + 10]; buf[w + 11] = a[o + 13]
					buf[w + 12] = a[o + 14]; buf[w + 13] = a[o + 15]; buf[w + 14] = a[o + 16]; buf[w + 15] = 1.0
					w += 16
				g[key] = buf
		r.cosas = g
	cerrojo.lock(); listos.append(r); cerrojo.unlock()

# Multiplica cada transformación del buffer (12 números + 4 de color) por f, a la derecha.
func _aplica(buf: PackedFloat32Array, f: Transform3D) -> PackedFloat32Array:
	var o = buf.duplicate()
	for j in range(0, buf.size(), 16):
		var t = Transform3D(Basis(Vector3(buf[j], buf[j + 4], buf[j + 8]), Vector3(buf[j + 1], buf[j + 5], buf[j + 9]), Vector3(buf[j + 2], buf[j + 6], buf[j + 10])), Vector3(buf[j + 3], buf[j + 7], buf[j + 11])) * f
		o[j] = t.basis.x.x; o[j + 1] = t.basis.y.x; o[j + 2] = t.basis.z.x; o[j + 3] = t.origin.x
		o[j + 4] = t.basis.x.y; o[j + 5] = t.basis.y.y; o[j + 6] = t.basis.z.y; o[j + 7] = t.origin.y
		o[j + 8] = t.basis.x.z; o[j + 9] = t.basis.y.z; o[j + 10] = t.basis.z.z; o[j + 11] = t.origin.z
	return o
# En el cuadro: arma un pedazo ya leído.
func _arma_uno() -> void:
	cerrojo.lock(); var r = listos.pop_front() if listos.size() else null; cerrojo.unlock()
	if r == null: return
	var k: Vector2i = r.k
	pedidos.erase(k)
	var cx = X0 + k.x * L + L * 0.5; var cz = Z0 + k.y * L + L * 0.5
	if r.has("alto"):
		if suelos.has(k): suelos[k].nodo.queue_free()
		var nodo = Node3D.new(); nodo.position = Vector3(cx, 0, cz); add_child(nodo)
		var m = ShaderMaterial.new(); m.shader = sombra_suelo
		m.set_shader_parameter("alto", ImageTexture.create_from_image(r.img_alto))
		m.set_shader_parameter("dvia", ImageTexture.create_from_image(r.img_via))
		m.set_shader_parameter("dv8", true)
		m.set_shader_parameter("ruta", ["cordillera", "trocha", "paramo", "desierto", "pista"].find(RUTA))
		m.set_shader_parameter("ruido", ruido)
		m.set_shader_parameter("R", L * 0.5); m.set_shader_parameter("P", 2.0); m.set_shader_parameter("n", N)
		for q in tex_suelo: m.set_shader_parameter(q, tex_suelo[q])
		var lo = 1e9; var hi = -1e9
		for v in r.alto: lo = min(lo, v); hi = max(hi, v)
		var mi = MeshInstance3D.new()
		mi.mesh = plano_fino if r.lod == 0 else plano_grueso
		mi.material_override = m
		mi.custom_aabb = AABB(Vector3(-L * 0.5, lo - 2, -L * 0.5), Vector3(L, hi - lo + 4, L))
		if r.lod != 0: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if "suelo" in sin_fx: nodo.visible = false
		nodo.add_child(mi)
		suelos[k] = {"nodo": nodo, "alto": r.alto, "lod": r.lod, "piso": r.get("piso"), "via": r.get("via")}
	if r.has("cosas"):
		var nodo = Node3D.new(); add_child(nodo)
		if "cosas" in sin_fx: nodo.visible = false
		for key in r.cosas:
			var buf: PackedFloat32Array = r.cosas[key]
			var espejo = key < 0
			var kk = -key - 1 if espejo else key
			var v = vestida(kk / 100000, kk % 100000, espejo)
			if v[0] == null: continue
			var mesh: Mesh = v[0]
			var tam = mesh.get_aabb().size.length()
			var gi: GeometryInstance3D
			if v.size() > 2: buf = _aplica(buf, v[2])
			if buf.size() == 16:
				var mi = MeshInstance3D.new(); mi.mesh = mesh
				mi.transform = Transform3D(Basis(Vector3(buf[0], buf[4], buf[8]), Vector3(buf[1], buf[5], buf[9]), Vector3(buf[2], buf[6], buf[10])), Vector3(buf[3], buf[7], buf[11]))
				gi = mi
			else:
				var mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh
				mm.instance_count = buf.size() / 16; mm.buffer = buf
				var mmi = MultiMeshInstance3D.new(); mmi.multimesh = mm
				gi = mmi
			if v[1] != null: gi.material_override = v[1]
			gi.visibility_range_end_margin = 30.0
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			_ajusta_gi(gi, tam)
			nodo.add_child(gi)
		cosas[k] = nodo

# ---------- lo que siente la física ----------
var FIS: Dictionary
var CARROS: Dictionary
var tipos: Array = []
var pisos = {}            # int de 4 bytes -> agarre ya armado
var topes = {}            # celda de 8 m -> lista de [x, z, R, o, null]
var cajas_g = {}          # celda de 16 m -> cajas de casas
var via_g = {}            # celda de 16 m -> índices de la vía
var baranda = PackedByteArray()
var exv = PackedFloat32Array()
var NADA: Array = []
var coche: Coche
var modelo: Node3D
var ruedas: Array = []
var control = {"gas": 0.0, "freno": 0.0, "giro": 0.0, "mano": false, "ayuda": true, "turbo": false, "cx": 0.0, "cy": 0.0, "rx": 0.0, "ry": 0.0}

func _fisica() -> void:
	FIS = JSON.parse_string(FileAccess.get_file_as_string(BASE + "fisica.json"))
	CARROS = JSON.parse_string(FileAccess.get_file_as_string(BASE + "carros.json"))
	tipos = FIS.tipos
	baranda = FileAccess.get_file_as_bytes(BASE + "baranda.bin")
	exv = FileAccess.get_file_as_bytes(BASE + "ex.bin").to_float32_array()
	var tp = FileAccess.get_file_as_bytes(BASE + "topes.bin").to_float32_array()
	for i in tp.size() / 5:
		var x = tp[i * 5]; var z = tp[i * 5 + 1]
		var o = null
		if tp[i * 5 + 3] > 0.0: o = {"masa": tp[i * 5 + 3], "aguanta": tp[i * 5 + 4], "fuera": false}
		var k = Vector2i(int(floor(x / 8.0)), int(floor(z / 8.0)))
		if not topes.has(k): topes[k] = []
		topes[k].append([x, z, tp[i * 5 + 2], o, null])
	for c in FIS.cajas:
		var r = float(c[2])
		for a in range(int(floor((c[0] - r) / 16.0)), int(floor((c[0] + r) / 16.0)) + 1):
			for b in range(int(floor((c[1] - r) / 16.0)), int(floor((c[1] + r) / 16.0)) + 1):
				var k = Vector2i(a, b)
				if not cajas_g.has(k): cajas_g[k] = []
				cajas_g[k].append(c)
	for i in nvia:
		var k = Vector2i(int(floor(via[i * 6] / 16.0)), int(floor(via[i * 6 + 2] / 16.0)))
		if not via_g.has(k): via_g[k] = PackedInt32Array()
		via_g[k].append(i)

func agarre(x: float, z: float) -> Dictionary:
	var k = Vector2i(int(floor((x - X0) / L)), int(floor((z - Z0) / L)))
	var s = suelos.get(k)
	var cod = (1 << 8) | (140 << 16) | (45 << 24)
	if s != null and s.piso != null:
		var i: int = clamp(int(round((x - X0 - k.x * L) / 2.0)), 0, N - 1); var j: int = clamp(int(round((z - Z0 - k.y * L) / 2.0)), 0, N - 1)
		var o = (j * N + i) * 4; var P: PackedByteArray = s.piso
		cod = P[o] | (P[o + 1] << 8) | (P[o + 2] << 16) | (P[o + 3] << 24)
	if pisos.has(cod): return pisos[cod]
	var a = cod & 255
	var d = {"tipo": tipos[a & 15], "blando": (a & 16) != 0, "rally": (a & 32) != 0, "mu": ((cod >> 8) & 255) / 200.0, "rueda": ((cod >> 16) & 255) / 1000.0, "hondo": ((cod >> 24) & 255) / 255.0, "m": 0.0}
	pisos[cod] = d
	return d

# El punto de la vía más cercano, con su distancia y de qué lado queda.
func cerca(x: float, z: float) -> Array:
	var a = int(floor(x / 16.0)); var b = int(floor(z / 16.0)); var mejor = -1; var dm = 1e12
	for j in range(b - 1, b + 2):
		for i in range(a - 1, a + 2):
			var l = via_g.get(Vector2i(i, j))
			if l == null: continue
			for n in l:
				var dd = (via[n * 6] - x) * (via[n * 6] - x) + (via[n * 6 + 2] - z) * (via[n * 6 + 2] - z)
				if dd < dm: dm = dd; mejor = n
	if mejor < 0: return [-1, 99.0, 0]
	var h = via[mejor * 6 + 3]
	var lado = (x - via[mejor * 6]) * cos(h) + (z - via[mejor * 6 + 2]) * sin(h)
	return [mejor, sqrt(dm), 1 if lado >= 0.0 else -1]

func borde(x: float, z: float):
	for c in cajas_g.get(Vector2i(int(floor(x / 16.0)), int(floor(z / 16.0))), NADA):
		var dx: float = x - c[0]; var dz: float = z - c[1]
		if dx * dx + dz * dz > c[2] * c[2]: continue
		var u: float = dx * c[3] - dz * c[4]; var vv: float = dx * c[4] + dz * c[3]
		var pu: float = c[5] - abs(u); var pv: float = c[6] - abs(vv)
		if pu < 0.0 or pv < 0.0: continue
		var nu = sign(u) if pu < pv else 0.0; var nv = 0.0 if pu < pv else sign(vv)
		return {"nx": nu * c[3] + nv * c[4], "nz": -nu * c[4] + nv * c[3], "pen": min(0.5, min(pu, pv))}
	var r = cerca(x, z)
	var i: int = r[0]
	if i < 0: return null
	var bits = baranda[i]
	if via[i * 6 + 5] < 0.5 and (bits & 4) == 0: return null
	var s: int = r[2]
	if (bits & (1 if s < 0 else 2)) == 0: return null
	var LE: float = float(FIS.LB) + exv[i]
	var d: float = r[1]
	if d < LE - 0.06 or d > LE + 1.2: return null
	var h = via[i * 6 + 3]
	return {"nx": -cos(h) * s, "nz": -sin(h) * s, "pen": min(0.6, d - LE + 0.06)}

func cuerpo(x: float, z: float) -> Array:
	var a = int(floor(x / 8.0)); var b = int(floor(z / 8.0)); var r: Array = []
	for j in range(b - 1, b + 2):
		for i in range(a - 1, a + 2):
			var l = topes.get(Vector2i(i, j))
			if l != null: r.append_array(l)
	if circ_traf.size(): r.append_array(circ_traf)
	return r

func tumba(o, _dx, _dz, _v) -> void:
	o.fuera = true

# ---------- el carro ----------
func _carro() -> void:
	_fisica()
	VISTAS = JSON.parse_string(FileAccess.get_file_as_string("res://carros/vistas.json"))
	var s: Array = MAP.salida
	var p0 = Vector3(s[0], s[1], s[2]); var r0 = float(s[3])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--desde="):
			var i = int(a.substr(8)); var j = i + 3
			p0 = Vector3(via[i * 6], via[i * 6 + 1], via[i * 6 + 2]); r0 = atan2(-(via[j * 6] - via[i * 6]), -(via[j * 6 + 2] - via[i * 6 + 2]))
		if a.begins_with("--carro="): carro_id = a.substr(8)
		if a.begins_with("--vista="): vista = int(a.substr(8))
		if a.begins_with("--hora="): hora_ini = a.substr(7)
		if a.begins_with("--calidad="): calidad_ini = int(a.substr(10))
		if a.begins_with("--sala="): sala_ini = a.substr(7)
		if a == "--regalo": regalo_prueba = true; fotos = [40.0, 53.5, 57.0, 60.5]
	# El carro propio se carga antes de pedir los modelos del tráfico, la gente y los animales en otros hilos:
	# si los hilos de carga están todos ocupados y este hilo espera un modelo, Godot se puede trabar.
	var aj0 = Menu.lee()
	var id0 = carro_id
	if not prueba and aj0.has("carro") and CARROS.has(aj0.carro): id0 = aj0.carro
	if ResourceLoader.exists("res://carros/%s.glb" % id0): modelos_pre[id0] = load("res://carros/%s.glb" % id0)
	trafico.arranca(self, BASE)
	asfalto = Asfalto.new(); add_child(asfalto); asfalto.arma(self, trafico.tipo)
	gente = Gente.new(); add_child(gente); gente.arranca(self, trafico)
	red = Red.new(); red.M = self; add_child(red)
	vida = Vida.new(); add_child(vida); vida.arranca(self, trafico, gente.mat_gente)
	sorpresa = Sorpresa.new(); add_child(sorpresa)
	red.cambio.connect(func(s): avisa(s))
	var aj = Menu.lee()
	if not prueba:
		if aj.has("carro") and CARROS.has(aj.carro): carro_id = aj.carro
		manual = bool(aj.get("manual", false))
	pon_carro(carro_id)
	if not prueba:
		if aj.has("manejo"): coche.manejo = aj.manejo
		if aj.has("hora") and clima.C.has(aj.hora): clima.poner(aj.hora)
	pon_calidad(int(aj.get("calidad", 1)) if not prueba else calidad_ini)
	menu = Menu.new(); add_child(menu); menu.arma(self)
	lbl_sala = Label.new(); lbl_sala.position = Vector2(24, 18); lbl_sala.add_theme_font_size_override("font_size", 20)
	lbl_sala.add_theme_color_override("font_color", Color(0.98, 0.93, 0.82)); lbl_sala.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7)); lbl_sala.add_theme_constant_override("outline_size", 6)
	var cls = CanvasLayer.new(); add_child(cls); cls.add_child(lbl_sala)
	lbl_fps = Label.new(); lbl_fps.position = Vector2(24, 48); lbl_fps.visible = false; lbl_fps.add_theme_font_size_override("font_size", 18)
	lbl_fps.add_theme_color_override("font_color", Color(0.85, 1.0, 0.8)); lbl_fps.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8)); lbl_fps.add_theme_constant_override("outline_size", 6)
	cls.add_child(lbl_fps)
	if sala_ini.begins_with("crear:"): red.crear(sala_ini.substr(6))
	elif sala_ini.begins_with("unir:"): red.unir(sala_ini.substr(5))
	if not prueba or "--menu" in OS.get_cmdline_user_args(): menu.abre()
	else: menu.cierra()
	clima.faroles(modelo, CARROS[carro_id])
	if hora_ini != "": clima.poner(hora_ini)
	coche.p = p0; coche.q = Quaternion(Vector3.UP, r0); rumboCam = r0
	esperando = true
	cam.global_position = coche.p + Vector3(0, 3, 0)
	cursor = _mas_cerca(coche.p, 0, nvia)

var VISTAS: Dictionary
var son: Sonido
var menu: Menu
var gente: Gente
var red: Red
var vida: Vida
const Asfalto = preload("res://asfalto.gd")
var asfalto: Asfalto
var sorpresa: Sorpresa
var regalo_prueba = false
var foto_vida = false
var foto_cicla = false
var sala_ini = ""
var lbl_sala: Label
var pito = false
var foto_traf = false
var vis_k = 1.0
# Ajuste automático: si el juego no llega a 60 fps, baja de a 10 % (hasta 50 %) las sombras y un poco la distancia;
# si va sobrado un buen rato, lo vuelve a subir. Así no hay que bajar la calidad a mano.
var auto_k = 1.0
var auto_res = 1.0
# En pantallas Retina el juego dibujaría más de 5 millones de puntos: se arranca por debajo y FSR completa.
func res_max() -> float:
	var px = get_viewport().get_visible_rect().size
	var tope = [1.0, 0.85, 0.7][calidad]
	if px.x * px.y > 2.2e6: tope = min(tope, sqrt(2.2e6 / (px.x * px.y)))
	return tope
func _pon_res() -> void:
	var vp = get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if auto_res < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = auto_res
# Distancia a la que aparece cada cosa y si da sombra. Lo pequeño aparece desde 160 m.
# Cuando faltan fps se recortan primero las sombras (más cosas sin sombra y sombra más corta) y la distancia casi nada.
func _ajusta_gi(gi: GeometryInstance3D, tam: float) -> void:
	gi.visibility_range_end = clamp(tam * 70.0, 160.0, 1200.0) * vis_k * max(0.8, auto_k)
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if tam < sombra_min / auto_k else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
var auto_t = 0.0
var auto_n = 0
var auto_bien = 0.0
func _auto_distancia(dt: float) -> void:
	if prueba or esperando: return
	auto_t += dt; auto_n += 1
	if auto_t < 2.0: return
	var fps = auto_n / auto_t
	auto_t = 0.0; auto_n = 0
	# Primero la resolución (FSR la reescala nítida), después sombras y distancia.
	var vp = get_viewport()
	if fps < 57.5:
		auto_bien = 0.0
		if auto_res > 0.5:
			auto_res = max(0.5, auto_res - (0.15 if fps < 40.0 else 0.06)); _pon_res(); return
	elif fps > 59.5:
		auto_bien += 2.0
		if auto_bien >= 16.0 and auto_k >= 0.999 and auto_res < res_max():
			auto_res = min(res_max(), auto_res + 0.05); _pon_res(); auto_bien = 0.0; return
	var k = auto_k
	if fps < 57.5: k = max(0.5, auto_k * 0.9); auto_bien = 0.0
	elif fps > 59.5 and auto_bien >= 20.0: k = min(1.0, auto_k * 1.05); auto_bien = 0.0
	if abs(k - auto_k) > 0.001:
		auto_k = k
		for c in cosas:
			for gi in cosas[c].get_children():
				if gi is GeometryInstance3D: _ajusta_gi(gi, gi.get_aabb().size.length())
		sol_luz.directional_shadow_max_distance = [130.0, 70.0, 50.0][calidad] * max(0.6, auto_k)
var sombra_min = 4.0
var calidad = 0
const CALIDADES = ["Alta", "Media", "Baja"]
# Calidad: Alta para el Mac, Media y Baja para computadores más flojos.
func pon_calidad(n: int) -> void:
	calidad = n
	sol_luz.shadow_enabled = n < 2 and not ("sombra" in sin_fx)
	sol_luz.directional_shadow_max_distance = [130.0, 70.0, 50.0][n]
	sol_luz.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if n == 0 else DirectionalLight3D.SHADOW_ORTHOGONAL
	vis_k = [1.0, 0.7, 0.5][n]
	sombra_min = [4.0, 8.0, 1e9][n]
	auto_res = res_max(); _pon_res()
	env.ssao_enabled = n == 0 and not ("ssao" in sin_fx)
	for k in cosas:
		for gi in cosas[k].get_children():
			if gi is GeometryInstance3D:
				var tam = gi.get_aabb().size.length()
				_ajusta_gi(gi, tam)
var foto_gente = false
var foto_red = false
var hora_ini = ""
var calidad_ini = 0
var trafico: Trafico
var clima: Clima
var sol_luz: DirectionalLight3D
var circ_traf: Array = []
var grabador: AudioEffectRecord
var carro_id = "arriero"
var modelos_pre = {}
const Bajos = preload("res://bajos.gd")
# ---------- texturas de los carros ----------
# Cambia los materiales de un solo color del modelo por superficie.gdshader, con textura según lo que es cada pieza.
# Se guarda un material nuevo por cada material del modelo, así el tráfico comparte los del carro igual.
const VIEJOS = ["arriero", "yipao", "chiva", "mula", "volqueta", "toro", "lonero", "camioneta"]
var sombra_carro: Shader
var vestidos := {}
func _det(nombre: String) -> Array:
	return [textura(nombre), textura(nombre + "-n")]
func viste_carro(nodo: Node, id: String) -> void:
	if sombra_carro == null: sombra_carro = load("res://superficie.gdshader")
	var viejo = 0.55 if id in VIEJOS else 0.0
	for mi in nodo.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		for i in mi.mesh.get_surface_count():
			var m = mi.get_active_material(i)
			if not (m is StandardMaterial3D): continue
			if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.albedo_color.a < 0.99 or m.emission_enabled: continue
			var clave = [m.get_instance_id(), viejo]
			if not vestidos.has(clave): vestidos[clave] = _nuevo_vestido(m, viejo)
			mi.set_surface_override_material(i, vestidos[clave])
func _nuevo_vestido(m: StandardMaterial3D, viejo: float, mundo := false) -> ShaderMaterial:
	if sombra_carro == null: sombra_carro = load("res://superficie.gdshader")
	var s = ShaderMaterial.new(); s.shader = sombra_carro
	var c = m.albedo_color
	var lum = c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	var tipo = 0; var det = "pan"; var esc = 1.5; var k = 0.5
	if m.metallic >= 0.85 and m.roughness <= 0.25: tipo = 2; det = "alu"; esc = 2.0
	elif m.metallic >= 0.45: tipo = 1; det = "alu"; esc = 1.6; k = 0.55
	elif lum < 0.07 and m.roughness >= 0.45: tipo = 3; det = "gom"; esc = 3.0; k = 0.6
	elif m.roughness >= 0.8: tipo = 4; det = "cue"; esc = 2.2; k = 0.5
	if mundo and tipo == 4:
		# paredes, postes y piezas del mapa: concreto o pañete con relieve, no cuero
		det = "par" if lum > 0.35 else "hum"; esc = 0.8; k = 0.7
	elif mundo and tipo == 0:
		det = "pan"; esc = 1.0; k = 0.6
	var d = _det(det)
	s.set_shader_parameter("color", c); s.set_shader_parameter("metal", m.metallic); s.set_shader_parameter("rugoso", m.roughness)
	s.set_shader_parameter("tipo", tipo); s.set_shader_parameter("det_c", d[0]); s.set_shader_parameter("det_n", d[1])
	s.set_shader_parameter("det_esc", esc); s.set_shader_parameter("det_k", k)
	s.set_shader_parameter("uso", textura("a-uso")); s.set_shader_parameter("oxido", textura("oxi")); s.set_shader_parameter("viejo", viejo)
	s.set_shader_parameter("tierra_c", textura("tie")); s.set_shader_parameter("tierra_n", textura("tie-n"))
	if m.albedo_texture: s.set_shader_parameter("tex", m.albedo_texture); s.set_shader_parameter("usa_tex", true)
	if mundo: s.set_shader_parameter("usa_vc", true); s.set_shader_parameter("sucio", 0.35)
	return s
# El barro del carro propio: sube al andar por tierra o barro y se va lavando despacio en el asfalto o con lluvia.
var barro_carro = 0.25
var barro_t = 0.0
func _barro_carro(dt: float) -> void:
	if modelo == null or coche == null: return
	var tierra = 0
	for r in coche.R:
		if r.toca and r.piso.tipo != "asfalto": tierra += 1
	var v = abs(coche.velocidad())
	if tierra > 0: barro_carro = min(1.0, barro_carro + dt * min(v, 20.0) * 0.0015 * tierra * (3.0 if coche.lodo > 0.3 else 1.0))
	else: barro_carro = max(0.15, barro_carro - dt * (0.002 + clima.lluvia_k() * 0.02))
	barro_t += dt
	if barro_t < 0.5: return
	barro_t = 0.0
	for mi in modelo.find_children("*", "MeshInstance3D", true, false): mi.set_instance_shader_parameter("barro", barro_carro)
var bajos: Node3D
var vista = 0
var rumboCam = 0.0
var giroCam = 0.0
var altoCam = 0.0
var tCam = 0.0
var centra = false
var temblor = 0.0
var colg = {"d": 0.0, "dv": 0.0, "l": 0.0, "lv": 0.0, "k": 0.0, "s": 0.0}
var suspY = 0.0
var gk = 0.0
var manual = false
var raton = Vector2.ZERO
var arrastra = false
const ORDEN_M = ["auto", "carretera", "rally", "offroad", "drift"]
const NOMBRE_M = {"auto": "Automático", "carretera": "Carretera", "rally": "Rally", "offroad": "Todoterreno", "drift": "Drift"}

# Pone otro carro donde está el actual (o en la salida al empezar).
func pon_carro(id: String) -> void:
	if not CARROS.has(id) or not ResourceLoader.exists("res://carros/%s.glb" % id): return
	carro_id = id
	if modelo: modelo.queue_free()
	# Si el tráfico ya pidió este modelo en otro hilo, se espera ese pedido: cargarlo dos veces a la vez
	# traba Godot en equipos con pocos núcleos (los 4 hilos de carga quedan esperándose entre sí).
	var ruta = "res://carros/%s.glb" % id
	var ps: PackedScene = modelos_pre[id] if modelos_pre.has(id) else (ResourceLoader.load_threaded_get(ruta) if ResourceLoader.load_threaded_get_status(ruta) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(ruta))
	modelo = ps.instantiate()
	for l in modelo.find_children("*", "Light3D", true, false): l.free()
	viste_carro(modelo, id)
	add_child(modelo)
	ruedas = []
	for i in 4:
		var r: Node3D = modelo.find_child("rueda%d" % i, true, false)
		ruedas.append([r, r.get_child(0) if r and r.get_child_count() else null])
	bajos = Bajos.new(); modelo.add_child(bajos); bajos.arma(CARROS[id])
	var viejo = coche
	coche = Coche.new(CARROS[id], self)
	if viejo:
		coche.manejo = viejo.manejo
		coche.poner(viejo.p.x, viejo.p.z, viejo.rumbo())
	avisa(String(id).capitalize())
	if son: son.arranque(String(CARROS[id].get("voz", "")))
	if clima: clima.faroles(modelo, CARROS[id])

var esperando = false

func _mas_cerca(p: Vector3, desde: int, hasta: int) -> int:
	var mejor: int = max(0, desde); var dm = 1e12
	for i in range(max(0, desde), min(nvia, hasta)):
		var d = Vector2(via[i * 6] - p.x, via[i * 6 + 2] - p.z).length_squared()
		if d < dm: dm = d; mejor = i
	return mejor

# ---------- órdenes: las mismas teclas y botones del juego ----------
func _unhandled_input(e: InputEvent) -> void:
	if prueba: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT: arrastra = e.pressed
	if e is InputEventMouseMotion and arrastra: raton += e.relative
	var k = -1
	if e is InputEventKey and e.pressed and not e.echo: k = e.keycode
	var bt = -1
	if e is InputEventJoypadButton and e.pressed: bt = e.button_index
	if k == KEY_ESCAPE or bt == JOY_BUTTON_START:
		if menu.abierto: menu.cierra()
		else: menu.abre()
		get_viewport().set_input_as_handled(); return
	if menu.abierto: return
	if k == KEY_C or bt == JOY_BUTTON_Y:
		vista = (vista + 1) % 4
		if vista == 0: rumboCam = coche.rumbo()
	if k == KEY_V or bt == JOY_BUTTON_RIGHT_STICK: centra = true
	if k == KEY_F: lbl_fps.visible = not lbl_fps.visible
	if k == KEY_T or bt == JOY_BUTTON_DPAD_UP: avisa(clima.siguiente())
	if k == KEY_R or bt == JOY_BUTTON_X: _rescata()
	if k == KEY_N or (not manual and bt == JOY_BUTTON_LEFT_SHOULDER): pon_carro(CARROS.keys()[(CARROS.keys().find(carro_id) + 1) % CARROS.size()])
	if manual and (k == KEY_E or bt == JOY_BUTTON_RIGHT_SHOULDER): coche.cambia(1)
	if manual and (k == KEY_Q or bt == JOY_BUTTON_LEFT_SHOULDER): coche.cambia(-1)
	if k == KEY_J: manual = not manual; avisa("Caja manual" if manual else "Caja automática")
	if k == KEY_X or bt == JOY_BUTTON_DPAD_RIGHT:
		if coche.f("reductora") > 0.0: coche.bajo = not coche.bajo; avisa("Bajo y bloqueo puestos" if coche.bajo else "Tracción normal")
		else: avisa("Este carro no tiene bajo")
	if k == KEY_M or (not manual and bt == JOY_BUTTON_RIGHT_SHOULDER):
		coche.manejo = ORDEN_M[(ORDEN_M.find(coche.manejo) + 1) % ORDEN_M.size()]; avisa("Manejo: " + NOMBRE_M[coche.manejo])

func _rescata() -> void:
	var i = _mas_cerca(coche.p, 0, nvia); var j: int = min(nvia - 1, i + 2)
	var r = atan2(-(via[j * 6] - via[i * 6]), -(via[j * 6 + 2] - via[i * 6 + 2]))
	coche.poner(via[i * 6], via[i * 6 + 2], r); rumboCam = r

func zm(v: float, z: float = 0.08) -> float:
	return 0.0 if abs(v) < z else sign(v) * (abs(v) - z) / (1.0 - z)

func _tecla(a: Array) -> float:
	for x in a:
		if Input.is_key_pressed(x): return 1.0
	return 0.0

var gas_k = 0.0
var lbl_fps: Label
var fps_t = 0.0
var fps_peor = 0.0
var freno_k = 0.0
func _lee_control(dt: float) -> void:
	var hay = Input.get_connected_joypads().size() > 0
	var J = func(ax): return Input.get_joy_axis(0, ax) if hay else 0.0
	var B = func(b): return hay and Input.is_joy_button_pressed(0, b)
	# Teclado: el volante gira con calma y vuelve rápido al centro, más lento a más velocidad.
	var g = _tecla([KEY_D, KEY_RIGHT]) - _tecla([KEY_A, KEY_LEFT])
	var v = abs(coche.velocidad())
	var vel = ((2.6 + 2.2 * coche.der) if g != 0.0 and sign(g) == sign(gk if gk != 0.0 else g) else 5.5) / (1.0 + v / 40.0)
	gk += clamp(g - gk, -dt * vel, dt * vel)
	var x = zm(J.call(JOY_AXIS_LEFT_X))
	control.giro = clamp(gk + sign(x) * pow(abs(x), 1.5), -1.0, 1.0)
	# Teclado: el acelerador y el freno se pisan en un instante corto en vez de saltar de 0 a 1,
	# y se sueltan más rápido. Así el carro no da tirones al arrancar ni al frenar.
	var tg = _tecla([KEY_W, KEY_UP]); var tf = _tecla([KEY_S, KEY_DOWN])
	gas_k += clamp(tg - gas_k, -dt * 9.0, dt * 4.5)
	freno_k += clamp(tf - freno_k, -dt * 10.0, dt * 6.0)
	control.gas = max(gas_k, J.call(JOY_AXIS_TRIGGER_RIGHT))
	control.freno = max(freno_k, J.call(JOY_AXIS_TRIGGER_LEFT))
	control.mano = Input.is_key_pressed(KEY_SPACE) or B.call(JOY_BUTTON_A)
	control.turbo = Input.is_key_pressed(KEY_SHIFT) or B.call(JOY_BUTTON_B)
	control.ayuda = coche.modo == "carretera"
	control.cx = zm(J.call(JOY_AXIS_RIGHT_X)); control.cy = zm(J.call(JOY_AXIS_RIGHT_Y))
	control.rx = raton.x; control.ry = raton.y; raton = Vector2.ZERO
	coche.auto = not manual
	if prueba:
		var vp = coche.velocidad()
		cursor = _mas_cerca(coche.p, cursor - 10, cursor + 60)
		var o: int = min(nvia - 1, cursor + 12 + int(abs(vp) * 0.6))
		var loc = coche.q.inverse() * (Vector3(via[o * 6], via[o * 6 + 1], via[o * 6 + 2]) - coche.p)
		control.giro = clamp(atan2(loc.x, -loc.z) * 2.2, -1.0, 1.0); control.gas = 1.0 if vp < 16.0 else 0.0; control.freno = 0.0; control.mano = false
		if sorpresa and sorpresa.t >= 0.0: control.gas = 0.0; control.freno = 0.0; control.mano = true; control.giro = 0.0

var pR = Vector3.ZERO
var qR = Quaternion.IDENTITY

func _posa() -> void:
	var k = coche.resto * 480.0
	pR = coche.prev_p.lerp(coche.p, k); qR = coche.prev_q.slerp(coche.q, k)
	var cdm = float(coche.e.cdm)
	modelo.transform = Transform3D(Basis(qR), pR - (qR * Vector3.UP) * cdm)
	for i in 4:
		var r = ruedas[i][0]
		if r == null: continue
		var w: Dictionary = coche.R[i]
		r.position = Vector3(w.x, cdm + float(w.y), w.z)
		r.rotation = Vector3(0, -coche.dir if i < 2 else 0.0, 0)
		if ruedas[i][1]: ruedas[i][1].rotation.x = -float(w.giro)
	if bajos:
		var pos = []
		for i in 4:
			var w: Dictionary = coche.R[i]; pos.append(Vector3(w.x, cdm + float(w.y), w.z))
		bajos.paso(pos)

func _ola(k: float) -> float:
	return sin(t_cam * 17.3 + k) * 0.45 + sin(t_cam * 29.1 + k * 2.3) * 0.33 + sin(t_cam * 47.7 + k * 4.1) * 0.22
var t_cam = 0.0

# ---------- cámara: la misma del juego (resorte, curva, cabina, capó y llanta) ----------
func _camara(dt: float) -> void:
	t_cam += dt
	var o = control
	var vv = coche.v.length(); var v = coche.velocidad()
	if centra:
		o.cx = 0.0; o.cy = 0.0; o.rx = 0.0; o.ry = 0.0
		if abs(giroCam) + abs(altoCam) < 0.01: centra = false; giroCam = 0.0; altoCam = 0.0
	if abs(o.cx) + abs(o.cy) + abs(o.rx) + abs(o.ry) > 0.02: tCam = 0.0
	else: tCam += dt
	giroCam += -o.cx * 2.8 * dt - o.rx * 0.005
	altoCam = clamp(altoCam + o.cy * 1.5 * dt + o.ry * 0.003, -0.25, 0.9)
	if centra or (tCam > 0.9 and (vista == 1 or vista == 2)):
		var q = exp(-dt * (9.0 if centra else 4.0)); giroCam *= q; altoCam *= q
	giroCam = atan2(sin(giroCam), cos(giroCam))
	temblor *= exp(-dt * 7.0)
	var tierra = false
	for r in coche.R:
		if r.toca and r.piso.tipo != "asfalto": tierra = true
	var te = temblor * 0.02 + (min(vv, 30.0) * 0.00026 if tierra else pow(min(1.0, vv / 45.0), 2) * 0.003)
	# La cámara va colgada de un resorte: se queda atrás al acelerar, se arrima al frenar y se inclina en la curva.
	var n = max(1, ceil(dt / 0.008)); var h = min(dt, 0.1) / n
	var gx = clamp(coche.gLon, -0.6, 1.1); var gy = clamp(coche.gLat, -1.4, 1.4)
	for i in n:
		colg.dv += ((gx - colg.d) * 30.0 - colg.dv * 8.2) * h; colg.d += colg.dv * h
		colg.lv += ((gy - colg.l) * 26.0 - colg.lv * 8.6) * h; colg.l += colg.lv * h
	colg.k += (1.0 - exp(-vv / 19.0) - colg.k) * min(1.0, dt * 2.6)
	var VI: Dictionary = VISTAS.get(carro_id, {})
	var mc = VI.get("camara")
	var ejes = VI.get("ejes", true)
	var rumbo = coche.rumbo()
	if vista == 0:
		var rv = atan2(-coche.v.x, -coche.v.z) if vv > 4.0 and v > 0.0 else rumbo
		var dr = atan2(sin(rv - rumbo), cos(rv - rumbo))
		var mt = rumbo + clamp(dr, -0.7 - 0.3 * coche.der, 0.7 + 0.3 * coche.der) * (0.55 + 0.27 * coche.der)
		dr = atan2(sin(mt - rumboCam), cos(mt - rumboCam)); rumboCam += dr * (1.0 - exp(-dt * 3.4))
		var w = rumboCam + giroCam
		var dis = (float(mc[0]) if mc else 5.1) * (1.0 - 0.13 * colg.k) + colg.d * 1.45
		var al = (float(mc[1]) if mc else (2.05 if ejes else 1.42)) * (1.0 - 0.17 * colg.k) + altoCam * 4.0
		var su = (qR * Vector3(0, 0, -1)).y
		colg.s += (clamp(0.0 if abs(su) < 0.06 else su - sign(su) * 0.06, -0.5, 0.6) - colg.s) * min(1.0, dt * 2.4)
		var cu = colg.s * cos(giroCam)
		suspY += (pR.y - suspY) * (1.0 - exp(-dt * 7.0))
		if abs(suspY - pR.y) > 2.0: suspY = pR.y
		var ojo = Vector3(pR.x + sin(w) * dis, suspY + al - dis * cu * 0.72, pR.z + cos(w) * dis)
		ojo.y = max(ojo.y, altura(ojo.x, ojo.z) + 0.45)
		var meta = Vector3(pR.x - sin(w) * 3.0 + cos(w) * colg.l * 0.42, suspY + (float(mc[1]) * 0.36 if mc else (0.75 if ejes else 0.62)) + 3.0 * cu * 0.85, pR.z - cos(w) * 3.0 - sin(w) * colg.l * 0.42)
		cam.global_position = ojo
		cam.look_at(meta)
		cam.fov += (56.0 + 31.0 * colg.k + coche.turbando * 7.0 - cam.fov) * min(1.0, dt * 4.0)
		cam.rotate_object_local(Vector3(0, 0, 1), -colg.l * 0.046 * (1.0 - 0.5 * min(1.0, abs(giroCam))))
	elif vista == 3:
		var w = rumbo + giroCam; var s = sin(w); var c = cos(w)
		var at = func(x, z): return Vector3(pR.x + c * x + s * z, 0.0, pR.z - s * x + c * z)
		var ojo: Vector3 = at.call(-1.75, 2.45)
		suspY += (pR.y - suspY) * (1.0 - exp(-dt * 6.0))
		if abs(suspY - pR.y) > 1.2: suspY = pR.y
		ojo.y = max(suspY - 0.22 + altoCam * 2.0, altura(ojo.x, ojo.z) + 0.28)
		var meta: Vector3 = at.call(-0.15, 0.55); meta.y = suspY - 0.14
		cam.global_position = ojo; cam.look_at(meta); cam.fov = 54.0
	else:
		var C: Array = VI.get("capo" if vista == 1 else "ojo", [0, 1.4, -0.4])
		var base = modelo.global_position
		var pos = base + qR * Vector3(C[0], C[1], C[2])
		var cab = float(VI.get("cabeceo", -0.035)) if vista == 2 and VI.get("cabeceo") != null else -0.035
		var eu = Basis.from_euler(Vector3(cab - altoCam * 0.6, giroCam + (-coche.dir * 0.35 if vista == 2 else 0.0), coche.gLat * 0.02 if vista == 2 else 0.0), EULER_ORDER_YXZ)
		cam.global_transform = Transform3D(Basis(qR) * eu, pos)
		if vista == 2: cam.global_position += qR * (Vector3(-colg.l * 0.035, -abs(colg.d) * 0.008, colg.d * 0.05))
		cam.fov = 65.0 + 11.0 * colg.k if vista == 2 else 64.0 + 17.0 * colg.k
	cam.rotate_object_local(Vector3(1, 0, 0), _ola(0.0) * te)
	cam.rotate_object_local(Vector3(0, 1, 0), _ola(5.0) * te * 0.8)

# ---------- velocímetro ----------
const Hud = preload("res://hud.gd")
var hud: Control
func _tablero() -> void:
	if hud == null:
		var cl = CanvasLayer.new(); add_child(cl)
		hud = Hud.new(); hud.M = self; cl.add_child(hud)

# ---------- avisos en pantalla ----------
var aviso_lbl: Label
var aviso_t = 0.0
func avisa(txt: String) -> void:
	if aviso_lbl == null:
		aviso_lbl = Label.new(); var cl = CanvasLayer.new(); add_child(cl); cl.add_child(aviso_lbl)
		aviso_lbl.add_theme_font_size_override("font_size", 24); aviso_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 0.9))
		var pild = StyleBoxFlat.new(); pild.bg_color = Color(0.04, 0.05, 0.05, 0.7); pild.set_corner_radius_all(20)
		pild.content_margin_left = 22; pild.content_margin_right = 22; pild.content_margin_top = 8; pild.content_margin_bottom = 8
		aviso_lbl.add_theme_stylebox_override("normal", pild)
		aviso_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP); aviso_lbl.position.y = 60
	aviso_lbl.text = txt; aviso_lbl.visible = true; aviso_t = 2.5
	aviso_lbl.position.x = get_viewport().get_visible_rect().size.x * 0.5 - aviso_lbl.get_minimum_size().x * 0.5

# Modelos que se cargan en otro hilo (tráfico, gente, animales): de a uno. Pedirlos todos a la vez traba Godot
# en equipos con pocos núcleos (los hilos de carga se quedan esperándose y el suelo nunca llega).
var cola_carga: Array = []
var cargando = ""
func pide_carga(ruta: String) -> void:
	if ruta != cargando and not ruta in cola_carga: cola_carga.append(ruta)
func _sigue_carga() -> void:
	if cargando != "" and ResourceLoader.load_threaded_get_status(cargando) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
	cargando = ""
	while cola_carga.size() and cargando == "":
		var r = cola_carga.pop_front()
		if ResourceLoader.load_threaded_request(r) == OK: cargando = r

func _process(dt: float) -> void:
	var tp0 = Time.get_ticks_usec()
	_barro_carro(dt)
	_auto_distancia(dt)
	if lbl_fps and lbl_fps.visible:
		# Contador (tecla F): cuadros por segundo, el peor cuadro del último medio segundo y cuántos dibujos hace la tarjeta.
		fps_peor = max(fps_peor, dt); fps_t += dt
		if fps_t > 0.5:
			lbl_fps.text = "%d fps | peor %.0f ms | %d dibujos | calidad %s | resolución %d%% | sombras %d%% | video %d MB" % [Engine.get_frames_per_second(), fps_peor * 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), ["alta", "media", "baja"][calidad], int(auto_res * 100.0), int(auto_k * 100.0), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576]
			fps_t = 0.0; fps_peor = 0.0
	_sigue_carga()
	_pide_alrededor()
	var t0 = Time.get_ticks_usec()
	while listos.size() and Time.get_ticks_usec() - t0 < 4000: _arma_uno()
	ms_arma += (Time.get_ticks_usec() - tp0) / 1000.0
	if aviso_t > 0.0:
		aviso_t -= dt
		if aviso_t <= 0.0: aviso_lbl.visible = false
	if esperando:
		var hh = altura(coche.p.x, coche.p.z)
		if hh > -1e8:
			coche.poner(coche.p.x, coche.p.z, coche.rumbo()); esperando = false
		else: return
	_lee_control(dt)
	if menu and menu.abierto: control.gas = 0.0; control.freno = 0.0; control.giro = 0.0; control.mano = true; control.turbo = false
	pito = not (menu and menu.abierto) and (Input.is_key_pressed(KEY_H) or (Input.get_connected_joypads().size() > 0 and Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_STICK)))
	son.pita(carro_id, pito)
	if not "trafico" in sin_fx: trafico.paso(dt, coche)
	if not "gente" in sin_fx: gente.paso(dt, coche, pito)
	if not "vida" in sin_fx: vida.paso(dt, coche, pito)
	if sorpresa.M: sorpresa.paso(dt, pito)
	if regalo_prueba and t > 3.0 and sorpresa.t < 0.0: regalo_prueba = false; sorpresa.empieza(true)
	circ_traf = trafico.circulos(coche.p)
	red.paso(dt)
	if not red.otros.is_empty(): circ_traf.append_array(red.circulos(coche.p))
	circ_traf.append_array(vida.circulos(coche.p))
	if lbl_sala: lbl_sala.text = red.texto()
	var tf = Time.get_ticks_usec()
	coche.avanza(dt, control)
	ms_fisica += (Time.get_ticks_usec() - tf) / 1000.0
	if coche.golpe > 1.0: temblor = max(temblor, min(3.0, coche.golpe * 0.5)); Input.start_joy_vibration(0, clamp(coche.golpe / 8.0, 0.0, 1.0), 0.5, 0.16)
	if coche.p.y < -80.0: _rescata()
	_posa()
	_camara(dt)
	son.paso(dt, coche, vista == 2, clima.lluvia_k())
	asfalto.mat.set_shader_parameter("lluvia", clima.lluvia_k())
	for w in aguas: w.set_shader_parameter("lluvia", clima.lluvia_k())
	for h in hojas: h.set_shader_parameter("viento", 1.0 + clima.lluvia_k() * 1.5)
	_tablero()
	# Neblina de montaña: entre más alto, más espesa y más blanca (nube de páramo arriba de 600 m).
	var alt = clamp((cam.global_position.y - 150.0) / 750.0, 0.0, 1.0)
	niebla += (alt - niebla) * min(1.0, dt * 0.8)
	var nb = niebla * niebla
	env.fog_density = 0.0009 + nb * 0.0075
	env.fog_light_color = Color(0.66, 0.74, 0.84).lerp(Color(0.86, 0.88, 0.9), niebla)
	env.fog_sky_affect = 0.25 + 0.7 * niebla
	env.fog_aerial_perspective = 0.7 * (1.0 - niebla)
	if not "clima" in sin_fx: clima.paso(dt, cam, coche.v, cam.global_position.y)
	if not prueba: return
	t += dt
	if t > 3.0: cuadros.append(dt * 1000.0)
	if t > 12.0 and not foto_traf:
		var mejor = null; var dm = 1e9
		for o in trafico.carros:
			if o.vivo:
				var d = Vector2(o.x - coche.p.x, o.z - coche.p.z).length()
				if d < dm: dm = d; mejor = o
		if mejor and dm < 200.0:
			foto_traf = true
			var c = Vector3(mejor.x, mejor.y, mejor.z)
			cam.global_position = c + Vector3(sin(mejor.rumbo) * -1.0 + 6.0, 3.0, cos(mejor.rumbo) * -1.0 + 6.0); cam.look_at(c + Vector3(0, 1, 0))
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/trafico.jpg" % salida, 0.9)
	if t > 14.0 and not foto_gente:
		var mejor = null; var dm = 1e9
		for o in gente.gente:
			if o.vivo and o.m:
				var d = Vector2(o.x - coche.p.x, o.z - coche.p.z).length()
				if d < dm: dm = d; mejor = o
		if mejor and dm < 200.0:
			foto_gente = true
			var c = mejor.m.global_position
			var lado = Vector3(cos(mejor.m.rotation.y), 0, -sin(mejor.m.rotation.y))
			cam.global_position = c + lado * 2.6 + Vector3(0, 1.3, 0) - Vector3(sin(mejor.m.rotation.y), 0, cos(mejor.m.rotation.y)) * 1.6
			cam.look_at(c + Vector3(0, 0.9, 0))
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/gente.jpg" % salida, 0.9)
	if t > 16.0 and not foto_vida:
		var mejor = null; var dm = 1e9
		for h in vida.manadas:
			var d = Vector2(h.cx - coche.p.x, h.cz - coche.p.z).length()
			if d < dm and h.tipo != "gallina": dm = d; mejor = h
		if mejor:
			foto_vida = true
			var b = mejor.bichos[0]
			var c = Vector3(b.x, altura(b.x, b.z), b.z)
			cam.global_position = c + Vector3(6.0, 2.4, 6.0); cam.look_at(c + Vector3(0, 0.8, 0))
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/vida_%s.jpg" % [salida, mejor.tipo], 0.9)
	if t > 20.0 and not foto_cicla and vida.ciclas.size():
		var mejor = null; var dm = 1e9
		for o in vida.ciclas:
			if o.has("x"):
				var d = Vector2(o.x - coche.p.x, o.z - coche.p.z).length()
				if d < dm: dm = d; mejor = o
		if mejor:
			foto_cicla = true
			var c: Vector3 = mejor.m.global_position
			cam.global_position = c + Vector3(3.2, 1.8, 3.2); cam.look_at(c + Vector3(0, 0.9, 0))
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/cicla.jpg" % salida, 0.9)
	if t > 18.0 and not foto_red and not red.otros.is_empty():
		var o = red.otros.values()[0]
		if o.has("pos"):
			foto_red = true
			var c: Vector3 = o.pos
			cam.global_position = c + Vector3(5.5, 2.6, 5.5); cam.look_at(c + Vector3(0, 1, 0))
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/otro.jpg" % salida, 0.9)
	if t > 6.0 and not foto_bajos:
		# el carro visto desde abajo, de lado: para ver chasis, ejes, amortiguadores y escape
		foto_bajos = true
		var r0 = coche.rumbo(); var lado = Vector3(cos(r0), 0, -sin(r0)); var fw0 = Vector3(-sin(r0), 0, -cos(r0))
		var a0 = coche.p - lado * 2.6 + fw0 * 0.6
		cam.global_position = Vector3(a0.x, altura(a0.x, a0.z) + 0.12, a0.z)
		cam.look_at(Vector3(coche.p.x, altura(coche.p.x, coche.p.z) + 0.35, coche.p.z))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/bajos.jpg" % salida, 0.9)
	if t > 8.0 and not foto_via:
		# la carretera de cerca, delante del carro y sin él: para juzgar huellas, barro, líneas y charcos
		foto_via = true
		var r = coche.rumbo(); var fw = Vector3(-sin(r), 0, -cos(r))
		var a = coche.p + fw * 5.0; var b = coche.p + fw * 22.0
		cam.global_position = Vector3(a.x, max(altura(a.x, a.z), -1e3) + 1.7, a.z)
		cam.look_at(Vector3(b.x, altura(b.x, b.z), b.z))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/via.jpg" % salida, 0.9)
	if fotos.size() and t > fotos[0]:
		fotos.pop_front(); get_viewport().get_texture().get_image().save_jpg("%s/mapa_%d.jpg" % [salida, int(t)], 0.9)
	if t > dur:
		cuadros.sort()
		print("huecos: casillas vistas ", huecos.size(), " | con hueco ", huecos.values().filter(func(x): return not x.is_empty()).size(), " | pasos de rueda dentro de un hueco ", pisadas_hueco)
		print("cuadros ", cuadros.size(), " | mediana ", snappedf(cuadros[cuadros.size() / 2], 0.1), " ms | peor1% ", snappedf(cuadros[int(cuadros.size() * 0.99)], 0.1), " | max ", snappedf(cuadros[-1], 0.1), " | largos ", cuadros.filter(func(x): return x > 33.0).size(), " | fps ", snappedf(cuadros.size() / (dur - 3.0), 1))
		print("arma ms ", snappedf(ms_arma / max(1, cuadros.size() + 180), 0.01), " | process total ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, " ms | gpu ", RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), " | cpu render ", RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()))
		print("física ms por cuadro ", snappedf(ms_fisica / max(1, cuadros.size() + 180), 0.01), " | velocidad final ", snappedf(coche.velocidad() * 3.6, 1), " km/h | marcha ", coche.marcha, " | rpm ", int(coche.rpm), " | modo ", coche.modo)
		print("dibujos ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " triangulos ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " video MB ", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))
		print("pixeles ", get_viewport().get_texture().get_size(), " pantalla ", DisplayServer.window_get_current_screen(), " escala ", DisplayServer.screen_get_scale())
		if grabador: grabador.set_recording_active(false); var w = grabador.get_recording(); if w: w.save_to_wav(salida + "/sonido.wav")
		print("tráfico: hechos ", trafico.carros.size(), " vivos ", trafico.carros.filter(func(o): return o.vivo).size(), " cerca ", trafico.carros.filter(func(o): return o.vivo and Vector2(o.x - coche.p.x, o.z - coche.p.z).length() < 150).size())
		print("vida: manadas ", vida.manadas.size(), " (", ", ".join(vida.manadas.map(func(h): return h.tipo + " x" + str(h.bichos.size()))), ") | ciclas ", vida.ciclas.size(), " | huyendo ", vida.huyen)
		print("gente: vivos ", gente.gente.filter(func(o): return o.vivo).size(), " de ", gente.gente.size(), " | dichos ", gente.dichos)
		print("red: ", red.estado, " | otros ", red.otros.size(), " | recibidos ", red.recibidos, " | ", red.texto(), (" | distancia al otro %.0f m" % red.otros.values()[0].pos.distance_to(coche.p)) if red.otros.size() and red.otros.values()[0].has("pos") else "")
		print("recorrido hasta ", coche.p, " punto ", cursor, "/", nvia)
		get_tree().quit()

var ms_fisica = 0.0
var env: Environment
var niebla = 0.0
var ms_arma = 0.0
var ms_proc = 0.0
