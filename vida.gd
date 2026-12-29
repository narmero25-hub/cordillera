# La vida de la vía: manadas en los potreros, gallinas y perros en la orilla, animales que cruzan,
# huyen si les pitas o les pasas encima, perros que persiguen el carro, y ciclistas pedaleando.
# Los cuerpos vienen del juego viejo ya animados por cuadros (seres/*.glb, herramientas/godot/seres.cjs).
class_name Vida
extends Node3D

const PESO = {"vaca": 30, "caballo": 12, "burro": 8, "oveja": 8, "chivo": 8, "gallina": 14, "perro": 12, "toro": 4, "chiguiro": 2, "venado": 2}
const MANADAS = 7
const CICLAS = 6

var M: Node
var T: Trafico
var meta: Dictionary
var cuadros := {}        # "vaca0" -> {"c": [Mesh], "r": [Mesh], "q0": Mesh, "q1": Mesh}
var bici := []           # [[Mesh x14] x4]
var manadas: Array = []
var ciclas: Array = []
var mat: ShaderMaterial
var t = 0.0
var tM = 0.0
var huyen = 0

func arranca(mapa: Node, traf: Trafico, material: ShaderMaterial) -> void:
	M = mapa; T = traf; mat = material
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://seres/seres.json"))
	for k in meta.animales: ResourceLoader.load_threaded_request("res://seres/%s.glb" % k)
	for i in meta.ciclas.size(): ResourceLoader.load_threaded_request("res://seres/cicla%d.glb" % i)

func _mallas(ruta: String) -> Dictionary:
	if ResourceLoader.load_threaded_get_status(ruta) != ResourceLoader.THREAD_LOAD_LOADED: return {}
	var s: Node = (ResourceLoader.load_threaded_get(ruta) as PackedScene).instantiate()
	var d = {}
	for mi in s.find_children("*", "MeshInstance3D", true, false): d[String(mi.name)] = mi.mesh
	s.free()
	return d

func _cuadros(k: String):
	if cuadros.has(k): return cuadros[k]
	var d = _mallas("res://seres/%s.glb" % k)
	if d.is_empty(): return null
	var inf = meta.animales[k]
	var c = []; var r = []
	for i in int(inf.camina[0]): c.append(d.get("c%d" % i))
	for i in int(inf.corre[0]): r.append(d.get("r%d" % i))
	cuadros[k] = {"c": c, "r": r, "q0": d.get("q0"), "q1": d.get("q1"), "inf": inf}
	return cuadros[k]

func _bicis() -> bool:
	if bici.size() == meta.ciclas.size(): return true
	for i in range(bici.size(), meta.ciclas.size()):
		var d = _mallas("res://seres/cicla%d.glb" % i)
		if d.is_empty(): return false
		var L = []
		for f in int(meta.ciclas[i]): L.append(d.get("c%d" % f))
		bici.append(L)
	return true

func _sorteo() -> String:
	var total = 0
	for k in PESO: total += PESO[k]
	var r = randi() % total
	for k in PESO:
		r -= PESO[k]
		if r < 0: return k
	return "vaca"

func _mi() -> MeshInstance3D:
	var m = MeshInstance3D.new(); m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visibility_range_end = 230.0
	add_child(m); return m

# ---------- manadas ----------
func _nueva_manada(p: Vector3):
	var k = T._busca(p, 90.0, 260.0)
	if k < 0: return null
	var tv = T._t(k)
	if tv == "autopista": return null
	var tipo = _sorteo()
	var y = T.via[k * 6 + 1]
	if tipo == "chiguiro" and y > 250.0: tipo = "vaca"
	if tipo == "venado" and y < 300.0: tipo = "caballo"
	var var_ = tipo + str(randi() % 2)
	var cq = _cuadros(var_)
	if cq == null: return null
	var lado = -1.0 if randf() < 0.5 else 1.0
	var d = 3.5 + randf() * 3.0 if tipo in ["gallina", "perro"] else 9.0 + randf() * 15.0
	var c = T.lado(k, lado * d)
	var n = {"vaca": randi_range(2, 5), "oveja": randi_range(3, 6), "gallina": randi_range(3, 6), "chivo": randi_range(2, 4)}.get(tipo, randi_range(1, 3))
	var h = {"tipo": tipo, "cq": cq, "k": k, "lado": lado, "cx": c.x, "cz": c.y, "bichos": []}
	for i in n:
		var b = {"m": _mi(), "x": c.x + randf_range(-4, 4), "z": c.y + randf_range(-4, 4), "rum": randf() * TAU, "modo": "come",
			"tm": randf_range(1, 6), "fase": randf(), "tx": 0.0, "tz": 0.0, "v": 0.0, "sem": randf()}
		b.m.scale = Vector3.ONE * randf_range(0.9, 1.08)
		h.bichos.append(b)
	return h

func paso(dt: float, yo: Coche, pito: bool) -> void:
	if dt <= 0.0 or T.N == 0: return
	t += dt
	var p = yo.p
	var vy = Vector2(yo.v.x, yo.v.z).length()
	tM -= dt
	if tM <= 0.0:
		tM = 0.4
		for h in manadas.duplicate():
			if Vector2(h.cx - p.x, h.cz - p.z).length() > 330.0:
				for b in h.bichos: b.m.queue_free()
				manadas.erase(h)
		if manadas.size() < MANADAS:
			var h = _nueva_manada(p)
			if h: manadas.append(h)
		if ciclas.size() < CICLAS and _bicis():
			var o = _nueva_cicla(p)
			if o: ciclas.append(o)
	huyen = 0
	for h in manadas:
		for b in h.bichos: _bicho(h, b, dt, yo, vy, pito)
	for o in ciclas.duplicate(): _cicla(o, dt, yo)

func _bicho(h: Dictionary, b: Dictionary, dt: float, yo: Coche, vy: float, pito: bool) -> void:
	var p = yo.p
	var dx = b.x - p.x; var dz = b.z - p.z
	var dj = Vector2(dx, dz).length()
	var inf = h.cq.inf
	# Se asusta: pito cerca, o el carro viene rápido encima.
	if (pito and dj < 32.0) or (vy > 5.0 and dj < 10.0 + vy * 0.3 and (dx * yo.v.x + dz * yo.v.z) > 0.0):
		if b.modo != "corre" and h.tipo != "perro":
			var a = atan2(dx, dz) + randf_range(-0.6, 0.6)
			b.tx = b.x + sin(a) * randf_range(14, 24); b.tz = b.z + cos(a) * randf_range(14, 24)
			b.modo = "corre"; b.tm = 4.0
	if h.tipo == "perro" and b.modo != "persigue" and vy > 4.0 and dj < 22.0 and b.tm < 30.0:
		b.modo = "persigue"; b.tm = randf_range(4, 7)
	b.tm -= dt
	var vel = 0.0
	match b.modo:
		"come":
			if b.tm <= 0.0:
				var r = randf()
				if r < 0.06 and h.tipo != "gallina":
					# cruza la vía al otro potrero
					var c = T.lado(h.k + randi_range(-6, 6), -h.lado * (9.0 + randf() * 8.0))
					b.tx = c.x; b.tz = c.y; b.modo = "camina"; b.tm = 30.0
				elif r < 0.5:
					b.tx = h.cx + randf_range(-6, 6); b.tz = h.cz + randf_range(-6, 6); b.modo = "camina"; b.tm = 12.0
				else: b.tm = randf_range(2, 7)
		"camina", "corre":
			vel = float(inf.paso) if b.modo == "camina" else float(inf.vcorre)
			var d = Vector2(b.tx - b.x, b.tz - b.z)
			if d.length() < 0.6 or b.tm <= 0.0: b.modo = "come"; b.tm = randf_range(2, 6); vel = 0.0
			else: b.rum = lerp_angle(b.rum, atan2(d.x, d.y), min(1.0, dt * 4.0))
		"persigue":
			var obj = Vector2(p.x + yo.v.x * 0.4, p.z + yo.v.z * 0.4) + Vector2(dx, dz).normalized() * 4.0
			var d = obj - Vector2(b.x, b.z)
			vel = min(float(inf.vcorre), d.length() * 2.0)
			b.rum = lerp_angle(b.rum, atan2(d.x, d.y), min(1.0, dt * 6.0))
			if b.tm <= 0.0 or dj > 45.0:
				b.tx = h.cx; b.tz = h.cz; b.modo = "camina"; b.tm = 40.0
	if b.modo == "corre": huyen += 1
	b.x += sin(b.rum) * vel * dt; b.z += cos(b.rum) * vel * dt
	# no se meten debajo del carro
	if dj < 2.2:
		var e = Vector2(dx, dz).normalized() * (2.2 - dj)
		b.x += e.x; b.z += e.y
	b.m.position = Vector3(b.x, M.altura(b.x, b.z), b.z)
	b.m.rotation.y = b.rum + PI   # los cuerpos miran hacia -Z
	if dj > 140.0 and Engine.get_process_frames() % 3 != 0: return
	if vel > 0.05:
		var corre = b.modo != "camina"
		var L: Array = h.cq.r if corre else h.cq.c
		var per = float(inf.corre[1] if corre else inf.camina[1])
		b.fase = fmod(b.fase + dt / max(0.2, per) * (vel / (float(inf.vcorre) if corre else float(inf.paso))), 1.0)
		b.m.mesh = L[int(b.fase * L.size()) % L.size()]
	else:
		b.m.mesh = h.cq.q1 if sin(t * 0.4 + b.sem * 9.0) > -0.3 else h.cq.q0

# ---------- ciclistas ----------
func _nueva_cicla(p: Vector3):
	var k = T._busca(p, 60.0, 260.0)
	if k < 0: return null
	var tv = T._t(k)
	if tv in ["trocha", "autopista"] or T.via[k * 6 + 1] > 330.0: return null
	var d = 1 if randf() < 0.5 else -1
	var o = {"m": _mi(), "r": randi() % bici.size(), "k": float(k), "d": d, "l": d * (6.0 if tv == "calle" else 3.3), "v": randf_range(4.0, 7.0), "f": randf()}
	o.m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return o

func _cicla(o: Dictionary, dt: float, yo: Coche) -> void:
	var p = yo.p
	var i = clamp(int(o.k), 0, T.N - 2); var u = o.k - i
	var a = T.lado(i, o.l); var b = T.lado(i + 1, o.l)
	var q = a.lerp(b, u)
	if Vector2(q.x - p.x, q.y - p.z).length() > 300.0 or o.k < 2 or o.k > T.N - 3:
		o.m.queue_free(); ciclas.erase(o); return
	# Frena si el carro está justo adelante en su carril.
	var v = o.v
	if Vector2(q.x - p.x, q.y - p.z).length() < 6.0: v = 1.0
	# En subida pedalea más despacio.
	var dy = T.via[(i + o.d) * 6 + 1] - T.via[i * 6 + 1]
	v *= clamp(1.0 - dy * o.d * 0.8, 0.45, 1.3)
	o.k += o.d * v * dt / T.DS
	var dir = (b - a) * o.d
	var y = M.altura(q.x, q.y)
	o.m.position = Vector3(q.x, y, q.y)
	var pend = atan2(M.altura(q.x - dir.normalized().x * 0.6, q.y - dir.normalized().y * 0.6) - M.altura(q.x + dir.normalized().x * 0.6, q.y + dir.normalized().y * 0.6), 1.2)
	o.m.rotation = Vector3(pend, atan2(-dir.x, -dir.y), 0)
	o.f += v * dt * 0.21
	var L: Array = bici[o.r]
	o.m.mesh = L[int(o.f * L.size()) % L.size()]
	o.x = q.x; o.z = q.y

# Animales y ciclas como obstáculos para la física del carro.
func circulos(p: Vector3) -> Array:
	var r = []
	for h in manadas:
		if Vector2(h.cx - p.x, h.cz - p.z).length() > 60.0: continue
		for b in h.bichos:
			if Vector2(b.x - p.x, b.z - p.z).length() < 12.0 and h.tipo != "gallina":
				r.append([b.x, b.z, float(h.cq.inf.R), null, null])
	for o in ciclas:
		if o.has("x") and Vector2(o.x - p.x, o.z - p.z).length() < 12.0: r.append([o.x, o.z, 0.45, null, null])
	return r
