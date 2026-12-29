# El regalo del cielo (port de cielo.js). Se dispara al coronar El Coloso, o pitando de noche en la plaza de
# San Arriero. Luces que cambian de figura, globos de papel y pólvora; dura poco más de un minuto.
class_name Sorpresa
extends Node3D

const N = 2400
const FORMA = {"sube": 0.0, "girasol": 6.0, "carro": 17.0, "letras": 37.0, "condor": 48.0, "fin": 66.0}
const COLOSO = Vector2(4150, -4450)
const PLAZA = Vector2(-987.83, 968.64)        # plaza de San Arriero en la ruta cordillera
const TIN = [Color(7, 4.6, 0.6), Color(7, 0.9, 0.5), Color(0.9, 2.2, 8), Color(1.2, 6, 1.4), Color(6, 1.2, 5), Color(7, 6, 5)]
const NP = 4000

var M: Node
var formas: Dictionary
var luces: MultiMeshInstance3D
var mat_l: ShaderMaterial
var img: Image
var tex: ImageTexture
var globos: MultiMeshInstance3D
var mat_g: ShaderMaterial
var chispas: MultiMeshInstance3D
var A := PackedFloat32Array(); var B := PackedFloat32Array(); var CA := PackedFloat32Array(); var CB := PackedFloat32Array()
var aR := PackedFloat32Array()
var t = -1.0
var fase = ""
var tm = 0.0
var dm = 1.0
var prox = 0.0
var espera = 0.0
var lejos = true
var cima_r = 1e9
var hac = Vector3.FORWARD
var der = Vector3.RIGHT
var cen = Vector3.ZERO
var piso = 0.0
var cola: Array = []
var hora_antes = ""
var g_uGb = 0.0; var g_uIn = 0.0; var g_uAb = 0.0
# chispas: posición, velocidad, vida, vida total, color, tamaño, freno, caída, empieza
var cp := PackedVector3Array(); var cv := PackedVector3Array(); var cvida := PackedFloat32Array(); var cmax := PackedFloat32Array()
var ccol := PackedColorArray(); var ctam := PackedFloat32Array(); var cfre := PackedFloat32Array(); var ccae := PackedFloat32Array(); var cini := PackedFloat32Array()
var cn = 0

func arma(mapa: Node) -> void:
	M = mapa
	formas = JSON.parse_string(FileAccess.get_file_as_string("res://seres/formas.json"))
	A.resize(N * 3); B.resize(N * 3); CA.resize(N * 3); CB.resize(N * 3)
	aR.resize(N)
	for i in N: aR[i] = randf()
	img = Image.create(N, 4, false, Image.FORMAT_RGBAF)
	tex = ImageTexture.create_from_image(img)
	var q = QuadMesh.new(); q.size = Vector2(1, 1)
	var mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q; mm.instance_count = N
	for i in N: mm.set_instance_transform(i, Transform3D.IDENTITY)
	mat_l = ShaderMaterial.new(); mat_l.shader = load("res://regalo_luces.gdshader"); mat_l.set_shader_parameter("datos", tex)
	luces = MultiMeshInstance3D.new(); luces.multimesh = mm; luces.material_override = mat_l
	luces.custom_aabb = AABB(Vector3(-200, -200, -200), Vector3(400, 400, 400)); luces.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(luces)
	# globos
	var cil = CylinderMesh.new(); cil.top_radius = 0.22; cil.bottom_radius = 0.42; cil.height = 1.3; cil.radial_segments = 10; cil.rings = 2
	var mg = MultiMesh.new(); mg.transform_format = MultiMesh.TRANSFORM_3D; mg.use_custom_data = true; mg.mesh = cil; mg.instance_count = 150
	for i in 150:
		var a = randf_range(-PI, PI); var r = 16.0 + 150.0 * sqrt(randf())
		mg.set_instance_transform(i, Transform3D.IDENTITY)
		mg.set_instance_custom_data(i, Color(cos(a) * r / 150.0, sin(a) * r / 150.0, randf(), randf()))
	mat_g = ShaderMaterial.new(); mat_g.shader = load("res://regalo_globos.gdshader")
	globos = MultiMeshInstance3D.new(); globos.multimesh = mg; globos.material_override = mat_g
	globos.custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 600, 800)); globos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(globos)
	# chispas
	var mc = MultiMesh.new(); mc.transform_format = MultiMesh.TRANSFORM_3D; mc.use_colors = true; mc.mesh = q; mc.instance_count = NP; mc.visible_instance_count = 0
	var mat_c = ShaderMaterial.new(); mat_c.shader = load("res://regalo_chispas.gdshader")
	chispas = MultiMeshInstance3D.new(); chispas.multimesh = mc; chispas.material_override = mat_c
	chispas.custom_aabb = AABB(Vector3(-1e4, -1e4, -1e4), Vector3(2e4, 2e4, 2e4)); chispas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(chispas)
	cp.resize(NP); cv.resize(NP); cvida.resize(NP); cmax.resize(NP); ctam.resize(NP); cfre.resize(NP); ccae.resize(NP); cini.resize(NP); ccol.resize(NP)
	visible = false
	# Qué tan cerca pasa la vía de la cima de El Coloso.
	for i in M.nvia: cima_r = min(cima_r, Vector2(M.via[i * 6] - COLOSO.x, M.via[i * 6 + 2] - COLOSO.y).length())

# ---------- figuras ----------
func _fija(nombre: String, P: PackedFloat32Array, C: PackedFloat32Array) -> void:
	var f = formas[nombre]
	for i in N * 3: P[i] = float(f.P[i]); C[i] = float(f.C[i])

func _carro(P: PackedFloat32Array, C: PackedFloat32Array) -> bool:
	# El carro que se esté manejando, sacado de su propio modelo: solo la piel de afuera.
	var modelo: Node3D = M.modelo
	var inv = modelo.global_transform.affine_inverse()
	var T: Array = []; var S = 0.0
	for mi in modelo.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null: continue
		var xf = inv * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var mat = mi.get_active_material(s)
			var col = Color(0.6, 0.6, 0.6)
			if mat is BaseMaterial3D:
				if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and mat.albedo_color.a < 0.9: continue
				col = mat.albedo_color
			var ar = mi.mesh.surface_get_arrays(s)
			var V: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var I = ar[Mesh.ARRAY_INDEX]
			var n = (I.size() if I != null and I.size() else V.size()) / 3
			var paso = max(1, ceili(n / 1500.0))
			var t3 = 0
			while t3 < n:
				var i0 = I[t3 * 3] if I != null and I.size() else t3 * 3
				var i1 = I[t3 * 3 + 1] if I != null and I.size() else t3 * 3 + 1
				var i2 = I[t3 * 3 + 2] if I != null and I.size() else t3 * 3 + 2
				var a = xf * V[i0]; var b = xf * V[i1]; var c = xf * V[i2]
				var ar2 = (b - a).cross(c - a).length() * paso
				if ar2 > 1e-7:
					S += ar2; T.append([S, a, b, c, col])
				t3 += paso
	if T.is_empty(): return false
	var L: Array = []
	for i in 12000:
		var s = randf() * S
		var lo = 0; var hi = T.size() - 1
		while lo < hi:
			var k = (lo + hi) >> 1
			if T[k][0] < s: lo = k + 1
			else: hi = k
		var tt = T[lo]; var p = randf(); var q = randf()
		if p + q > 1.0: p = 1.0 - p; q = 1.0 - q
		L.append([tt[1] * (1.0 - p - q) + tt[2] * p + tt[3] * q, tt[4]])
	var ok = {}; var cel = 0.055
	for e_s in [[0, 1], [0, -1], [1, 1], [2, 1], [2, -1]]:
		var G = {}; var e = e_s[0]; var sg = e_s[1]; var pa = (e + 1) % 3; var qa = (e + 2) % 3
		for i in L.size():
			var v: Vector3 = L[i][0]
			var k = Vector2i(floori(v[pa] / cel), floori(v[qa] / cel))
			if not G.has(k) or v[e] * sg > L[G[k]][0][e] * sg: G[k] = i
		for i in G.values(): ok[i] = true
	var R = ok.keys(); R.shuffle()
	var lo3 = Vector3(9, 9, 9); var hi3 = Vector3(-9, -9, -9)
	for i in R: lo3 = lo3.min(L[i][0]); hi3 = hi3.max(L[i][0])
	var e2 = 78.0 / max(2.0, hi3.z - lo3.z, (hi3.y - lo3.y) * 1.9)
	var mid = (lo3 + hi3) * 0.5
	for i in N:
		var l = L[R[i % R.size()]]
		var p3: Vector3 = (l[0] - mid) * e2
		P[i * 3] = p3.x; P[i * 3 + 1] = p3.y; P[i * 3 + 2] = p3.z
		var c: Color = l[1]
		var r = sqrt(max(0.0, c.r)); var g = sqrt(max(0.0, c.g)); var b2 = sqrt(max(0.0, c.b))
		var mx = max(r, g, b2, 0.02); var kk = clamp(mx * 1.5, 0.34, 1.25) / mx; var gr = (r + g + b2) / 3.0
		C[i * 3] = max(0.02, gr + (r - gr) * 1.6) * kk * 0.62; C[i * 3 + 1] = max(0.02, gr + (g - gr) * 1.6) * kk * 0.62; C[i * 3 + 2] = max(0.02, gr + (b2 - gr) * 1.6) * kk * 0.62
	return true

func _forma_carro(P: PackedFloat32Array, C: PackedFloat32Array) -> void:
	if not _carro(P, C): _fija("girasol", P, C)

func _sube_tex() -> void:
	for i in N:
		img.set_pixel(i, 0, Color(A[i * 3], A[i * 3 + 1], A[i * 3 + 2], aR[i]))
		img.set_pixel(i, 1, Color(B[i * 3], B[i * 3 + 1], B[i * 3 + 2], 0))
		img.set_pixel(i, 2, Color(CA[i * 3], CA[i * 3 + 1], CA[i * 3 + 2], 0))
		img.set_pixel(i, 3, Color(CB[i * 3], CB[i * 3 + 1], CB[i * 3 + 2], 0))
	tex.update(img)

# Pasa de la figura actual a la siguiente.
func _a2(f: Callable, dur: float, ga: float, inc: float, alas: float) -> void:
	A = B.duplicate(); CA = CB.duplicate()
	mat_l.set_shader_parameter("uGa", g_uGb); mat_l.set_shader_parameter("uAa", g_uAb)
	var uin = Vector2(g_uIn, inc)
	f.call(B, CB)
	g_uGb = ga; g_uIn = inc; g_uAb = alas
	mat_l.set_shader_parameter("uGb", ga); mat_l.set_shader_parameter("uIn", uin); mat_l.set_shader_parameter("uAb", alas)
	tm = 0.0; dm = dur
	_sube_tex()

# ---------- pólvora ----------
func _suelta(p: Vector3, v: Vector3, vida: float, col: Color, tam: float, freno: float, cae: float, despues: float = 0.0) -> void:
	var i = cn % NP; cn += 1
	cp[i] = p; cv[i] = v; cvida[i] = vida; cmax[i] = vida; ccol[i] = col; ctam[i] = tam; cfre[i] = freno; ccae[i] = cae; cini[i] = t + despues

func _revienta(p: Vector3, f: float) -> void:
	var n = int(60 + 80 * f)
	var c: Color = TIN[randi() % TIN.size()]
	var c2: Color = TIN[randi() % TIN.size()] if randf() < 0.4 else c
	var tipo = randf(); var v = (26.0 + 20.0 * randf()) * (0.7 + 0.5 * f); var sauce = tipo > 0.75
	_suelta(p, Vector3.ZERO, 0.25, Color(9, 8, 7), 9.0, 0.0, 0.0)
	for i in n:
		var d: Vector3
		if tipo < 0.18:
			var q = float(i) / n * TAU; d = der * cos(q); d.y += sin(q)
		else: d = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		d *= v * (1.0 if tipo < 0.18 else randf_range(0.86, 1.05))
		if sauce: _suelta(p, d, randf_range(2.6, 3.6), Color(6, 3.4, 0.9), 1.25, 0.4, 5.5)
		else: _suelta(p, d, randf_range(1.5, 2.3), c if i % 2 else c2, 1.25, 0.4, 3.0)
	var dist = p.distance_to(M.cam.global_position)
	_polvora(dist, f)

func _polvora(d: float, f: float) -> void:
	var v = clamp(170.0 / max(60.0, d), 0.25, 1.3) * (0.5 + 0.5 * f)
	var r = 0.42 + randf() * 0.16
	get_tree().create_timer(d / 343.0).timeout.connect(func():
		M.son.toca("res://son/polvora.wav", v, r)
		get_tree().create_timer(0.42 + randf() * 0.3).timeout.connect(func(): M.son.toca("res://son/polvora.wav", v * 0.28, r * 0.8)))

func _cohete(f: float, lat: float, alto: float) -> void:
	var x = cen.x + der.x * lat + hac.x * randf_range(-30, 30); var z = cen.z + der.z * lat + hac.z * randf_range(-30, 30)
	var y = piso + alto; var T = 1.25
	for i in 26:
		var k = i / 26.0; var e = 1.0 - (1.0 - k) * (1.0 - k)
		_suelta(Vector3(x + randf_range(-0.25, 0.25), piso + alto * e, z + randf_range(-0.25, 0.25)), Vector3(randf_range(-0.5, 0.5), -2, randf_range(-0.5, 0.5)), 0.5, Color(5, 2.8, 0.9), 0.34, 0.08, 2.0, k * T)
	cola.append([t + T, Vector3(x, y, z), f])

func _chispas(dt: float) -> void:
	var mc = chispas.multimesh
	var buf = PackedFloat32Array(); buf.resize(NP * 16)
	var w = 0
	for i in min(cn, NP):
		if cvida[i] <= 0.0 or t < cini[i]: continue
		cvida[i] -= dt
		if cvida[i] <= 0.0: continue
		cv[i] *= exp(-cfre[i] * dt); cv[i].y -= ccae[i] * dt
		cp[i] += cv[i] * dt
		var k = cvida[i] / cmax[i]
		var s = ctam[i] * (0.4 + 0.6 * k)
		var o = w * 16; var p = cp[i]; var c = ccol[i]
		buf[o] = s; buf[o + 1] = 0; buf[o + 2] = 0; buf[o + 3] = p.x
		buf[o + 4] = 0; buf[o + 5] = s; buf[o + 6] = 0; buf[o + 7] = p.y
		buf[o + 8] = 0; buf[o + 9] = 0; buf[o + 10] = s; buf[o + 11] = p.z
		buf[o + 12] = c.r; buf[o + 13] = c.g; buf[o + 14] = c.b; buf[o + 15] = k * k
		w += 1
	mc.buffer = buf
	mc.visible_instance_count = w

# ---------- el show ----------
func empieza(alta: bool) -> void:
	if t >= 0.0: return
	var c: Coche = M.coche
	var f = c.q * Vector3(0, 0, -1); f.y = 0
	hac = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	der = Vector3(-hac.z, 0, hac.x)
	var p: Vector3 = c.p
	cen = p + hac * 165.0
	piso = max(p.y - 12.0, M.altura(cen.x, cen.z))
	cen.y = max(p.y + (41.0 if alta else 32.0), M.altura(cen.x, cen.z) + 30.0)
	luces.position = cen; luces.rotation = Vector3(0, atan2(-hac.x, -hac.z), 0); luces.scale = Vector3.ONE * (1.0 if alta else 0.72)
	globos.position = p
	cola = []; t = 0.0; fase = "sube"; prox = 9.0; espera = 150.0
	cn = 0
	cvida.fill(0.0)
	_fija("nube", B, CB)
	for i in N: B[i * 3 + 1] = -60.0 - randf() * 30.0
	g_uGb = 0.0; g_uIn = 0.0; g_uAb = 0.0
	_a2(func(P, C): _fija("nube", P, C), 6.0, 0, 0, 0)
	visible = true
	hora_antes = ""
	if alta and M.clima.hora != "noche": hora_antes = M.clima.hora; M.clima.poner("noche")

func para() -> void:
	if t < 0.0: return
	t = -1.0; visible = false
	if hora_antes != "" and M.clima.hora == "noche": M.clima.poner(hora_antes)
	hora_antes = ""

func paso(dt: float, pito: bool) -> void:
	espera = max(0.0, espera - dt)
	var p: Vector3 = M.coche.p
	if t < 0.0:
		var d = Vector2(p.x - COLOSO.x, p.z - COLOSO.y).length()
		if d > 420.0: lejos = true
		var cima = d < cima_r + 22.0 and lejos
		var plaza = pito and M.clima.hora == "noche" and espera <= 0.0 and Vector2(p.x - PLAZA.x, p.z - PLAZA.y).length() < 190.0
		if cima or plaza:
			if cima: lejos = false
			empieza(cima)
		return
	if Vector2(p.x - globos.position.x, p.z - globos.position.z).length() > 700.0: para(); return
	t += dt; tm += dt
	var sale = clamp((FORMA.fin + 6.0 - t) / 5.0, 0.0, 1.0)
	mat_l.set_shader_parameter("uT", t); mat_l.set_shader_parameter("uM", min(1.0, tm / dm)); mat_l.set_shader_parameter("uV", min(1.0, t / 2.0) * sale)
	mat_g.set_shader_parameter("uT", t); mat_g.set_shader_parameter("uV", clamp((FORMA.fin + 8.0 - t) / 8.0, 0.0, 1.0))
	if fase == "sube" and t > FORMA.girasol: fase = "girasol"; _a2(func(P, C): _fija("girasol", P, C), 3.6, 0, 0, 0)
	if fase == "girasol" and t > FORMA.carro:
		fase = "carro"; _a2(_forma_carro, 3.8, 0.75, 0.13, 0)
	if fase == "carro" and t > FORMA.letras: fase = "letras"; _a2(func(P, C): _fija("letras", P, C), 3.4, 0, 0, 0)
	if fase == "letras" and t > FORMA.condor: fase = "condor"; _a2(func(P, C): _fija("condor", P, C), 3.6, 0.30, -0.95, 1)
	if fase == "carro": g_uGb += dt * 0.42; mat_l.set_shader_parameter("uGb", g_uGb)
	if fase == "condor":
		var k = max(0.0, t - FORMA.condor - 4.0)
		luces.position.y = cen.y + 6.0 * min(1.0, k / 4.0) + k * k * 0.16
		luces.position += der * dt * min(5.0, k * 0.6)
	if fase == "girasol": luces.rotation.z -= dt * 0.16
	else: luces.rotation.z *= exp(-dt * 1.6)
	if t > prox and t < FORMA.fin:
		var fi = t > 52.0
		_cohete(randf_range(0.7, 1.0) if fi else 0.5, randf_range(-95, 95) if fi else (-1.0 if randf() < 0.5 else 1.0) * randf_range(48, 92), randf_range(58, 96))
		prox = t + (randf_range(0.22, 0.55) if fi else randf_range(1.6, 3.4))
	for i in range(cola.size() - 1, -1, -1):
		if t >= cola[i][0]:
			var q = cola[i]; cola.remove_at(i); _revienta(q[1], q[2])
	_chispas(dt)
	if t > FORMA.fin + 8.0: para()
