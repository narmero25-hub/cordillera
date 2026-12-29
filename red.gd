# Online de 2 a 4 personas. Uno crea la sala y pasa un código de 5 letras; los demás entran con él.
# Un servidor MQTT público y gratis (EMQX) solo presenta a los jugadores; después los datos van por WebRTC
# directo entre ellos, pasando por quien creó la sala. Si dos redes no se dejan conectar, WebRTC usa el
# intermediario (TURN) de intermediario.json. Los datos del juego van cifrados de punta a punta.
class_name Red
extends Node

const SENAL = "wss://broker.emqx.io:8084/mqtt"
const PREFIJO = "cordillera-godot/v1/"
const LETRAS = "ABCDEFGHJKMNPQRTUVWXYZ2346789"
const MAXIMO = 4
const VERSION = 1

signal cambio(texto: String)

var M: Node
var ws := WebSocketPeer.new()
var mp: WebRTCMultiplayerPeer
var hielo: Array = []
var codigo = ""
var anfitrion = false
var mi_id = ""
var mi_pid = 0
var estado = "fuera"       # fuera, conectando, en_sala
var latido = 0.0
var envio = 0.0
var conexiones := {}       # pid -> {"c": WebRTCPeerConnection, "dst": id PeerJS}
var otros := {}            # pid -> carro remoto
var recibidos = 0
var t = 0.0
var abierto_ws = false

func _ready() -> void:
	name = "Red"
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://intermediario.json")) if FileAccess.file_exists("res://intermediario.json") else null
	hielo = [{"urls": ["stun:stun.l.google.com:19302", "stun:stun.cloudflare.com:3478"]}]
	if j is Dictionary and String(j.get("servidor", "")) != "":
		var s = String(j.servidor).strip_edges().trim_prefix("turns:").trim_prefix("turn:").get_slice("?", 0)
		hielo.append({"urls": ["turn:%s?transport=udp" % s, "turn:%s?transport=tcp" % s], "username": String(j.get("usuario", "")).strip_edges(), "credential": String(j.get("clave", "")).strip_edges()})

func _codigo() -> String:
	var c = ""
	for i in 5: c += LETRAS[randi() % LETRAS.length()]
	return c

func _token() -> String:
	return str(randi()) + str(randi())

func crear(c: String = "") -> void:
	sal()
	anfitrion = true; codigo = c if c != "" else _codigo()
	mi_pid = 1; mi_id = "1"
	mp = WebRTCMultiplayerPeer.new(); mp.create_server()
	_engancha()
	_conecta()
	_avisa("Creando la sala %s…" % codigo)

func unir(c: String) -> void:
	sal()
	anfitrion = false; codigo = c.strip_edges().to_upper()
	mi_pid = randi_range(2, 2000000000); mi_id = str(mi_pid)
	mp = WebRTCMultiplayerPeer.new(); mp.create_client(mi_pid)
	_engancha()
	_conecta()
	_avisa("Entrando a la sala %s…" % codigo)

func _engancha() -> void:
	multiplayer.multiplayer_peer = mp
	if not multiplayer.peer_connected.is_connected(_entro):
		multiplayer.peer_connected.connect(_entro); multiplayer.peer_disconnected.connect(_salio)

var pendiente = false
var intentos = 0
func _conecta() -> void:
	# Se conecta en el siguiente cuadro del juego: si se abre mientras el mapa carga, el servidor la cierra.
	estado = "conectando"; pendiente = true

func _abre() -> void:
	pendiente = false
	ws = WebSocketPeer.new(); abierto_ws = false; mq_paso = 0; buf = PackedByteArray()
	ws.supported_protocols = PackedStringArray(["mqtt"])
	ws.connect_to_url(SENAL)
	espera_sala = 9.0

# ---------- MQTT mínimo (3.1.1): conectar, suscribirse, publicar ----------
var mq_paso = 0
var buf = PackedByteArray()
var espera_sala = 0.0
func _vl(n: int) -> PackedByteArray:
	var b = PackedByteArray()
	while true:
		var d = n % 128; n /= 128
		if n > 0: d |= 128
		b.append(d)
		if n == 0: break
	return b
func _s(x: String) -> PackedByteArray:
	var u = x.to_utf8_buffer(); var b = PackedByteArray([u.size() >> 8, u.size() & 255]); b.append_array(u); return b
func _pk(h: int, cuerpo: PackedByteArray) -> PackedByteArray:
	var b = PackedByteArray([h]); b.append_array(_vl(cuerpo.size())); b.append_array(cuerpo); return b
func _tema(id: String) -> String:
	return PREFIJO + codigo + "/" + id

func sal() -> void:
	for p in conexiones.values(): p.c.close()
	conexiones.clear()
	for o in otros.values(): if o.m: o.m.queue_free()
	otros.clear()
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN: ws.close()
	if mp: mp.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	estado = "fuera"; codigo = ""

func _avisa(s: String) -> void:
	if M and M.prueba: print("[red %.1f] %s" % [t, s])
	cambio.emit(s)

func texto() -> String:
	if estado == "fuera": return ""
	if estado == "conectando": return "Conectando a la sala %s…" % codigo
	return "Sala %s · %d %s" % [codigo, otros.size() + 1, "jugador" if otros.size() == 0 else "jugadores"]

# ---------- señal (PeerJS) ----------
func _manda(o: Dictionary) -> void:
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN: return
	if o.type == "HEARTBEAT": ws.send(PackedByteArray([0xC0, 0])); return
	o.src = mi_id
	var b = _s(_tema(String(o.dst))); b.append_array(JSON.stringify(o).to_utf8_buffer())
	ws.send(_pk(0x30, b))

func _lee_senal() -> void:
	ws.poll()
	var st = ws.get_ready_state()
	if st == WebSocketPeer.STATE_CLOSED and estado == "conectando":
		if M and M.prueba: print("[red] señal cerrada ", ws.get_close_code(), " ", ws.get_close_reason())
		intentos += 1
		if intentos < 4: pendiente = true
		else: estado = "fuera"; _avisa("No se pudo conectar. Revisa el internet.")
		return
	if st != WebSocketPeer.STATE_OPEN: return
	if mq_paso == 0:
		mq_paso = 1
		var c = _s("MQTT"); c.append_array(PackedByteArray([4, 2, 0, 60])); c.append_array(_s("cg" + _token()))
		ws.send(_pk(0x10, c))
	if not anfitrion and abierto_ws and otros.is_empty() and not multiplayer.get_peers().size():
		espera_sala -= get_process_delta_time()
		if espera_sala < 0.0: estado = "fuera"; _avisa("No hay ninguna sala %s abierta." % codigo); sal(); return
	while ws.get_available_packet_count() > 0:
		buf.append_array(ws.get_packet())
	while buf.size() >= 2:
		var n = 0; var mult = 1; var i = 1
		while i < buf.size():
			n += (buf[i] & 127) * mult; mult *= 128
			if buf[i] < 128: break
			i += 1
		if i >= buf.size() or buf.size() < i + 1 + n: break
		var tipo = buf[0] >> 4; var cuerpo = buf.slice(i + 1, i + 1 + n)
		buf = buf.slice(i + 1 + n)
		if tipo == 2:
			var sb = PackedByteArray([0, 1]); sb.append_array(_s(_tema(mi_id))); sb.append(0); ws.send(_pk(0x82, sb))
		elif tipo == 9:
			abierto_ws = true; intentos = 0
			if anfitrion: estado = "en_sala"; _avisa("Sala creada. Código: %s — pásaselo a tus amigos." % codigo)
			else: _pide()
		elif tipo == 3:
			var tl = (cuerpo[0] << 8) | cuerpo[1]
			var m = JSON.parse_string(cuerpo.slice(2 + tl).get_string_from_utf8())
			if m is Dictionary: _llega(m)

func _llega(m: Dictionary) -> void:
	match String(m.get("type", "")):
		"OFFER": _oferta(m)
		"ANSWER": _respuesta(m)
		"CANDIDATE": _candidato(m)


func _nueva(pid: int, dst: String) -> WebRTCPeerConnection:
	var c = WebRTCPeerConnection.new()
	c.initialize({"iceServers": hielo})
	c.session_description_created.connect(func(tipo, sdp):
		c.set_local_description(tipo, sdp)
		_manda({"type": "OFFER" if tipo == "offer" else "ANSWER", "dst": dst, "payload": {"sdp": {"type": tipo, "sdp": sdp}, "type": "data", "pid": mi_pid, "v": VERSION}}))
	c.ice_candidate_created.connect(func(mid, idx, cand):
		_manda({"type": "CANDIDATE", "dst": dst, "payload": {"candidate": {"candidate": cand, "sdpMid": mid, "sdpMLineIndex": idx}, "type": "data", "pid": mi_pid}}))
	conexiones[pid] = {"c": c, "dst": dst}
	mp.add_peer(c, pid)
	return c

func _pide() -> void:
	var c = _nueva(1, "1")
	c.create_offer()

func _oferta(m: Dictionary) -> void:
	if not anfitrion: return
	var p: Dictionary = m.get("payload", {})
	var pid = int(p.get("pid", 0))
	if pid < 2 or conexiones.has(pid): return
	if int(p.get("v", 0)) != VERSION: return
	if conexiones.size() >= MAXIMO - 1:
		_manda({"type": "ANSWER", "dst": m.src, "payload": {"lleno": true, "type": "data"}})
		return
	var c = _nueva(pid, String(m.src))
	c.set_remote_description("offer", String(p.sdp.sdp))

func _respuesta(m: Dictionary) -> void:
	var p: Dictionary = m.get("payload", {})
	if p.get("lleno", false): _avisa("La sala %s está llena (máximo %d)." % [codigo, MAXIMO]); sal(); return
	if conexiones.has(1): conexiones[1].c.set_remote_description("answer", String(p.sdp.sdp))

func _candidato(m: Dictionary) -> void:
	var p: Dictionary = m.get("payload", {})
	var pid = int(p.get("pid", 0)) if anfitrion else 1
	if not conexiones.has(pid): return
	var c = p.candidate
	conexiones[pid].c.add_ice_candidate(String(c.sdpMid), int(c.sdpMLineIndex), String(c.candidate))

func _entro(pid: int) -> void:
	estado = "en_sala"
	_avisa("Entró alguien. %s" % texto())

func _salio(pid: int) -> void:
	if otros.has(pid):
		if otros[pid].m: otros[pid].m.queue_free()
		otros.erase(pid)
	conexiones.erase(pid)
	if pid == 1 and not anfitrion: _avisa("Se cerró la sala %s." % codigo); sal()
	else: _avisa("Alguien salió. %s" % texto())

# ---------- juego ----------
func paso(dt: float) -> void:
	t += dt
	if estado == "fuera": return
	if pendiente: _abre(); return
	_lee_senal()
	latido -= dt
	if latido <= 0.0: latido = 25.0; _manda({"type": "HEARTBEAT"})
	if mp: mp.poll()
	envio -= dt
	if envio <= 0.0 and multiplayer.multiplayer_peer is WebRTCMultiplayerPeer and not multiplayer.get_peers().is_empty():
		envio = 0.05
		var c: Coche = M.coche
		var ru = PackedFloat32Array()
		for i in 4: ru.append(float(c.R[i].y)); ru.append(float(c.R[i].giro))
		var tr: Transform3D = M.modelo.transform
		estado_de.rpc(M.carro_id, tr.origin, tr.basis.get_rotation_quaternion(), c.v, c.dir, ru, c.rpm, Time.get_ticks_msec())
	for pid in otros: _mueve(otros[pid], dt)

@rpc("any_peer", "unreliable_ordered")
func estado_de(id: String, pos: Vector3, q: Quaternion, v: Vector3, dir: float, ru: PackedFloat32Array, rpm: float, ms: int) -> void:
	var pid = multiplayer.get_remote_sender_id()
	recibidos += 1
	if not M.CARROS.has(id): return
	var o = otros.get(pid)
	if o == null or o.id != id:
		if o and o.m: o.m.queue_free()
		o = _haz(id)
		if o == null: return
		otros[pid] = o
		_avisa(texto())
	o.cola.append({"t": t, "p": pos, "q": q, "v": v, "dir": dir, "ru": ru, "rpm": rpm})
	if o.cola.size() > 12: o.cola.pop_front()

func _haz(id: String):
	var ruta = "res://carros/%s.glb" % id
	var m: Node3D = (load(ruta) as PackedScene).instantiate()
	for l in m.find_children("*", "Light3D", true, false): l.free()
	M.add_child(m)
	var ruedas = []
	for i in 4:
		var r: Node3D = m.find_child("rueda%d" % i, true, false)
		ruedas.append([r, r.get_child(0) if r and r.get_child_count() else null])
	var voz = AudioStreamPlayer3D.new(); voz.unit_size = 7.0; voz.max_distance = 350.0; voz.bus = "Fuera"
	voz.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
	m.add_child(voz)
	var e: Dictionary = M.CARROS[id]
	var zs = []; var an = 0.0
	for qq in e.caja: zs.append(float(qq[2])); an = max(an, float(qq[0]))
	return {"id": id, "m": m, "e": e, "ruedas": ruedas, "voz": voz, "capa": -1, "cola": [], "z0": zs.min(), "z1": zs.max(), "an": an}

# Se dibuja 0,1 s atrás, entre los dos estados que lo rodean: se ve suave aunque lleguen a saltos.
func _mueve(o: Dictionary, dt: float) -> void:
	if o.cola.is_empty(): return
	var tv = t - 0.1
	var a = o.cola[0]; var b = o.cola[-1]
	for i in o.cola.size() - 1:
		if o.cola[i].t <= tv and o.cola[i + 1].t >= tv: a = o.cola[i]; b = o.cola[i + 1]; break
	var k = 1.0 if b.t <= a.t else clamp((tv - a.t) / (b.t - a.t), 0.0, 1.0)
	var p: Vector3 = a.p.lerp(b.p, k)
	if tv > b.t: p = b.p + b.v * min(tv - b.t, 0.25)   # si se atrasa, sigue por donde iba un rato
	o.m.transform = Transform3D(Basis(a.q.slerp(b.q, k)), p)
	o.pos = p; o.q = b.q
	var cdm = float(o.e.cdm)
	for i in 4:
		var r = o.ruedas[i][0]
		if r == null: continue
		r.position.y = cdm + lerp(a.ru[i * 2], b.ru[i * 2], k)
		r.rotation = Vector3(0, -b.dir if i < 2 else 0.0, 0)
		if o.ruedas[i][1]: o.ruedas[i][1].rotation.x = -lerp(a.ru[i * 2 + 1], b.ru[i * 2 + 1], k)
	# motor al tono de sus vueltas, con las capas del tráfico
	var capas: Array = M.trafico.motor_capas
	if capas.size():
		var hz = float(b.rpm) / 30.0
		var q = 0
		while q < capas.size() - 1 and hz > float(capas[q + 1].hz): q += 1
		if o.capa != q:
			o.capa = q
			var s: AudioStreamWAV = load("res://son/motor%d.wav" % int(capas[q].n)).duplicate()
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_end = int(s.get_length() * s.mix_rate)
			o.voz.stream = s; o.voz.play(randf() * 0.5)
		o.voz.pitch_scale = clamp(hz / float(capas[q].hz), 0.5, 2.5)

# Los carros de los demás como obstáculos para la física de uno.
func circulos(p: Vector3) -> Array:
	var r = []
	for o in otros.values():
		if not o.has("pos") or Vector2(o.pos.x - p.x, o.pos.z - p.z).length() > 18.0: continue
		var adelante: Vector3 = o.q * Vector3(0, 0, 1)
		var rumbo = atan2(adelante.x, adelante.z)
		for i in 4:
			var z = o.z0 + o.an + (o.z1 - o.z0 - 2.0 * o.an) * i / 3.0
			r.append([o.pos.x + sin(rumbo) * z, o.pos.z + cos(rumbo) * z, o.an, null, null])
	return r
