class_name GwPanico
extends Node
## CUANDO ELLA APARECE (el usuario: «es cuando quiero que el jugador sienta más miedo»). Un orden que se aprende y no se olvida:
##  antes: las cuerdas crecen y se cortan en seco, las luces se mueren desde lo lejos hacia aquí, y en el silencio, su cuerpo que cruje;
##  al verla: el color se va (menos lo rojo: su sangre), suena el golpe y la vista se cierra sobre ella;
##  viniendo: la linterna falla un instante y, al volver, está más cerca, quieta (ha corrido a oscuras: nunca salta de sitio);
##  al irse: todo vuelve despacio.
## Lo fuerte, solo cazando. Si solo te sigue, un violín lejos y medio color.
var juego: Node3D
var partida: GwPartida
var drena := 0.0             # 0 color, 1 solo lo rojo (color.gd, post.gdshader)
var frente := 99.0           # a cuántos metros de Evan siguen vivas las luces
var _t := 0.0
var _vista := 0.0
var _t_golpe := -99.0
var _t_hueso := 1.0
var _t_fallo := 2.6
var _salto := 0.0            # corre a oscuras
var _estatua := 0.0          # y al volver la luz, quieta
var _avisado := false
var _hubo := 0.0
var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var golpes := 0
var saltos := 0

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_a = AudioStreamPlayer.new()
	_b = AudioStreamPlayer.new()
	for q in [_a, _b]:
		q.set_meta("seco", true)
		add_child(q)

func _suena(en: AudioStreamPlayer, n: String, db: float, desde := 0.0) -> void:
	en.stream = ZarekSonido.uno(n)
	en.volume_db = db
	en.play(desde)

func _cazando(ma: GwMadre) -> bool:
	return ma.caza in [GwMadre.C.VIENE, GwMadre.C.ATACA, GwMadre.C.TECHO, GwMadre.C.ESPALDA, GwMadre.C.CAMA, GwMadre.C.ESCALERA, GwMadre.C.BUSCA] and not (ma.caza == GwMadre.C.ESCALERA and bool(ma._es.get("vaga", false)))

## Cuánto queda de cada luz (interior.gd pregunta por entidad.gd). Las de la sala de Evan no se tocan: la luz sigue siendo un refugio.
func luz(q: Vector3) -> float:
	if frente > 40.0:
		return 1.0
	var d := Vector2(q.x - juego.player.global_position.x, q.z - juego.player.global_position.z).length()
	return 1.0 - 0.96 * smoothstep(frente - 1.5, frente + 1.5, d)

## madre.gd: ¿está corriendo a oscuras? ¿tiene que estar quieta?
func corre() -> bool:
	return _salto > 0.0
func quieta() -> bool:
	return _estatua > 0.0

func tick(delta: float) -> void:
	_t += delta
	var ma: GwMadre = juego.madre
	var pl: AetherPlayerFP = juego.player
	if ma == null or partida.fin != "" or partida.explorar:
		drena = move_toward(drena, 0.0, delta)
		return
	var viva: bool = ma.vive and not ma.mansa and not ma.final_
	var d := ma.global_position.distance_to(pl.global_position)
	var caza := viva and ma.visible and _cazando(ma)
	var ve: bool = viva and ma.visible and d < 17.0 and juego.historia.escondido.is_empty() and ma._en_pantalla()
	_vista = _vista + delta if ve else 0.0
	# ---- antes: viene a buscarle y todavía no está
	var viene: bool = viva and ma.caza == GwMadre.C.AVISO and ma._busco
	if viene and not _avisado:
		_avisado = true
		_suena(_a, "gw_ella_viene", -5.0, 3.35)       # se corta justo cuando ella llega
		if juego.terror:
			juego.terror._frio()
		if juego.ambiente:
			juego.ambiente.callar(12.0)
	elif not viene and not caza:
		_avisado = false
	if viene:
		frente = lerpf(20.0, 6.0, clampf(ma.t_caza / 4.4, 0.0, 1.0))
	elif caza:
		frente = move_toward(minf(frente, 20.0), 6.0, delta * 9.0)
	else:
		frente = move_toward(frente, 60.0, delta * (5.0 if frente < 25.0 else 60.0))
	# ---- sus huesos, en el silencio (y así se sabe por dónde)
	if caza and _vista <= 0.0 and d < 20.0 or viva and ma.visible and not ma.mente.som.is_empty() and d < 9.0:
		_t_hueso -= delta
		if _t_hueso <= 0.0:
			_t_hueso = randf_range(1.1, 2.6)
			ZarekSonido.en(ma, "huesos", ma.global_position + Vector3(0, 1.3, 0), -1.0 if caza else -9.0, 22.0, randf_range(0.7, 0.95))
	# ---- se la ve
	if _vista > 0.10 and _vista - delta <= 0.10:
		var gordo := caza or d < 5.0
		if _t - _t_golpe > (20.0 if gordo else 34.0):
			_t_golpe = _t
			golpes += 1
			_suena(_b, "gw_ella" if gordo else "gw_ella_lejos", (-1.0 if golpes < 3 else -3.0) if gordo else -9.0)
			pl.shake(2.2 if gordo else 0.7)
			partida.vibrar(340 if gordo else 140, 1.0 if gordo else 0.5)
			if juego.evan:
				juego.evan.asustar(1.6 if gordo else 0.8)
	var meta := 0.0
	if ve and _vista > 0.06:
		meta = 1.0 if caza else 0.82
	elif caza and d < 12.0:
		meta = 0.6
	drena = move_toward(drena, meta, delta * (4.5 if meta > drena else 0.22))
	pl.base_fov = GwCuerpo.FOV - 13.0 * drena * (1.0 if ve else 0.35)
	if caza and juego.evan:
		juego.evan._miedo = maxf(juego.evan._miedo, 0.95 if d < 9.0 else 0.7)
	# ---- a tirones: solo de lejos, con aviso de sobra, y nunca los últimos tres metros y medio
	_salto = maxf(0.0, _salto - delta)
	if _salto <= 0.0 and _estatua > 0.0:
		_estatua -= delta
	if caza and ma.caza == GwMadre.C.VIENE and ve and _vista > 0.8 and d > 4.6 and not partida.a_salvo_de_ella() and juego.flash.visible and not partida.camara.abierta and partida.relato.fase != GwRelato.F.HUYE:
		_t_fallo -= delta
		if _t_fallo <= 0.0:
			_t_fallo = randf_range(2.8, 4.6)
			_salto = 0.42
			_estatua = [1.1, 0.8, 0.6, 0.45][partida.dif]
			saltos += 1
			juego.falla_linterna = 0.46
			ZarekSonido.en(ma, "gw_ella_salto", ma.global_position + Vector3(0, 1.4, 0), 3.0, 30.0)
			partida.vibrar(90, 0.8)
	elif not caza:
		_t_fallo = 0.9
	# ---- el alivio: suelta el aire cuando ya no está
	if caza:
		_hubo += delta
	elif _hubo > 3.0 and drena < 0.35 and not viene:
		_hubo = 0.0
		ZarekSonido.en(juego, "aliento", pl.camera.global_position, 1.0, 6.0, 0.8)
