# Menú de Cordillera: al abrir y con Esc / Options. Se maneja con ratón, teclado o mando (flechas y X).
class_name Menu
extends CanvasLayer

var M: Node
var caja: VBoxContainer
var panel: PanelContainer
var titulo: Label
var nota: Label
var nombres: Dictionary
var abierto = false
var b_carro: Button
var b_mapa: Button
var b_hora: Button
var b_manejo: Button
var b_caja: Button
var b_cal: Button
var b_crear: Button
var entrada: LineEdit

func _online_crear() -> void:
	if M.red.estado != "fuera": M.red.sal()
	else: M.red.crear()
	_pinta()

func _online_unir() -> void:
	var c = entrada.text.strip_edges().to_upper()
	if c.length() < 5: M.avisa("Escribe el código de 5 letras que te pasaron."); return
	M.red.unir(c); cierra()
const RUTA_AJ = "user://ajustes.json"

var b_ir: Button
var NAR = Color(0.98, 0.66, 0.22)
var CLARO = Color(0.98, 0.96, 0.9)

func arma(mapa: Node) -> void:
	M = mapa
	nombres = JSON.parse_string(FileAccess.get_file_as_string("res://carros/nombres.json"))
	layer = 10
	var fondo = ColorRect.new(); fondo.color = Color(0.02, 0.03, 0.03, 0.6); fondo.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(fondo)
	var centro = CenterContainer.new(); centro.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(centro)
	panel = PanelContainer.new()
	var st = StyleBoxFlat.new(); st.bg_color = Color(0.06, 0.07, 0.07, 0.94); st.set_corner_radius_all(26)
	st.border_color = Color(1, 1, 1, 0.07); st.set_border_width_all(1)
	st.content_margin_left = 36; st.content_margin_right = 36; st.content_margin_top = 26; st.content_margin_bottom = 24
	st.shadow_color = Color(0, 0, 0, 0.45); st.shadow_size = 24
	panel.add_theme_stylebox_override("panel", st)
	panel.custom_minimum_size = Vector2(0, 0)
	centro.add_child(panel)
	var raiz = VBoxContainer.new(); raiz.add_theme_constant_override("separation", 8); panel.add_child(raiz)
	caja = raiz
	titulo = Label.new(); titulo.text = "Cordillera"; titulo.add_theme_font_size_override("font_size", 46); titulo.add_theme_color_override("font_color", CLARO); caja.add_child(titulo)
	var sub = Label.new(); sub.text = "Trocha, montaña y barro"; sub.add_theme_font_size_override("font_size", 18); sub.add_theme_color_override("font_color", NAR); caja.add_child(sub)
	_espacio(6)
	# dos columnas: a la izquierda lo de manejar (ruta y carro), a la derecha ajustes y amigos
	var cols = HBoxContainer.new(); cols.add_theme_constant_override("separation", 28); raiz.add_child(cols)
	var izq = VBoxContainer.new(); izq.add_theme_constant_override("separation", 8); cols.add_child(izq)
	var der = VBoxContainer.new(); der.add_theme_constant_override("separation", 8); cols.add_child(der)
	caja = izq
	b_ir = _boton("Manejar", func(): cierra(), true)
	_seccion("Carro")
	b_mapa = _boton("", func(): _mapa(1)); b_mapa.visible = false   # un solo mapa abierto
	b_carro = _boton("", func(): _carro(1))
	nota = Label.new(); nota.autowrap_mode = TextServer.AUTOWRAP_WORD; nota.custom_minimum_size = Vector2(400, 0); nota.add_theme_font_size_override("font_size", 15); nota.add_theme_color_override("font_color", Color(1, 1, 1, 0.55)); caja.add_child(nota)
	caja = der
	_seccion("Ajustes")
	b_hora = _boton("", func(): M.clima.siguiente(); _pinta(); guarda())
	b_manejo = _boton("", func(): M.coche.manejo = M.ORDEN_M[(M.ORDEN_M.find(M.coche.manejo) + 1) % M.ORDEN_M.size()]; _pinta(); guarda())
	b_caja = _boton("", func(): M.manual = not M.manual; _pinta(); guarda())
	b_cal = _boton("", func(): M.pon_calidad((M.calidad + 1) % 3); _pinta(); guarda())
	_seccion("Jugar con amigos")
	b_crear = _boton("", func(): _online_crear())
	var fila = HBoxContainer.new(); fila.add_theme_constant_override("separation", 8)
	entrada = LineEdit.new(); entrada.placeholder_text = "Código"; entrada.max_length = 5; entrada.custom_minimum_size = Vector2(150, 44)
	entrada.add_theme_font_size_override("font_size", 20); entrada.text_submitted.connect(func(_x): _online_unir())
	var se = StyleBoxFlat.new(); se.bg_color = Color(1, 1, 1, 0.06); se.set_corner_radius_all(12); se.content_margin_left = 14
	entrada.add_theme_stylebox_override("normal", se); entrada.add_theme_stylebox_override("focus", se)
	entrada.text_changed.connect(func(x): var p = entrada.caret_column; entrada.text = x.to_upper(); entrada.caret_column = p)
	fila.add_child(entrada)
	caja.add_child(fila)
	var b_unir = _boton("Entrar a la sala", func(): _online_unir())
	b_unir.custom_minimum_size = Vector2(0, 44); b_unir.size_flags_horizontal = Control.SIZE_EXPAND_FILL; caja.remove_child(b_unir); fila.add_child(b_unir)
	_espacio(6)
	var abajo = HBoxContainer.new(); abajo.add_theme_constant_override("separation", 8); caja.add_child(abajo)
	for par in [["Volver a la vía", func(): M._rescata(); cierra()], ["Salir", func(): guarda(); M.get_tree().quit()]]:
		var b = _boton(par[0], par[1]); caja.remove_child(b); b.custom_minimum_size = Vector2(0, 44); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.alignment = HORIZONTAL_ALIGNMENT_CENTER; abajo.add_child(b)
	caja = raiz
	var ayuda = Label.new(); ayuda.add_theme_font_size_override("font_size", 14); ayuda.add_theme_color_override("font_color", Color(1, 1, 1, 0.42))
	ayuda.text = "W acelera · S frena · Espacio freno de mano · Shift turbo · C cámara · R rescate\nT hora · N otro carro · M manejo · H pito · F fps · Esc menú   (mando: R2 · L2 · X · O · △ · □ · Options)"
	caja.add_child(ayuda)
	b_mapa.gui_input.connect(func(e): if e.is_action_pressed("ui_left"): _mapa(-1); b_mapa.accept_event() elif e.is_action_pressed("ui_right"): _mapa(1); b_mapa.accept_event())
	b_carro.gui_input.connect(func(e): if e.is_action_pressed("ui_left"): _carro(-1); b_carro.accept_event() elif e.is_action_pressed("ui_right"): _carro(1); b_carro.accept_event())
	b_ir.grab_focus.call_deferred()

func _seccion(t: String) -> void:
	_espacio(4)
	var l = Label.new(); l.text = t.to_upper(); l.add_theme_font_size_override("font_size", 13); l.add_theme_color_override("font_color", Color(1, 1, 1, 0.4))
	caja.add_child(l)

func _espacio(h: int) -> void:
	var c = Control.new(); c.custom_minimum_size = Vector2(0, h); caja.add_child(c)

func _boton(t: String, f: Callable, grande := false) -> Button:
	var b = Button.new(); b.text = t; b.alignment = HORIZONTAL_ALIGNMENT_CENTER if grande else HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 24 if grande else 19)
	b.custom_minimum_size = Vector2(400, 56 if grande else 44); b.pressed.connect(f)
	var n = StyleBoxFlat.new(); n.bg_color = Color(NAR, 0.9) if grande else Color(1, 1, 1, 0.05); n.set_corner_radius_all(12); n.content_margin_left = 16
	var s = StyleBoxFlat.new(); s.bg_color = Color(1.0, 0.78, 0.42) if grande else NAR; s.set_corner_radius_all(12); s.content_margin_left = 16
	b.add_theme_stylebox_override("normal", n); b.add_theme_stylebox_override("hover", s); b.add_theme_stylebox_override("focus", s); b.add_theme_stylebox_override("pressed", s)
	b.add_theme_color_override("font_color", Color(0.08, 0.07, 0.05) if grande else CLARO)
	b.add_theme_color_override("font_hover_color", Color(0.08, 0.07, 0.05)); b.add_theme_color_override("font_focus_color", Color(0.08, 0.07, 0.05)); b.add_theme_color_override("font_pressed_color", Color(0.08, 0.07, 0.05))
	caja.add_child(b)
	return b

func _mapas() -> Array:
	return M.MAPAS.filter(func(m): return FileAccess.file_exists("res://mapa/%s/mapa.json" % m[0]))

func _mapa(d: int) -> void:
	if M.red.estado != "fuera": M.avisa("Sal de la sala para cambiar de mapa."); return
	var L = _mapas()
	if L.size() < 2: return
	var i = 0
	for k in L.size():
		if L[k][0] == M.RUTA: i = k
	guarda(L[(i + d + L.size()) % L.size()][0])
	M.get_tree().reload_current_scene()

func _carro(d: int) -> void:
	var L: Array = M.CARROS.keys()
	M.pon_carro(L[(L.find(M.carro_id) + d + L.size()) % L.size()])
	_pinta(); guarda()

func _pinta() -> void:
	var n = nombres.get(M.carro_id, [M.carro_id, ""])
	for m in M.MAPAS:
		if m[0] == M.RUTA: b_mapa.text = "Ruta      ‹  " + m[1] + "  ›"
	b_carro.text = "Carro     ‹  " + n[0] + "  ›"
	nota.text = n[1]
	b_hora.text = "Hora      " + M.clima.NOMBRE[M.clima.hora]
	b_manejo.text = "Manejo    " + M.NOMBRE_M[M.coche.manejo]
	b_caja.text = "Caja      " + ("Manual (E / Q)" if M.manual else "Automática")
	b_crear.text = "Crear sala online" if M.red.estado == "fuera" else "Salir de la sala " + M.red.codigo
	b_cal.text = "Calidad   " + M.CALIDADES[M.calidad]

func abre() -> void:
	abierto = true; visible = true; _pinta()
	_cabe.call_deferred()

# Si la ventana es baja, el menú se achica para caber completo (después de que Godot le calcula el tamaño).
func _cabe() -> void:
	await M.get_tree().process_frame
	var vp = M.get_viewport().get_visible_rect().size
	var tam = panel.size
	var k = min(1.0, min(vp.y * 0.94 / max(1.0, tam.y), vp.x * 0.96 / max(1.0, tam.x)))
	panel.pivot_offset = tam * 0.5; panel.scale = Vector2(k, k)
	b_ir.grab_focus()

func cierra() -> void:
	abierto = false; visible = false
	if M.aviso_lbl: M.aviso_lbl.visible = false

func guarda(mapa: String = "") -> void:
	var f = FileAccess.open(RUTA_AJ, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"mapa": mapa if mapa != "" else M.RUTA, "carro": M.carro_id, "hora": M.clima.hora, "manejo": M.coche.manejo, "manual": M.manual, "calidad": M.calidad}))

static func lee() -> Dictionary:
	if not FileAccess.file_exists(RUTA_AJ): return {}
	var j = JSON.parse_string(FileAccess.get_file_as_string(RUTA_AJ))
	return j if j is Dictionary else {}
