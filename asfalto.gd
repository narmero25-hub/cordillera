# Vías pavimentadas: se arman en pedazos de unos 300 m a partir del trazado (tipo de tramo de cada punto).
# Los tramos de tierra los pinta el suelo; aquí solo va lo que en el juego viejo era asfalto.
# Se carga con preload desde mapa.gd (sin class_name: así no depende de la lista de clases de Godot).
extends Node3D

const ASF = [0, 1, 2, 3, 6]   # autopista, calle, rápida, puerto, cruce
const PEDAZO = 150

var mat: ShaderMaterial

func arma(M: Node, tipos: PackedByteArray) -> void:
	mat = ShaderMaterial.new(); mat.shader = load("res://asfalto.gdshader")
	# M.textura busca primero las de Poly Haven (tex/ph/) y si no están usa las de siempre
	for q in ["lis", "agr", "rem"]:
		mat.set_shader_parameter(q + "_c", M.textura("via-" + q))
	mat.set_shader_parameter("lis_n", M.textura("via-lis-n")); mat.set_shader_parameter("agr_n", M.textura("via-agr-n"))
	mat.set_shader_parameter("ruido", M.ruido)
	var via: PackedFloat32Array = M.via
	var n: int = M.nvia
	var i = 0
	var hechos = 0
	while i < n - 1:
		# junta un tramo seguido de asfalto
		while i < n - 1 and not (int(tipos[i]) in ASF): i += 1
		var j = i
		while j < n - 1 and (int(tipos[j]) in ASF) and j - i < PEDAZO: j += 1
		if j - i >= 2:
			_tira(via, tipos, i, min(j + 1, n - 1)); hechos += 1
		i = j
	print("asfalto: ", hechos, " pedazos")

func _tira(via: PackedFloat32Array, tipos: PackedByteArray, a: int, b: int) -> void:
	var st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var L = [-1.0, -0.6, -0.25, 0.0, 0.25, 0.6, 1.0]
	var s = 0.0
	var o = Vector3(via[a * 6], via[a * 6 + 1], via[a * 6 + 2])
	var cols = 0
	for i in range(a, b + 1):
		var p = Vector3(via[i * 6], via[i * 6 + 1] + 0.035, via[i * 6 + 2])
		if i > a: s += p.distance_to(Vector3(via[(i - 1) * 6], via[(i - 1) * 6 + 1] + 0.035, via[(i - 1) * 6 + 2]))
		var h = via[i * 6 + 3]
		var lat = Vector3(-cos(h), 0, -sin(h))
		var au = int(tipos[i]) == 0
		var W = 8.9 if au else 3.95
		for k in L.size():
			var l = L[k] * W
			st.set_color(Color(1.0 if au else 0.0, 0, 0))
			st.set_uv(Vector2(l, s))
			st.set_normal(Vector3.UP)
			st.add_vertex(p + lat * l - o)
		cols += 1
	var nk = L.size()
	for r in cols - 1:
		for k in nk - 1:
			var v = r * nk + k
			st.add_index(v); st.add_index(v + nk); st.add_index(v + 1)
			st.add_index(v + 1); st.add_index(v + nk); st.add_index(v + nk + 1)
	st.generate_normals(); st.generate_tangents()
	var mi = MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat
	mi.position = o; mi.visibility_range_end = 1800.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
