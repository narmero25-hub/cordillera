# Sonido del carro, pasado de sonido.js: capas grabadas del motor que se mezclan según las vueltas,
# llantas en asfalto y tierra, viento, chillido al derrapar, golpes y el sonido apagado dentro de la cabina.
class_name Sonido
extends Node

const VOCES = {
	"yipao": {"p": 0.92, "abre": [2200, 8000], "vol": 1.3, "tono": 0.96, "arr": 0.82, "pito": [330, 415]},
	"chiva": {"p": 0.62, "abre": [1300, 4200], "vol": 1.15, "arr": 0.58, "pito": "chiva"},
	"mula": {"p": 0.80, "abre": [1400, 4600], "vol": 1.1, "arr": 0.62, "pito": [233, 294, 349]},
	"volqueta": {"p": 0.70, "abre": [1400, 4600], "vol": 1.1, "arr": 0.62, "de": "mula", "pito": [196, 247, 311]},
	"camioneta": {"de": "paramo", "tono": 0.90, "p": 1.0, "abre": [2400, 8500], "vol": 1.45, "arr": 0.86, "pito": [392, 494]},
	"paramo": {"tono": 0.80, "p": 0.85, "abre": [1900, 6800], "vol": 1.35, "arr": 0.74, "pito": [392, 494]},
	"pulga": {"p": 0.95, "abre": [1700, 6500], "vol": 1.05, "arr": 1.12, "pito": [440, 554]},
	"cucarron": {"p": 0.92, "abre": [1900, 6500], "vol": 1.0, "arr": 0.95, "pito": "cucarron"},
	"condor": {"de": "pulga", "p": 1.0, "abre": [3200, 11000], "vol": 1.0, "arr": 1.0, "pito": [420, 528]},
	"zancudo": {"p": 1.0, "abre": [3400, 12000], "vol": 1.0, "arr": 1.35, "pito": [620, 740]},
	"relampago": {"p": 1.0, "abre": [3200, 12000], "vol": 1.0, "arr": 1.05, "pito": [440, 554]},
	"zorro": {"de": "pulga", "p": 1.0, "abre": [3200, 12000], "vol": 1.0, "arr": 1.1, "pito": [440, 554]},
	"samurai": {"de": "relampago", "p": 0.88, "abre": [3000, 12000], "vol": 1.0, "arr": 0.92, "pito": [494, 622]},
	"ronin": {"de": "relampago", "tono": 1.17, "p": 1.0, "abre": [3400, 13000], "vol": 0.82, "arr": 1.15, "pito": [466, 587]},
	"titan": {"de": "relampago", "tono": 0.90, "p": 1.0, "abre": [3400, 13000], "vol": 1.05, "arr": 1.1, "pito": [370, 466]},
	"dragon": {"de": "relampago", "tono": 0.94, "p": 1.0, "abre": [3400, 13000], "vol": 1.05, "arr": 1.1, "pito": [392, 494]},
	"gavilan": {"de": "toro", "tono": 1.10, "p": 1.0, "abre": [2700, 10500], "vol": 1.0, "arr": 0.78, "pito": [330, 415]},
	"tigrillo": {"de": "relampago", "tono": 0.82, "p": 0.9, "abre": [2800, 10500], "vol": 1.05, "arr": 0.85, "pito": [370, 466]},
	"toro": {"p": 0.95, "abre": [2600, 10000], "vol": 1.0, "arr": 0.70, "pito": [262, 330, 392]},
}

var capas: Array = []        # [{"pl", "hz", "g"}]
var modo = ""                # "voz", "campero" o "motor"
var V: Dictionary = {}
var voz_id = ""
var suelta: AudioStreamPlayer
var baja = 0.0
var rueda: AudioStreamPlayer
var tierra: AudioStreamPlayer
var viento: AudioStreamPlayer
var ch1: AudioStreamPlayer
var ch2: AudioStreamPlayer
var lluvia: AudioStreamPlayer
var pajaros: AudioStreamPlayer
var pito: AudioStreamPlayer
var pito_gen: AudioStreamGenerator
var pito_fase: Array = []
var cab = false
var nace = 0.0
var antes = 0.0
var reloj = 0.0
var ruido: AudioStreamWAV
var lp_motor: AudioEffectLowPassFilter
var lp_fuera: AudioEffectLowPassFilter
var bp1: AudioEffectBandPassFilter
var bp2: AudioEffectBandPassFilter

func _bus(nombre: String, envia: String, efecto: AudioEffect = null) -> int:
	var i = AudioServer.get_bus_index(nombre)
	if i < 0:
		AudioServer.add_bus(); i = AudioServer.bus_count - 1; AudioServer.set_bus_name(i, nombre)
		if efecto: AudioServer.add_bus_effect(i, efecto)
	AudioServer.set_bus_send(i, envia)
	return i

func _ready() -> void:
	lp_fuera = AudioEffectLowPassFilter.new(); lp_fuera.cutoff_hz = 20000
	_bus("Fuera", "Master", lp_fuera)
	lp_motor = AudioEffectLowPassFilter.new(); lp_motor.cutoff_hz = 6000; lp_motor.resonance = 0.5
	_bus("Motor", "Fuera", lp_motor)
	var bt = AudioEffectBandPassFilter.new(); bt.cutoff_hz = 260; bt.resonance = 0.7
	_bus("Tierra", "Fuera", bt)
	var lv = AudioEffectLowPassFilter.new(); lv.cutoff_hz = 500; lv.resonance = 0.6
	_bus("Viento", "Master", lv)
	var lr = AudioEffectLowPassFilter.new(); lr.cutoff_hz = 900; lr.resonance = 0.5
	_bus("Rueda", "Fuera", lr)
	bp1 = AudioEffectBandPassFilter.new(); bp1.cutoff_hz = 780; bp1.resonance = 0.95
	_bus("Chilla1", "Fuera", bp1)
	bp2 = AudioEffectBandPassFilter.new(); bp2.cutoff_hz = 1180; bp2.resonance = 0.95
	_bus("Chilla2", "Fuera", bp2)
	ruido = _ruido()
	rueda = _bucle(load("res://son/loop_highway.ogg"), "Rueda")
	tierra = _bucle(ruido, "Tierra")
	viento = _bucle(ruido, "Viento")
	ch1 = _bucle(ruido, "Chilla1"); ch2 = _bucle(ruido, "Chilla2")
	lluvia = _bucle(load("res://son/lluvia.wav"), "Master")
	pajaros = _bucle(load("res://son/pajaros.ogg"), "Master")
	suelta = _bucle(load("res://son/suelta.wav"), "Motor")

func _ruido() -> AudioStreamWAV:
	var n = 44100 * 3; var d = PackedByteArray(); d.resize(n * 2)
	for i in n: d.encode_s16(i * 2, randi_range(-32000, 32000))
	var w = AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = 44100; w.data = d
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = n
	return w

func _bucle(s: AudioStream, bus: String) -> AudioStreamPlayer:
	if s is AudioStreamWAV:
		s = s.duplicate(); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	elif s is AudioStreamOggVorbis: s.loop = true
	var p = AudioStreamPlayer.new(); p.stream = s; p.bus = bus; p.volume_linear = 0.0
	add_child(p); p.play(randf() * max(0.1, s.get_length() - 0.1))
	return p

func _json(r: String):
	return JSON.parse_string(FileAccess.get_file_as_string(r)) if FileAccess.file_exists(r) else null

# Cambia las capas del motor cuando cambia el carro.
func elige(voz: String) -> void:
	if voz == voz_id: return
	voz_id = voz
	for k in capas: k.pl.queue_free()
	capas = []
	V = VOCES.get(voz, {})
	var lista = null; var pre = ""
	if voz == "campero":
		modo = "campero"; lista = _json("res://son/campero.json").capas; pre = "campero"
	elif V.size():
		var vz = V.get("de", voz)
		lista = _json("res://son/v_%s.json" % vz)
		if lista == null: vz = voz; lista = _json("res://son/v_%s.json" % voz)
		if lista != null: modo = "voz"; pre = "v_" + vz
	if lista == null:
		modo = "motor"; lista = _json("res://son/motor.json"); pre = "motor"
	for c in lista:
		var r = "res://son/%s%d.wav" % [pre, int(c.n)]
		if not ResourceLoader.exists(r): continue
		capas.append({"pl": _bucle(load(r), "Motor"), "hz": float(c.hz), "g": float(c.g)})

func arranque(voz: String) -> void:
	nace = reloj
	var p = AudioStreamPlayer.new(); p.bus = "Fuera"
	p.stream = load("res://son/arranque_campero.wav" if voz == "campero" else "res://son/arranque.wav")
	p.pitch_scale = float(VOCES.get(voz, {}).get("arr", 1.0)); p.volume_linear = 0.8
	add_child(p); p.play(); p.finished.connect(p.queue_free)

func toca(r: String, v: float, tono: float = 1.0) -> void:
	if not ResourceLoader.exists(r): return
	var p = AudioStreamPlayer.new(); p.stream = load(r); p.bus = "Fuera"; p.volume_linear = v; p.pitch_scale = tono
	add_child(p); p.play(); p.finished.connect(p.queue_free)

func _pon(p: AudioStreamPlayer, v: float, dt: float, k: float = 12.0) -> void:
	if is_nan(v) or is_inf(v):
		if not avisado: avisado = true; push_warning("volumen raro en " + p.bus + " " + str(v))
		v = 0.0
	var a = float(p.get_meta("g", 0.0))
	a += (v - a) * min(1.0, dt * k)
	p.set_meta("g", a)
	p.volume_db = linear_to_db(max(a, 0.00001))
var avisado = false

# Mezcla de capas: la que más se parece al tono pedido suena, con la vecina entrando en cruz.
func _mezcla(hz: float, dt: float, gan: float) -> void:
	var n = capas.size()
	if n == 0: return
	var q = 0
	while q < n - 2 and hz > capas[q + 1].hz: q += 1
	var u = clamp(log(hz / capas[q].hz) / log(capas[q + 1].hz / capas[q].hz), 0.0, 1.0) if n > 1 else 0.0
	for j in n:
		var k = capas[j]
		var w = cos(u * 1.5708) if j == q else (sin(u * 1.5708) if j == q + 1 else 0.0)
		_pon(k.pl, w * k.g * gan, dt, 30.0)
		if w > 0.001: k.pl.pitch_scale = clamp(hz / k.hz, 0.4, 3.2)

func paso(dt: float, c: Coche, cabina: bool, lluvia_k: float = 0.0) -> void:
	reloj += dt
	if cab != cabina:
		cab = cabina; lp_fuera.cutoff_hz = 1500.0 if cab else 20000.0
	elige(String(c.e.get("voz", "")))
	var cg = 0.12 if c.tCambio > 0.0 else c.carga
	var ralenti = float(c.e.ralenti); var corte = float(c.e.corte)
	var a = clamp((c.rpm - ralenti) / (corte - ralenti), 0.0, 1.05)
	var alto = c.rpm / 7300.0
	var t0 = reloj - nace
	var hz = clamp(c.rpm, 600.0, 8000.0) / 30.0
	if modo == "voz":
		var h = capas[0].hz * pow(max(0.6, c.rpm / ralenti), float(V.p)) * float(V.get("tono", 1.0)) if capas.size() else hz
		var gan = float(V.vol) * (0.0 if t0 < 0.75 else 0.50 + 0.48 * cg + 0.24 * a) * (1.3 if cab else 1.0)
		_mezcla(h, dt, gan)
		var ab: Array = V.abre
		lp_motor.cutoff_hz = float(ab[0]) + (float(ab[1]) - float(ab[0])) * cg * (0.45 + 0.55 * a) + 1400.0 * a
		_pon(suelta, 0.0, dt)
	elif modo == "campero":
		var su = clamp((c.rpm - 1700.0) / 900.0, 0.0, 1.0) if c.gas < 0.12 and c.rpm > 1700.0 else 0.0
		baja += (su - baja) * min(1.0, dt * 12.0)
		var gan = (0.0 if t0 < 2.35 else 0.62 + 0.42 * cg + 0.22 * alto) * (1.35 if cab else 1.0)
		_mezcla(hz, dt, gan * (1.0 - 0.75 * baja))
		_pon(suelta, baja * 0.95 * gan, dt, 30.0); suelta.pitch_scale = clamp(hz / 95.0, 0.4, 3.2)
		lp_motor.cutoff_hz = 1500.0 + 5200.0 * cg + 2400.0 * alto
	else:
		_mezcla(hz, dt, (0.42 + 0.50 * cg + 0.30 * alto) * (1.25 if cab else 1.0))
		lp_motor.cutoff_hz = 1100.0 + 5200.0 * cg * (0.35 + alto) + 1800.0 * alto
		_pon(suelta, 0.0, dt)
	# Llantas: zumbido en asfalto, tierra crujiendo, viento con la velocidad y la altura.
	var v = abs(c.velocidad())
	var asf = 0.0; var ti = 0.0; var de = 0.0
	for k in c.R:
		if not k.toca: continue
		if k.piso.tipo == "asfalto": asf += 0.25; de = max(de, float(k.desl))
		else: ti += 0.25
	_pon(rueda, asf * pow(clamp(v / 32.0, 0.0, 1.0), 1.3) * 0.75, dt); rueda.pitch_scale = 0.6 + v / 45.0
	_pon(tierra, ti * clamp(v / 14.0, 0.0, 1.0) * 0.55, dt); tierra.pitch_scale = 0.6 + v / 25.0
	_pon(viento, (pow(clamp(v / 42.0, 0.0, 1.15), 1.6) + clamp((c.p.y - 350.0) / 900.0, 0.0, 1.0) * 0.25) * (0.35 if cab else 1.0), dt, 4.0)
	var q = clamp((de - 0.25) / 1.6, 0.0, 1.0)
	_pon(ch1, q * 1.5, dt, 25.0); _pon(ch2, q * q * 1.1, dt, 25.0)
	bp1.cutoff_hz = 700.0 + 160.0 * q + v * 5.0; bp2.cutoff_hz = 1050.0 + 260.0 * q + v * 7.0
	_pon(lluvia, lluvia_k * 0.55 * (0.5 if cab else 1.0), dt, 2.0)
	_pon(pajaros, (1.0 - lluvia_k) * 0.20 * (0.5 if cab else 1.0), dt, 2.0)
	# Choque: la lata además del totazo.
	if c.roce > 3.0 and c.golpe > 0.6 and c.bajos <= 0.5 and reloj - antes > 0.18:
		antes = reloj
		toca("res://son/metal_hit_0%d.ogg" % randi_range(1, 2), clamp(c.golpe / 6.0, 0.2, 1.3), 0.55 + randf() * 0.3)
	elif c.toque > 1.0 and reloj - antes > 0.15:
		antes = reloj
		toca("res://son/wood_hit_0%d.ogg" % randi_range(1, 2), min(1.2, c.toque / 6.0), 0.92 + randf() * 0.16)

# Pito: acorde sintetizado con las notas de cada carro (o la grabación de la chiva y el cucarrón).
var pito_p: AudioStreamPlayer
var pito_de = ""
func pita(voz: String, on: bool) -> void:
	if pito_p == null:
		pito_p = AudioStreamPlayer.new(); pito_p.bus = "Fuera"; add_child(pito_p)
	if not on:
		if pito_p.playing: pito_p.stop()
		return
	if pito_de != voz:
		pito_de = voz
		var pt = VOCES.get(voz, {}).get("pito", [349, 440])
		if pt is String: pito_p.stream = load("res://son/pito_%s.wav" % pt)
		else: pito_p.stream = _acorde(pt)
	if not pito_p.playing: pito_p.play()

func _acorde(notas: Array) -> AudioStreamWAV:
	var hz = 22050; var n = hz  # un segundo que se repite
	var d = PackedByteArray(); d.resize(n * 2)
	for i in n:
		var s = 0.0
		for f in notas:
			var ff = round(float(f)) # cada nota cierra ciclos enteros en un segundo: el bucle no se nota
			var ph = fmod(i * ff / hz, 1.0)
			s += (1.0 if ph < 0.42 else -1.0) * 0.6 + sin(ph * TAU) * 0.4
		s = tanh(s / notas.size() * 1.6) * 0.55
		d.encode_s16(i * 2, int(s * 32767))
	var w = AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = hz; w.data = d
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = n
	return w
