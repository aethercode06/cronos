extends Node3D
class_name GwAcecho
## Espiar y robarle a Damian. Mirarle sin que te vea enseña cosas de él (`DATOS`, página ELLOS del diario): por dónde
## anda (sale en el mapa), cuándo no oye y de qué pie cojea. Agachado y por la espalda se le puede quitar algo del
## cinto; al rato se da cuenta. Y en sus sitios de trabajo se le puede estropear la sierra, echarle pastillas en la
## comida o dejar un clavo en el suelo del taller para la próxima vez que te ate.

const NIVELES := [8.0, 20.0, 38.0, 60.0]
const DATOS := [
	"Lleva las llaves al cinto. Por la espalda, agachado y sin prisa, quizá.",
	"Siempre hace el mismo recorrido. Ya sale en el mapa.",
	"Cuando corta o sierra no oye nada a su espalda. Se le oye de lejos, y así sabes dónde está.",
	"Pisa mal con la pierna izquierda. Si se cae, le cuesta más levantarse.",
]
const LIBRETA := ["libreta de Damian", "Su libreta", "Dibujos de máscaras. Listas de comida para tres.\n\nUna página entera con la misma frase:\n\n«HOY NO HA SIDO MAMÁ. HOY NO HA SIDO MAMÁ. HOY NO»\n\nLa última línea está sin acabar."]

var juego: Node3D
var partida: GwPartida
var visto := 0.0             # segundos mirándole sin que te vea
var robos := 0
var sierra := 0              # 0 bien, 1 aflojada
var comida := 0              # 0 nada, 1 con pastillas
var clavo := false
var dormido := false
var _t_robo := -1.0
var _t_cuenta := -1.0        # lo que tarda en darse cuenta
var _t_otra := 0.0
var _donde_robo := Vector3.ZERO
var _p_sierra := Vector3.INF
var _t_ronca := 0.0
var _t_ver := 0.0
var _viendo := false
var _rng := RandomNumberGenerator.new()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_rng.randomize()
	for par in juego.interior.piezas_nodos:
		if "g_sierra" in String(par[1]["m"]):
			_p_sierra = juego.terror._caja_mundo(par[0]).get_center()
	if _p_sierra == Vector3.INF:
		_p_sierra = Vector3(11.4, -1.6, -5.5)

func nivel() -> int:
	var n := 0
	for t in NIVELES:
		if visto >= t:
			n += 1
	return n

func _tranquilo() -> bool:
	var dm: GwDamian = juego.damian
	return dm != null and dm.visible and dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE]

## ¿Está Evan pegado a su espalda?
func detras() -> bool:
	var dm: GwDamian = juego.damian
	if not _tranquilo():
		return false
	var v: Vector3 = juego.player.global_position - dm.global_position
	if absf(v.y) > 0.7:
		return false
	v.y = 0.0
	var frente := Vector3(sin(dm.rotation.y + PI), 0, cos(dm.rotation.y + PI))
	return v.length() < (2.5 if _t_robo >= 0.0 else 2.05) and frente.dot(v.normalized()) < (0.1 if _t_robo >= 0.0 else -0.15)

func _llave() -> bool:
	return partida.relato.activa and partida.relato.fase == GwRelato.F.LLAVE
func _txt() -> String:
	return "QUITARLE LA LLAVE" if _llave() else "QUITARLE ALGO DEL CINTO"

func puntos() -> Array:
	var r := []
	var dm: GwDamian = juego.damian
	if _t_robo < 0.0 and (_t_otra <= 0.0 or _llave()) and (juego.player.crouching or dm.trabaja()) and detras():
		r.append({"k": "robar", "p": dm.global_position + Vector3(0, 1.0, 0), "r": 2.9, "peso": 0.2, "txt": _txt()})
	if (dormido or dm.tumbado()) and _t_robo < 0.0 and (_t_otra <= 0.0 or _llave()) and dm.estado == GwDamian.S.FUERA:
		r.append({"k": "robar", "p": dm.global_position + Vector3(0, 0.3, 0), "r": 2.3, "peso": 0.35, "txt": _txt()})
	if sierra == 0:
		r.append({"k": "sabotaje", "id": "sierra", "p": _p_sierra, "r": 2.3, "peso": 0.9, "txt": "AFLOJAR LA SIERRA"})
	if comida == 0 and int(partida.inventos.llevo["pastillas"]) > 0:
		r.append({"k": "sabotaje", "id": "comida", "p": Vector3(9.3, 1.7, -5.2), "r": 2.3, "peso": 0.3, "txt": "PASTILLAS EN SU COMIDA"})
	if partida.capturas > 0 and not clavo and not partida.preso:
		r.append({"k": "sabotaje", "id": "clavo", "p": GwPartida.TALLER + Vector3(0, 0.15, 0), "r": 2.4, "peso": 1.0, "txt": "ESCONDER UN CLAVO AQUÍ"})
	return r

func usar(o: Dictionary) -> void:
	if o["k"] == "robar":
		_t_robo = 0.0
		if juego.damian.trabaja():          # que no acabe justo ahora
			juego.damian.tarea["t"] = maxf(float(juego.damian.tarea["t"]), 2.5)
		ZarekSonido.en(juego, "llaves", juego.damian.global_position + Vector3(0, 1.0, 0), -16.0, 5.0)
		partida.vibrar(40, 0.3)
		return
	match String(o["id"]):
		"sierra":
			partida.inventos._empieza({"id": "ajeno", "p": o["p"], "t": 2.6, "ing": "Aflojas la tuerca de la hoja. Un cuarto de vuelta. Otro.", "snd": "impacto_metal", "ruido": 5.0, "fin": func():
				sierra = 1
				juego.aviso("La hoja baila en su eje. La próxima vez que sierre…")})
		"comida":
			partida.inventos._empieza({"id": "ajeno", "p": o["p"], "t": 1.8, "ing": "Las aplastas con la cuchara y lo remueves.", "snd": "gw_loza", "ruido": 3.0, "fin": func():
				partida.inventos.llevo["pastillas"] -= 1
				comida = 1
				juego.aviso("No se nota. Cuando venga a cocinar, lo probará. Siempre lo prueba.")
				partida.inventos.aprende_nota("pastillas")})
		"clavo":
			partida.inventos._empieza({"id": "ajeno", "p": o["p"], "t": 1.4, "ing": "Un clavo, entre dos tablas, donde llegan las manos atadas.", "snd": "impacto_madera", "ruido": 2.0, "fin": func():
				clavo = true
				juego.aviso("Si vuelve a traerme aquí, saldré antes.")})

func tick(delta: float) -> void:
	_t_otra = maxf(0.0, _t_otra - delta)
	var dm: GwDamian = juego.damian
	if dm == null:
		return
	_espiar(delta, dm)
	_ocasion(dm)
	_robo_tick(delta, dm)
	# sus tareas, saboteadas
	if not dm.tarea.is_empty() and dm.estado == GwDamian.S.PATRULLA:
		dm.set_meta("t_tarea", float(dm.get_meta("t_tarea", 0.0)) + delta)
		var tt := float(dm.get_meta("t_tarea"))
		if sierra == 1 and String(dm.tarea["que"]) == "serrar" and tt > 3.0:
			sierra = 2
			ZarekSonido.en(juego, "impacto_metal", _p_sierra, 8.0, 60.0, 0.7)
			ZarekSonido.en(juego, "carne", _p_sierra, 4.0, 40.0, 0.8)
			if dm.herir("golpe", 3.2, 2.4):
				dm.cojear(60.0)
				partida.inventos._cayo_sin("La hoja ha saltado. El grito llega hasta el tejado.")
				partida.guardar()
		elif comida == 1 and String(dm.tarea["que"]) == "cortar" and tt > 4.0:
			comida = 0
			dormir(70.0)
			partida.guardar()
	else:
		dm.set_meta("t_tarea", 0.0)
	if dormido:
		if dm.estado != GwDamian.S.FUERA or dm._t_fuera < 0.6:
			dormido = false
			juego.aviso("Un gruñido. Se está levantando.")
			return
		_t_ronca -= delta
		if _t_ronca <= 0.0:
			_t_ronca = 3.4
			ZarekSonido.en(juego, "damian_resp", dm.global_position + Vector3(0, 0.4, 0), 2.0, 18.0, 0.7)
		var pl: AetherPlayerFP = juego.player
		if pl.running and pl.global_position.distance_to(dm.global_position) < 5.0:
			dm._t_fuera = minf(dm._t_fuera, 0.5)

## Las pastillas: se sienta en el suelo y se le va la cabeza.
func dormir(t: float) -> void:
	var dm: GwDamian = juego.damian
	dm.inmune = 0.0
	if not dm.herir("sueno", t, 0.0):
		return
	dormido = true
	_t_ronca = 2.0
	partida.inventos._cayo_sin("En la cocina, un plato que se rompe. Luego, ronquidos.")
	partida.inventos._bolsillo_libre = 1.0

func _espiar(delta: float, dm: GwDamian) -> void:
	_t_ver -= delta
	if _t_ver <= 0.0:
		_t_ver = 0.25
		var cam: Camera3D = juego.player.camera
		var d := dm.global_position.distance_to(cam.global_position)
		_viendo = _tranquilo() and not dm.le_ve and d < 14.0 and juego.terror._visible(dm.global_position + Vector3(0, 1.3, 0), cam)
	if not _viendo:
		return
	var n0 := nivel()
	visto += delta
	var n := nivel()
	if n > n0:
		ZarekSonido.en(juego, "pagina", juego.player.camera.global_position, -14.0, 4.0)
		juego.aviso("«" + DATOS[n - 1] + "»")
		partida.consejo("acecho", "Mirarle sin que te vea enseña cosas. Se apuntan en el DIARIO, en la página ELLOS.")
		partida.guardar()

## Buscando la llave: se le oye trabajar, y Evan sabe lo que eso significa. Una vez por cada vez que se pone.
var _dicho := ""
func _ocasion(dm: GwDamian) -> void:
	var que := String(dm.tarea["que"]) if _llave() and dm.trabaja() and dm.planta == "0" else ""
	if que == _dicho or partida.preso or partida.relato.miedo.guion:
		return
	if que != "" and absf(juego.player.global_position.y - 0.8) > 2.0:
		return
	_dicho = que
	if que == "cortar":
		juego.aviso("Está cortando en la cocina. De espaldas a la puerta. Con ese ruido no me oirá entrar.")
	elif que == "servir":
		juego.aviso("Platos. Está poniendo la mesa en el comedor, de espaldas a la puerta. Ahora.")

func _robo_tick(delta: float, dm: GwDamian) -> void:
	if _t_robo >= 0.0:
		_t_robo += delta
		var sigue: bool = dormido or dm.tumbado() or detras()
		if not sigue:
			_t_robo = -1.0
			juego.aviso("Se ha movido.")
		elif _t_robo > 0.75:
			_t_robo = -1.0
			_llevarse()
	if _t_cuenta > 0.0 and _tranquilo():
		_t_cuenta -= delta
		if _t_cuenta <= 0.0:
			ZarekSonido.en(juego, "damian_rugido", dm.global_position + Vector3(0, 1.6, 0), 4.0, 60.0, 0.95)
			juego.aviso("Se palpa el cinto. Se ha dado cuenta.")
			dm.atraer(_donde_robo)

func _llevarse() -> void:
	robos += 1
	_t_otra = 75.0
	_donde_robo = juego.player.global_position
	if not dormido:
		_t_cuenta = _rng.randf_range(14.0, 26.0)
	ZarekSonido.en(juego, "llaves", juego.player.camera.global_position, -10.0, 5.0)
	partida.vibrar(70, 0.6)
	var h: GwHistoria = juego.historia
	if partida.relato.activa:
		if not partida.relato.roba():
			partida.inventos.llevo["cerillas"] = mini(6, int(partida.inventos.llevo["cerillas"]) + 3)
			partida._dar_venda("Cerillas y una venda.")
		partida.guardar()
		return
	if not h.tiene("llave del cobertizo") and not juego.partida.lugares.abierto_cob():
		h._dar("llave del cobertizo")
		juego.aviso("Una llave pequeña, brillante de tanto usarla. Huele a jabón, como el cobertizo.")
	elif not LIBRETA[0] in h.leidas:
		h.nota_extra(LIBRETA[0], LIBRETA[1], LIBRETA[2])
	elif robos % 2 == 0:
		partida.bombillas = mini(GwCamara.MAX, partida.bombillas + 3)
		juego.aviso("Un cartucho de fotos a medias. Era de Abel.")
	else:
		partida.inventos.llevo["cerillas"] = mini(6, int(partida.inventos.llevo["cerillas"]) + 3)
		partida._dar_venda("Cerillas y una venda. Las llevaba para él.")
	partida.guardar()

func estado() -> Dictionary:
	return {"visto": visto, "robos": robos, "sierra": sierra, "comida": comida, "clavo": clavo}

func aplicar(s: Dictionary) -> void:
	visto = float(s.get("visto", 0.0))
	robos = int(s.get("robos", 0))
	sierra = int(s.get("sierra", 0))
	comida = int(s.get("comida", 0))
	clavo = bool(s.get("clavo", false))
