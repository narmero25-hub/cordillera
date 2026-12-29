# Tablero del carro: velocidad grande, marcha y una aguja de revoluciones en arco, abajo a la derecha.
# Se carga con preload desde mapa.gd.
extends Control

var M: Node
const ANCHO = 290.0
const ALTO = 170.0
var naranja = Color(0.98, 0.66, 0.22)
var rojo = Color(0.95, 0.27, 0.2)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _process(_dt: float) -> void:
	visible = M != null and M.coche != null and not (M.menu and M.menu.abierto)
	if visible: queue_redraw()

func _draw() -> void:
	var c = M.coche
	var r = get_viewport_rect().size
	var o = Vector2(r.x - ANCHO - 24.0, r.y - ALTO - 24.0)
	var caja = StyleBoxFlat.new(); caja.bg_color = Color(0.04, 0.05, 0.05, 0.6)
	caja.set_corner_radius_all(22); caja.border_color = Color(1, 1, 1, 0.08); caja.set_border_width_all(1)
	draw_style_box(caja, Rect2(o, Vector2(ANCHO, ALTO)))
	var f = ThemeDB.fallback_font
	# arco de revoluciones (270°), con la zona roja al final
	var centro = o + Vector2(98.0, 92.0)
	var a0 = PI * 0.75; var a1 = PI * 2.25
	var corte = max(1000.0, float(c.e.corte))
	var k = clamp(float(c.rpm) / corte, 0.0, 1.0)
	draw_arc(centro, 64.0, a0, a1, 48, Color(1, 1, 1, 0.12), 9.0, true)
	draw_arc(centro, 64.0, a0 + (a1 - a0) * 0.86, a1, 12, Color(rojo, 0.45), 9.0, true)
	if k > 0.005: draw_arc(centro, 64.0, a0, a0 + (a1 - a0) * k, 48, rojo if k > 0.86 else naranja, 9.0, true)
	# velocidad
	var v = str(int(abs(c.velocidad()) * 3.6))
	var tv = 50
	var w = f.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, tv).x
	draw_string(f, centro + Vector2(-w * 0.5, 14.0), v, HORIZONTAL_ALIGNMENT_LEFT, -1, tv, Color(0.98, 0.96, 0.9))
	var u = "km/h"; var wu = f.get_string_size(u, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(f, centro + Vector2(-wu * 0.5, 36.0), u, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.55))
	# marcha
	var m = "R" if c.marcha < 0 else ("N" if c.marcha == 0 else str(c.marcha))
	var pm = o + Vector2(200.0, 40.0)
	var cm = StyleBoxFlat.new(); cm.bg_color = Color(1, 1, 1, 0.07); cm.set_corner_radius_all(14)
	draw_style_box(cm, Rect2(pm, Vector2(66, 66)))
	var wm = f.get_string_size(m, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_string(f, pm + Vector2(33.0 - wm * 0.5, 47.0), m, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, naranja if not c.bajo else Color(0.55, 0.85, 1.0))
	var et = "manual" if M.manual else "auto"
	var we = f.get_string_size(et, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(f, pm + Vector2(33.0 - we * 0.5, 86.0), et, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.5))
	if c.bajo: draw_string(f, pm + Vector2(8.0, 112.0), "BAJO", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.55, 0.85, 1.0))
	var rp = "%d rpm" % (int(c.rpm / 50) * 50)
	var wr = f.get_string_size(rp, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(f, centro + Vector2(-wr * 0.5, 66.0), rp, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.45))
