extends Node3D
class_name GwRito
## Las ataduras. Hay una piedra negra, siempre mojada, por cada cosa que la madre entregó. Para romper la atadura hay que
## entregar lo mismo: el dedo apoyado en la pantalla mientras se lo lleva. Se puede levantar cuando se quiera, y entonces
## no pasa nada… salvo que esa atadura sigue entera. Lo que se pierde se pierde de verdad.

signal acabado(bien: bool)
const DURA := 24.0

var juego: Node3D
var partida: GwPartida
var id := ""
var p := Vector3.ZERO
var roto := false
var activo := false
var tocando := false
var t := 0.0
var al_pasar := Callable()    # (k 0-1): lo que se va notando
var _espera := 0.0
var _capa: CanvasLayer
var _negro: ColorRect
var _lbl: Label
var _snd: AudioStreamPlayer
var _luz: OmniLight3D
var _piedra: Node3D
var _t_vibra := 0.0
var _t_gota := 1.0

func construir(j: Node3D, pa: GwPartida, que: String, sitio: Vector3, yaw := 0.0) -> void:
	juego = j
	partida = pa
	id = que
	p = sitio
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.012, 0.013, 0.016)
	m.roughness = 0.07
	m.metallic_specular = 0.9
	m.normal_enabled = true
	if ResourceLoader.exists("res://greywood/texturas/ruido.png"):
		var nt := NoiseTexture2D.new()
		nt.width = 128
		nt.height = 128
		nt.as_normal_map = true
		nt.seamless = true
		nt.bump_strength = 6.0
		var fn := FastNoiseLite.new()
		fn.frequency = 0.03
		nt.noise = fn
		m.normal_texture = nt
		m.normal_scale = 0.5
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 1.6
	_piedra = partida.lugares._pon("greywood/objetos/g_megalito", p, yaw, 1.02, self, true, m)
	_luz = OmniLight3D.new()
	_luz.light_color = Color(0.55, 0.68, 0.9)
	_luz.light_energy = 0.35
	_luz.omni_range = 2.6
	_luz.shadow_enabled = false
	add_child(_luz)
	_luz.global_position = p + Vector3(0.3, 1.7, 0.5)
	_capa = CanvasLayer.new()
	_capa.layer = 65
	_capa.visible = false
	add_child(_capa)
	_negro = ColorRect.new()
	_negro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_negro.color = Color(0, 0, 0, 0)
	_negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(_negro)
	_lbl = partida._etiqueta(27, Color(0.88, 0.84, 0.74))
	_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_lbl.offset_left = -430
	_lbl.offset_right = 430
	_lbl.offset_top = -150
	_lbl.offset_bottom = -60
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_capa.add_child(_lbl)
	_snd = AudioStreamPlayer.new()
	add_child(_snd)

func puntos() -> Array:
	if roto or activo:
		return []
	return [{"k": "rito", "rito": self, "p": p + Vector3(0, 0.95, 0), "r": 2.3, "peso": 0.4, "txt": "PONER LA MANO"}]

func empezar() -> void:
	if activo or roto:
		return
	activo = true
	tocando = false
	t = 0.0
	_espera = 0.0
	var pl: AetherPlayerFP = juego.player
	pl.frozen = true
	juego.touch.visible = false
	partida.memoria.mirar(p + Vector3(0, 0.8, 0), 0.9)
	_capa.visible = true
	_lbl.text = "Apoya el dedo en la pantalla y no lo levantes.\nSi lo levantas, todo se queda como está."
	_lbl.modulate.a = 1.0

func _input(ev: InputEvent) -> void:
	if not activo:
		return
	var baja: bool = (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventKey and ev.pressed and ev.keycode == KEY_E and not ev.echo)
	var sube: bool = (ev is InputEventScreenTouch and not ev.pressed) or (ev is InputEventMouseButton and not ev.pressed) or (ev is InputEventKey and not ev.pressed and ev.keycode == KEY_E)
	if baja and not tocando and _espera > 0.6:
		poner_dedo(true)
	elif sube and tocando:
		poner_dedo(false)
	else:
		return
	get_viewport().set_input_as_handled()

func poner_dedo(si: bool) -> void:
	tocando = si
	if si:
		_snd.stream = ZarekSonido.uno("gw_piedra")
		_snd.volume_db = -4.0
		_snd.play()
		create_tween().tween_property(_lbl, "modulate:a", 0.0, 1.2)
	elif t < DURA:
		_fin(false)

func _fin(bien: bool) -> void:
	activo = false
	tocando = false
	roto = bien
	juego.player.frozen = false
	juego.touch.visible = true
	create_tween().tween_property(_snd, "volume_db", -60.0, 0.5 if bien else 0.25)
	var tw := create_tween()
	tw.tween_property(_negro, "color:a", 0.0, 1.8 if bien else 0.5)
	tw.tween_callback(func(): _capa.visible = false)
	if not bien and al_pasar.is_valid():
		al_pasar.call(0.0)
	if bien:
		_luz.visible = false
	acabado.emit(bien)

func _process(delta: float) -> void:
	if juego == null:
		return
	# gotea sin que haya agua encima
	if not roto and juego.player.global_position.distance_to(p) < 9.0:
		_t_gota -= delta
		if _t_gota <= 0.0:
			_t_gota = randf_range(1.6, 3.4)
			ZarekSonido.en(juego, "goteo", p + Vector3(0, 0.2, 0), -12.0, 9.0, 0.7)
	if not activo:
		return
	_espera += delta
	if not tocando:
		if _espera > 25.0:
			_fin(false)      # no se ha atrevido
		return
	t += delta
	var k := clampf(t / DURA, 0.0, 1.0)
	_negro.color.a = 0.82 * smoothstep(0.35, 1.0, k)
	juego.player.shake(0.25 + k * 0.9)
	_t_vibra -= delta
	if _t_vibra <= 0.0:
		_t_vibra = lerpf(1.3, 0.22, k)
		partida.vibrar(int(40 + 90 * k), 0.25 + 0.75 * k)
	if al_pasar.is_valid():
		al_pasar.call(k)
	if t >= DURA:
		_fin(true)
