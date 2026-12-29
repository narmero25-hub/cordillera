# Física de un carro de Cordillera, pasada tal cual desde coche.js: motor con curva de par, caja, llantas con deslizamiento
# y suspensión en cada rueda. Unidades reales (N, kg, m). Corre a 480 pasos por segundo, como en el juego original.
class_name Coche
extends RefCounted

const PASO := 1.0 / 480.0
const G := 9.81
const MANEJOS := {
	"carretera": {"resp": 6.0, "cola": 0.02, "suelta": 0.06, "linea": 5.0, "asis": 4.6, "pega": 0.38, "mu": 1.18, "muT": 1.0, "forma": 1.40, "tras": 1.05, "contra": 0.10, "vol": 1.0, "velD": 27.0, "par": 1.34, "tc": 1.0, "dur": 0.92, "bar": 0.62, "firme": 1.0, "guin": 0.25, "mano": 1.0, "empuje": 0.0},
	"rally": {"resp": 5.4, "cola": 0.15, "suelta": 0.20, "linea": 3.0, "asis": 4.2, "pega": 0.25, "mu": 1.10, "muT": 1.24, "forma": 1.30, "tras": 0.90, "contra": 0.45, "vol": 1.15, "velD": 28.0, "par": 1.36, "tc": 0.0, "dur": 1.08, "bar": 1.0, "firme": 1.0, "guin": 0.6, "mano": 1.0, "empuje": 1.6},
	"offroad": {"resp": 4.4, "cola": 0.11, "suelta": 0.17, "linea": 1.5, "asis": 3.2, "pega": 0.18, "mu": 1.0, "muT": 1.03, "forma": 1.34, "tras": 0.95, "contra": 0.0, "vol": 1.0, "velD": 24.0, "par": 1.22, "tc": 1.0, "dur": 1.0, "bar": 1.0, "firme": 0.0, "guin": 0.0, "mano": 1.0, "empuje": 0.0},
	"drift": {"resp": 14.0, "cola": 0.10, "suelta": 0.10, "linea": 2.5, "asis": 4.0, "pega": 0.12, "mu": 1.04, "muT": 1.0, "forma": 1.20, "tras": 0.72, "contra": 0.92, "vol": 1.40, "velD": 13.0, "par": 1.68, "tc": 0.0, "dur": 1.10, "bar": 1.0, "firme": 1.0, "guin": 1.2, "mano": 0.8, "empuje": 5.2, "trac": [0, 1]},
}

var e: Dictionary
var mundo: Object
var manejo = "auto"
var modo = "offroad"
var via2 = ""
var mj: Dictionary
var p = Vector3.ZERO
var v = Vector3.ZERO
var w = Vector3.ZERO
var q = Quaternion.IDENTITY
var qi = Quaternion.IDENTITY
var prev_p = Vector3.ZERO
var prev_q = Quaternion.IDENTITY
var R: Array = []
var kg = 0.0
var bajo = false
var bajoA = false
var tBajo = 0.0
var dir = 0.0
var rpm = 0.0
var marcha = 1
var tCambio = 0.0
var auto = true
var resto = 0.0
var golpe = 0.0
var toque = 0.0
var roce = 0.0
var bajos = 0.0
var carga = 0.0
var gas = 0.0
var freno = 0.0
var volcado = 0.0
var gLat = 0.0
var gLon = 0.0
var beta = 0.0
var giroS = 0.0
var der = 0.0
var ladoD = 0
var pideD = 0.0
var colaD = 0.0
var bS = 0.0
var bV = 0.0
var aS = 0.0
var sD = 0.0
var tD = 0.0
var bM = 0.0
var bO = 0.0
var sost = false
var jala = false
var velAbs = 0.0
var alto = 0.0
var lodo = 0.0
var loma = 0.0
var tSube = 0.0
var tAlto = 9.0
var z0b = 0.0
var z1b = 0.0
var xW = 0.0
var turbo = 1.0
var turbando = 0.0

func _init(esp: Dictionary, m: Object) -> void:
	mundo = m
	mj = MANEJOS.offroad.duplicate()
	pone(esp)

func lim(x: float, a: float, b: float) -> float:
	return min(b, max(a, x))

func f(k: String, d: float = 0.0) -> float:
	var x = e.get(k)
	return float(x) if x != null and x is float or x is int else d

func masa_total() -> float:
	return float(e.masa) + kg

func cargado() -> float:
	var r = kg / float(e.masa)
	return 1.6 * r / (1.0 + 0.6 * r)

func lento() -> float:
	return lim(pow(1200.0 / float(e.masa), 0.55), 0.55, 1.08) / (1.0 + 0.95 * cargado())

func pone(esp: Dictionary) -> void:
	e = esp
	kg = 0.0
	R = []
	for i in 4:
		R.append({"x": (1.0 if i % 2 else -1.0) * float(e.ancho), "z": float(e.ejes[i >> 1]), "eje": i >> 1, "co": 0.0, "w": 0.0, "giro": 0.0, "y": 0.0, "toca": false, "N": 0.0, "desl": 0.0, "lat": 0.0, "piso": {"mu": 1.0, "tipo": "asfalto", "rueda": 0.012, "blando": false, "hondo": 0.0, "rally": false, "m": 0.0}, "pt": Vector3.ZERO, "alt": 0.0, "cv": 0.0, "cM": 0.0, "cR": 0.0, "tp": 0.0, "hun": 0.0})
	bajo = false; dir = 0.0; rpm = float(e.ralenti); marcha = 1; tCambio = 0.0; auto = true; resto = 0.0
	golpe = 0.0; roce = 0.0; carga = 0.0; gas = 0.0; freno = 0.0; volcado = 0.0; gLat = 0.0; gLon = 0.0
	z0b = 1e9; z1b = -1e9; xW = -1e9
	for c in e.caja:
		z0b = min(z0b, float(c[2])); z1b = max(z1b, float(c[2])); xW = max(xW, float(c[0]))

func poner(x: float, z: float, rumbo_: float) -> void:
	var s = sin(rumbo_); var c = cos(rumbo_)
	var H = func(l: float, d: float) -> float: return mundo.altura(x + c * l - s * d, z - s * l - c * d)
	var L = 1.2; var W = 0.7
	var hw: float = H.call(W, 0.0) - H.call(-W, 0.0); var hl: float = H.call(0.0, L) - H.call(0.0, -L)
	var nu = Vector3(-hw / (2.0 * W) * c + hl / (2.0 * L) * s, 1.0, hw / (2.0 * W) * s + hl / (2.0 * L) * c).normalized()
	q = Quaternion(Vector3.UP, nu) * Quaternion(Vector3.UP, rumbo_)
	p = Vector3(x, (H.call(0.0, L) + H.call(0.0, -L) + H.call(W, 0.0) + H.call(-W, 0.0)) / 4.0 + (float(e.cdm) + 0.05) / max(0.7, nu.y), z)
	v = Vector3.ZERO; w = Vector3.ZERO
	for k in R: k.w = 0.0; k.co = 0.0
	marcha = 1; rpm = float(e.ralenti)
	volcado = 0.0; dir = 0.0; giroS = 0.0; resto = 0.0; der = 0.0; ladoD = 0; pideD = 0.0; colaD = 0.0
	bS = 0.0; bV = 0.0; aS = 0.0; sD = 0.0; tD = 0.0; bM = 0.0; bO = 0.0
	prev_p = p; prev_q = q

func velocidad() -> float:
	return v.dot(q * Vector3(0, 0, -1))

func rumbo() -> float:
	var b = q * Vector3(0, 0, -1)
	return atan2(-b.x, -b.z)

func par(r: float) -> float:
	var c: Array = e.par
	if r <= float(c[0][0]): return float(c[0][1])
	for i in range(1, c.size()):
		if r < float(c[i][0]):
			var x = float(c[i - 1][0]); var y = float(c[i - 1][1]); var u = float(c[i][0]); var vv = float(c[i][1])
			return y + (vv - y) * (r - x) / (u - x)
	return 0.0

func relacion(m: int = -99) -> float:
	if m == -99: m = marcha
	var b = f("reductora", 1.0) if bajo else 1.0
	if b == 0.0: b = 1.0
	var r = 0.0
	if m < 0: r = -float(e.atras) * float(e.final)
	elif m > 0: r = float(e.marchas[m - 1]) * float(e.final)
	return r * b

func cambia(d: int) -> bool:
	var m = int(clamp(marcha + d, -1, e.marchas.size()))
	if m == marcha or tCambio > 0.0: return false
	marcha = m if m != 0 else d
	tCambio = 0.2
	return true

func ajusta(dt: float) -> void:
	var k = manejo
	if k == "auto":
		var n = 0; var r = false
		for x in R:
			if x.toca and x.piso.tipo == "asfalto": n += 1
			if x.piso.get("rally", false): r = true
		if n > 2: k = "carretera"
		elif r: k = "rally"
		elif n > 0: k = via2 if via2 != "" else "offroad"
		else: k = "offroad"
		via2 = k
		if k != "offroad" and colaD > 0.0: k = "drift"
	elif k != "offroad" and colaD > 0.0: k = "drift"
	modo = k
	var M: Dictionary = MANEJOS.get(k, MANEJOS.offroad)
	var qq: float = min(1.0, dt * 4.0)
	for j in M:
		if M[j] is float: mj[j] = float(mj.get(j, M[j])) + (float(M[j]) - float(mj.get(j, M[j]))) * qq
	mj["trac"] = M.get("trac")

func avanza(dt: float, c: Dictionary) -> void:
	ajusta(dt)
	golpe = 0.0; toque = 0.0; roce = 0.0; bajos = 0.0
	for k in R: k.cM = 0.0; k.cR = 0.0; k.tp = 0.0
	resto += min(dt, 0.08)
	var v0 = v; var t = 0.0
	while resto >= PASO:
		resto -= PASO; t += PASO; prev_p = p; prev_q = q
		paso(PASO, c)
	if t > 0.0:
		var dv = (v - v0) / t / G
		var k: float = min(1.0, dt * 10.0)
		gLat += (dv.dot(q * Vector3(1, 0, 0)) - gLat) * k
		gLon += (dv.dot(q * Vector3(0, 0, -1)) - gLon) * k

func fuerza(P: Vector3, Rr: Vector3, h: float) -> void:
	v += P * (h / masa_total())
	var r = qi * Rr.cross(P)
	var i: Array = e.inercia; var c = kg * 1.6
	r = Vector3(r.x / (float(i[0]) + c), r.y / (float(i[1]) + c), r.z / (float(i[2]) + kg * 0.25))
	w += (q * r) * h

func paso(h: float, c: Dictionary) -> void:
	var trac: Array = mj.trac if mj.get("trac") != null else e.trac
	qi = q.inverse()
	var x0 = q * Vector3(1, 0, 0); var y0 = q * Vector3(0, 1, 0); var z0 = q * Vector3(0, 0, -1)
	var ade = v.dot(z0); var va: float = abs(ade)
	var Mt = masa_total(); var cg = cargado(); var len_ = lento()
	var c_mano: bool = c.mano
	# Pedales: en automático, el freno mete la reversa cuando el carro ya está quieto.
	var g_: float = c.gas; var fr: float = c.freno
	if auto:
		if marcha > 0 and ade < 0.6 and fr > 0.1 and g_ < 0.05: marcha = -1
		elif marcha < 0 and ade > -0.8 and g_ > 0.05: marcha = 1
		if marcha < 0: var tt = g_; g_ = fr; fr = tt
		# Sostén en subida: con gas no se va para atrás, y suelto en una loma se queda quieto.
		if f("reductora") > 0.0:
			if not bajo and g_ > 0.4 and ade < 3.0 and z0.y > 0.27 and R[0].piso.tipo != "asfalto":
				tBajo += h
				if tBajo > 0.35: bajo = true; bajoA = true
			else:
				tBajo = 0.0
				if bajoA and (z0.y < 0.12 or not bajo): bajo = false; bajoA = false
		jala = c.get("jala", false)
		sost = not jala and not c_mano and marcha > 0 and g_ > 0.03 and ade < 1.5 and abs(v.dot(x0)) < 3.0 and z0.y > 0.05
		if not c_mano and g_ < 0.03 and fr < 0.05 and va < 0.7 and abs(z0.y) > 0.05: fr = 0.55
	gas += lim(g_ - gas, -7.0 * h, 3.6 * h); freno += lim(fr - freno, -8.0 * h, 4.6 * h)
	var lat = v.dot(x0)
	var be = atan2(lat, max(2.0, va)) if va > 3.0 else 0.0
	beta = be
	var gm = float(e.volante) * max(1.0, float(mj.vol))
	velAbs = va; alto = lim((float(e.cdm) - 0.60) / 0.12, 0.0, 1.0)
	lodo += ((1.0 if R[0].toca and R[0].piso.tipo == "barro" else 0.0) - lodo) * min(1.0, h * 5.0)
	var cgiro: float = c.giro
	var k1 = 1.0 if ladoD else (1.0 - 0.42 * lodo) / (1.0 + (0.55 if abs(cgiro) > abs(giroS) and cgiro * giroS >= 0.0 else 0.05) * pow(va / 34.0, 2))
	giroS += (cgiro - giroS) * min(1.0, float(mj.resp) * k1 * (1.0 if ladoD or modo == "drift" else len_) * h * (1.5 if abs(cgiro) < abs(giroS) else 1.0))
	var Lw = float(e.ejes[1]) - float(e.ejes[0])
	if Lw == 0.0: Lw = 2.5
	var topeY = (1.0 - 0.20 * min(1.3, cg)) * (float(R[0].piso.mu) + float(R[3].piso.mu)) / 2.0 * min(1.12, float(e.mu)) * (0.96 - min(0.34, max(0.0, float(e.cdm) - 0.55) * 0.85)) * (float(mj.mu) if R[0].piso.tipo == "asfalto" else float(mj.muT)) * G * (1.0 + float(mj.pega) * min(1.0, va / 45.0)) / max(4.0, va)
	var maxT: float = min(float(e.volante) * float(mj.vol) / (1.0 + pow(va / float(mj.velD), 1.35)), 9.0 if ladoD or va < 5.0 else atan(Lw * topeY / va) + 0.10)
	var meta = lim((giroS * maxT + (be * float(mj.contra) * min(1.0, abs(be) * 5.0) if ade > 3.0 else 0.0)) * (1.0 - der) + (be * 0.92 + sD * 0.16) * der, -gm, gm)
	var fc = 1.0 + min(1.0, cg * 1.5) * (min(1.0 + max(0.0, -z0.y) * 2.6, float(e.masa) * 8.2 * float(e.radio) / (2.0 * (float(e.freno[0]) + float(e.freno[1]))) * (1.0 + max(0.0, -z0.y) * 1.2 * (1.0 + kg / float(e.masa)))) - 1.0)
	var tm = f("timon", 2.6) / (1.0 + 0.5 * cg) * (1.0 + float(mj.contra) * 1.6) * h
	var tocanA: bool = R[0].toca or R[1].toca or R[2].toca or R[3].toca
	if float(mj.guin) > 0.0 and der < 0.05 and tocanA and va > 4.0:
		var yw = w.dot(y0); var ex: float = max(0.0, abs(be) - 0.55)
		if ex > 0.0 and sign(yw) == sign(be): w += y0 * (-yw * min(1.0, ex * 14.0 * float(mj.guin) * h))
	dir += lim(meta - dir, -tm, tm)
	# Motor
	var nT = (2 if float(trac[0]) > 0.0 else 0) + (2 if float(trac[1]) > 0.0 else 0)
	var wT = 0.0
	for k in R:
		if float(trac[k.eje]) > 0.0: wT += float(k.w) / nT
	var rel = relacion(); var rR: float = abs(wT * rel) * 9.549
	tCambio = max(0.0, tCambio - h)
	var emb = tCambio > 0.0
	var corte = float(e.corte); var ralenti = float(e.ralenti)
	var lanza: float = min(corte * 0.52, ralenti + gas * corte * 0.44)
	var obj: float = max(ralenti, min(rR, corte)) if emb else max(lanza if abs(marcha) == 1 else ralenti, rR)
	rpm += (min(obj, corte + 120.0) - rpm) * min(1.0, h * (16.0 if emb else 26.0))
	var T = 0.0 if emb else par(rpm) * float(mj.par) * gas - pow(1.0 - gas, 2) * (12.0 + rpm * 0.0062) * (1.0 if rR > ralenti * 0.9 else 0.0)
	if rR > corte: T = -25.0
	carga = gas
	# Subida: lo que pide la loma y lo que da cada cambio.
	loma += (z0.y - loma) * min(1.0, h * 5.0); tSube = max(0.0, tSube - h); tAlto += h
	var radio = float(e.radio)
	var pide = Mt * G * (loma + 0.035) + float(e.aire) * ade * ade
	var rv: float = min(rR, abs(ade / radio * rel) * 9.549 * 1.08)
	var queda: float = max(0.0, 1.0 - G * max(0.0, loma) * 0.32 / max(0.5, ade))
	var nm: int = e.marchas.size()
	var cuesta = auto and marcha > 0 and loma > 0.05
	var puede = not cuesta or marcha >= nm
	if not puede and tSube <= 0.0 and queda > 0.82:
		var qm = float(e.marchas[marcha]) / float(e.marchas[marcha - 1])
		puede = par(max(ralenti, rv * qm * queda)) * float(mj.par) * gas * abs(rel) * qm / radio > pide * 1.12
	if cuesta and not puede and T > 0.0: T *= lim((0.972 - rR / corte) / 0.03, 0.0, 1.0)
	if auto and marcha > 0 and not emb:
		var sube = corte * (0.50 + 0.44 * gas)
		if rpm > sube and rR > sube * 0.96 and ade * 1.7 > abs(float(R[2].w) * radio) and marcha < nm and puede:
			if cambia(1): tAlto = 0.0
		elif marcha > 1:
			var mm = rR * float(e.marchas[marcha - 2]) / float(e.marchas[marcha - 1])
			if mm < corte * (0.34 + 0.40 * gas) and cambia(-1): tSube = (6.0 if tAlto < 4.0 else 1.5) if cuesta else 0.0
	var vx0 = v.x; var vz0 = v.z
	v.y -= G * h
	var tocan = 0
	var D: Array = e.caida if e.has("caida") else [float(e.libre) * 0.3, float(e.libre) * 0.3]
	var Nk = [0.0, 0.0, 0.0, 0.0]
	var cdm = float(e.cdm)
	# altura de cada rueda
	for k in R:
		var a = x0 * float(k.x) - z0 * float(k.z)
		var alt: float = mundo.altura(p.x + a.x, p.z + a.z) + mundo.hueco(p.x + a.x, p.z + a.z, k.piso.tipo)
		if k.piso.blando: alt -= float(k.hun) * (0.12 + 0.26 * float(k.piso.hondo))
		var d: float = (p.y + a.y - alt) / max(0.3, y0.y)
		k.alt = alt
		var co = lim(cdm + float(D[k.eje]) - d, 0.0, 1.0)
		k.cv = (co - float(k.co)) / h; k.co = co
		k.cM = max(float(k.cM), float(k.cv)); k.cR = max(float(k.cR), -float(k.cv))
		k.toca = co > 0.0 and y0.y > 0.2
		k.y = -(min(d, cdm + float(D[k.eje])) - radio)
	var durF = float(mj.dur) + ((1.08 - float(mj.dur)) * alto if float(mj.firme) > 0.0 else 0.0)
	var barF = float(mj.bar) + ((0.9 - float(mj.bar)) * alto if float(mj.firme) > 0.0 else 0.0)
	for i in 4:
		var k: Dictionary = R[i]
		if not k.toca: k.N = 0.0; continue
		var j: int = k.eje; var ot: Dictionary = R[i ^ 1]
		var est = float(e.masa) * G / 4.0 / float(e.k[j]); var est2 = est / durF
		var ay = 1.0 + max(0.0, kg / float(e.masa) - 0.45) * 1.15
		var Dj = float(D[j]); var co = float(k.co); var cv = float(k.cv)
		var N = float(e.k[j]) * durF * (co + est2 - Dj - f("baja") + (ay - 1.0) * max(0.0, co - Dj - 0.03)) + lim(cv, -5.0, 5.0) * (float(e.comp[j]) if cv > 0.0 else float(e.reb[j])) * durF * pow(ay, 0.3) + (co - float(ot.co)) * float(e.barra[j]) * barF * (1.0 - 0.5 * min(1.0, cg))
		var m = co - Dj - float(e.tope) * 0.62
		if m > 0.0:
			k.tp = max(float(k.tp), cv + m * 4.0)
			N += (m * m * 1500000.0 + m * 45000.0 + max(0.0, cv) * 1800.0) * f("dura", 1.0)
		Nk[i] = max(0.0, min(N, Mt * 26.0))
	var taco = f("taco", 1.0)
	for i in 4:
		var k: Dictionary = R[i]
		var ej = float(trac[k.eje])
		var I = f("giroR", 1.1) + (0.16 * rel * rel / nT if ej > 0.0 and not emb else 0.0)
		var Tm = T * rel * 0.9 * ej / 2.0 if ej > 0.0 and rel != 0.0 else 0.0
		var N: float = Nk[i]; k.N = N
		var mano: bool = c_mano and k.eje == 1
		var Tf = freno * float(e.freno[k.eje]) * (1.0 if sost or va < 1.5 else fc) + (2600.0 * float(mj.mano) * f("dura", 1.0) if mano else 0.0)
		if not k.toca or N < 1.0:
			k.w += Tm / I * h; k.w -= lim(k.w, -Tf / I * h, Tf / I * h); k.w = lim(k.w, -260.0, 260.0); k.giro += k.w * h; k.desl = 0.0
			continue
		tocan += 1
		var u = 0.3
		var wx = p.x + x0.x * float(k.x) - z0.x * float(k.z); var wz = p.z + x0.z * float(k.x) - z0.z * float(k.z)
		var n = Vector3(mundo.altura(wx - u, wz) - float(k.alt), u, mundo.altura(wx, wz - u) - float(k.alt)).normalized()
		if n.y < 0.5: n = Vector3.UP
		var a = x0 * float(k.x) - z0 * float(k.z) + y0 * (float(k.y) - radio)
		k.pt = p + a
		var gg = 0.0 if k.eje else dir
		var ff = z0 * cos(gg) + x0 * sin(gg)
		ff = (ff - n * ff.dot(n)).normalized()
		var s = ff.cross(n).normalized()
		var Mv = w.cross(a) + v
		var vx = Mv.dot(ff); var vy = Mv.dot(s)
		var P: Dictionary = mundo.agarre(k.pt.x, k.pt.z); k.piso = P
		var asf: bool = P.tipo == "asfalto"
		var blando: bool = P.blando
		var hondo: float = P.hondo
		var kp = 1.0
		if asf: kp = f("liso", 1.0)
		elif f("muerde") > 0.0 and (blando or P.tipo == "barro"): kp = f("muerde")
		var Dg = float(P.mu) * float(e.mu) * (float(mj.mu) if asf else float(mj.muT)) * (0.35 + 0.65 * float(mj.tras) if k.eje else 1.0) * (taco if blando else 1.0) * kp * (1.18 if bajo and f("reductora") > 0.0 and not asf else 1.0) * (1.0 - 0.18 * float(k.hun)) * N * (1.08 - 0.08 * N / (Mt * G / 4.0)) * (1.0 + float(mj.pega) * min(1.0, va / 45.0))
		var base: float = max(abs(vx), 2.6)
		# Llanta: deslizamiento combinado a lo largo y de lado.
		var sx = (float(k.w) * radio - vx) / base * 11.0
		var sy = -vy / base * (6.0 if mano else 9.5) * (1.12 * float(mj.tras) if k.eje else 1.0) * (0.62 if P.tipo == "barro" else (0.75 if P.tipo == "arena" else 1.0))
		var m = sqrt(sx * sx + sy * sy) + 1e-6
		var Q = Dg * sin(float(mj.forma) * atan(m))
		var Fx = Q * sx / m; var Fy = Q * sy / m
		var dF = Dg * float(mj.forma) * 11.0 * radio / base / (1.0 + m * m)
		if not mano and freno > 0.0 and sx < -1.8 and va > 3.0: Tf *= 0.25
		if float(mj.tc) > 0.5 and c.get("ayuda", true) and Tm != 0.0 and sx * sign(rel) > 1.9: Tm *= 0.35
		var hd = 0.0
		if blando and float(k.desl) > 1.2 and va < 5.0: hd = 0.30
		else: hd = lim(((0.30 + hondo * lim(0.18 + 0.30 * cg + 0.05 * (float(e.masa) / 1500.0 - 1.0), 0.1, 0.62) if P.tipo == "barro" and blando else 0.0) - float(k.hun)) * 6.0, -0.45 - va * 0.10, 0.9)
		k.hun = lim(float(k.hun) - (0.9 * h if jala else 0.0) + hd * h, 0.0, 0.9 if f("reductora") > 0.0 else 0.55)
		var res = float(P.rueda) * (1.0 + (1.1 + 0.55 * hondo) * float(k.hun) * (0.5 if bajo else 1.0)) / (taco if blando else 1.0) * N * radio * sign(float(k.w)) * min(1.0, abs(float(k.w)))
		k.w += h * (Tm - Fx * radio - res) / (I + h * radio * dF)
		var q2 = Tf * h / (I + (0.0 if mano or sost or va < 1.5 else min(1.0, cg * 1.5) * h * radio * dF))
		k.w -= lim(float(k.w), -q2, q2)
		if (sost and float(k.w) < 0.0) or (freno > 0.7 and va < 1.2 and g_ < 0.1): k.w = 0.0
		k.giro += float(k.w) * h
		k.desl = max(0.0, m - 1.35) * min(1.0, (abs(vx) + abs(vy) + abs(float(k.w) * radio)) / 5.0); k.lat = vy
		var F = n * (N * 0.55) + y0 * (N * 0.45) + ff * Fx
		var sube = float(mj.firme) * max(0.0, cdm - float(e.ancho) / 1.75)
		if sube == 0.0: F += s * Fy
		fuerza(F, a, h)
		if sube != 0.0: fuerza(s * Fy, a + y0 * sube, h)
	# bloqueo: las cuatro giran parejo
	if bajo and f("reductora") > 0.0:
		var mw = 0.0
		for k in R: mw += float(k.w) / 4.0
		for k in R: k.w += (mw - float(k.w)) * min(1.0, h * 90.0) * (0.4 if abs(dir) > 0.3 else 1.0)
	# ayuda contra el vuelco
	if tocan > 0:
		var X = q * Vector3(1, 0, 0)
		var lad = X.y - lim(X.y, -0.24, 0.24)
		if lad != 0.0:
			var Zb = q * Vector3(0, 0, 1)
			w += Zb * (-(lad * 75.0 + Zb.dot(w) * 5.0) * h)
	# Ayuda de volante: el carro gira lo que pide el timón mientras haya agarre.
	if tocan > 2 and ade > 4.0 and not c_mano and not ladoD:
		var vh = Vector2(v.x, v.z).length(); var va0 = Vector2(vx0, vz0).length()
		var nat = (v.x * vz0 - v.z * vx0) / (vh * va0 + 1e-6) / h if vh > 3.0 else 0.0
		var gs = giroS; var fz: float = min(1.0, (va - 4.0) / 5.0)
		var tq: float = topeY * min(1.0, abs(gs) * 1.15)
		var quiere = lim(-ade * tan(lim(gs * maxT, -1.0, 1.0)) / Lw, -tq, tq)
		var suave = pow(1.0 - der, 2)
		var da = lim((quiere - nat) * vh, -float(mj.linea), float(mj.linea)) * suave * fz * (0.6 if freno > 0.6 else 1.0)
		v.x += v.z / vh * da * h; v.z -= v.x / vh * da * h
		var bt = -gs * min(1.0, va / 13.0) * (float(mj.cola) + float(mj.suelta) * max(1.0 - gas * 2.0, freno))
		var yq = lim(nat + da / vh, -topeY * 1.15, topeY * 1.15) + lim((bt - be) * 3.2, -1.2, 1.2)
		var yw = w.dot(y0)
		w += y0 * ((yq - yw) * min(1.0, float(mj.asis) * len_ * fz * suave * h))
	# Derrape: un solo ángulo (bS) se mueve como péndulo amortiguado; la trayectoria la manda el timón.
	var modoD = manejo == "drift"; var suelto = modo != "offroad"; var gi: float = cgiro; var ag: float = abs(gi)
	var vh2 = Vector2(v.x, v.z).length(); var va02 = Vector2(vx0, vz0).length()
	colaD = max(0.0, colaD - h)
	if golpe > 5.0: ladoD = 0; der = 0.0
	if ladoD and (ade < (2.6 if modoD else 2.8) or not suelto): ladoD = 0
	if not ladoD and tocan > 2 and golpe < 5.0 and suelto:
		if modoD:
			if ade > 3.6: _inicia(be, vh2, va02, vx0, vz0, h, gi); ladoD = 1
		elif ade > 4.0:
			if c_mano and ag > 0.2: pideD = 1.0
			elif e.get("deriva", false) and ag > 0.85 and gas > 0.5 and ade > 7.0 and ade < 27.0: pideD += h / 0.2
			else: pideD = max(0.0, pideD - h * 4.0)
			if pideD >= 1.0: _inicia(be, vh2, va02, vx0, vz0, h, gi); ladoD = 1
	der = lim(der + ((3.0 if modoD else 4.5) if ladoD else -2.6) * h, 0.0, 1.0)
	if der > 0.0 and tocan > 1 and vh2 > 2.0 and va02 > 2.0:
		var mu = (float(R[0].piso.mu) + float(R[1].piso.mu) + float(R[2].piso.mu) + float(R[3].piso.mu)) / 4.0 * min(1.1, float(e.mu))
		var alto2 = lim(1.25 - cdm * 0.5, 0.7, 1.0) * (1.0 - lim((0.95 - float(R[2].piso.mu)) / 0.25, 0.0, 1.0) * (0.10 if e.get("deriva", false) else 0.24))
		var peso = lim(len_, 0.6, 1.05)
		var g1: float = max(max(min(1.0, gas * 1.9), 1.0 if c_mano else 0.0), freno * 0.85)
		tD += h; sD += (gi - sD) * min(1.0, 11.0 * h)
		var bt = 0.0
		if ladoD:
			colaD = 0.7; bM += (bS - bM) * min(1.0, 1.5 * h)
			var fs = sign(sD) * pow(abs(sD), 1.25 if modoD else 1.0)
			bt = (-fs * (0.74 if c_mano else 0.60) + bM * 0.34) * (0.35 + 0.65 * g1) * alto2 * lim((vh2 - 2.5) / 5.0, 0.0, 1.0) * (1.0 - lim((vh2 - 26.0) / 60.0, 0.0, 0.5))
		bO += (bt - bO) * min(1.0, 12.0 * h)
		var wn = (6.6 if ladoD else 5.4) * peso
		bV = lim(bV + (wn * wn * (bO - bS) - 2.0 * wn * bV) * h, -3.0, 3.0); bS += bV * h
		var K0 = der * der * (3.0 - 2.0 * der); var K = K0 * 0.94
		var lado = lim(be / 0.32, -1.0, 1.0)
		var aL = lim(-sD * 1.02 + 0.24 * lado, -1.26, 1.26) * pow(mu, 0.32) * G
		aS += (aL - aS) * min(1.0, 10.0 * h)
		var camino = lim(aS / max(6.0, vh2), -1.5, 1.5)
		var pot = lim(sqrt(1200.0 / Mt), 0.75, 1.1)
		var tope = lim((corte * 1.02 - abs(vh2 / radio * rel) * 9.549) / 500.0, 0.0, 1.0) if not auto and marcha > 0 else 1.0
		var ac = 5.4 * pot * float(mj.par) / 1.5 * gas * tope * max(0.0, 1.0 - vh2 / 46.0) - (0.5 + 2.6 * abs(be) + 2.6 * be * be) * min(1.0, mu + 0.2) - (1.0 - gas) * 1.6 - freno * 7.5 * sqrt(mu) - (1.6 if c_mano else 0.0) - lim(v.y / vh2, -0.4, 0.4) * G
		var KL = K * lim(abs(be) / 0.22, 0.0, 1.0)
		var an = camino * h
		var ux = (vx0 + vz0 * an) / va02; var uz = (vz0 - vx0 * an) / va02
		var vL = vh2 + (max(0.0, va02 + ac * h) - vh2) * KL
		v.x += (ux * vL - v.x) * K; v.z += (uz * vL - v.z) * K
		var yq = lim(camino + bV + (bS - be) * 7.0, -3.6, 3.6)
		w += y0 * ((yq - w.dot(y0)) * min(1.0, 26.0 * K0 * h))
		if not modoD and ladoD and tD > 0.5 and not c_mano and abs(be) < 0.11 and abs(bt) < 0.13: ladoD = 0
	# Turbo: empuja mientras quede y se recarga solo; derrapar y volar lo llenan más rápido.
	turbando = 1.0 if c.get("turbo", false) and turbo > 0.01 and gas > 0.3 and marcha > 0 and tocan > 1 else 0.0
	if turbando > 0.0:
		turbo = max(0.0, turbo - 0.26 * h)
		v += z0 * (6.8 * max(0.0, 1.0 - va / 78.0) * min(1.0, float(R[2].piso.mu) + 0.15) * h)
	elif not c.get("turbo", false): turbo = min(1.0, turbo + (0.075 + (0.16 if abs(be) > 0.22 and va > 6.0 else 0.0) + (0.0 if tocan else 0.35)) * h)
	var vv = v.length()
	if tocan > 2 and der < 0.05 and float(mj.empuje) > 0.05 and ade > 4.0 and abs(be) > 0.12:
		v += v * (float(mj.empuje) * gas * min(1.0, (abs(be) - 0.12) * 4.0) * max(0.0, 1.0 - vv / 30.0) / vv * h)
	v += v * (-float(e.aire) * vv / Mt * h)
	w *= 1.0 - h * (0.35 if tocan > 0 else 0.12)
	# Carrocería contra el piso, barandas y barrancos.
	for cj in e.caja:
		var a = x0 * float(cj[0]) + y0 * float(cj[1]) - z0 * float(cj[2])
		var px = p.x + a.x; var pz = p.z + a.z
		var g: float = mundo.altura(px, pz) - (p.y + a.y - 0.12)
		if g > 0.0:
			var Mv = w.cross(a) + v
			fuerza(Vector3(-Mv.x * 900.0, min(90000.0, g * 160000.0 * f("dura", 1.0)) - min(0.0, Mv.y) * 5000.0, -Mv.z * 900.0), a, h)
			if Mv.y < -1.5: golpe = max(golpe, -Mv.y)
			if Mv.y < -0.5: bajos = max(bajos, -Mv.y)
			roce = max(roce, vv)
		var B = mundo.borde(px, pz)
		if B != null:
			var Mv = w.cross(a) + v
			var vn: float = Mv.x * B.nx + Mv.z * B.nz
			var tx: float = -B.nz; var tz: float = B.nx
			var vt = Mv.x * tx + Mv.z * tz
			var J: float = min(260000.0, float(B.pen) * 420000.0) - min(0.0, vn) * 16000.0
			var ft = lim(vt * 800.0, -J * 0.25, J * 0.25)
			a.y *= 0.2
			fuerza(Vector3(B.nx * J - tx * ft, 0.0, B.nz * J - tz * ft), a, h)
			if vn < -0.8: golpe = max(golpe, -vn)
			roce = max(roce, abs(vt))
	# El cuerpo entero contra troncos, piedras, postes y cercas: lo firme detiene el carro, lo delgado se tumba.
	var Lc: Array = mundo.cuerpo(p.x, p.z)
	if Lc.size() > 0:
		var l0 = Vector2(x0.x, x0.z).length()
		if l0 == 0.0: l0 = 1.0
		var rx = x0.x / l0; var rz = x0.z / l0; var bx = -rz; var bz = rx
		var ine = float(e.inercia[1]) + kg * 1.6
		for O in Lc:
			var o = O[3]
			if o != null and o.fuera: continue
			var dx: float = O[0] - p.x; var dz: float = O[1] - p.z
			var lx = dx * rx + dz * rz; var lz = dx * bx + dz * bz
			var qx = lim(lx, -xW, xW); var qz = lim(lz, z0b, z1b)
			var ex = qx - lx; var ez = qz - lz; var d = sqrt(ex * ex + ez * ez); var pen = 0.0
			if d >= float(O[2]): continue
			if d > 1e-4:
				ex /= d; ez /= d; pen = float(O[2]) - d
			else:
				var pxx = xW - abs(lx); var pzz = z1b - lz if lz > 0.0 else lz - z0b
				if pxx < pzz:
					ex = -1.0 if lx > 0.0 else 1.0; ez = 0.0; pen = pxx + float(O[2])
				else:
					ex = 0.0; ez = -1.0 if lz > 0.0 else 1.0; pen = pzz + float(O[2])
			var nx = ex * rx + ez * bx; var nz = ex * rz + ez * bz
			var a = Vector3(rx * qx + bx * qz, 0.0, rz * qx + bz * qz)
			var Mv = w.cross(a) + v
			var vn = Mv.x * nx + Mv.z * nz
			var brazo = a.z * nx - a.x * nz
			var me = 1.0 / (1.0 / Mt + brazo * brazo / ine)
			if o != null and float(o.masa) > 0.0 and vn < -float(o.aguanta):
				var jj: float = min(-vn * me, -vn * float(o.masa))
				fuerza(Vector3(nx * jj, 0.0, nz * jj), a, 1.0)
				mundo.tumba(o, -nx, -nz, -vn); toque = max(toque, -vn)
				continue
			if vn < 0.0:
				var tx = -nz; var tz = nx
				var vt = Mv.x * tx + Mv.z * tz
				var j = -vn * me * 1.12
				var jt = lim(-vt * me * 0.4, -j * 0.3, j * 0.3)
				fuerza(Vector3(nx * j + tx * jt, 0.0, nz * j + tz * jt), a, 1.0)
				if vn < -0.6: golpe = max(golpe, -vn)
				roce = max(roce, vv)
			var co2: float = min(pen * 0.25, 0.02)
			p.x += nx * co2; p.z += nz * co2
	volcado = volcado + h if y0.y < 0.35 and vv < 2.0 else 0.0
	if volcado > 1.5: poner(p.x, p.z, rumbo())
	if vv < 0.25 and gas < 0.02 and tocan > 2:
		v.x *= 1.0 - h * 8.0; v.z *= 1.0 - h * 8.0; w *= 1.0 - h * 4.0
	p += v * h
	var l = w.length()
	if l > 1e-6: q = (Quaternion(w / l, l * h) * q).normalized()

func _inicia(be: float, vh: float, va0: float, vx0: float, vz0: float, h: float, gi: float) -> void:
	pideD = 0.0; tD = 0.0
	if der < 0.05:
		bS = be; bO = be; bM = be; bV = 0.0
		aS = (v.x * vz0 - v.z * vx0) / (vh * va0 + 1e-6) / h * vh if vh > 3.0 and va0 > 3.0 else 0.0
		sD = gi
