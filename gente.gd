# Gente a la orilla de la vía: camina, se para a conversar, saluda y te suelta algo cuando pasas.
# Los cuerpos salen del juego viejo (gente/g0..g22.glb) con los mismos huesos; el paso es el mismo de seres.js.
class_name Gente
extends Node3D

const CAMPO = [0, 3, 5, 7, 12, 13, 16, 17, 18, 16, 17, 5]
const URBE = [1, 2, 4, 6, 8, 9, 10, 11, 14, 15, 19, 20, 19, 20]
const MUJER = [4, 6, 9, 13, 15, 18, 20, 22]
const NINO = [8, 10, 15]
const MAYOR = [12, 13]
const CUANTOS = 16
const HUESOS = ["cu", "cab", "brI_m", "brI_b", "brD_m", "brD_b", "piI_m", "piI_b", "piI_t", "piD_m", "piD_b", "piD_t"]

var M: Node
var T: Trafico
var gente: Array = []
var escenas := {}
var t = 0.0
var t_voz = 0.0
var ult: Array = []
var dichos = 0
var mat_gente: ShaderMaterial

func _telas() -> void:
	mat_gente = ShaderMaterial.new(); mat_gente.shader = load("res://gente.gdshader")
	var im: Image = (load("res://gente/ropa.jpg") as Texture2D).get_image()
	if im.is_compressed(): im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	var L: Array[Image] = []
	for i in im.get_height() / im.get_width():
		var s = im.get_region(Rect2i(0, i * im.get_width(), im.get_width(), im.get_width())); s.generate_mipmaps(); L.append(s)
	var arr = Texture2DArray.new(); arr.create_from_images(L)
	mat_gente.set_shader_parameter("ropa", arr)
	mat_gente.set_shader_parameter("ruido", M.ruido)

func arranca(mapa: Node, traf: Trafico) -> void:
	M = mapa; T = traf
	_telas()
	for i in 23: ResourceLoader.load_threaded_request("res://gente/g%d.glb" % i)

func _escena(r: int) -> PackedScene:
	if escenas.has(r): return escenas[r]
	var ruta = "res://gente/g%d.glb" % r
	if ResourceLoader.load_threaded_get_status(ruta) != ResourceLoader.THREAD_LOAD_LOADED: return null
	escenas[r] = ResourceLoader.load_threaded_get(ruta)
	return escenas[r]

func _una(L: Array): return L[randi() % L.size()]

func _haz(n: int):
	var o = {"n": n, "vivo": false, "m": null, "sk": null, "hb": [], "r": -1, "f": randf(), "an": 0.0, "ve": 0.0, "sal": 0.0, "sus": 0.0, "grito": false, "sem": n * 1.37}
	return o

func _viste(o: Dictionary, r: int) -> bool:
	var e = _escena(r)
	if e == null: return false
	if o.m: o.m.queue_free()
	o.m = e.instantiate(); add_child(o.m); o.r = r
	o.sk = o.m.find_children("*", "Skeleton3D", true, false)[0]
	o.hb = HUESOS.map(func(h): return o.sk.find_bone(h))
	for mi in o.m.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 220.0
		mi.material_override = mat_gente
	return true

func _pone(o: Dictionary, k: int) -> void:
	var tv = T._t(k)
	var ciudad = tv == "calle"
	var r = _una(URBE) if ciudad else _una(CAMPO)
	if not _viste(o, r): return
	var ancho = 7.9 if ciudad else (5.5 if tv in ["rapida", "puerto", "rally"] else 4.1)
	o.k = float(k); o.d = 1 if randf() < 0.5 else -1
	o.l = (-1.0 if randf() < 0.5 else 1.0) * (ancho + randf() * (1.6 if ciudad else 0.9))
	var esc = 1.0
	if r in NINO: esc = randf_range(0.7, 0.8)
	o.m.scale = Vector3.ONE * esc * randf_range(0.95, 1.05)
	o.st = {"paso": 1.0, "brazo": 1.0, "menea": 1.0, "joroba": 0.0}
	if r in MAYOR: o.v = randf_range(0.6, 0.8); o.st = {"paso": 0.72, "brazo": 0.45, "menea": 1.3, "joroba": 1.0}
	elif r in NINO: o.v = randf_range(1.0, 1.5); o.st.paso = 0.8; o.st.brazo = 1.4
	else: o.v = randf_range(1.05, 1.55)
	o.para = randf_range(6, 30) if randf() < 0.34 else 0.0
	o.vivo = true; o.grito = false; o.sal = 0.0; o.sus = 0.0
	o.m.visible = true
	_ubica(o)

func _ubica(o: Dictionary) -> void:
	var i = clamp(int(o.k), 0, T.N - 2); var u = o.k - i
	var a = T.lado(i, o.l); var b = T.lado(i + 1, o.l)
	var q = a.lerp(b, u)
	o.x = q.x; o.z = q.y
	var dir = (b - a) * o.d
	o.rum = atan2(-dir.x, -dir.y)

func paso(dt: float, yo: Coche, pito: bool) -> void:
	if dt <= 0.0 or T == null or T.N == 0: return
	t += dt
	var p = yo.p
	if gente.size() < CUANTOS: gente.append(_haz(gente.size()))
	for o in gente:
		if o.vivo and Vector2(o.x - p.x, o.z - p.z).length() > 270.0: o.vivo = false; o.m.visible = false
	if randf() < dt * 4.0:
		for o in gente:
			if o.vivo: continue
			var k = T._busca(p, 70.0 if Engine.get_process_frames() > 300 else 20.0, 230.0)
			if k >= 0 and T._t(k) != "autopista" and T.via[k * 6 + 1] < 460.0: _pone(o, k)
			break
	var vy = Vector2(yo.v.x, yo.v.z).length()
	for o in gente:
		if o.vivo: _mueve(o, min(dt, 0.05), yo, vy, pito)

func _mueve(o: Dictionary, dt: float, yo: Coche, vy: float, pito: bool) -> void:
	var p = yo.p
	var dj = Vector2(o.x - p.x, o.z - p.z).length()
	# Se aparta si el carro viene encima.
	var adelante = (o.x - p.x) * yo.v.x + (o.z - p.z) * yo.v.z
	if vy > 6.0 and dj < 9.0 and adelante > 0.0 and o.sus <= 0.0:
		o.sus = 1.2
	var vel = o.v
	if o.para > 0.0: o.para -= dt; vel = 0.0
	if o.sus > 0.0:
		o.sus -= dt; vel = 0.0
		o.l += sign(o.l) * dt * 2.2
	o.k += o.d * vel * dt / T.DS
	if o.k < 1.0 or o.k > T.N - 3: o.vivo = false; o.m.visible = false; return
	_ubica(o)
	if pito and dj < 22.0: o.sal = 1.8
	# Al paso: el que lo ve venir le suelta algo.
	if dj > 45.0: o.grito = false
	elif not o.grito and t >= t_voz and vy > 2.5 and dj < 15.0 + vy * 0.55 and adelante / vy > 3.0:
		o.grito = true
		var tv = T._t(int(o.k))
		if randf() < (0.45 if tv == "calle" else 0.75):
			var L: Array
			if vy > 17.0: L = ["pilas", "despacio", "loco", "bambaro", "nave", "bambaro2", "curva", "eso"]
			elif tv == "trocha": L = ["barro", "buenas", "sucio", "hagale", "bambaro", "tinto", "bien", "curva"]
			elif o.r in CAMPO: L = ["buenas", "vecino", "quihubo", "nave", "bambaro", "tinto", "bonito", "bien"]
			else: L = ["nave", "quihubo", "bambaro2", "bonito", "afan", "bien", "bambaro"]
			if _di(o, _una(L)): o.sal = max(o.sal, 1.6)
	o.sal = max(0.0, o.sal - dt)
	var y = M.altura(o.x, o.z)
	var quieto = vel < 0.1
	var mira = o.rum
	if quieto and dj < 25.0: mira = atan2(-(p.x - o.x), -(p.z - o.z))
	o.m.position = Vector3(o.x, y, o.z)
	o.m.rotation.y = lerp_angle(o.m.rotation.y, mira, min(1.0, dt * 6.0))
	if dj < 90.0 or Engine.get_process_frames() % 4 == o.n % 4: _anima(o, dt, vel)

func _di(o: Dictionary, que: String) -> bool:
	if que in ult and not que.begins_with("bambaro"): return false
	var nino = o.r in NINO and o.m.scale.y < 0.85
	var q = "dora" if (o.r in MUJER or nino) else ("alex" if o.n % 2 else "santa")
	var ruta = "res://voces/g_%s_%s.wav" % [q, que]
	if not ResourceLoader.exists(ruta): return false
	var s = AudioStreamPlayer3D.new(); s.stream = load(ruta); s.bus = "Fuera"
	s.unit_size = 9.0; s.max_distance = 70.0; s.volume_db = 4.0
	s.pitch_scale = (1.22 if nino else 0.95) + (o.n % 7) * 0.018
	s.position = Vector3(0, 1.6, 0)
	o.m.add_child(s); s.play(); s.finished.connect(s.queue_free)
	ult.push_front(que); if ult.size() > 4: ult.pop_back()
	t_voz = t + s.stream.get_length() + 0.8 + randf() * 1.6
	dichos += 1
	return true

func _gau(u: float, c: float, a: float) -> float:
	var d = u - c - round(u - c)
	return exp(-(d * d) / (a * a))

func _rot(o: Dictionary, h: int, x: float, y: float = 0.0, z: float = 0.0) -> void:
	var b = o.hb[h]
	if b < 0: return
	o.sk.set_bone_pose_rotation(b, Basis.from_euler(Vector3(x, y, z), EULER_ORDER_XYZ).get_rotation_quaternion())

# El mismo paso del juego viejo: talón, rodilla suave, empuje con la punta; brazos al contrario.
func _anima(o: Dictionary, dt: float, v: float) -> void:
	o.ve += (v - o.ve) * min(1.0, dt * 7.0)
	o.an += (clamp(o.ve / 0.55, 0.0, 1.0) - o.an) * min(1.0, dt * 8.0)
	var st = o.st; var an = o.an; var ve = o.ve; var sem = o.sem
	var largo = (0.78 + 0.46 * ve) * st.paso
	o.f = fmod(o.f + dt * ve / largo, 1.0)
	var amp = an * clamp(0.55 + ve * 0.34, 0.5, 1.5) * st.paso
	var resp = sin(t * 1.7 + sem)
	var alcance = 0.0
	var lados = [[6, 7, 8, -1.0], [9, 10, 11, 1.0]]
	for L in lados:
		var u = o.f + (0.5 if L[3] > 0 else 0.0); var w = u * TAU
		var ca = 0.10 * an + amp * (0.36 * cos(w) + 0.05 * cos(2.0 * w - 0.6))
		var ro = an * (0.07 + 0.25 * _gau(u, 0.13, 0.08) + 0.98 * _gau(u, 0.71, 0.13))
		_rot(o, L[0], ca, 0.0, L[3] * 0.02)
		_rot(o, L[1], -ro)
		var uu = u - floor(u)
		var pisa = clamp(uu / 0.10, 0.0, 1.0) * clamp((0.52 - uu) / 0.12, 0.0, 1.0) if an > 0.0 else 1.0
		var pl = 1.0 - an + an * pisa
		_rot(o, L[2], clamp(-(ca - ro) * pl + an * (0.16 * _gau(uu, 0, 0.07) - 0.42 * _gau(uu, 0.60, 0.07)), -0.6, 0.7))
		alcance = max(alcance, 0.42 * cos(ca) + 0.42 * cos(ca - ro))
	var w2 = o.f * TAU
	var baja = 0.84 - alcance
	var b_cu = o.hb[0]
	if b_cu >= 0: o.sk.set_bone_pose_position(b_cu, Vector3(an * st.menea * 0.016 * sin(w2 - 0.5), 0.88 - baja + (1.0 - an) * 0.003 * resp, 0))
	for L in [[6, -1.0], [9, 1.0]]:
		var bb = o.hb[L[0]]
		if bb >= 0: o.sk.set_bone_pose_position(bb, Vector3(L[1] * 0.085, 0.88 - baja, 0))
	var sus = clamp(o.sus, 0.0, 1.0)
	_rot(o, 0, -an * 0.03 - st.joroba * 0.26 + (1.0 - an) * 0.008 * resp + sus * 0.2, -an * st.brazo * 0.10 * cos(w2), an * st.menea * 0.035 * sin(w2 - 0.4))
	_rot(o, 1, st.joroba * 0.2, 0.42 * sin(t * 0.37 + sem) * sin(t * 0.61 + sem * 2.1) * (1.0 - an), 0.0)
	for q in [[2, 3, -1.0], [4, 5, 1.0]]:
		var c = cos(w2 + (0.0 if q[2] > 0 else PI))
		var sal = clamp(o.sal, 0.0, 1.0) if q[2] > 0 else 0.0
		var x = an * st.brazo * 0.40 * c + (1.0 - an) * 0.03 * resp + sal * 2.7 + sus * 1.15
		var e = 0.16 + an * (0.14 + 0.22 * max(0.0, c)) + sus * 1.3
		_rot(o, q[0], x, 0.0, q[2] * (0.085 + sal * 0.25 + (1.0 - an) * 0.02 + sus * 0.3))
		_rot(o, q[1], e, 0.0, sal * 0.55 * sin(t * 9.0))
