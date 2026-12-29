# Lo de abajo del carro: largueros del chasis, palieres y diferencial en cada eje con tracción, amortiguadores y
# resortes que se estiran con la suspensión, cardán, cárter, tanque y el tubo de escape con su silenciador.
# Se arma sobre el modelo del carro y se mueve con las ruedas en cada cuadro. Sin sombras: no se ven desde lejos.
extends Node3D

var esp: Dictionary
var piezas := {}
var R0 := 0.0   # alto de las ruedas en reposo (centro)

static var mats := {}
static func mat(nombre: String) -> StandardMaterial3D:
	if mats.has(nombre): return mats[nombre]
	var m = StandardMaterial3D.new()
	match nombre:
		"hierro": m.albedo_color = Color(0.09, 0.09, 0.09); m.metallic = 0.55; m.roughness = 0.62
		"grasa": m.albedo_color = Color(0.05, 0.045, 0.04); m.metallic = 0.3; m.roughness = 0.4
		"oxido": m.albedo_color = Color(0.28, 0.14, 0.07); m.metallic = 0.4; m.roughness = 0.8
		"cromo": m.albedo_color = Color(0.75, 0.75, 0.76); m.metallic = 1.0; m.roughness = 0.18
		"resorte": m.albedo_color = Color(0.55, 0.12, 0.08); m.metallic = 0.3; m.roughness = 0.5
		"barro": m.albedo_color = Color(0.22, 0.16, 0.1); m.roughness = 0.95
	mats[nombre] = m
	return m

func _pieza(clave: String, malla: Mesh, material: String) -> MeshInstance3D:
	var mi = MeshInstance3D.new(); mi.mesh = malla; mi.material_override = mat(material)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); piezas[clave] = mi
	return mi

func _caja(x: float, y: float, z: float) -> BoxMesh:
	var b = BoxMesh.new(); b.size = Vector3(x, y, z); return b

func _tubo(r: float, l: float = 1.0) -> CylinderMesh:
	var c = CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = l; c.radial_segments = 10; c.rings = 1; return c

func arma(e: Dictionary) -> void:
	esp = e
	var an = float(e.ancho); var ej: Array = e.ejes; var ra = float(e.radio)
	var largo = float(ej[1]) - float(ej[0])
	R0 = ra
	var yc = ra + 0.12
	# largueros
	for s in [-1, 1]:
		var l = _pieza("larguero%d" % s, _caja(0.08, 0.12, largo + 0.9), "hierro")
		l.position = Vector3(s * an * 0.55, yc, (float(ej[0]) + float(ej[1])) * 0.5)
	# travesaños
	for z in [float(ej[0]) - 0.3, (float(ej[0]) + float(ej[1])) * 0.5, float(ej[1]) + 0.3]:
		var t = _pieza("trav%.2f" % z, _caja(an * 1.1, 0.07, 0.07), "hierro"); t.position = Vector3(0, yc, z)
	# cárter del motor y caja de cambios
	var c = _pieza("carter", _caja(an * 0.55, 0.16, 0.55), "grasa"); c.position = Vector3(0, yc - 0.06, float(ej[0]) + 0.15)
	var cj = _pieza("caja", _caja(an * 0.35, 0.18, 0.5), "grasa"); cj.position = Vector3(0, yc - 0.02, float(ej[0]) + 0.7)
	# tanque de combustible
	var tq = _pieza("tanque", _caja(an * 0.7, 0.2, 0.5), "hierro"); tq.position = Vector3(-an * 0.15, yc - 0.03, float(ej[1]) - 0.55)
	# escape: tubo a lo largo, silenciador y la punta detrás del eje de atrás
	var ex = _pieza("escape", _tubo(0.028, largo + 0.6), "oxido"); ex.rotation.x = PI * 0.5
	ex.position = Vector3(an * 0.3, yc - 0.1, (float(ej[0]) + float(ej[1])) * 0.5 + 0.35)
	var si = _pieza("silenciador", _tubo(0.085, 0.55), "oxido"); si.rotation.x = PI * 0.5; si.position = Vector3(an * 0.3, yc - 0.1, float(ej[1]) - 0.1)
	var pu = _pieza("punta", _tubo(0.032, 0.12), "cromo"); pu.rotation.x = PI * 0.5; pu.position = Vector3(an * 0.3, yc - 0.1, float(ej[1]) + 0.95)
	# por eje: palieres (izq y der), diferencial si tiene tracción, amortiguadores y resortes
	var trac: Array = e.get("trac", [0.5, 0.5])
	for a in 2:
		var motriz = float(trac[a]) > 0.01
		for s in [-1, 1]:
			_pieza("palier%d%d" % [a, s], _tubo(0.035), "grasa" if motriz else "hierro")
			_pieza("amort%d%d" % [a, s], _tubo(0.022), "cromo")
			_pieza("resorte%d%d" % [a, s], _tubo(0.055), "resorte")
		if motriz:
			var d = SphereMesh.new(); d.radius = 0.13; d.height = 0.22; d.radial_segments = 12; d.rings = 6
			_pieza("dif%d" % a, d, "grasa")
	if float(trac[1]) > 0.01: _pieza("cardan", _tubo(0.03), "hierro")
	if float(trac[0]) > 0.01 and float(trac[1]) > 0.01: _pieza("cardan_ad", _tubo(0.03), "hierro")

# Pone un cilindro entre dos puntos (en coordenadas del carro).
func _entre(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d = b - a; var l = d.length()
	if l < 0.001: return
	var y = d / l
	var x = y.cross(Vector3.FORWARD if abs(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z = x.cross(y)
	mi.transform = Transform3D(Basis(x, y * l, z), (a + b) * 0.5)

# ruedas: posiciones de los centros de las 4 ruedas (0 y 1 adelante, 2 y 3 atrás; pares a la izquierda).
func paso(ruedas: Array) -> void:
	var an = float(esp.ancho); var yc = R0 + 0.12
	for a in 2:
		var izq: Vector3 = ruedas[a * 2]; var der: Vector3 = ruedas[a * 2 + 1]
		var centro = Vector3(0, (izq.y + der.y) * 0.5 + 0.02, (izq.z + der.z) * 0.5)
		if piezas.has("dif%d" % a): piezas["dif%d" % a].position = centro
		for s in [-1, 1]:
			var w: Vector3 = izq if s < 0 else der
			_entre(piezas["palier%d%d" % [a, s]], centro, w)
			var abajo = Vector3(w.x * 0.78, w.y + 0.03, w.z + (0.12 if a == 0 else -0.12))
			var arriba = Vector3(s * an * 0.55, yc + 0.08, abajo.z)
			_entre(piezas["amort%d%d" % [a, s]], abajo, arriba)
			var ma = abajo.lerp(arriba, 0.35); var mb = abajo.lerp(arriba, 0.85)
			_entre(piezas["resorte%d%d" % [a, s]], ma, mb)
	var dt: Vector3 = Vector3(0, yc - 0.02, float(esp.ejes[0]) + 0.95)
	if piezas.has("cardan"):
		var dr = Vector3(0, (ruedas[2].y + ruedas[3].y) * 0.5 + 0.02, (ruedas[2].z + ruedas[3].z) * 0.5)
		_entre(piezas["cardan"], dt, dr)
	if piezas.has("cardan_ad"):
		var df = Vector3(0, (ruedas[0].y + ruedas[1].y) * 0.5 + 0.02, (ruedas[0].z + ruedas[1].z) * 0.5)
		_entre(piezas["cardan_ad"], Vector3(0.12, yc - 0.04, float(esp.ejes[0]) + 0.7), df + Vector3(0.12, 0, 0))
