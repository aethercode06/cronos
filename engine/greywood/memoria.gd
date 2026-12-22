extends Node3D
class_name GwMaya
## Maya, encerrada en el dormitorio de invitados: llama a la puerta cuando Evan llega, y al abrir está en el jergón,
## encogida y encadenada por el tobillo. Se la suelta, hablan un momento y se va por la ventana del mirador hasta el
## coche. En cuanto sale de la casa, lo que hay en el sótano rompe las cadenas (capítulo 6).

const SITIO := Vector3(10.1, 4.4, 7.1)
const MODELO := "res://greywood/objetos/maya.glb"
const PUERTA := "1:8:2"

const CHARLA := [
	["MAYA", "¿Evan…? No. Otra vez no. No eres él."],
	["EVAN", "Soy yo. Mírame. Te debo una cena, ¿te acuerdas? O me la debías tú."],
	["MAYA", "…Tres días. He contado las velas."],
	["EVAN", "Nos vamos. Ahora."],
	["MAYA", "Escúchame. Lo de abajo no es su madre. La lleva puesta, como un abrigo. Mientras yo estaba aquí se quedaba quieta. En cuanto salga de esta casa lo va a notar."],
	["EVAN", "Sal por la ventana, baja por el tejado del porche y enciérrate en mi coche."],
	["MAYA", "La luz le hace daño. Mi cámara, Evan. Y en la tercera planta hay un archivo: ahí explica cómo volver a cerrarlo."],
	["MAYA", "No la mires mucho rato."],
]

var juego: Node3D
var partida: GwPartida
var escena := false
var nodo: Node3D
var _llamo := 0.0
var _i := 0
var _t_linea := 0.0
var _capa: CanvasLayer
var _quien: Label
var _dice: Label
var _soltando := false
var _luz: OmniLight3D
var _t := 0.0

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	nodo = Node3D.new()
	add_child(nodo)
	nodo.position = SITIO + Vector3(0, 0.1, -0.05)   # sentada en el borde del jergón
	if ResourceLoader.exists(MODELO):
		var n: Node3D = (load(MODELO) as PackedScene).instantiate()
		nodo.add_child(n)
		ZarekMateriales.arreglar(n, true)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).visibility_range_end = 22.0
		# mirando hacia la puerta
		nodo.rotation.y = atan2(8.0 - SITIO.x, 2.0 - SITIO.z)
	# un respiro de luz para que se la vea al abrir (la vela que ha ido contando)
	_luz = OmniLight3D.new()
	_luz.light_color = Color(1.0, 0.68, 0.38)
	_luz.light_energy = 1.1
	_luz.omni_range = 3.4
	_luz.shadow_enabled = false
	_luz.position = Vector3(-0.5, 0.75, -0.75)
	nodo.add_child(_luz)
	_ui()

func puntos() -> Array:
	if partida.maya_libre or _soltando or partida.explorar:
		return []
	return [{"k": "maya", "p": SITIO + Vector3(0, 0.6, 0), "txt": "SOLTAR A MAYA", "r": 2.3, "peso": 0.4}]

## Detrás de la puerta cerrada: dos golpes flojos cuando Evan está al otro lado.
func _process(delta: float) -> void:
	_t += delta
	if _luz.visible:
		_luz.light_energy = 1.1 + sin(_t * 9.0) * 0.08 + sin(_t * 23.0) * 0.05
	if escena:
		_t_linea += delta
		return
	if partida.maya_libre or not partida.jugando or partida.explorar or juego.puertas == null:
		return
	_llamo -= delta
	var d: Dictionary = juego.puertas.por_id(PUERTA)
	if d.is_empty():
		return
	var c: Vector3 = juego.puertas.centro(d)
	if _llamo <= 0.0 and not d["abierta"] and juego.player.global_position.distance_to(c) < 3.4 and juego.player.global_position.z < 2.0:
		_llamo = 22.0
		juego.historia.marcas["maya_vista"] = true
		for i in 2:
			get_tree().create_timer(0.35 * i, false).timeout.connect(func(): ZarekSonido.en(self, "golpe_madera", c + Vector3(0, -0.5, 0.4), -7.0, 14.0, 1.25))

func usar(_o: Dictionary) -> void:
	if _soltando or partida.maya_libre:
		return
	_soltando = true
	var pl: AetherPlayerFP = juego.player
	pl.frozen = true
	ZarekSonido.en(self, "cadenas", SITIO + Vector3(0, 0.2, 0), -4.0, 10.0, 1.2)
	mirar(SITIO + Vector3(0, 0.75, 0), 0.7)
	await get_tree().create_timer(1.6, false).timeout
	ZarekSonido.en(self, "impacto_metal", SITIO, -4.0, 10.0, 1.3)
	escena = true
	_i = -1
	_siguiente()

func mirar(p: Vector3, t: float) -> void:
	var pl: AetherPlayerFP = juego.player
	var v: Vector3 = p - pl.camera.global_position
	var y0 := pl.rotation.y
	var y1 := y0 + wrapf(atan2(-v.x, -v.z) - y0, -PI, PI)
	var p0 := pl.head.rotation.x
	var p1 := asin(clampf(v.normalized().y, -1.0, 1.0))
	create_tween().tween_method(func(k: float): pl.set_look(lerpf(y0, y1, k), lerpf(p0, p1, k)), 0.0, 1.0, t).set_trans(Tween.TRANS_SINE)

func _siguiente() -> void:
	_i += 1
	_t_linea = 0.0
	if _i >= CHARLA.size():
		_capa.visible = false
		_marcharse()
		return
	_capa.visible = true
	juego.touch.visible = false
	_quien.text = CHARLA[_i][0]
	_dice.text = CHARLA[_i][1]

func _input(ev: InputEvent) -> void:
	if not escena or not _capa.visible or _t_linea < 0.45:
		return
	var toca: bool = (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventKey and ev.pressed and ev.keycode in [KEY_E, KEY_SPACE, KEY_ENTER])
	if toca:
		get_viewport().set_input_as_handled()
		_siguiente()

func _marcharse() -> void:
	var negro := partida._negro
	var tw := create_tween()
	tw.tween_property(negro, "color:a", 1.0, 0.9)
	tw.tween_callback(func(): ZarekSonido.en(self, "ventana", Vector3(8.0, 5.6, 10.6), -2.0, 20.0))
	tw.tween_interval(1.6)
	tw.tween_callback(func(): ZarekSonido.en(self, "coche_puerta", Vector3(6.0, 1.0, 51.0), 6.0, 90.0, 0.9))
	tw.tween_interval(1.0)
	tw.tween_callback(func():
		irse_ya()
		partida.maya_libre = true
		juego.touch.visible = true
		juego.player.frozen = false
		escena = false
		juego.aviso("Maya ya está fuera, en el coche. Puedes irte con ella… o bajar a terminar esto."))
	tw.tween_property(negro, "color:a", 0.0, 1.6)
	tw.tween_interval(2.6)
	tw.tween_callback(_cadenas)

## Lo de abajo se da cuenta.
func _cadenas() -> void:
	if not partida.jugando:
		return
	var pl: AetherPlayerFP = juego.player
	var abajo := pl.global_position + Vector3(0.5, -3.0, -1.0)
	ZarekSonido.en(self, "cadenas", abajo, 8.0, 60.0, 0.6)
	pl.shake(2.0)
	partida.vibrar(400, 0.9)
	await get_tree().create_timer(1.1, false).timeout
	ZarekSonido.en(self, "impacto_metal", abajo, 8.0, 60.0, 0.5)
	ZarekSonido.en(self, "grito", abajo, 6.0, 60.0, 0.7)
	pl.shake(4.0)
	partida.vibrar(600, 1.0)
	if juego.evan:
		juego.evan.asustar(1.0)
	if juego.elec and juego.elec.corriente:
		juego.elec.pulsar_general()
		juego.aviso("Se va la luz en toda la casa. El general está en el sótano.")
	partida.capitulo(6)
	if juego.madre:
		juego.madre.soltar(28.0)

func irse_ya() -> void:
	nodo.visible = false
	_luz.visible = false

func _ui() -> void:
	_capa = CanvasLayer.new()
	_capa.layer = 67
	_capa.visible = false
	add_child(_capa)
	var f := ColorRect.new()
	f.color = Color(0, 0, 0, 0.62)
	f.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	f.offset_top = -190
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(f)
	_quien = partida._etiqueta(19, Color(0.8, 0.62, 0.4))
	_dice = partida._etiqueta(26, Color(0.93, 0.9, 0.84))
	for par in [[_quien, -176.0, 28.0], [_dice, -144.0, 110.0]]:
		var l: Label = par[0]
		l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		l.offset_left = -470
		l.offset_right = 470
		l.offset_top = float(par[1])
		l.offset_bottom = float(par[1]) + float(par[2])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_capa.add_child(l)
	var pie := partida._etiqueta(15, Color(0.6, 0.58, 0.52))
	pie.text = "toca para seguir"
	pie.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	pie.offset_left = -190
	pie.offset_right = -20
	pie.offset_top = -34
	pie.offset_bottom = -10
	_capa.add_child(pie)
