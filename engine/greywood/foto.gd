extends CanvasLayer
class_name GwFoto
## Las fotos.
## - `instantanea()`: cada vez que se dispara el flash sale una foto de papel de lo que hay delante, y en ella se ve lo
##   que los ojos no ven: la presencia de la casa en el sitio donde está de verdad (GwEntidad), quien se sienta en la
##   silla vacía, los signos ocultos. Se hace en un solo fotograma, tapado por el destello: se enseña lo oculto, se copia
##   la imagen y se vuelve a esconder.
## - `ver()`: mirar una foto de papel (la de la cena) a pantalla completa, con unas líneas que se pasan tocando.
## - la foto de los cinco en la mano de Evan (botón FOTO): su cara se borra cuanto más cerca está la madre.

const CENA := "res://greywood/texturas/foto_cena.jpg"
const TINTA := Color(0.88, 0.84, 0.74)

var juego: Node3D
var partida: GwPartida
var escena := false           # mirando una foto a pantalla completa: nada se mueve
var ultima: Image             # la última instantánea (para las pruebas)
var salio := ""               # quién salió en ella: "" | "ella" | "silla"
var _fig: Node3D
var _anim: AnimationPlayer
var _pol: Control
var _pol_img: TextureRect
var _pol_velo: ColorRect
var _pol_t := -1.0
var _grande: Control
var _g_img: TextureRect
var _g_txt: Label
var _g_pie: Label
var _lineas: Array = []
var _i := 0
var _t_linea := 0.0
var _luego := Callable()
var _mano: Control
var _mano_borra: TextureRect
var _tomando := false

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	layer = 67
	# la figura que solo sale en las fotos
	_fig = Node3D.new()
	juego.add_child(_fig)
	_fig.visible = false
	var n: Node3D = (load("res://zarek/modelos/elena.glb") as PackedScene).instantiate()
	_fig.add_child(n)
	ZarekMateriales.arreglar(n, true)
	var a := n.find_children("*", "AnimationPlayer", true, false)
	if not a.is_empty():
		_anim = a[0]
		_anim.play("idle")
		_anim.seek(0.6, true)
		_anim.pause()
	_polaroid_ui()
	_grande_ui()
	_mano_ui()

# ================================================================================================== la instantánea
func _visible_en_camara(p: Vector3, lejos: float) -> bool:
	var cam: Camera3D = juego.player.camera
	if cam.global_position.distance_to(p) > lejos or not cam.is_position_in_frustum(p):
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, GwOido.CAPA)
	return juego.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Dónde saldría ella si se hiciera la foto ahora: [sitio, quién] o [].
func quien_hay() -> Array:
	if juego.madre and juego.madre.visible:
		return []             # ya se la ve sin foto
	var si: GwSilla = partida.silla
	if si and si.fuera() and _visible_en_camara(si.sitio() + Vector3(0, 1.3, 0), 11.0):
		return [si.detras(), "silla"]
	var en: GwEntidad = juego.entidad
	if en and en.estado in [GwEntidad.E.VIENE, GwEntidad.E.AQUI, GwEntidad.E.SE_VA] and _visible_en_camara(en.p + Vector3(0, 1.4, 0), 12.0):
		return [en.p, "ella"]
	return []

func instantanea() -> void:
	if _tomando:
		return
	_tomando = true
	salio = ""
	var q := quien_hay()
	if not q.is_empty():
		salio = String(q[1])
		_fig.global_position = q[0]
		var c: Vector3 = juego.player.camera.global_position
		_fig.rotation.y = atan2(c.x - _fig.global_position.x, c.z - _fig.global_position.z)
		_fig.visible = true
	var ui_antes: bool = juego.ui.visible
	var to_antes: bool = juego.touch.visible
	juego.ui.visible = false
	juego.touch.visible = false
	partida.capa.visible = false
	visible = false
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		ultima = Image.create(8, 8, false, Image.FORMAT_RGB8)
	else:
		await RenderingServer.frame_post_draw
		ultima = juego.get_viewport().get_texture().get_image()
	_fig.visible = false
	juego.ui.visible = ui_antes
	juego.touch.visible = to_antes
	partida.capa.visible = true
	visible = true
	_tomando = false
	if ultima == null:
		return
	# cuadrada y pequeña, como una foto de papel
	var l := mini(ultima.get_width(), ultima.get_height())
	ultima = ultima.get_region(Rect2i((ultima.get_width() - l) / 2, (ultima.get_height() - l) / 2, l, l))
	ultima.resize(220, 220, Image.INTERPOLATE_BILINEAR)
	if RenderingServer.get_rendering_device() != null and juego.get_viewport().use_hdr_2d:
		# en el teléfono la pantalla está en lineal y con medios decimales: se pasa a mano, sin perder las sombras
		for y in ultima.get_height():
			for x in ultima.get_width():
				ultima.set_pixel(x, y, ultima.get_pixel(x, y).linear_to_srgb())
	ultima.convert(Image.FORMAT_RGB8)
	_pol_img.texture = ImageTexture.create_from_image(ultima)
	_pol_t = 0.0
	_pol.visible = true
	if salio != "":
		partida.consejo("foto_ve", "En la foto hay alguien que tú no ves. Cuando la casa se calle, dispara: te dirá dónde está.")
		get_tree().create_timer(2.6, false).timeout.connect(func():
			partida.vibrar(120, 0.6)
			if juego.evan:
				juego.evan.asustar(0.8))

func _polaroid_ui() -> void:
	_pol = Control.new()
	_pol.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_pol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pol.visible = false
	add_child(_pol)
	var m := ColorRect.new()
	m.color = Color(0.83, 0.81, 0.74)
	m.position = Vector2(-140, -160)
	m.size = Vector2(280, 330)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pol.add_child(m)
	_pol_img = TextureRect.new()
	_pol_img.position = Vector2(16, 16)
	_pol_img.size = Vector2(248, 248)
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

func _input(ev: InputEvent) -> void:
	if not escena or _t_linea < 0.7:
		return
	if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventKey and ev.pressed and ev.keycode in [KEY_E, KEY_SPACE, KEY_ENTER]):
		get_viewport().set_input_as_handled()
		_siguiente()

# ================================================================================================== la de los cinco, en la mano
## Dónde está la cara de Evan en la foto (0-1).
const CARA := Rect2(0.045, 0.24, 0.19, 0.33)
func _mano_ui() -> void:
	_mano = Control.new()
	_mano.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_mano.visible = false
	_mano.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mano)
	var m := ColorRect.new()
	m.color = Color(0.8, 0.77, 0.69)
	m.position = Vector2(-150, 60)
	m.size = Vector2(300, 266)
	m.rotation = 0.03
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mano.add_child(m)
	var t := TextureRect.new()
	t.position = Vector2(13, 13)
	t.size = Vector2(274, 205)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(CENA):
		t.texture = load(CENA)
	m.add_child(t)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.05, 0.04, 0.035, 1), Color(0.07, 0.055, 0.045, 0.95), Color(0.08, 0.06, 0.05, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	_mano_borra = TextureRect.new()
	_mano_borra.texture = gt
	_mano_borra.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mano_borra.position = t.position + CARA.position * t.size
	_mano_borra.size = CARA.size * t.size
	_mano_borra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(_mano_borra)

func tiene_foto() -> bool:
	return partida.recuerda and not partida.explorar and not partida.noche.activa

func mirar_mano(si: bool) -> void:
	_mano.visible = si and tiene_foto()

func _process(delta: float) -> void:
	_t_linea += delta
	if juego == null:
		return
	_polaroid_tick(delta)
	if _mano.visible:
		if not tiene_foto() or partida.menu != null or partida.preso:
			_mano.visible = false
		_mano_borra.modulate.a = move_toward(_mano_borra.modulate.a, partida.cerca_de_ella(), delta * 0.8)
