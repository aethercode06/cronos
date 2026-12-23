extends Node3D
class_name GwMemoria
## El cuarto de la vela (dormitorio de invitados, segunda planta): donde Damian tuvo encerrada a Inés después de la cena.
## Encima de la cama está la foto de aquella noche, boca abajo: Abel la metió por debajo de la puerta y alguien la ha
## recogido. Al darle la vuelta Evan recuerda que tenía una hermana… y con eso se rompe el trato que ella hizo
## («que los demás salgan vivos») mientras nadie la recordaba: la madre ya no tiene por qué dejarlo en paz.

const SITIO := Vector3(10.1, 4.4, 7.1)
const PUERTA := "1:8:2"

const LINEAS := [
	"Es el comedor de abajo. La noche de la tormenta. Tomás, Nora, Abel, yo…",
	"…y una chica. Somos cinco.",
	"Está en la cabecera, al fondo. Mueve la cuchara y no come. Sonríe para que no se nos note a los demás.",
	"Me enseñó a atarme los zapatos. Me firmaba las notas del colegio, porque no había nadie más que las firmara.",
	"Se llama Inés. Es mi hermana. Y yo cené mientras ella se quedaba aquí.",
]

var juego: Node3D
var partida: GwPartida
var nodo: Node3D
var _luz: OmniLight3D
var _t := 0.0
var _hecho := false

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	nodo = Node3D.new()
	add_child(nodo)
	if not GwPartida.VIEJA:
		set_process(false)
		return
	nodo.position = SITIO + Vector3(0, 0.3, 0)
	var f := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.088, 0.003, 0.107)
	f.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.59, 0.5)
	m.roughness = 0.5
	f.material_override = m
	f.rotation.y = 0.4
	nodo.add_child(f)
	# la vela de la ventana llega hasta la cama
	_luz = OmniLight3D.new()
	_luz.light_color = Color(1.0, 0.68, 0.38)
	_luz.light_energy = 0.8
	_luz.omni_range = 3.2
	_luz.shadow_enabled = false
	_luz.position = Vector3(-0.4, 0.8, 0.3)
	nodo.add_child(_luz)
	asentar.call_deferred()

## Encima del jergón, a la altura que tenga de verdad.
func asentar() -> void:
	await get_tree().physics_frame
	var r: Dictionary = juego.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(SITIO + Vector3(0, 1.0, 0), SITIO - Vector3(0, 0.1, 0), 1 | 8))
	var y := SITIO.y + 0.2
	if not r.is_empty() and float(r["position"].y) - SITIO.y < 0.75:
		y = maxf(y, float(r["position"].y) + 0.004)
	nodo.position.y = y

func puntos() -> Array:
	if partida.recuerda or _hecho or partida.explorar or partida.aparte():
		return []
	return [{"k": "foto_cena", "p": nodo.global_position + Vector3(0, 0.05, 0), "txt": "DAR LA VUELTA A LA FOTO", "r": 2.3, "peso": 0.4}]

func _process(delta: float) -> void:
	_t += delta
	if _luz.visible:
		_luz.light_energy = 0.8 + sin(_t * 9.0) * 0.06 + sin(_t * 23.0) * 0.04

func usar(_o: Dictionary) -> void:
	if _hecho or partida.recuerda:
		return
	_hecho = true
	ZarekSonido.en(juego, "pagina", nodo.global_position, -4.0, 8.0)
	partida.foto.ver(load(GwFoto.CENA) if ResourceLoader.exists(GwFoto.CENA) else null, LINEAS, _recuerda)

func mirar(p: Vector3, t: float) -> void:
	var pl: AetherPlayerFP = juego.player
	var v: Vector3 = p - pl.camera.global_position
	var y0 := pl.rotation.y
	var y1 := y0 + wrapf(atan2(-v.x, -v.z) - y0, -PI, PI)
	var p0 := pl.head.rotation.x
	var p1 := asin(clampf(v.normalized().y, -1.0, 1.0))
	create_tween().tween_method(func(k: float): pl.set_look(lerpf(y0, y1, k), lerpf(p0, p1, k)), 0.0, 1.0, t).set_trans(Tween.TRANS_SINE)

## El trato se rompe. Primero, silencio: la lluvia, la casa, todo. Luego la campanilla, sin que nadie la toque. Luego la luz.
func _recuerda() -> void:
	partida.recuerda = true
	nodo.visible = false
	juego.aviso("Te guardas la foto. La vela de la ventana se inclina hacia un lado. No hay corriente.")
	if juego.ambiente:
		juego.ambiente.callar(9.0)
	if juego.damian:
		juego.damian.descansar(40.0)
	if partida.prueba:
		_trato_roto()
	else:
		get_tree().create_timer(6.5, false).timeout.connect(_trato_roto)

func _trato_roto() -> void:
	if not partida.jugando:
		return
	var pl: AetherPlayerFP = juego.player
	var o := pl.global_position
	ZarekSonido.en(juego, "gw_campanilla_sola", o + Vector3(0.5, -3.0, -1.0), 6.0, 60.0, 0.85)
	partida.vibrar(200, 0.6)
	await get_tree().create_timer(0.1 if partida.prueba else 2.4, false).timeout
	if juego.elec and juego.elec.corriente:
		juego.elec.pulsar_general()
	pl.shake(3.0)
	partida.vibrar(600, 1.0)
	ZarekSonido.en(juego, "impacto_metal", o + Vector3(0.5, -3.0, -1.0), 6.0, 60.0, 0.45)
	if juego.evan:
		juego.evan.asustar(1.0)
	juego.aviso("Inés pidió que nos dejara salir. Mientras nadie la recordara, ella cumplía. Ya no.")
	partida.capitulo(6)
	if juego.madre:
		juego.madre.soltar(38.0)

func irse_ya() -> void:
	_hecho = true
	nodo.visible = false
