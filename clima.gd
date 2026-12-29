# Hora y tiempo, pasado de mundo/clima.js: los mismos colores de cielo, sol y niebla del juego, lluvia alrededor
# de la cámara, rayos con trueno, estrellas de noche, farolas del carro y el mar de nubes a media montaña.
class_name Clima
extends Node3D

const ORDEN = ["dia", "atardecer", "noche", "amanecer", "tormenta", "escampa"]
const NOMBRE = {"dia": "Día", "atardecer": "Atardecer", "noche": "Noche", "amanecer": "Amanecer", "tormenta": "Aguacero", "escampa": "Después del aguacero"}
const AVISO = {"tormenta": "\nVía lisa y barro hondo: frena antes", "escampa": "\nLa vía sigue mojada", "amanecer": "\nHay rocío: agarra un poco menos"}
# sol: [elevación, rumbo]; colores lineales como en el juego.
const C = {
	"dia": {"sol": [0.42, 0.75], "luz": [3.3, 2.62, 1.85], "cenit": [0.035, 0.135, 0.40], "medio": [0.16, 0.36, 0.66], "horizonte": [0.66, 0.71, 0.74], "ambiente": [0.34, 0.47, 0.68], "disco": 1.0, "halo": 1.0, "nublado": 0.0, "noche": 0.0, "lluvia": 0.0, "exp": 1.0},
	"atardecer": {"sol": [0.105, 0.35], "luz": [3.5, 1.30, 0.40], "cenit": [0.045, 0.085, 0.24], "medio": [0.30, 0.24, 0.38], "horizonte": [0.98, 0.42, 0.17], "ambiente": [0.36, 0.29, 0.38], "disco": 1.0, "halo": 1.5, "nublado": 0.0, "noche": 0.35, "lluvia": 0.0, "exp": 1.05},
	"noche": {"sol": [0.62, -0.45], "luz": [0.30, 0.40, 0.62], "cenit": [0.0035, 0.0065, 0.020], "medio": [0.010, 0.019, 0.047], "horizonte": [0.030, 0.047, 0.090], "ambiente": [0.036, 0.054, 0.10], "disco": 0.55, "halo": 0.55, "nublado": 0.0, "noche": 1.0, "lluvia": 0.0, "exp": 1.55},
	"tormenta": {"sol": [0.7, 0.6], "luz": [0.40, 0.45, 0.50], "cenit": [0.050, 0.062, 0.080], "medio": [0.080, 0.097, 0.118], "horizonte": [0.150, 0.172, 0.195], "ambiente": [0.150, 0.180, 0.220], "disco": 0.0, "halo": 0.12, "nublado": 1.0, "noche": 0.75, "lluvia": 1.0, "exp": 1.35},
	"amanecer": {"sol": [0.15, -0.75], "luz": [3.4, 1.95, 1.02], "cenit": [0.09, 0.17, 0.38], "medio": [0.38, 0.40, 0.56], "horizonte": [0.95, 0.62, 0.40], "ambiente": [0.40, 0.38, 0.46], "disco": 1.0, "halo": 1.5, "nublado": 0.0, "noche": 0.12, "lluvia": 0.0, "exp": 1.05},
	"escampa": {"sol": [0.40, 2.3], "luz": [4.0, 3.25, 2.35], "cenit": [0.04, 0.11, 0.26], "medio": [0.18, 0.31, 0.48], "horizonte": [0.60, 0.67, 0.70], "ambiente": [0.36, 0.45, 0.56], "disco": 1.0, "halo": 1.2, "nublado": 0.16, "noche": 0.0, "lluvia": 0.0, "exp": 1.05},
}
const NIEBLA = {"dia": 1.0, "atardecer": 1.3, "noche": 1.3, "tormenta": 4.0, "escampa": 1.2, "amanecer": 1.5}

var hora = "dia"
var de: Dictionary
var a: Dictionary
var k = 1.0
var V: Dictionary = {}
var sol: DirectionalLight3D
var env: Environment
var cielo: ShaderMaterial
var lluvia: MultiMeshInstance3D
var lluvia_mat: ShaderMaterial
var mar: Array = []
var prox = 3.0
var trt = 9.0
var destello = 0.0
var rayo: MeshInstance3D
var faros: Array = []
var son: Sonido
var cae = 0.0

func arma(s: DirectionalLight3D, e: Environment, sonido: Sonido) -> void:
	sol = s; env = e; son = sonido
	cielo = ShaderMaterial.new(); cielo.shader = load("res://cielo.gdshader")
	var sky = Sky.new(); sky.sky_material = cielo; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL; sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	# Lluvia: gotas alargadas alrededor de la cámara.
	lluvia_mat = ShaderMaterial.new(); lluvia_mat.shader = load("res://lluvia.gdshader")
	var q = QuadMesh.new(); q.size = Vector2(1, 2); q.center_offset = Vector3(0.5, 0, 0)
	var mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = 5200
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	lluvia = MultiMeshInstance3D.new(); lluvia.multimesh = mm; lluvia.material_override = lluvia_mat
	lluvia.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5)); lluvia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lluvia)
	# Mar de nubes: un manto a media montaña que se atraviesa subiendo y queda abajo al llegar arriba.
	var nm = ShaderMaterial.new(); nm.shader = load("res://nubes.gdshader")
	var nt = NoiseTexture2D.new(); nt.seamless = true; nt.generate_mipmaps = true; nt.width = 256; nt.height = 256
	var fn = FastNoiseLite.new(); fn.fractal_octaves = 5; fn.frequency = 0.012; nt.noise = fn
	nm.set_shader_parameter("ruido", nt)
	for i in 2:
		var pl = MeshInstance3D.new(); var pm = PlaneMesh.new(); pm.size = Vector2(12000, 12000); pl.mesh = pm
		var m2: ShaderMaterial = nm.duplicate(); m2.set_shader_parameter("capa", float(i))
		pl.material_override = m2; pl.position.y = 640.0 + i * 45.0; pl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pl); mar.append(pl)
	# Rayo
	rayo = MeshInstance3D.new(); rayo.mesh = ImmediateMesh.new()
	var rm = StandardMaterial3D.new(); rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rm.albedo_color = Color(0.8, 0.85, 1.0)
	rm.emission_enabled = true; rm.emission = Color(0.7, 0.8, 1.0); rm.emission_energy_multiplier = 12.0; rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	rayo.material_override = rm; rayo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; rayo.visible = false
	add_child(rayo)
	poner(hora)

func faroles(modelo: Node3D, e: Dictionary) -> void:
	for f in faros: f.queue_free()
	faros = []
	var zs = []; for q in e.caja: zs.append(float(q[2]))
	for s in [-1.0, 1.0]:
		var l = SpotLight3D.new(); l.spot_range = 70.0; l.spot_angle = 32.0; l.spot_attenuation = 0.8; l.light_energy = 0.0
		l.light_color = Color(1.0, 0.92, 0.78); l.shadow_enabled = false
		l.position = Vector3(s * float(e.ancho) * 0.95, float(e.cdm) + 0.15, zs.min() - 0.1); l.rotation.x = -0.06
		modelo.add_child(l); faros.append(l)

func _col(x: Array) -> Color:
	return Color(x[0], x[1], x[2])

func poner(h: String) -> void:
	hora = h; de = V.duplicate() if V.size() else C[h]; a = C[h]; k = 0.0 if V.size() else 1.0
	_mezcla(1.0 if k >= 1.0 else 0.0)

func siguiente() -> String:
	poner(ORDEN[(ORDEN.find(hora) + 1) % ORDEN.size()])
	return NOMBRE[hora] + AVISO.get(hora, "")

func _mezcla(t: float) -> void:
	var e = t * t * (3.0 - 2.0 * t)
	for n in a:
		if a[n] is Array: V[n] = []; for i in a[n].size(): V[n].append(lerp(float(de[n][i]), float(a[n][i]), e))
		else: V[n] = lerp(float(de[n]), float(a[n]), e)

func lluvia_k() -> float:
	return max(0.0, (float(V.lluvia) - 0.35) / 0.65)

func paso(dt: float, cam: Camera3D, vel: Vector3, altura_cam: float) -> void:
	if k < 1.0: k = min(1.0, k + dt / 1.5); _mezcla(k)
	var s: Array = V.sol
	var d = Vector3(cos(s[0]) * sin(s[1]), sin(s[0]), -cos(s[0]) * cos(s[1]))
	var luz = _col(V.luz)
	var fuerza = max(luz.r, max(luz.g, luz.b))
	sol.light_color = luz / max(0.001, fuerza)
	sol.light_energy = fuerza * 0.42 * (0.0 if d.y < -0.05 else 1.0) + destello * 2.0
	sol.look_at_from_position(Vector3.ZERO, -d if d.y > 0.0 else Vector3(-d.x, abs(d.y), -d.z), Vector3.UP)
	var hz = _col(V.horizonte)
	cielo.set_shader_parameter("cenit", _col(V.cenit)); cielo.set_shader_parameter("medio", _col(V.medio)); cielo.set_shader_parameter("horizonte", hz)
	cielo.set_shader_parameter("sol_dir", d); cielo.set_shader_parameter("sol_col", luz); cielo.set_shader_parameter("disco", V.disco); cielo.set_shader_parameter("halo", V.halo)
	cielo.set_shader_parameter("nublado", V.nublado); cielo.set_shader_parameter("noche", V.noche); cielo.set_shader_parameter("rayo", destello)
	env.ambient_light_energy = 0.55 + 0.45 * (1.0 - float(V.noche))
	env.tonemap_exposure = 1.15 * float(V.exp)
	env.fog_light_color = env.fog_light_color.lerp(hz * 1.1, 0.5)
	env.fog_density *= NIEBLA.get(hora, 1.0)
	# Farolas del carro: de noche, al atardecer y en el aguacero.
	for f in faros: f.light_energy = 3.5 * clamp(float(V.noche) * 1.3, 0.0, 1.0); f.visible = f.light_energy > 0.01
	# Lluvia
	var ll = lluvia_k()
	lluvia.visible = ll > 0.02
	cae = fmod(cae + dt * 42.0, 5600.0)
	lluvia_mat.set_shader_parameter("cae", cae); lluvia_mat.set_shader_parameter("cant", ll); lluvia_mat.set_shader_parameter("vel", vel)
	lluvia_mat.set_shader_parameter("amb", _col(V.ambiente) + Color(destello, destello, destello) * 0.34)
	for m in mar:
		m.position.x = cam.global_position.x; m.position.z = cam.global_position.z
		m.material_override.set_shader_parameter("luz", _col(V.ambiente) * 1.6 + luz * 0.12)
		m.material_override.set_shader_parameter("debajo", 1.0 if altura_cam < m.position.y else 0.0)
	# Rayos con trueno
	if ll > 0.5:
		prox -= dt
		if prox < 0.0: prox = 2.5 + randf() * 7.0; _descarga(cam.global_position)
	trt += dt
	var f2 = 1.0 if trt < 0.09 else (0.15 if trt < 0.14 else (0.85 if trt < 0.22 else max(0.0, 0.7 - (trt - 0.22) * 2.6)))
	destello = f2 if trt < 0.6 else 0.0
	rayo.visible = destello > 0.02

func _descarga(c: Vector3) -> void:
	var w = randf() * TAU; var d = 1800.0 + randf() * 4500.0
	var q = Vector3(c.x + cos(w) * d, 1700.0, c.z + sin(w) * d)
	var im: ImmediateMesh = rayo.mesh; im.clear_surfaces(); im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var n = [0]
	var rama = func(rec, o: Vector3, ang: float, paso: float, grueso: float, prof: int):
		var b = o
		while b.y > 5.0 and n[0] < 90:
			var aa = b
			b = b + Vector3((randf() - 0.5 + ang) * paso * 0.9, -paso * (0.6 + randf() * 0.6), (randf() - 0.5) * paso * 0.9)
			var l = (b - aa).cross(aa - c).normalized() * grueso * aa.distance_to(c) * 0.0042
			im.surface_add_vertex(aa - l); im.surface_add_vertex(aa + l); im.surface_add_vertex(b + l)
			im.surface_add_vertex(aa - l); im.surface_add_vertex(b + l); im.surface_add_vertex(b - l)
			n[0] += 1
			if prof < 2 and randf() < 0.18: rec.call(rec, b, (randf() - 0.5) * 2.6, paso * 0.6, grueso * 0.4, prof + 1)
			if prof and randf() < 0.12: break
	rama.call(rama, q, 0.0, 95.0, 1.0, 0)
	im.surface_end()
	trt = 0.0
	if son: get_tree().create_timer(d / 340.0 * 0.26).timeout.connect(func(): son.toca("res://son/thunder_01.ogg", clamp(1.6 - d / 5000.0, 0.4, 1.4), 0.7 + randf() * 0.3))
