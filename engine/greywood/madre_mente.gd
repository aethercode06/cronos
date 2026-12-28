class_name GwMadreMente
extends Node
## Lo que ella siente. No piensa como Damian (mente.gd), que deduce: ella huele el miedo.
## - MIEDO (0-1) de Evan: sube al correr, al huir de Damian y a oscuras; baja quieto, con luz o aguantando la respiración. Cuanto más miedo,
##   antes viene a buscarle; tranquilo, tarda más.
## - SOMBRA: con miedo y en sus descansos, le sigue sin atacar, a unos metros y por la espalda. Anda cuando él anda y se para cuando él se para.
##   Si la mira, se queda quieta; si la sigue mirando, se va hacia atrás. Si al final sigue con miedo, vuelve a por él de verdad; si se ha
##   calmado, lo deja.
## - QUEMADURAS: recuerda dónde le hizo daño el fuego o el flash. Sus paseos evitan ese sitio, y al cazarte cerca duda antes de acercarse.
## - APRENDE: si el flash la ha echado muchas veces de frente, deja de venir de frente.
## - ESCONDITES: el que ya olió no lo olvida: la segunda vez se queda más rato.

var ma: GwMadre
var juego: Node3D
var en_prueba := false
var miedo := 0.0
var quemas: Array = []       # [{lv, p: Vector3, t}]  t = segundos que le quedan en la memoria
var flashes := 0
var olidos := {}             # escondite → veces
var hechos := {}
var som := {}                # {t, dura, vistas, mir, para, parado}
var _t_som := 40.0
var _t_acude := 60.0
var _duda := 0.0
var _dudado := false
const OLVIDA := 420.0
const LEJOS := 6.2           # nunca más cerca

func construir(m: GwMadre, j: Node3D) -> void:
	ma = m
	juego = j

func activa() -> bool:
	return ma.vive and not ma.mansa and not ma.final_ and ma.partida.relato.activa and (en_prueba or ma.libre_en_prueba or not ma.partida.prueba)

func estado() -> Dictionary:
	return {"miedo": miedo, "flashes": flashes, "olidos": olidos.duplicate(), "hechos": hechos.duplicate(), "quemas": quemas.map(func(q): return [q["lv"], q["p"].x, q["p"].y, q["p"].z, q["t"]])}

func aplicar(s: Dictionary) -> void:
	miedo = float(s.get("miedo", 0.0))
	flashes = int(s.get("flashes", 0))
	olidos = (s.get("olidos", {}) as Dictionary).duplicate()
	hechos = (s.get("hechos", {}) as Dictionary).duplicate()
	quemas = Array(s.get("quemas", [])).map(func(q): return {"lv": String(q[0]), "p": Vector3(q[1], q[2], q[3]), "t": float(q[4])})
	som = {}
	_t_som = 40.0

func _apunta(q: String) -> void:
	hechos[q] = int(hechos.get(q, 0)) + 1
	if en_prueba or ma.partida.prueba or OS.get_environment("GW_VER_MENTE") != "":
		print("ELLA %s · miedo %.2f · a %.1f m · en %s" % [q, miedo, ma.global_position.distance_to(juego.player.global_position), ma.global_position.snapped(Vector3.ONE * 0.1)])

# ---------------------------------------------------------------- el miedo
func _siente(delta: float) -> void:
	var pl: AetherPlayerFP = juego.player
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	var pa: GwPartida = ma.partida
	# a cada situación le toca un miedo, y se va hacia él: deprisa al subir, despacio al bajar
	var hacia := 0.46 if v > 0.4 else 0.26          # andar a oscuras por la casa
	if not juego.flash.visible:
		hacia += 0.1
	if v > 3.6:
		hacia = 1.0
	if juego.damian and juego.damian.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]:
		hacia = 1.0
	elif juego.damian and juego.damian.planta == ma._planta and juego.damian.global_position.distance_to(pl.global_position) < 10.0:
		hacia += 0.15
	if pa.a_salvo_de_ella():
		hacia = 0.05
	if pa.conteniendo:
		hacia = 0.0
	miedo = move_toward(miedo, minf(1.0, hacia), delta * (0.05 if hacia > miedo else (0.045 if hacia < 0.1 else 0.016)))

## Con cuánta prisa le toca volver a por él.
func prisa() -> float:
	return lerpf(0.6, 1.7, miedo) if activa() else 1.0

# ---------------------------------------------------------------- donde se quemó
func quema(fuego: bool) -> void:
	if not fuego:
		flashes += 1
	var p: Vector3 = juego.player.global_position
	for q in quemas:
		if (q["p"] as Vector3).distance_to(p) < 3.0:
			q["t"] = OLVIDA
			return
	quemas.append({"lv": ma._planta, "p": p, "t": OLVIDA})
	if quemas.size() > 5:
		quemas.pop_front()

func quemado(p: Vector3, r := 4.0) -> bool:
	for q in quemas:
		if (q["p"] as Vector3).distance_to(p) < r:
			return true
	return false

## Cazándote, al llegar cerca de donde se quemó, se para y alarga la mano antes de seguir (una vez por cacería). true = quieta.
func duda(delta: float, lejos: float, ve: bool) -> bool:
	if not activa() or not ve:
		return false
	if _duda > 0.0:
		_duda -= delta
		if _duda <= 0.0:
			ma.model.gesto("gruñe", 5)
		return _duda > 0.0
	if _dudado or lejos > 5.6 or lejos < 2.6 or not quemado(juego.player.global_position):
		return false
	_dudado = true
	_duda = [4.2, 3.4, 2.6, 2.0][ma.partida.dif]
	ma._corre = false
	ma._t_arranca = -1.0
	ma.model.haz("alcanza", 0.3)
	ma.model.gesto("dolor", 6)
	ZarekSonido.en(ma, "madre_gime", ma.global_position + Vector3(0, 1.5, 0), -2.0, 20.0, 0.85)
	ma.partida.consejo("quema", "Se acuerda de dónde se quemó. Aprovecha y vete.")
	_apunta("duda")
	return true

func empieza_caza() -> void:
	_dudado = false
	_duda = 0.0
	_corta()

## ¿Ya sabe lo que hace el flash? Entonces no viene de frente.
func rodea() -> bool:
	return activa() and flashes >= 3

## Cuántos segundos más se queda delante de un escondite que ya conoce.
func de_mas(e: Dictionary) -> float:
	var k := str((e["pos"] as Vector3).snapped(Vector3.ONE * 0.5))
	var n := int(olidos.get(k, 0))
	olidos[k] = n + 1
	if n > 0:
		_apunta("conoce")
	return minf(5.0, n * 2.5) if activa() else 0.0

# ---------------------------------------------------------------- la sombra
func _corta() -> void:
	if som.is_empty():
		return
	som = {}
	_t_som = 150.0
	ma._ci = {}
	ma._t_act = -1.0

func _bien_para_sombra(esc: bool) -> bool:
	var pl: AetherPlayerFP = juego.player
	var dm: GwDamian = juego.damian
	var re: GwRelato = ma.partida.relato
	if esc or ma.partida.preso or re.no_guarda or re.gesto.abierto or re.miedo.oscuro > 0.0 or ma.partida.a_salvo_de_ella():
		return false
	if dm.visible and (dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.REVISA] or dm.planta == ma._planta and dm.global_position.distance_to(pl.global_position) < 9.0):
		return false
	return absf(pl.global_position.y - ma.global_position.y) < 0.9

## Cada fotograma mientras anda por la casa. true = lleva ella el paso.
func tick(delta: float, esc: bool) -> bool:
	if not activa():
		if not som.is_empty():
			_corta()
		return false
	_siente(delta)
	if OS.get_environment("GW_VER_ELLA") != "" and Engine.get_process_frames() % 300 == 0:
		var pp: Vector3 = juego.player.global_position
		print("ELLA? %.0f s fase %d · miedo %.2f · t_som %.0f · bien %s · a %.1f m · planta %s, él %s · la ve %s · a salvo %s · prox %.0f cita %.0f" % [ma.partida.tiempo, ma.partida.relato.fase, miedo, _t_som, _bien_para_sombra(esc), ma.global_position.distance_to(pp), ma._planta, juego.damian._planta_de(pp.y + 0.1), ma._en_pantalla(), ma.partida.a_salvo_de_ella(), ma.t_proxima, ma._t_cita])
	for q in quemas:
		q["t"] -= delta
	quemas = quemas.filter(func(q): return q["t"] > 0.0)
	if not som.is_empty():
		return _sombra_tick(delta, esc)
	_t_som -= delta
	_t_acude -= delta
	var pl: AetherPlayerFP = juego.player
	var l := ma.global_position.distance_to(pl.global_position)
	if ma._ci.get("dentro", false) and not esc:
		# ha salido con ella delante
		if l < 4.5 and absf(pl.global_position.y - ma.global_position.y) < 1.0 and not ma.partida.a_salvo_de_ella():
			_apunta("salio")
			ma._poner(GwMadre.C.VIENE)
			ma._t_arranca = 0.8
			ma.model.haz("quieta", 0.15)
			ma.model.gesto("sonrisa", 6)
			return true
		ma._ci["dentro"] = false
	if ma._ci.has("paso") or ma._ci.get("que", "") == "huele":
		return false
	if _t_som <= 0.0 and miedo > 0.4 and _bien_para_sombra(esc) and l > LEJOS and l < 24.0 and not ma._en_pantalla():
		som = {"t": 0.0, "dura": ma._rng.randf_range(38.0, 60.0), "vistas": 0, "mir": 0.0, "parado": 9.0, "pose": "", "cerca": false, "t_lejos": 0.0}
		ma._ci = {}
		ma._t_act = -1.0
		ma._camino = PackedVector2Array()
		ma._t_cam = 0.0
		_apunta("sombra")
		return true
	# desde otra planta o lejos, si tiene mucho miedo, se va acercando (andando)
	if _t_acude <= 0.0 and _t_som < 0.0 and miedo > 0.36 and not esc and not String(juego._donde(pl.global_position)).begins_with("Fuera") and (l > 16.0 or absf(pl.global_position.y - ma.global_position.y) > 1.5):
		_t_acude = 75.0
		_apunta("acude")
		ma.ve_a(pl.global_position)
		ma._ci["prisa"] = false
		ma._ci["t"] = 3.0
	return false

func _sombra_tick(delta: float, esc: bool) -> bool:
	var pl: AetherPlayerFP = juego.player
	var pj := pl.global_position
	som["t"] += delta
	ma.t_proxima = maxf(ma.t_proxima, 10.0)      # así no ataca
	if esc:
		# se ha metido en algún sitio: va, lo huele y se marcha
		_fin(false)
		ma.t_proxima = maxf(ma.t_proxima, 26.0)
		ma._t_huele = 0.0
		var e: Dictionary = juego.historia.escondido
		if not e.is_empty():
			_apunta("huele_dentro")
			ma.partida.consejo("huele_d", "Te seguía y te ha olido. No salgas hasta que se vaya.")
			if ma._d2(e["salida"]) < 10.0 and ma._va_a_buscar():
				ma._bu["tope"] = 26.0      # viene desde más lejos que cuando te caza
				return true
			ma.huele(e["salida"], e["pos"], true)
		return false
	if not _bien_para_sombra(false):
		_fin(false)
		_t_som = minf(_t_som, 80.0)      # cambió de planta, o encendió la luz: no ha acabado con él
		return false
	var d := pj - ma.global_position
	d.y = 0.0
	var l := d.length()
	som["t_lejos"] = som["t_lejos"] + delta if l > 17.0 else 0.0
	if som["t"] > som["dura"] or som["t_lejos"] > 14.0:
		_fin(true)
		return false
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	# sus pasos se paran medio segundo después que los tuyos
	som["parado"] = 0.0 if v > 0.5 else som["parado"] + delta
	var vista := ma._en_pantalla() and l < 13.0
	if vista:
		som["mir"] += delta
		if som["mir"] > 0.25 and not som.get("ya", false):
			som["ya"] = true
			som["vistas"] += 1
			_apunta("vista")
			if som["vistas"] == 1:
				if juego.evan:
					juego.evan.asustar(0.75)
				if juego.ambiente:
					juego.ambiente.callar(5.0)
				ZarekSonido.en(ma, "gw_tension", ma.global_position + Vector3(0, 1.5, 0), -5.0, 24.0, 0.65)
				ma.partida.vibrar(160, 0.55)
				ma.partida.consejo("sombra", "Te está siguiendo. Siente el miedo: si corres, vendrá a por ti. Anda, respira, busca luz.")
		# la primera vez que la descubre siguiéndole, se va hacia atrás; después, se encara con él
		if som["mir"] > 0.45 and ma.trato.activa() and int(hechos.get("vista", 0)) > 1:
			ma.trato.entra()
			return true
		if som["mir"] > (2.4 if l > 8.0 else 1.5):
			# se va sin dejar de mirarte
			som["mir"] = 0.0
			som["ya"] = false
			if som["vistas"] >= 2:
				_fin(true)
			ma.model.gesto("sonrisa", 3)
			ma._retrocede(func(): ma.model.haz("quieta", 0.4))
			return true
	elif som["mir"] > 0.0:
		som["mir"] = maxf(0.0, som["mir"] - delta * 0.6)
		if som["mir"] <= 0.0:
			som["ya"] = false
	var anda: bool = not vista and som["parado"] < 0.5 and l > LEJOS + (0.0 if som.get("andando", false) else 1.2) and not ma._en_luz(d) and not quemado(ma.global_position + d.normalized() * 1.2, 2.5)
	if anda:
		var vel := clampf(v, 0.8, 2.9) if l < 11.0 else 2.6
		ma._andar(pj, vel, delta)
		ma._anda(vel, delta)
		som["andando"] = true
		som["pose"] = ""
		som["paso"] = float(som.get("paso", 0.0)) - delta * vel
		if som["paso"] <= 0.0:
			som["paso"] = 0.78
			ZarekSonido.en(ma, "paso_descalzo" if ZarekSonido.hay("paso_descalzo") else "paso_madera", ma.global_position, -5.0, 19.0, 0.72)
	else:
		var paraba: bool = som.get("andando", false)
		if paraba:
			som["andando"] = false
			som["paso"] = 0.0
			# el último paso, de más
			ZarekSonido.en(ma, "paso_descalzo" if ZarekSonido.hay("paso_descalzo") else "paso_madera", ma.global_position, -3.0, 19.0, 0.66)
		ma.rotation.y = ma.inercia.giro(ma.rotation.y, atan2(d.x, d.z), 5.0, delta)
		if som["pose"] == "":
			som["pose"] = "quieta2" if som["vistas"] == 1 and vista else "quieta"
			if paraba and ma.gestos.toca("a_medias", 25.0):
				som["pose"] = "a_medias"      # con el pie en el aire, donde le ha pillado
			ma.model.haz(som["pose"], 0.35)
			ma.model.gesto("seria", 3)
	return true

## Se acaba. `suya` = la ha acabado ella: si Evan sigue con miedo, no se va: viene.
func _fin(suya: bool) -> void:
	som = {}
	_t_som = ma._rng.randf_range(150.0, 230.0) / float(ma.partida.d()["madre"])
	ma._ci = {}
	ma._t_act = -1.0
	ma._t_ci = 0.0
	if suya and miedo > 0.62:
		_apunta("vuelve")
		ma._toca_ver = false
		ma.t_proxima = 9.0
		ma._t_cita = 10.0
	else:
		_apunta("lo_deja")
		ma.t_proxima = maxf(ma.t_proxima, 30.0)
