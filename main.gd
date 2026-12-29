# Prueba de Cordillera en Godot: un cuadro real de 1,6 km de la Trocha de los cerros, con sus plantas y el Arriero.
extends Node3D

const D := "res://datos/"
var n: int
var R: float
var P: float
var alto: PackedFloat32Array
var via: Array
var carro: VehicleBody3D
var cam: Camera3D
var prueba := false
var salida := ""
var t := 0.0
var cuadros: Array = []
var fotos := [8.0, 15.0, 22.0]
var cursor := 0
var cabina := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--prueba": prueba = true
		if a.begins_with("--salida="): salida = a.substr(9)
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(D + "via.json"))
	n = int(info.n); R = float(info.R); P = float(info.P); via = info.via
	alto = FileAccess.get_file_as_bytes(D + "alto.f32").to_float32_array()
	var dv := FileAccess.get_file_as_bytes(D + "dvia.f32").to_float32_array()
	var t0 := Time.get_ticks_msec()
	_entorno(); _terreno(dv); _plantas(); _carro(info)
	print("armado ms ", Time.get_ticks_msec() - t0)
	if prueba: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

func _entorno() -> void:
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-34, -40, 0)
	sol.light_energy = 1.25
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 320.0
	sol.directional_shadow_blend_splits = true
	add_child(sol)
	var sky := Sky.new()
	var cm := ProceduralSkyMaterial.new()
	cm.sky_top_color = Color(0.16, 0.36, 0.72)
	cm.sky_horizon_color = Color(0.62, 0.74, 0.86)
	cm.ground_horizon_color = Color(0.55, 0.6, 0.62)
	cm.ground_bottom_color = Color(0.2, 0.22, 0.2)
	cm.sun_angle_max = 20.0
	cm.energy_multiplier = 1.1
	sky.sky_material = cm
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.fog_light_color = Color(0.66, 0.74, 0.84)
	env.ssao_enabled = true
	env.ssil_enabled = true
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.00025
	env.fog_aerial_perspective = 0.7
	env.fog_sky_affect = 0.25
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0015
	env.volumetric_fog_length = 120.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.fov = 66.0
	cam.far = 3000.0
	add_child(cam)

func _terreno(dv: PackedFloat32Array) -> void:
	var lo := 1e9; var hi := -1e9
	for v in alto: lo = min(lo, v); hi = max(hi, v)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(2 * R, 2 * R)
	mesh.subdivide_width = n - 2
	mesh.subdivide_depth = n - 2
	mesh.custom_aabb = AABB(Vector3(-R, lo - 5, -R), Vector3(2 * R, hi - lo + 10, 2 * R))
	var m := ShaderMaterial.new()
	m.shader = load("res://terreno.gdshader")
	m.set_shader_parameter("alto", ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RF, alto.to_byte_array())))
	m.set_shader_parameter("dvia", ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RF, dv.to_byte_array())))
	var ru := NoiseTexture2D.new()
	ru.seamless = true; ru.generate_mipmaps = true; ru.width = 512; ru.height = 512
	ru.noise = FastNoiseLite.new()
	m.set_shader_parameter("ruido", ru)
	m.set_shader_parameter("R", R); m.set_shader_parameter("P", P); m.set_shader_parameter("n", n)
	var tx := {"pasto": "leafy_grass", "hojas": "leaves_forest_ground", "roca": "rock_face_03", "barro": "muddy_tracks", "trocha": "red_dirt_mud_01"}
	for k in tx:
		m.set_shader_parameter(k + "_c", load("res://tex/%s-Diffuse.jpg" % tx[k]))
		m.set_shader_parameter(k + "_n", load("res://tex/%s-nor_gl.jpg" % tx[k]))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	add_child(mi)
	# choque: el mismo relieve, a la mitad de alto y escalado x2 (la forma solo deja escalar parejo)
	var cuerpo := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = n; hm.map_depth = n
	var mitad := PackedFloat32Array(); mitad.resize(alto.size())
	for i in alto.size(): mitad[i] = alto[i] / P
	hm.map_data = mitad
	forma.shape = hm
	forma.scale = Vector3(P, P, P)
	cuerpo.add_child(forma)
	add_child(cuerpo)

func altura(x: float, z: float) -> float:
	var u: float = clamp((x + R) / P, 0.0, n - 1.001); var v: float = clamp((z + R) / P, 0.0, n - 1.001)
	var a := int(u); var b := int(v); var fu := u - a; var fv := v - b
	var h00 := alto[b * n + a]; var h10 := alto[b * n + a + 1]; var h01 := alto[(b + 1) * n + a]; var h11 := alto[(b + 1) * n + a + 1]
	return lerp(lerp(h00, h10, fu), lerp(h01, h11, fu), fv)

func _plantas() -> void:
	var esc: Node = load(D + "plantas.glb").instantiate()
	var mallas := {}
	for m in esc.find_children("*", "MeshInstance3D", true, false): mallas[String(m.name)] = m.mesh
	var tipos: Array = JSON.parse_string(FileAccess.get_file_as_string(D + "copias.json"))
	var total := 0
	for tp in tipos:
		var mesh: Mesh = mallas.get(tp.nm)
		if mesh == null: print("falta ", tp.nm); continue
		for s in mesh.get_surface_count():
			var mat = mesh.surface_get_material(s)
			if mat is StandardMaterial3D:
				mat = mat.duplicate()
				mat.vertex_color_use_as_albedo = true
				if mat.albedo_texture == null and mat.albedo_color.v > 0.9:
					mat.albedo_texture = load("res://tex/rock_face_03-Diffuse.jpg")
					mat.normal_enabled = true
					mat.normal_texture = load("res://tex/rock_face_03-nor_gl.jpg")
					mat.uv1_triplanar = true
					mat.uv1_scale = Vector3(0.6, 0.6, 0.6)
					mat.albedo_color = Color(0.82, 0.8, 0.76)
					mat.roughness = 0.85
				if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or mat.alpha_scissor_threshold > 0.0:
					mat.backlight_enabled = true
					mat.backlight = Color(0.35, 0.45, 0.2)
				mesh.surface_set_material(s, mat)
		var L: Array = tp.L
		var color: bool = L[0].size() >= 19
		var trozos := {}
		for q in L:
			var k := Vector2i(int(floor(q[12] / 128.0)), int(floor(q[14] / 128.0)))
			if not trozos.has(k): trozos[k] = []
			trozos[k].append(q)
		var radio := mesh.get_aabb().size.length()
		for k in trozos:
			var Q: Array = trozos[k]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = color
			mm.mesh = mesh
			mm.instance_count = Q.size()
			for i in Q.size():
				var q: Array = Q[i]
				var b := Basis(Vector3(q[0], q[1], q[2]), Vector3(q[4], q[5], q[6]), Vector3(q[8], q[9], q[10]))
				mm.set_instance_transform(i, Transform3D(b, Vector3(q[12], q[13], q[14])))
				if color: mm.set_instance_color(i, Color(q[16], q[17], q[18]))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.visibility_range_end = clamp(radio * 110.0, 220.0, 1500.0)
			mi.visibility_range_end_margin = 40.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if radio < 1.5: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			total += Q.size()
	print("plantas ", total)

func _carro(info: Dictionary) -> void:
	carro = VehicleBody3D.new()
	carro.mass = 1700.0
	var modelo: Node3D = load(D + "arriero.glb").instantiate()
	modelo.rotation.y = PI
	carro.add_child(modelo)
	add_child(carro)
	var caja := AABB(); var primero := true
	for m in modelo.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = m.global_transform * m.get_aabb()
		if primero: caja = bb; primero = false
		else: caja = caja.merge(bb)
	print("carro caja ", caja)
	# llantas de verdad: cada rueda del modelo pasa a girar y doblar con su VehicleWheel3D
	var centro := caja.get_center()
	for i in 4:
		var r: Node3D = modelo.find_child("rueda%d" % i, true, false)
		if r == null: print("sin rueda ", i); continue
		var bb := AABB(); var pri := true
		for m in r.find_children("*", "MeshInstance3D", true, false) + ([r] if r is MeshInstance3D else []):
			var b2: AABB = m.global_transform * m.get_aabb()
			if pri: bb = b2; pri = false
			else: bb = bb.merge(b2)
		var w := VehicleWheel3D.new()
		var del := bb.get_center().z > centro.z
		w.position = bb.get_center()
		carro.add_child(w)
		r.reparent(w, true)
		w.wheel_radius = bb.size.y * 0.5
		w.wheel_rest_length = 0.24
		w.position.y += 0.15
		w.suspension_travel = 0.28
		w.suspension_stiffness = 38.0
		w.suspension_max_force = 16000.0
		w.damping_compression = 2.6
		w.damping_relaxation = 3.4
		w.wheel_friction_slip = 2.4
		w.wheel_roll_influence = 0.25
		w.use_as_traction = true
		w.use_as_steering = del
		print("rueda ", i, " radio ", snappedf(w.wheel_radius, 0.01), " del ", del)
	var forma := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(caja.size.x * 0.95, caja.size.y * 0.5, caja.size.z * 0.96)
	forma.shape = bx
	forma.position = caja.get_center() + Vector3(0, caja.size.y * 0.12, 0)
	carro.add_child(forma)
	carro.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	carro.center_of_mass = Vector3(0, caja.position.y + 0.6, caja.get_center().z)
	var c: Array = info.carro
	carro.global_position = Vector3(c[0], altura(c[0], c[2]) + 0.9, c[2])
	carro.rotation.y = float(info.rumbo) + PI
	cam.global_position = carro.global_position + Vector3(0, 3, 0) - carro.global_basis.z * 8.0
	for i in via.size():
		if Vector2(via[i][1] - c[0], via[i][3] - c[2]).length() < Vector2(via[cursor][1] - c[0], via[cursor][3] - c[2]).length(): cursor = i

func _unhandled_input(e: InputEvent) -> void:
	var tecla: bool = e is InputEventKey and e.pressed and not e.echo
	if (tecla and e.keycode == KEY_C) or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_Y): cabina = not cabina
	if (tecla and e.keycode == KEY_R) or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_BACK): _rescata()
	if tecla and e.keycode == KEY_ESCAPE: get_tree().quit()

func _rescata() -> void:
	var p := carro.global_position; var mejor := 0
	for i in via.size():
		if Vector2(via[i][1] - p.x, via[i][3] - p.z).length() < Vector2(via[mejor][1] - p.x, via[mejor][3] - p.z).length(): mejor = i
	var q: Array = via[mejor]; var q2: Array = via[min(via.size() - 1, mejor + 2)]
	carro.linear_velocity = Vector3.ZERO; carro.angular_velocity = Vector3.ZERO
	carro.global_transform = Transform3D(Basis(Vector3.UP, atan2(q2[1] - q[1], q2[3] - q[3])), Vector3(q[1], altura(q[1], q[3]) + 0.8, q[3]))

func _physics_process(dt: float) -> void:
	var gas := 0.0; var fre := 0.0; var giro := 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): gas = 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): fre = 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): giro += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): giro -= 1.0
	if Input.get_connected_joypads().size() > 0:
		var jx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		if abs(jx) > 0.08: giro -= jx
		gas = max(gas, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT))
		fre = max(fre, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT))
	var p := carro.global_position
	var v := carro.linear_velocity.dot(carro.global_basis.z)
	if prueba:
		var mejor := cursor
		for i in range(max(0, cursor - 20), min(via.size(), cursor + 40)):
			if Vector2(via[i][1] - p.x, via[i][3] - p.z).length() < Vector2(via[mejor][1] - p.x, via[mejor][3] - p.z).length(): mejor = i
		cursor = mejor
		var o: Array = via[min(via.size() - 1, cursor + 6 + int(abs(v) * 0.4))]
		var loc := carro.global_transform.affine_inverse() * Vector3(o[1], o[2], o[3])
		giro = clamp(atan2(loc.x, loc.z) * 2.0, -1.0, 1.0)
		gas = 1.0 if v < 15.0 else 0.0
		fre = 0.0
	carro.engine_force = gas * 8000.0 - (fre * 3200.0 if v < 1.0 else 0.0)
	carro.brake = fre * 70.0 if v > 1.0 else 0.0
	carro.steering = move_toward(carro.steering, giro * 0.55 / (1.0 + abs(v) * 0.035), dt * 2.8)

func _process(dt: float) -> void:
	var fw := carro.global_basis.z; fw.y = 0; fw = fw.normalized()
	if cabina:
		cam.global_transform = carro.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0.38, 1.55, 0.15))
		return _mide(dt)
	var obj := carro.global_position + Vector3(0, 1.8, 0) - fw * 5.2
	obj.y = max(obj.y, altura(obj.x, obj.z) + 0.8)
	cam.global_position = cam.global_position.lerp(obj, 1.0 - exp(-dt * 7.0))
	cam.look_at(carro.global_position + fw * 3.0 + Vector3(0, 0.95, 0))
	_mide(dt)

func _mide(dt: float) -> void:
	if not prueba: return
	t += dt
	if t > 3.0: cuadros.append(dt * 1000.0)
	if fotos.size() and t > fotos[0]:
		fotos.pop_front()
		get_viewport().get_texture().get_image().save_jpg("%s/godot_%d.jpg" % [salida, int(t)], 0.9)
	if t > 25.0:
		cuadros.sort()
		var largos := cuadros.filter(func(x): return x > 33.0).size()
		print("cuadros ", cuadros.size(), " | mediana ", snappedf(cuadros[cuadros.size() / 2], 0.1), " ms | peor1% ", snappedf(cuadros[int(cuadros.size() * 0.99)], 0.1), " | max ", snappedf(cuadros[-1], 0.1), " | largos ", largos, " | fps ", snappedf(cuadros.size() / 22.0, 1))
		print("dibujos ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " triangulos ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " memoria video MB ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
		print("carro en ", carro.global_position, " cursor ", cursor, "/", via.size())
		get_tree().quit()
