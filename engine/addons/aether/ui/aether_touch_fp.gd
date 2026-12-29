@icon("res://addons/aether/icons/ui.svg")
class_name AetherTouchFP
extends CanvasLayer
## Controles táctiles para primera persona.
## Mitad izquierda: joystick que aparece donde pones el dedo (al máximo = correr).
## Mitad derecha: arrastrar para mirar. Botones configurables a la derecha.
##   touch.buttons = [["usar", "USAR", Vector2(-150, -170), 82.0], ...]

@export var radius := 110.0
@export var player_path: NodePath
## Mostrar aunque no haya pantalla táctil (pruebas).
@export var force := false

var buttons: Array = []
var player: AetherPlayerFP
var _move_id := -1
var _look_id := -1
var _center := Vector2.ZERO
var _base: Control
var _dot: Control
var _btns: Array[TouchScreenButton] = []
var _labels := {}
## Zona muerta del joystick (el dedo nunca está quieto) y correr solo si se mantiene al borde un instante.
@export var dead_zone := 0.14
@export var run_hold := 0.22
## Tamaño de los botones y mandos cambiados de lado para zurdos.
var escala := 1.0
var zurdo := false
## Aspecto propio del juego (si no, círculos lisos): func(radio, número, tocado) -> Texture2D, y la letra de los botones.
var pinta := Callable()
var letra: Font
## Dibujo de cada botón (si no, solo la palabra): func(acción, texto) -> Texture2D. Con dibujo, la palabra va debajo, sobre el aro.
var icono := Callable()
var _iconos := {}
## Lo que se toca por encima de los mandos (burbujas, tarjetas): func(p: Vector2) -> bool. Ahí no sale el mando ni gira la vista.
var tapa := Callable()
## Al tocar un botón: func(acción: String). El juego hace vibrar el teléfono.
var al_tocar := Callable()
var _t_borde := 0.0
var _v_joy := Vector2.ZERO

func _ready() -> void:
	layer = 60
	if not (force or DisplayServer.is_touchscreen_available()):
		return
	if player == null and player_path != NodePath():
		player = get_node_or_null(player_path)
	_base = _circle_ctrl(radius, Color(1, 1, 1, 0.08))
	_dot = _circle_ctrl(radius * 0.42, Color(1, 1, 1, 0.28))
	_base.visible = false
	_dot.visible = false
	add_child(_base)
	add_child(_dot)
	build_buttons()
	get_viewport().size_changed.connect(rehacer)

func enabled() -> bool:
	return _base != null

func build_buttons() -> void:
	if _base == null:
		return
	for b in _btns:
		b.queue_free()
	_btns.clear()
	_labels.clear()
	_iconos.clear()
	var vs := get_viewport().get_visible_rect().size
	for b in buttons:
		var btn := TouchScreenButton.new()
		btn.action = b[0]
		var r: float = b[3] * escala
		var shape := CircleShape2D.new()
		shape.radius = r
		btn.shape = shape
		if pinta.is_valid():
			btn.texture_normal = pinta.call(r, _btns.size(), false)
			btn.texture_pressed = pinta.call(r, _btns.size(), true)
		else:
			btn.texture_normal = _circle_tex(r, Color(0.9, 0.85, 0.75, 0.13))
			btn.texture_pressed = _circle_tex(r, Color(1, 0.8, 0.5, 0.35))
		var off: Vector2 = b[2]
		off *= escala
		var x := -off.x if zurdo else vs.x + off.x
		if off.x > 0.0:                    # contado desde el otro lado (el de la mano que lleva el mando)
			x = vs.x - off.x if zurdo else off.x
		btn.position = Vector2(x - r, vs.y + off.y - r)
		var l := Label.new()
		l.text = b[1]
		l.size = Vector2(r * 2, r * 2)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", int(r * (0.38 if letra else 0.34)))
		if letra:
			l.add_theme_font_override("font", letra)
			l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
			l.add_theme_constant_override("outline_size", 4)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD
			l.add_theme_constant_override("line_spacing", -6)
			_encaja(l)
		l.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8, 0.95 if letra else 0.75))
		var di: Texture2D = icono.call(b[0], b[1]) if icono.is_valid() else null
		if di:
			var ic := TextureRect.new()
			ic.texture = di
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.modulate = Color(0.95, 0.9, 0.8, 0.92)
			ic.size = Vector2(r, r) * 1.16
			ic.position = Vector2(r, r * 0.9) - ic.size * 0.5
			btn.add_child(ic)
			_iconos[b[0]] = ic
			l.size = Vector2(r * 2.9, r * 0.7)
			l.position = Vector2(r - l.size.x * 0.5, r * 1.5)
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			l.add_theme_constant_override("outline_size", 9)
			l.add_theme_color_override("font_outline_color", Color(0.01, 0.01, 0.012, 0.92))
			l.set_meta("bajo", r)
			_encaja(l)
		btn.add_child(l)
		_labels[b[0]] = l
		add_child(btn)
		_btns.append(btn)
		btn.pressed.connect(_hunde.bind(btn, true))
		btn.released.connect(_hunde.bind(btn, false))

## El botón se hunde bajo el dedo y vuelve de golpe.
func _hunde(btn: TouchScreenButton, si: bool) -> void:
	if si and al_tocar.is_valid():
		al_tocar.call(String(btn.action))
	if not btn.has_meta("p0"):
		btn.set_meta("p0", btn.position)
	var p0: Vector2 = btn.get_meta("p0")
	var r: float = (btn.shape as CircleShape2D).radius
	var k := 0.86 if si else 1.0
	var w := create_tween().set_parallel()
	w.set_trans(Tween.TRANS_QUAD if si else Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	w.tween_property(btn, "scale", Vector2(k, k), 0.05 if si else 0.18)
	w.tween_property(btn, "position", p0 + Vector2(r, r) * (1.0 - k), 0.05 if si else 0.18)

## Otra vez los botones (cambió el tamaño o el lado), cada uno como estaba.
func rehacer() -> void:
	var antes := {}
	for b in _btns:
		antes[b.action] = [b.visible, (_labels[b.action] as Label).text]
	build_buttons()
	for a in antes:
		set_visible_button(a, antes[a][0])
		set_label(a, antes[a][1])

## Cambia el texto de un botón (por ejemplo USAR → SALIR).
func set_label(action: String, text: String) -> void:
	if _labels.has(action):
		if _labels[action].text != text:
			_labels[action].text = text
			if _iconos.has(action):
				_iconos[action].texture = icono.call(action, text)
			if letra:
				_encaja(_labels[action])

## La palabra más larga cabe dentro del aro.
func _encaja(l: Label) -> void:
	if l.has_meta("bajo"):
		var r: float = l.get_meta("bajo")
		var f := clampi(int(r * 0.36), 18, 25)
		var t2 := ""
		for q in l.text.split("\n"):
			t2 = q if q.length() > t2.length() else t2
		while f > 14 and letra.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x > r * 2.9:
			f -= 1
		l.add_theme_font_size_override("font_size", f)
		return
	var t := int(l.size.x * 0.19)
	for w in l.text.split(" "):
		while t > 15 and letra.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > l.size.x * 0.86:
			t -= 1
	l.add_theme_font_size_override("font_size", t)

## Con algo entre manos solo valen estos botones (vacío = todos): los demás se quitan de en medio y no tapan lo que hay que tocar.
var solo: Array = []:
	set(q):
		solo = q
		if not q.is_empty():
			for b in _btns:
				if not b.action in q:
					b.visible = false

func set_visible_button(action: String, v: bool) -> void:
	for b in _btns:
		if b.action == action:
			b.visible = v and (solo.is_empty() or action in solo)

func _on_button(p: Vector2) -> bool:
	for b in _btns:
		if not b.visible:
			continue
		var r: float = (b.shape as CircleShape2D).radius
		if p.distance_to(b.position + Vector2(r, r)) <= r * 1.15:
			return true
	return false

func _input(e: InputEvent) -> void:
	if _base == null or not visible:
		return
	var vs := get_viewport().get_visible_rect().size
	if e is InputEventScreenTouch:
		if e.pressed:
			if _on_button(e.position):
				return
			if tapa.is_valid() and tapa.call(e.position):
				return
			if (e.position.x > vs.x * 0.55 if zurdo else e.position.x < vs.x * 0.45) and _move_id == -1:
				_move_id = e.index
				_center = e.position
				_base.visible = true
				_dot.visible = true
				_place(_base, _center, radius)
				_place(_dot, _center, radius * 0.42)
			elif _look_id == -1:
				_look_id = e.index
		else:
			if e.index == _move_id:
				_move_id = -1
				_base.visible = false
				_dot.visible = false
				if player:
					player.move_override = Vector2.ZERO
					player.run_override = false
			elif e.index == _look_id:
				_look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == _move_id:
			var d: Vector2 = e.position - _center
			if d.length() > radius:
				_center += d - d.normalized() * radius
				_place(_base, _center, radius)
				d = e.position - _center
			_place(_dot, _center + d, radius * 0.42)
			var v := d / radius
			# zona muerta + curva: los movimientos pequeños son finos, el borde es velocidad completa
			var mag := v.length()
			var adj := 0.0 if mag < dead_zone else pow((mag - dead_zone) / (1.0 - dead_zone), 1.35)
			_v_joy = v.normalized() * minf(adj, 1.0) if mag > 0.001 else Vector2.ZERO
			if player:
				player.move_override = _v_joy
				if mag < 0.93:
					_t_borde = 0.0
					player.run_override = false
		elif e.index == _look_id:
			Aether.look_delta += e.relative

func _process(delta: float) -> void:
	if _base == null or player == null or _move_id == -1:
		return
	if _v_joy.length() > 0.97:
		_t_borde += delta
		player.run_override = _t_borde >= run_hold
	# el punto se pone rojo al correr: se ve claramente que vas haciendo ruido
	if _dot:
		_dot.modulate = Color(1.0, 0.35, 0.3) if player.running else Color(1, 1, 1)

func _place(c: Control, p: Vector2, r: float) -> void:
	c.position = p - Vector2(r, r)

func _circle_ctrl(r: float, col: Color) -> Control:
	var t := TextureRect.new()
	t.texture = pinta.call(r, 2, false) if pinta.is_valid() else _circle_tex(r, col)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func _circle_tex(r: float, col: Color) -> Texture2D:
	var s := int(r * 2)
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := Vector2(x - r, y - r).length()
			if d <= r:
				var a := col.a * (1.0 if d > r - 3.0 else 0.55)
				img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	return ImageTexture.create_from_image(img)
