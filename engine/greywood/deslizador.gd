class_name GwDeslizador
extends Control
## Un ajuste que se arrastra: una pincelada que se pinta de rojo hasta el dedo. Con el dedo, el ratón o las flechas del teclado.
signal cambia(v: float)
var de := 0.0
var a := 1.0
var paso := 0.05
var valor := 0.5
var escribe := Callable()       # func(v) -> String
const LADO := 112.0             # lo que ocupa el número, a la derecha
var _dedo := -2                 # -1 = ratón

static func crea(de_: float, a_: float, paso_: float, v: float, letra: Callable) -> GwDeslizador:
	var d := GwDeslizador.new()
	d.de = de_
	d.a = a_
	d.paso = paso_
	d.valor = clampf(v, de_, a_)
	d.escribe = letra
	d.focus_mode = Control.FOCUS_ALL
	d.focus_entered.connect(d.queue_redraw)
	d.focus_exited.connect(d.queue_redraw)
	return d

func _k() -> float:
	return clampf((valor - de) / (a - de), 0.0, 1.0)

func _draw() -> void:
	var an := size.x - LADO
	var y := size.y * 0.5
	var t := GwArte.tex("barra")
	var tw := float(t.get_width())
	var k := _k()
	draw_texture_rect(t, Rect2(0, y - 12, an, 24), false, Color(0.45, 0.41, 0.35, 0.5))
	if k > 0.005:
		draw_texture_rect_region(t, Rect2(0, y - 13, an * k, 26), Rect2(0, 0, tw * k, t.get_height()), Color(0.72, 0.10, 0.07))
	var r := 21.0 if _dedo > -2 else (18.0 if has_focus() else 16.0)
	var q := Rect2(Vector2(an * k, y) - Vector2(r, r), Vector2(r, r) * 2.0)
	draw_texture_rect(GwArte.tex("aguada"), q.grow(3.0), false, Color(0.03, 0.03, 0.035, 1.0))
	draw_texture_rect(GwArte.tex("aguada"), q, false, Color(0.04, 0.035, 0.035, 1.0))
	draw_texture_rect(GwArte.tex("aro_2"), q, false, Color(1.0, 0.92, 0.78))
	var f := GwArte.mano()
	draw_string(f, Vector2(an + 38, y + 14), escribe.call(valor) if escribe.is_valid() else str(valor), HORIZONTAL_ALIGNMENT_LEFT, -1, 42, GwArte.HUESO)

func _pon(x: float) -> void:
	_valor(de + clampf(x / (size.x - LADO), 0.0, 1.0) * (a - de))

func _valor(v: float) -> void:
	v = clampf(snappedf(v, paso), de, a)
	if not is_equal_approx(v, valor):
		valor = v
		cambia.emit(v)
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	# en el teléfono el toque llega también como ratón: con uno basta
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_dedo = -1 if e.pressed else -2
		if e.pressed:
			_pon(e.position.x)
		queue_redraw()
		accept_event()
	elif e is InputEventMouseMotion and _dedo == -1:
		_pon(e.position.x)
		accept_event()
	elif e.is_action_pressed("ui_left", true):
		_valor(valor - paso)
		accept_event()
	elif e.is_action_pressed("ui_right", true):
		_valor(valor + paso)
		accept_event()
