extends Node3D
class_name GwCampanilla
## La campanilla de la mesa. Cuando suena, Damian acude: es como lo llama su madre. Mientras está en el comedor la hace
## sonar ella, y así se sabe dónde va a estar él. Si se la quitas, la tocas tú (botón CAMPANILLA) y viene a donde estés:
## sirve para sacarlo de un sitio o para llevarlo a una trampa. Junto a cierta tumba, sirve para otra cosa.

const MESA := Vector3(10.1, 1.575, 5.95)

var juego: Node3D
var partida: GwPartida
var n: Node3D
var mia := false             # la llevas tú
var donde := "mesa"          # mesa | mano | arcon
var t_sola := 150.0
var _t_toca := 0.0
var toques := 0
var _rng := RandomNumberGenerator.new()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	if not GwPartida.VIEJA:
		return
	_rng.randomize()
	n = partida.lugares._pon("zarek/objetos/s_campanilla", MESA, 0.4, 0.15, self)

func puntos() -> Array:
	if donde == "mesa" and n:
		return [{"k": "campanilla", "p": n.global_position + Vector3(0, 0.07, 0), "r": 2.2, "peso": 0.55, "txt": "COGER LA CAMPANILLA"}]
	return []

func coger() -> void:
	donde = "mano"
	mia = true
	if juego.evan:
		juego.evan.mano.coger(n)
	n.visible = false
	ZarekSonido.en(juego, "gw_campanilla", juego.player.camera.global_position, -22.0, 6.0, 1.1)
	juego.aviso("La coges por el badajo, para que no suene. Pesa más de lo que parece. Cuando la toques, él vendrá a donde estés.")
	partida.guardar()

## La toca el jugador.
func tocar() -> void:
	if not mia or _t_toca > 0.0 or partida.preso:
		return
	_t_toca = 9.0
	toques += 1
	var p: Vector3 = juego.player.global_position
	var tarda: float = juego.evan.mano.campanilla() if juego.evan else 0.0
	get_tree().create_timer(maxf(0.01, tarda), false).timeout.connect(func():
		ZarekSonido.en(juego, "gw_campanilla", juego.player.camera.global_position + Vector3(0.2, -0.3, 0), 2.0, 60.0)
		partida.vibrar(60, 0.5))
	if partida.acude_a_la_tumba():
		return
	if juego.damian:
		juego.damian.llamar(p)
	partida.consejo("campanilla", "Ya viene. No te quedes donde la has tocado.")

## La toca ella, desde la mesa. `a` = a dónde lo manda.
func suena(a := Vector3.INF) -> void:
	if donde != "mesa":
		return
	ZarekSonido.en(juego, "gw_campanilla_sola", MESA, 6.0, 70.0)
	if juego.damian:
		juego.damian.llamar(MESA + Vector3(-0.2, -0.77, 1.6) if a == Vector3.INF else a)

## Suena sola, sin que él haya bajado todavía (la primera noche: noche.gd lo trae).
func suena_sin_nadie() -> void:
	ZarekSonido.en(juego, "gw_campanilla_sola", MESA, 8.0, 70.0)

func consejo_robar() -> void:
	partida.consejo("robar", "La campanilla está en la mesa del comedor. Cuando la tengas, sale el botón CAMPANILLA.")

func tick(delta: float) -> void:
	_t_toca = maxf(0.0, _t_toca - delta)
	juego.touch.set_visible_button("campanilla", mia and not partida.preso and juego.historia.escondido.is_empty() and _t_toca <= 0.0)
	if mia and Input.is_action_just_pressed("campanilla"):
		tocar()
	if donde != "mesa" or partida.aparte() or not juego._dentro or partida.climax.encierro or partida.ritual.estado >= 1:
		return
	t_sola -= delta
	if t_sola <= 0.0:
		t_sola = _rng.randf_range(170.0, 260.0)
		suena()
		partida.consejo("campana_sola", "La campanilla de la mesa. Cuando suena, él va al comedor. Ahora sabes dónde está.")

func poner_en_mesa() -> void:
	donde = "mesa"
	mia = false
	n.visible = true
	n.global_position = MESA

func estado() -> Dictionary:
	return {"d": donde}

func aplicar(s: Dictionary) -> void:
	donde = String(s.get("d", "mesa"))
	mia = donde == "mano"
	if n:
		n.visible = donde == "mesa"
