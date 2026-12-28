extends CanvasLayer
class_name GwFoto
## Las fotos de papel.
## - `papel()`: la que acaba de salir de la cámara (camara.gd) se revela abajo, a un lado.
## - `ver()`: mirar una foto a pantalla completa, con unas líneas que se pasan tocando.

const TINTA := Color(0.88, 0.84, 0.74)

var juego: Node3D
var partida: GwPartida
var escena := false           # mirando una foto a pantalla completa: nada se mueve
var _pol: Control
var _pol_img: TextureRect
var _pol_velo: ColorRect
var _pol_t := -1.0
var acerca := false            # se la lleva a los ojos
var _ac := 0.0
var _grande: Control
var _g_img: TextureRect
var _g_txt: Label
var _g_pie: Label
var _lineas: Array = []
var _i := 0
var _t_linea := 0.0
var _luego := Callable()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	layer = 67
	_polaroid_ui()
	_grande_ui()

# ================================================================================================== la foto que sale
func _visible_en_camara(p: Vector3, lejos: float) -> bool:
	var cam: Camera3D = juego.player.camera
	if cam.global_position.distance_to(p) > lejos or not cam.is_position_in_frustum(p):
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, GwOido.CAPA)
	return juego.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## La foto recién hecha (camara.gd) sale por abajo y se revela.
func papel(tex: Texture2D) -> void:
	_pol_img.texture = tex
	_pol_t = 0.0
	acerca = false
	_ac = 0.0
	_pol.visible = true

func _polaroid_ui() -> void:
	_pol = Control.new()
	_pol.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_pol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pol.visible = false
	add_child(_pol)
	var m := ColorRect.new()
	m.color = Color(0.83, 0.81, 0.74)
	m.position = Vector2(-140, -160)
	m.size = Vector2(280, 290)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pol.add_child(m)
	_pol_img = TextureRect.new()
	_pol_img.position = Vector2(16, 16)
	_pol_img.size = Vector2(248, 210)
	_pol_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pol_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(_pol_img)
	_pol_velo = ColorRect.new()
	_pol_velo.position = _pol_img.position
	_pol_velo.size = _pol_img.size
	_pol_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(_pol_velo)

func _polaroid_tick(delta: float) -> void:
	if _pol_t < 0.0:
		return
	_pol_t += delta
	# sale por abajo, se revela despacio y se va
	var sube := clampf(_pol_t / 0.45, 0.0, 1.0) * clampf((7.6 - _pol_t) / 0.5, 0.0, 1.0)
	sube = 1.0 - pow(1.0 - sube, 3.0)
	_pol.position = Vector2(250, get_viewport().get_visible_rect().size.y + 190.0 - 390.0 * sube)
	_pol.rotation = -0.06 + 0.02 * sin(_pol_t * 0.7)
	_ac = move_toward(_ac, 1.0 if acerca and _pol_t < 7.0 else 0.0, delta * 0.9)
	var ea := smoothstep(0.0, 1.0, _ac)
	_pol.scale = Vector2.ONE * lerpf(1.0, 1.85, ea)
	_pol.position = _pol.position.lerp(get_viewport().get_visible_rect().size * Vector2(0.5, 0.52), ea)
	_pol_velo.color = Color(0.09, 0.08, 0.06, clampf(1.0 - (_pol_t - 0.8) / 2.4, 0.0, 1.0))
	if _pol_t > 7.7:
		_pol_t = -1.0
		_pol.visible = false

# ================================================================================================== una foto de cerca
func _grande_ui() -> void:
	_grande = Control.new()
	_grande.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grande.visible = false
	_grande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_grande)
	var f := ColorRect.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.color = Color(0.008, 0.008, 0.01, 0.93)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grande.add_child(f)
	var m := ColorRect.new()
	m.color = Color(0.8, 0.77, 0.69)
	m.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	m.offset_left = 70
	m.offset_right = 70 + 620
	m.offset_top = -270
	m.offset_bottom = 262
	m.rotation = -0.025
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grande.add_child(m)
	_g_img = TextureRect.new()
	_g_img.position = Vector2(24, 24)
	_g_img.size = Vector2(572, 429)
	_g_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_g_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_g_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(_g_img)
	_g_txt = partida._etiqueta(27, TINTA)
	_g_txt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_g_txt.offset_left = 730
	_g_txt.offset_right = -60
	_g_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_g_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grande.add_child(_g_txt)
	_g_pie = partida._etiqueta(15, Color(0.6, 0.58, 0.52))
	_g_pie.text = "toca para seguir"
	_g_pie.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_g_pie.offset_left = -190
	_g_pie.offset_right = -20
	_g_pie.offset_top = -34
	_g_pie.offset_bottom = -10
	_grande.add_child(_g_pie)

func ver(tex: Texture2D, lineas: Array, luego := Callable()) -> void:
	_g_img.texture = tex
	_lineas = lineas
	_luego = luego
	_i = -1
	escena = true
	juego.player.frozen = true
	juego.touch.visible = false
	_grande.visible = true
	_grande.modulate.a = 0.0
	create_tween().tween_property(_grande, "modulate:a", 1.0, 0.5)
	_siguiente()

func _siguiente() -> void:
	_i += 1
	_t_linea = 0.0
	if _i >= _lineas.size():
		escena = false
		juego.player.frozen = false
		juego.touch.visible = true
		_grande.visible = false
		if _luego.is_valid():
			var f := _luego
			_luego = Callable()
			f.call()
		return
	_g_txt.text = String(_lineas[_i])
	_g_txt.modulate.a = 0.0
	create_tween().tween_property(_g_txt, "modulate:a", 1.0, 0.6)

## Para las pruebas: pasa todas las líneas.
func pasar() -> void:
	while escena:
		_siguiente()

func pasar_una() -> void:
	var l := _lineas
	while escena and _lineas == l:
		_siguiente()

func _input(ev: InputEvent) -> void:
	if not escena or _t_linea < 0.7:
		return
	if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventKey and ev.pressed and ev.keycode in [KEY_E, KEY_SPACE, KEY_ENTER]):
		get_viewport().set_input_as_handled()
		_siguiente()

func _process(delta: float) -> void:
	_t_linea += delta
	if juego != null:
		_polaroid_tick(delta)
