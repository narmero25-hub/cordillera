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

func arma(mapa: Node) -> void:
	M = mapa
	nombres = JSON.parse_string(FileAccess.get_file_as_string("res://carros/nombres.json"))
	layer = 10
	var fondo = ColorRect.new(); fondo.color = Color(0.03, 0.04, 0.035, 0.55); fondo.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(fondo)
	panel = PanelContainer.new()
	var st = StyleBoxFlat.new(); st.bg_color = Color(0.09, 0.10, 0.09, 0.93); st.border_color = Color(0.86, 0.62, 0.2); st.border_width_left = 6
	st.content_margin_left = 34; st.content_margin_right = 34; st.content_margin_top = 20; st.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", st)
	panel.position = Vector2(70, 40); panel.custom_minimum_size = Vector2(520, 0)
	add_child(panel)
	caja = VBoxContainer.new(); caja.add_theme_constant_override("separation", 7); panel.add_child(caja)
	titulo = Label.new(); titulo.text = "Cordillera"; titulo.add_theme_font_size_override("font_size", 44); titulo.add_theme_color_override("font_color", Color(0.98, 0.93, 0.82)); caja.add_child(titulo)
	var sub = Label.new(); sub.text = "Trocha, montaña y barro"; sub.add_theme_font_size_override("font_size", 20); sub.add_theme_color_override("font_color", Color(0.86, 0.62, 0.2)); caja.add_child(sub)
	caja.add_child(HSeparator.new())
	var b_ir = _boton("Manejar", func(): cierra())
	b_mapa = _boton("", func(): _mapa(1))
	b_carro = _boton("", func(): _carro(1))
	nota = Label.new(); nota.autowrap_mode = TextServer.AUTOWRAP_WORD; nota.custom_minimum_size = Vector2(450, 0); nota.add_theme_font_size_override("font_size", 17); nota.add_theme_color_override("font_color", Color(0.78, 0.8, 0.76)); caja.add_child(nota)
	b_hora = _boton("", func(): M.clima.siguiente(); _pinta(); guarda())
	b_manejo = _boton("", func(): M.coche.manejo = M.ORDEN_M[(M.ORDEN_M.find(M.coche.manejo) + 1) % M.ORDEN_M.size()]; _pinta(); guarda())
	b_caja = _boton("", func(): M.manual = not M.manual; _pinta(); guarda())
	b_cal = _boton("", func(): M.pon_calidad((M.calidad + 1) % 3); _pinta(); guarda())
	b_crear = _boton("", func(): _online_crear())
	var fila = HBoxContainer.new(); fila.add_theme_constant_override("separation", 8)
	entrada = LineEdit.new(); entrada.placeholder_text = "Código"; entrada.max_length = 5; entrada.custom_minimum_size = Vector2(150, 40)
	entrada.add_theme_font_size_override("font_size", 21); entrada.text_submitted.connect(func(_x): _online_unir())
	entrada.text_changed.connect(func(x): var p = entrada.caret_column; entrada.text = x.to_upper(); entrada.caret_column = p)
	fila.add_child(entrada)
	caja.add_child(fila)
	var b_unir = _boton("Entrar a la sala", func(): _online_unir())
	b_unir.custom_minimum_size = Vector2(292, 40); b_unir.size_flags_horizontal = Control.SIZE_EXPAND_FILL; caja.remove_child(b_unir); fila.add_child(b_unir)
	_boton("Volver a la vía", func(): M._rescata(); cierra())
	_boton("Salir", func(): guarda(); M.get_tree().quit())
	var ayuda = Label.new(); ayuda.add_theme_font_size_override("font_size", 15); ayuda.add_theme_color_override("font_color", Color(0.6, 0.62, 0.58))
	ayuda.text = "Online: crea la sala y pásales el código, o escribe el que te pasaron.\nW / R2 acelera · S / L2 frena y reversa · Espacio / X freno de mano · Shift / O turbo\nC / triángulo cámara · R / cuadrado rescate · T / flecha arriba hora · N otro carro · H pito · Esc / Options menú"
	caja.add_child(ayuda)
	b_mapa.gui_input.connect(func(e): if e.is_action_pressed("ui_left"): _mapa(-1); b_mapa.accept_event() elif e.is_action_pressed("ui_right"): _mapa(1); b_mapa.accept_event())
	b_carro.gui_input.connect(func(e): if e.is_action_pressed("ui_left"): _carro(-1); b_carro.accept_event() elif e.is_action_pressed("ui_right"): _carro(1); b_carro.accept_event())
	b_ir.grab_focus.call_deferred()

func _boton(t: String, f: Callable) -> Button:
	var b = Button.new(); b.text = t; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.add_theme_font_size_override("font_size", 21)
	b.custom_minimum_size = Vector2(450, 40); b.pressed.connect(f)
	var n = StyleBoxFlat.new(); n.bg_color = Color(1, 1, 1, 0.04); n.content_margin_left = 14
	var s = StyleBoxFlat.new(); s.bg_color = Color(0.86, 0.62, 0.2); s.content_margin_left = 14
	b.add_theme_stylebox_override("normal", n); b.add_theme_stylebox_override("hover", s); b.add_theme_stylebox_override("focus", s); b.add_theme_stylebox_override("pressed", s)
	b.add_theme_color_override("font_hover_color", Color(0.08, 0.07, 0.05)); b.add_theme_color_override("font_focus_color", Color(0.08, 0.07, 0.05))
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
		if m[0] == M.RUTA: b_mapa.text = "Mapa:  ‹ " + m[1] + " ›"
	b_carro.text = "Carro:  ‹ " + n[0] + " ›"
	nota.text = n[1]
	b_hora.text = "Hora:  " + M.clima.NOMBRE[M.clima.hora]
	b_manejo.text = "Manejo:  " + M.NOMBRE_M[M.coche.manejo]
	b_caja.text = "Caja:  " + ("Manual (E / Q)" if M.manual else "Automática")
	b_crear.text = "Crear sala online" if M.red.estado == "fuera" else "Salir de la sala " + M.red.codigo
	b_cal.text = "Calidad:  " + M.CALIDADES[M.calidad] + ("  (para computadores flojos)" if M.calidad > 0 else "")

func abre() -> void:
	abierto = true; visible = true; _pinta()
	(caja.get_child(3) as Button).grab_focus()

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
