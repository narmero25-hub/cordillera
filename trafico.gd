# Tráfico, pasado de trafico.js: carros que manejan solos por su carril, frenan en las curvas y detrás de lo que
# tengan adelante, pitan si uno les estorba, se dejan empujar y suenan al pasar. Solo existen cerca del jugador.
class_name Trafico
extends Node3D

const DS = 2.0
const TOPE = {"autopista": 29.0, "calle": 11.5, "rapida": 21.0, "puerto": 13.5, "rally": 10.5, "trocha": 5.5, "cruce": 10.5}
const FLOTA = [["yipao", 0.85], ["mula", 0.78], ["camioneta", 1.0], ["ronin", 1.2], ["pulga", 0.92], ["chiva", 0.76], ["cucarron", 0.86], ["ronin", 1.12], ["paramo", 0.95], ["mula", 0.74], ["pulga", 1.0], ["relampago", 1.15], ["yipao", 0.82], ["pulga", 0.95], ["camioneta", 1.05]]
const CUANTOS = 8

var M: Node            # el mapa (altura, via, CARROS)
var via: PackedFloat32Array
var N = 0
var tipo := PackedByteArray()
var K := PackedFloat32Array()
var seg := PackedInt32Array()
var segs: Array = []
var cruces: Array = []
var TIPOS: Array = []
var carros: Array = []
var modelos := {}      # id -> PackedScene (cargados en otro hilo)
var pedidos := {}
var tC = 0.0
var motor_capas: Array = []

func arranca(mapa: Node, base: String) -> void:
	M = mapa; via = mapa.via; N = mapa.nvia
	tipo = FileAccess.get_file_as_bytes(base + "viatipo.bin")
	K = FileAccess.get_file_as_bytes(base + "viak.bin").to_float32_array()
	seg = FileAccess.get_file_as_bytes(base + "viaseg.bin").to_int32_array()
	var j = JSON.parse_string(FileAccess.get_file_as_string(base + "segs.json"))
	segs = j.segs; cruces = j.cruces; TIPOS = j.tipos
	motor_capas = JSON.parse_string(FileAccess.get_file_as_string("res://son/motor.json"))
	for f in FLOTA:
		if not pedidos.has(f[0]): pedidos[f[0]] = true; ResourceLoader.load_threaded_request("res://carros/%s.glb" % f[0])

func _t(i: int) -> String:
	return TIPOS[tipo[clamp(i, 0, N - 1)]]

func carril(i: int, o: Dictionary) -> float:
	var t = _t(i)
	if t == "autopista": return 6.2 if o.n % 3 else 2.6
	if t == "calle": return 5.1 if o.n % 3 else 1.9
	if t == "rapida" or t == "puerto": return 1.75
	if t == "rally": return 1.6
	return 1.35

func lado(i: int, l: float) -> Vector2:
	return Vector2(via[i * 6] + cos(via[i * 6 + 3]) * l, via[i * 6 + 2] + sin(via[i * 6 + 3]) * l)

# El punto que sigue por la vía; en los cruces a veces dobla.
func sigue(k: int, d: int):
	var g: Array = segs[seg[k]]; var n = k + d
	for c in cruces:
		if int(c[0]) == k and randf() < 0.28:
			var h: Array = segs[seg[int(c[1])]]
			return [int(c[1]), 1 if int(c[1]) == int(h[0]) else -1]
	if n >= int(g[0]) and n < int(g[1]): return [n, d]
	for c in cruces:
		if int(c[1]) == k: return [int(c[0]), 1 if randf() < 0.5 else -1]
	return null

func _modelo(id: String) -> Node3D:
	if not modelos.has(id):
		if ResourceLoader.load_threaded_get_status("res://carros/%s.glb" % id) != ResourceLoader.THREAD_LOAD_LOADED: return null
		modelos[id] = ResourceLoader.load_threaded_get("res://carros/%s.glb" % id)
	var m: Node3D = modelos[id].instantiate()
	for l in m.find_children("*", "Light3D", true, false): l.free()
	return m

func _haz(n: int):
	var id: String = FLOTA[n][0]
	var m = _modelo(id)
	if m == null: return null
	var e: Dictionary = M.CARROS[id]
	add_child(m); m.visible = false
	var zs = []; var an = 0.0
	for q in e.caja: zs.append(float(q[2])); an = max(an, float(q[0]))
	var ruedas = []
	for i in 4:
		var r: Node3D = m.find_child("rueda%d" % i, true, false)
		ruedas.append([r, r.get_child(0) if r and r.get_child_count() else null])
	var voz = AudioStreamPlayer3D.new(); voz.unit_size = 6.0; voz.max_distance = 300.0; voz.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	voz.bus = "Fuera"; voz.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	m.add_child(voz)
	return {"m": m, "e": e, "f": FLOTA[n][1], "n": n, "id": id, "ruedas": ruedas, "voz": voz, "capa": -1,
		"z0": zs.min(), "z1": zs.max(), "an": an, "largo": (zs.max() - zs.min()) / 2.0, "vivo": false, "cola": [],
		"v": 0.0, "rumbo": 0.0, "x": 0.0, "z": 0.0, "ex": 0.0, "ez": 0.0, "quieto": 0.0, "espera": 0.0, "pito": 0.0,
		"y": null, "cab": 0.0, "ala": 0.0, "nudo": 0.0, "giro": 0.0, "dir": 0.0}

func _pone(o: Dictionary, k: int, d: int) -> void:
	o.cola = [[k, d]]; o.vivo = true
	var p = lado(k, d * carril(k, o))
	o.x = p.x; o.z = p.y; o.rumbo = -via[k * 6 + 3] + (0.0 if d > 0 else PI); o.v = TOPE[_t(k)] * 0.6
	o.ex = 0.0; o.ez = 0.0; o.quieto = 0.0; o.espera = 0.0; o.pito = 0.0; o.y = null; o.nudo = 0.0
	o.m.visible = true

func _quita(o: Dictionary) -> void:
	o.vivo = false; o.m.visible = false; o.voz.stop(); o.capa = -1

func _busca(p: Vector3, a: float, b: float) -> int:
	var c = M._mas_cerca(p, 0, N)
	for n in 40:
		var k = clamp(c + randi_range(-int(b / DS), int(b / DS)), 0, N - 1)
		var g: Array = segs[seg[k]]
		var d = Vector2(via[k * 6] - p.x, via[k * 6 + 2] - p.z).length()
		if d > a and d < b and k > int(g[0]) + 30 and k < int(g[1]) - 30 and via[k * 6 + 1] < 520.0:
			var libre = true
			for w in carros:
				if w.vivo and Vector2(w.x - via[k * 6], w.z - via[k * 6 + 2]).length() < 45.0: libre = false
			if libre: return k
	return -1

func paso(dt: float, yo: Coche) -> void:
	if dt <= 0.0: return
	var p = yo.p
	if carros.size() < CUANTOS:
		tC -= dt
		if tC <= 0.0:
			tC = 0.5
			var o = _haz(carros.size())
			if o: carros.append(o)
	var vivos = 0
	for o in carros:
		if o.vivo and (Vector2(o.x - p.x, o.z - p.z).length() > 430.0 or o.nudo > 30.0): _quita(o)
		if o.vivo: vivos += 1
	if vivos < carros.size() and randf() < dt * 3.0:
		for o in carros:
			if o.vivo: continue
			var k = _busca(p, 150.0 if Engine.get_process_frames() > 300 else 60.0, 380.0)
			if k >= 0: _pone(o, k, 1 if randf() < 0.5 else -1)
			break
	for o in carros:
		if o.vivo: _mueve(o, min(dt, 0.05), yo)

func _mueve(o: Dictionary, dt: float, yo: Coche) -> void:
	# Trayecto: siempre con 60 m por delante.
	while o.cola.size() < 34:
		var s = sigue(o.cola[-1][0], o.cola[-1][1])
		if s == null: break
		o.cola.append(s)
	var fx = -sin(o.rumbo); var fz = -cos(o.rumbo); var Ld = 4.6 + o.v * 0.42 + o.largo * 0.3
	var a2 = Vector2.ZERO
	while o.cola.size() > 1:
		a2 = lado(o.cola[0][0], o.cola[0][1] * carril(o.cola[0][0], o))
		if (a2.x - o.x) * fx + (a2.y - o.z) * fz > Ld * 0.75 and Vector2(a2.x - o.x, a2.y - o.z).length() > Ld * 0.75: break
		o.cola.pop_front()
	a2 = lado(o.cola[0][0], o.cola[0][1] * carril(o.cola[0][0], o))
	var k0: int = o.cola[0][0]; var t = _t(k0)
	var vo = TOPE[t] * o.f
	for i in o.cola.size():
		var c = max(0.002, abs(K[o.cola[i][0]]))
		vo = min(vo, sqrt((1.8 if t == "trocha" else 3.4) / c + 2.0 * 2.2 * i * DS))
	if o.cola.size() < 12: vo = min(vo, 0.0)
	var e = wrapf(atan2(-(a2.x - o.x), -(a2.y - o.z)) - o.rumbo, -PI, PI)
	# Lo que haya adelante: el jugador y los otros carros.
	var tapa = ""
	var mira = func(x, z, vx, vz, r, quien):
		var dx = x - o.x; var dz = z - o.z
		var a = dx * fx + dz * fz - o.largo - r; var l = abs(dx * fz - dz * fx)
		if a < -1.0 or a > 7.0 + o.v * 1.9 or l > o.an + r * 0.7 + 0.25: return
		var m = max(0.0, max(0.0, vx * fx + vz * fz) + (a - 2.6) * 0.55)
		if m < vo: vo = m; tapa = quien
	mira.call(yo.p.x, yo.p.z, yo.v.x, yo.v.z, 1.9, "yo")
	if o.nudo <= 9.0:
		for q in carros:
			if q != o and q.vivo: mira.call(q.x, q.z, -sin(q.rumbo) * q.v, -cos(q.rumbo) * q.v, q.largo, "carro")
	if o.quieto > 0.0: o.quieto -= dt; vo = 0.0
	o.v += clamp(vo - o.v, -7.5 * dt, 2.3 * o.f * dt)
	if o.v < 0.05: o.v = max(0.0, o.v if vo > 0.2 else 0.0)
	o.nudo = o.nudo + dt if tapa == "carro" and o.v < 0.6 else max(0.0, o.nudo - dt * 0.5)
	o.espera = o.espera + dt if tapa == "yo" and o.v < 0.6 else 0.0
	o.pito = max(0.0, o.pito - dt)
	if o.espera > 3.0: o.pito = 0.45; o.espera = -randf_range(3.0, 6.0)
	# Golpe del jugador: lo empuja, frena y pita.
	var dx = yo.p.x - o.x; var dz = yo.p.z - o.z
	if (o.y == null or abs(yo.p.y - o.y) < 3.0) and dx * dx + dz * dz < 60.0:
		var aa = dx * fx + dz * fz; var ll = dx * fz - dz * fx
		if abs(aa) < o.largo + 1.9 and abs(ll) < o.an + 1.0:
			var n = max(0.001, Vector2(dx, dz).length())
			var vr = -((yo.v.x - fx * o.v - o.ex) * dx + (yo.v.z - fz * o.v - o.ez) * dz) / n
			if vr > 0.5:
				var mm = clamp(yo.masa_total() / (yo.masa_total() + float(o.e.masa)), 0.15, 0.6)
				o.ex -= dx / n * vr * mm; o.ez -= dz / n * vr * mm; o.v *= 0.3
				if vr > 2.0: o.quieto = 2.6; o.pito = 0.9
	o.x += (fx * o.v + o.ex) * dt; o.z += (fz * o.v + o.ez) * dt
	var fr = exp(-dt * 2.4); o.ex *= fr; o.ez *= fr
	var Lw = abs(float(o.e.ejes[1]) - float(o.e.ejes[0]))
	if Lw == 0.0: Lw = 2.5
	var dir = clamp(atan(2.0 * Lw * sin(e) / Ld), -0.6, 0.6)
	o.rumbo += o.v * tan(dir) / Lw * dt
	# Se acuesta sobre el piso.
	var A = func(a, l): return M.altura(o.x - sin(o.rumbo) * a + cos(o.rumbo) * l, o.z - cos(o.rumbo) * a - sin(o.rumbo) * l)
	var ya = A.call(Lw / 2.0, 0.0); var yb = A.call(-Lw / 2.0, 0.0); var yi = A.call(0.0, -0.7); var yd = A.call(0.0, 0.7)
	if ya < -1e8 or yb < -1e8: _quita(o); return
	var y = (ya + yb + yi + yd) / 4.0; var q2 = 1.0 - exp(-dt * 9.0)
	var cab = atan2(ya - yb, Lw); var ala = atan2(yd - yi, 1.4)
	if o.y == null: o.y = y; o.cab = cab; o.ala = ala
	o.y += (y - o.y) * min(1.0, q2 * 1.6); o.cab += (cab - o.cab) * q2; o.ala += (ala - o.ala) * q2
	o.dir += (-dir - o.dir) * q2
	o.m.transform = Transform3D(Basis.from_euler(Vector3(o.cab, o.rumbo, o.ala), EULER_ORDER_YXZ), Vector3(o.x, o.y, o.z))
	o.giro += o.v / float(o.e.get("radio", 0.35)) * dt
	var cdm = float(o.e.cdm)
	for i in 4:
		var r = o.ruedas[i][0]
		if r == null: continue
		r.rotation = Vector3(0, o.dir if i < 2 else 0.0, 0)
		if o.ruedas[i][1]: o.ruedas[i][1].rotation.x = -o.giro
	# Motor al pasar: una capa grabada al tono de sus vueltas.
	var d = Vector2(o.x - yo.p.x, o.z - yo.p.z).length()
	if d < 260.0:
		var marcha = clamp(1 + int(o.v / 5.0), 1, 5)
		var rpm = clamp(float(o.e.ralenti) + (o.v / (5.0 * marcha + 1.0)) * (float(o.e.corte) - float(o.e.ralenti)) * 0.62, float(o.e.ralenti), float(o.e.corte))
		var hz = rpm / 30.0
		var q = 0
		while q < motor_capas.size() - 1 and hz > float(motor_capas[q + 1].hz): q += 1
		if o.capa != q:
			o.capa = q
			var s: AudioStreamWAV = load("res://son/motor%d.wav" % int(motor_capas[q].n)).duplicate()
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_end = int(s.get_length() * s.mix_rate)
			o.voz.stream = s; o.voz.play(randf() * 0.5)
		o.voz.pitch_scale = clamp(hz / float(motor_capas[q].hz), 0.5, 2.5)
		o.voz.volume_db = linear_to_db(0.55 + 0.3 * (1.0 if vo > o.v + 0.3 else 0.0))
	elif o.voz.playing: o.voz.stop(); o.capa = -1

# Los carros del tráfico como obstáculos para la física del jugador.
func circulos(p: Vector3) -> Array:
	var r = []
	for o in carros:
		if not o.vivo or Vector2(o.x - p.x, o.z - p.z).length() > 18.0: continue
		for i in 4:
			var z = o.z0 + o.an + (o.z1 - o.z0 - 2.0 * o.an) * i / 3.0
			r.append([o.x + sin(o.rumbo) * z, o.z + cos(o.rumbo) * z, o.an, null, null])
	return r
