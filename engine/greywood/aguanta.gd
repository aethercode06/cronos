extends CanvasLayer
class_name GwAguanta
## Damian tira de la puerta del armario y Evan la sujeta desde dentro: las dos manos en la barra de colgar corbatas y a
## aguantar los tirones. Se sujeta con el dedo puesto (en cualquier sitio, o en AGUANTAR), el ratón, Espacio o E. Los brazos
## se cansan: entre tirón y tirón se puede aflojar. Si se abre, le saca; si aguanta, cree que está atrancada y se va.
## No sale si él le vio meterse ni en un escondite que ya se sabe de memoria (cazador.gd).

const LEJOS := 0.54            # de los ojos a la puerta
const TIRONES := [3, 3, 4, 5]
const CANSA := [0.0, 0.07, 0.115, 0.15]
var juego: Node3D
var partida: GwPartida
var activo := false
var apoya := false
var auto := -1.0               # las pruebas: 1 aguanta, 0 no (-1: el jugador)
var ab := 0.0                  # 0 cerrada, 1 se la arranca de las manos
var cansa := 0.0
var _t := 0.0
var _fase := 0                 # 0 mano en la puerta, 1 tirón, 2 respiro
var _tf := 0.0
var _n := 0
var _fuerte := 1.0
var _veces := 0
var _cam: Camera3D
var _de: Transform3D
var _arm: Node3D
var _hoja: Node3D
var _luz: OmniLight3D
var _ojo := Vector3.ZERO
var _f := Vector3.ZERO
var _dedo: Control
var _lbl: Label
var _snd := 0.0

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	layer = 58
	visible = false
	_dedo = Control.new()
	_dedo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dedo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dedo.draw.connect(_dibuja)
	add_child(_dedo)
	_lbl = Label.new()
	_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_lbl.offset_left = -300
	_lbl.offset_right = 300
	_lbl.offset_top = -92
	_lbl.offset_bottom = -52
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.add_theme_font_size_override("font_size", 21)
	_lbl.add_theme_color_override("font_color", GwGesto.TINTA)
	_lbl.add_theme_constant_override("outline_size", 5)
	_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	add_child(_lbl)

func sujeta() -> bool:
	if auto >= 0.0 or partida.prueba:
		return auto != 0.0
	return apoya or Input.is_action_pressed("aliento") or Input.is_action_pressed("usar")

func empieza() -> void:
	var e: Dictionary = juego.historia.escondido
	if activo or e.is_empty():
		return
	activo = true
	visible = true
	apoya = false
	ab = 0.0
	cansa = 0.0
	_t = 0.0
	_n = 0
	_fase = 0
	_tf = 0.0
	_snd = 0.0
	var pl: AetherPlayerFP = juego.player
	pl.frozen = true
	GwGesto.suelta_mando(juego)
	var s: Vector3 = e["salida"]
	var p: Vector3 = e["pos"]
	_f = Vector3(s.x - p.x, 0, s.z - p.z).normalized()
	_ojo = pl.camera.global_position
	pl.set_look(atan2(-_f.x, -_f.z), -0.05)
	juego.historia._rendija.visible = false
	_cam = Camera3D.new()
	_cam.fov = pl.camera.fov
	_cam.keep_aspect = pl.camera.keep_aspect
	_cam.near = 0.02
	_cam.far = pl.camera.far
	_cam.cull_mask = pl.camera.cull_mask
	_cam.environment = pl.camera.environment
	add_child(_cam)
	_de = pl.camera.global_transform
	_cam.global_transform = _de
	_cam.current = true
	# el armario por dentro: cuerpo, dos hojas y la barra
	var b := Basis(Vector3.UP.cross(_f).normalized(), Vector3.UP, _f)
	_arm = partida.relato._pon("zarek/kit/armario_escondite", _ojo + _f * (LEJOS - 0.445) - Vector3(0, 1.45, 0), 0.0)
	_arm.global_basis = b
	_hoja = _arm.find_child("puerta_izq", true, false)
	var bar := Node3D.new()
	_hoja.add_child(bar)
	var hi: Material = partida.relato._mat_kit("laton")
	for q in [[Vector3(0.40, 1.27, -0.062), Basis.IDENTITY.scaled(Vector3(0.35, 0.13, 0.13))], [Vector3(0.43, 1.27, -0.062), Basis(Vector3.UP, -PI / 2).scaled_local(Vector3(0.055, 0.12, 0.12))], [Vector3(0.72, 1.27, -0.062), Basis(Vector3.UP, -PI / 2).scaled_local(Vector3(0.055, 0.12, 0.12))]]:
		var tu: Node3D = (load("res://zarek/kit/tubo.glb") as PackedScene).instantiate()
		bar.add_child(tu)
		tu.transform = Transform3D(q[1], q[0])
		for m: MeshInstance3D in tu.find_children("*", "MeshInstance3D", true, false):
			m.material_override = hi
	for g: GeometryInstance3D in _arm.find_children("*", "GeometryInstance3D", true, false):
		g.ignore_occlusion_culling = true
		g.lod_bias = 16.0
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # la luz de su farol entra por la rendija
	_luz = OmniLight3D.new()
	_luz.light_color = Color(0.72, 0.8, 1.0)
	_luz.light_energy = 0.6
	_luz.omni_range = 2.6
	_luz.omni_attenuation = 0.8
	_luz.light_specular = 0.1
	_luz.shadow_enabled = false
	_luz.light_cull_mask = 0xFFFFF & ~(1 << 19)
	add_child(_luz)
	_luz.global_position = _ojo - _f * 0.24 + Vector3(0, 0.42, 0)
	if juego.evan and juego.evan.mano:
		var ma: GwManos = juego.evan.mano
		ma.raiz.visible = true
		ma.al_gesto(_cam, "sujeta", "", true)
		for l in ["Left", "Right"]:
			ma.ev._lleva(l, "")
			(ma.ev._hueco[l] as Node3D).transform = ma.ev.agarre("soga", l)
	_lbl.text = "Mantén el dedo puesto: ¡sujeta la puerta!" if DisplayServer.is_touchscreen_available() else "Mantén pulsado: ¡sujeta la puerta!"
	_lbl.visible = _veces > 0 and _veces < 4      # la primera vez lo dice el consejo
	_agarra()

## Pone la mano en la puerta: suena antes del tirón, y es el aviso.
func _agarra() -> void:
	_fase = 0
	_tf = 0.0
	var dm: GwDamian = juego.damian
	dm._cur = "saca"
	dm.model.otra_vez("saca", 0.22, 0.0)
	ZarekSonido.en(juego, "pomo_cerrado", _ojo + _f * LEJOS, -7.0, 12.0, 0.8)
	partida.vibrar(40, 0.4)

func cerrar(gana: bool) -> void:
	if not activo:
		return
	activo = false
	visible = false
	var pl: AetherPlayerFP = juego.player
	pl.frozen = false
	if juego.evan and juego.evan.mano:
		juego.evan.mano.fin_gesto()
	pl.camera.current = true
	for n in [_cam, _arm, _luz]:
		if is_instance_valid(n):
			n.queue_free()
	_cam = null
	_arm = null
	_hoja = null
	_luz = null
	var esc: bool = not juego.historia.escondido.is_empty()
	juego.historia._rendija.visible = esc
	var dm: GwDamian = juego.damian
	if not esc or partida.preso or partida.matando:
		return
	_veces += 1
	if gana:
		ZarekSonido.en(dm, "damian_gruñe", dm.global_position + Vector3(0, 1.6, 0), 0.0, 18.0, 0.85)
		dm.se_cansa_de_tirar()
		if _veces == 1:
			juego.aviso("Cree que está atrancada. Se va.")
	else:
		dm._sacar()

func _input(ev: InputEvent) -> void:
	if not activo:
		return
	if ev is InputEventScreenTouch:
		var e := ev as InputEventScreenTouch
		if juego.touch != null and juego.touch._on_button(e.position):
			return
		apoya = e.pressed
		get_viewport().set_input_as_handled()
	elif ev is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseButton and not DisplayServer.is_touchscreen_available() and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		apoya = ev.pressed

func tick(delta: float) -> void:
	if not activo:
		return
	var dm: GwDamian = juego.damian
	if partida.preso or partida.matando or juego.historia.escondido.is_empty() or dm.estado != GwDamian.S.REVISA:
		_aborta()
		return
	_t += delta
	_tf += delta
	var hold := sujeta()
	var d := partida.dif
	cansa = clampf(cansa + delta * (CANSA[d] if hold and _t > 0.8 else -0.45), 0.0, 1.0)
	var agarre_ := 1.0 if cansa < 0.98 else 0.0
	var tira := 0.0
	match _fase:
		0:
			if _tf > (0.95 if _n == 0 else 0.5):
				_fase = 1
				_tf = 0.0
				_n += 1
				_fuerte = randf_range(0.8, 1.0)
				ZarekSonido.en(juego, "armario", _ojo + _f * LEJOS, 3.0, 18.0, randf_range(0.75, 0.9))
				partida.vibrar(220, 1.0)
		1:
			tira = sin(clampf(_tf / 0.95, 0.0, 1.0) * PI) * (0.82 + 0.18 * sin(_tf * 43.0))
			if Engine.get_process_frames() % 6 == 0:
				partida.vibrar(18, 0.7)
			_snd -= delta
			if _snd <= 0.0:
				_snd = 0.3
				ZarekSonido.en(juego, "gw_crujido_casa", _ojo + _f * LEJOS, -7.0, 10.0, randf_range(1.3, 1.7))
			if _tf > 0.95:
				_fase = 2
				_tf = 0.0
				if _n < int(TIRONES[d]) and _n % 2 == 1:
					ZarekSonido.en(dm, "damian_gruñe", dm.global_position + Vector3(0, 1.6, 0), 0.0, 16.0, 1.05)
		2:
			if _tf > (0.55 if d >= 2 else 0.75):
				if _n >= int(TIRONES[d]):
					cerrar(true)
					return
				_agarra()
	# la hoja: sujeta cede un palmo; suelta, se va
	var meta := 0.0
	if tira > 0.05:
		meta = tira * (0.31 * _fuerte + 0.12 * cansa) if hold and agarre_ > 0.5 else 1.3
	var vel := 13.0
	if meta > 1.0:
		vel = [1.7, 2.1, 2.6, 3.1][d]           # lo que tarda en abrirla del todo: se llega a tiempo de agarrarla
		ab = move_toward(ab, meta, delta * vel)
	else:
		ab = lerpf(ab, meta, minf(1.0, delta * vel))
	if ab > 0.78:
		cerrar(false)
		return
	_pinta(delta, hold, tira)
	dm.model.anim.seek(clampf(0.30 if _fase != 1 else 0.30 + ab * 0.42, 0.0, 0.62) if _fase != 0 else minf(0.30, _tf * 0.75), true)

## Se corta desde fuera (un flash, le cogen, algo le echa): todo a su sitio y nada más.
func _aborta() -> void:
	activo = false
	visible = false
	juego.player.frozen = false
	if juego.evan and juego.evan.mano:
		juego.evan.mano.fin_gesto()
	if not partida.matando:
		juego.player.camera.current = true
	for n in [_cam, _arm, _luz]:
		if is_instance_valid(n):
			n.queue_free()
	_cam = null
	_arm = null
	_hoja = null
	_luz = null
	juego.historia._rendija.visible = not juego.historia.escondido.is_empty() and juego.damian.estado != GwDamian.S.GOLPE

func _pinta(delta: float, hold: bool, tira: float) -> void:
	var ang := ab * 0.62
	_hoja.rotation.y = -ang
	var der: Vector3 = _f.cross(Vector3.UP)
	var tem := Vector3(sin(_t * 61.0), sin(_t * 47.0), 0) * 0.0035 * tira
	var hasta := Transform3D(Basis(), _ojo + _f * (-0.03 + 0.05 * ab) + Vector3(0, sin(_t * 1.9) * 0.004, 0) + der * tem.x + Vector3(0, tem.y, 0)).looking_at(_ojo + _f + der * 0.10 + Vector3(0, -0.13, 0), Vector3.UP)
	_cam.global_transform = _de.interpolate_with(hasta, smoothstep(0.0, 0.4, _t))
	_cam.fov = juego.player.camera.fov - 7.0 * smoothstep(0.0, 0.5, _t)
	if juego.evan and juego.evan.mano:
		# sin sujetar, las manos se separan un palmo de la barra
		var fuera_ := (der * 0.02 - _f * 0.07 - Vector3(0, 0.05, 0)) * (0.0 if hold else 1.0)
		_sep = _sep.lerp(fuera_, minf(1.0, delta * 12.0))
		juego.evan.mano.gesto_en(_hoja.to_global(Vector3(0.485, 1.27, -0.062)) + _sep, delta, _hoja.to_global(Vector3(0.655, 1.27, -0.062)) + _sep)
	_dedo.queue_redraw()
var _sep := Vector3.ZERO

func _dibuja() -> void:
	var r := _dedo.size
	var c := Vector2(r.x * 0.22, r.y * 0.6)
	var hold := sujeta()
	var al := (0.75 if _fase == 0 or _fase == 1 else 0.35) if _veces < 3 else 0.3
	if hold:
		al *= 0.5
	var col := Color(GwGesto.TINTA, al)
	var lat := 1.0 + (0.12 * sin(_t * 9.0) if not hold else 0.0)
	_dedo.draw_circle(c, 18.0 * lat, Color(col, al * 0.5), true, -1.0, true)
	_dedo.draw_arc(c, 24.0 * lat, 0, TAU, 32, col, 2.0, true)
	if cansa > 0.35:                    # los brazos: hay que aflojar entre tirones
		_dedo.draw_arc(c, 34.0, -PI / 2, -PI / 2 + TAU * cansa, 40, Color(0.75, 0.22, 0.16, 0.7), 4.0, true)
