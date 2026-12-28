class_name GwGestos
extends Node
## Lo que las manos de Evan hacen solas, sin que el jugador lo pida: le tiemblan con el miedo, le da golpes a la linterna cuando falla, se tapa
## la boca al aguantar la respiración, se apoya en una pared al pararse sin aire, aparta ramas, sábanas y telarañas, se mira la sangre de la
## herida, se quita la lluvia de los ojos y, corriendo por el bosque, a veces tropieza. Nunca estorban: cualquier cosa que haga el jugador los
## corta, y no salen con Damian encima (salvo el temblor).

var juego: Node
var mano: GwManos
var ev: GwEvanBrazos
var tapando := false            # la mano en la boca (escondido): los brazos se ven aunque esté en el armario
var apoyado := false
var hechos := {}                # gesto -> veces (pruebas)
var forzar := ""                # pruebas y fotos: hace ese en cuanto pueda
var _rng := RandomNumberGenerator.new()
var _miedo := 0.0
var _quieto := 0.0
var _t_palmada := 0.0
var _t_seca := 50.0
var _t_aparta := 0.0
var _t_mira := 0.0
var _t_ramas := 0.0
var _t_marco := 0.0
var _t_apoya := 0.0             # descanso entre dos veces
var _pared := {}                # {p, n, yaw, k}
var _herida := false            # ya se ha mirado esta
var _sangre := 0.0
var _sangre_t := 0.0
var _mojado := 0.0
var _corrido := 0.0             # segundos seguidos corriendo por el monte
var _t_trop := 70.0
var _trop := -1.0
var _trop_giro := 0.0
var _jadeo := 0.0

func construir(j: Node, m: GwManos) -> void:
	juego = j
	mano = m
	ev = m.ev
	_rng.randomize()

func _pa() -> GwPartida:
	return juego.get("partida")

## ¿Tiene la derecha libre y nada más importante que hacer?
func libre() -> bool:
	var pa := _pa()
	if not mano.activas() or mano.gesticula or not ev.gesto.is_empty() or ev.sosten.has("Right") and not apoyado or _trop >= 0.0:
		return false
	if juego.fisica and juego.fisica.llevado:
		return false
	if pa and (pa.preso or pa.matando or pa._t_cerilla > 0.0 or pa._curando >= 0.0 or not pa.inventos.armando.is_empty() or pa.bloqueos.mirando or pa.relato.ocupado() or pa.camara.abierta or pa.diario._raiz.visible):
		return false
	return not (juego.historia and juego.historia.panel.visible)

## Lo que le persigue, o a cuántos metros está el que más cerca anda.
func _acoso() -> float:
	var pl: AetherPlayerFP = juego.player
	var d := 99.0
	var dm = juego.get("damian")
	if dm != null and dm.visible:
		d = dm.global_position.distance_to(pl.global_position)
		if dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]:
			d *= 0.35
	var ma = juego.get("madre")
	if ma != null and ma.visible:
		d = minf(d, ma.global_position.distance_to(pl.global_position) * 0.6)
	return d

func _hecho(n: String) -> void:
	hechos[n] = int(hechos.get(n, 0)) + 1
	if forzar == n:
		forzar = ""

func evento(n: String) -> void:
	var cam: Vector3 = juego.player.camera.global_position
	match n:
		"palmada", "palmada3":
			var fuerte := n == "palmada3"
			ZarekSonido.en(juego, "impacto_metal", cam + Vector3(0, -0.2, 0), -11.0 if fuerte else -17.0, 6.0, _rng.randf_range(1.5, 1.7))
			var pa := _pa()
			if pa:
				pa.vibrar(30 if fuerte else 18, 0.6 if fuerte else 0.35)
			# con ella delante no hay golpe que valga
			if fuerte and juego.falla_linterna > 0.0 and not (juego.terror and juego.terror._climax_t >= 0.0):
				juego.falla_linterna = minf(juego.falla_linterna, 0.12)
		"aparta":
			if juego.telas:
				juego.telas.manotazo()
		"seca":
			ZarekSonido.en(juego, "impacto_tela", cam, -22.0, 4.0, 1.5)
		"sacude":
			_mojado *= 0.5
		"herida":
			if _pa() and not _pa().sangrando and forzar == "" and _pa().marca.v > 0.1:      # se mira la mano por la marca, no por la herida
				return
			_sangre = 1.0
			_sangre_t = 0.0
			ZarekSonido.en(juego, "impacto_tela", cam + Vector3(0, -0.4, 0), -20.0, 4.0, 0.9)
		"ve_sangre":
			ZarekSonido.en(juego, "aliento", cam, -13.0, 4.0, 1.1)
			juego.evan._miedo = maxf(juego.evan._miedo, 0.55)
		"suelo":
			var pa := _pa()
			if pa:
				pa.vibrar(90, 0.8)
			ZarekSonido.en(juego, "impacto_mueble", cam + Vector3(0, -0.5, 0), -8.0, 9.0, 0.8)
			ZarekSonido.en(juego, "paso_hierba", cam + Vector3(0, -0.5, 0), 2.0, 9.0, 0.7)
			juego.player.shake(1.6)
			if juego.damian:
				juego.damian.oir(juego.player.global_position, 9.0)
		"aprieta":                   # la venda: se limpia la mano al apretarla
			_sangre = minf(_sangre, 0.45)

func _haz(n: String, vel := 1.0) -> void:
	_suelta_pared()
	ev.haz(n, 0.16, vel)
	_hecho(n)

func tick(delta: float) -> void:
	var pl: AetherPlayerFP = juego.player
	var pa := _pa()
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	_quieto = _quieto + delta if v < 0.15 else 0.0
	for q in ["_t_palmada", "_t_aparta", "_t_apoya", "_t_trop", "_t_seca"]:
		set(q, float(get(q)) - delta)
	# ---- el temblor: sube deprisa, se va despacio. Con la mano en algo, casi nada
	var m: float = juego.evan._miedo if juego.evan else 0.0
	if pa and pa.jugando and pa.salud < 35.0:
		m = maxf(m, 0.45)
	_miedo = lerpf(_miedo, m, 1.0 - exp(-delta * (2.5 if m > _miedo else 0.35)))
	ev.ajuste.tiembla = clampf((_miedo - 0.12) * 1.15, 0.0, 1.0) * (0.35 if ev.gesto.has("Right") or mano.gesticula or not mano._atado.is_empty() else 1.0)
	_piel_tick(delta, pa)
	# ---- la boca, al aguantar la respiración
	var quiere: bool = pa != null and pa.conteniendo and not pa.aguanta.activo and not mano.gesticula
	if quiere != tapando:
		tapando = quiere
		if quiere:
			_suelta_pared()
			ev.gesto.erase("Right")
			ev.sosten["Right"] = "boca"
			_hecho("boca")
		elif ev.sosten.get("Right", "") == "boca":
			ev.sosten.erase("Right")
	_tropieza_tick(delta, pl, pa, v)
	_pared_tick(delta, pl, v)
	if not libre():
		return
	var acoso := _acoso()
	# ---- la linterna falla: tres golpes
	if (juego.falla_linterna > 1.0 and juego.falla_linterna < 3.6 or forzar == "palmada") and juego.flash.visible and _t_palmada <= 0.0 and not pl.running and acoso > 3.0:
		_t_palmada = 20.0
		_haz("palmada", 1.15)
		return
	# ---- una sábana o una telaraña delante de la cara
	if juego.telas and _t_aparta <= 0.0 and v > 0.4 and juego.telas.delante(pl.global_position, Vector3(pl.velocity.x, 0, pl.velocity.z).normalized()):
		_t_aparta = 1.0
		_haz("aparta", 1.35 if pl.running else 1.1)
		return
	# ---- la maleza alta
	_t_ramas -= delta
	if _t_ramas <= 0.0 and v > 1.0 and juego.bosque and _t_aparta <= 0.0 and not juego._dentro:
		_t_ramas = 0.2
		if forzar == "aparta" or juego.bosque.maleza(pl.global_position + Vector3(pl.velocity.x, 0, pl.velocity.z).normalized() * 0.55, 0.55):
			_t_aparta = _rng.randf_range(5.0, 11.0)
			ZarekSonido.en(juego, "paso_hierba", pl.camera.global_position, -5.0, 8.0, 1.35)
			_haz("aparta", 1.3 if pl.running else 1.0)
			return
	if acoso < 9.0 and forzar == "":
		return
	# ---- la herida: cuando hay un momento de calma se la toca y se mira la mano
	if pa and pa.sangrando and not _herida or forzar == "mira_mano":
		_t_mira = _t_mira + delta if v < 2.6 else 0.0
		if _t_mira > 3.5 or forzar == "mira_mano":
			_herida = true
			_t_mira = 0.0
			_haz("mira_mano", 1.0)
			return
	# ---- la lluvia en los ojos
	if (_mojado > 0.6 and _t_seca <= 0.0 or forzar == "seca") and not pl.running:
		_t_seca = _rng.randf_range(55.0, 110.0)
		_haz("seca", 1.0)
		return
	# ---- se para sin aire o con miedo junto a una pared
	# ---- entra despacio en otra sala: la mano, un momento en el marco
	_t_marco -= delta
	if _t_marco <= 0.0 and v > 0.2 and v < 1.75 and not pl.crouching and juego.lbl_usar.text == "":
		_t_marco = 0.08
		for d in juego.puertas.puertas:
			var c: Vector3 = juego.puertas.centro(d)
			if d["abierta"] and absf(c.y - pl.global_position.y - 1.1) < 1.0 and Vector2(c.x - pl.global_position.x, c.z - pl.global_position.z).length() < 1.15:
				_busca_pared(pl, true)
				if apoyado:
					_pared["marco"] = true
					_t_marco = _rng.randf_range(8.0, 22.0)
					_hecho("marco")
				_t_apoya = maxf(_t_apoya, 0.0)
				break
	if _t_apoya <= 0.0 and _quieto > (0.5 if _jadeo > 0.4 else 1.4) and juego.lbl_usar.text == "" and (_jadeo > 0.4 or _miedo > 0.25 or forzar == "apoya" or _rng.randf() < delta * 0.35):
		_busca_pared(pl)

func _piel_tick(delta: float, pa: GwPartida) -> void:
	var pl: AetherPlayerFP = juego.player
	_jadeo = clampf(1.0 - pl.stamina / maxf(1.0, pl.stamina_max), 0.0, 1.0)
	if pa and not pa.sangrando:
		_herida = false
	var fuera: bool = not juego._dentro and pl.global_position.y > -1.0 and juego.clima != null
	_mojado = move_toward(_mojado, 1.0 if fuera else 0.0, delta / (40.0 if fuera else 90.0))
	if _sangre > 0.0:
		_sangre_t += delta
		if _sangre_t > 100.0 or fuera and _sangre_t > 40.0:      # se cae con el uso; la lluvia la lava antes
			_sangre = move_toward(_sangre, 0.0, delta / 70.0)
	var ps: ShaderMaterial = ev.piel["Right"]
	ps.set_shader_parameter("sangre", _sangre)
	ps.set_shader_parameter("seca", clampf((_sangre_t - 8.0) / 45.0, 0.0, 1.0))
	for l in ev.piel:
		(ev.piel[l] as ShaderMaterial).set_shader_parameter("mojado", _mojado)

# ================================================================================================== la mano en la pared
## Una pared (o el marco de una puerta) delante y algo a la derecha, a la distancia del brazo.
func _busca_pared(pl: AetherPlayerFP, marco := false) -> void:
	_t_apoya = 0.35
	var o := pl.camera.global_position
	var f := (-pl.camera.global_basis.z).slide(Vector3.UP).normalized()
	var sp := (juego as Node3D).get_world_3d().direct_space_state
	var mejor := {}
	var bs := 99.0
	for g in ([-34.0, -42.0, -50.0, -57.0] if marco else [-10.0, -20.0, -32.0, -46.0]):
		var d := f.rotated(Vector3.UP, deg_to_rad(g))
		var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3(0, -0.06, 0), o + Vector3(0, -0.06, 0) + d * (0.85 if marco else 0.75), GwOido.CAPA, [pl.get_rid()]))
		if r.is_empty():
			continue
		var l := o.distance_to(r["position"])
		var n: Vector3 = r["normal"]
		# de frente a la palma y al alcance; si hay un mueble entre medias, no
		if l < 0.43 or l > (0.76 if marco else 0.68) or absf(n.y) > 0.2 or n.dot(-d) < (0.45 if marco else 0.62) or n.dot(-f) < 0.78 or (o - (r["position"] as Vector3)).dot(n) < (0.36 if marco else 0.39):
			continue
		var q := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, (r["position"] as Vector3) + n * 0.03, 1, [pl.get_rid()]))
		if not q.is_empty():
			continue
		var s := absf(l - 0.52) + absf(g + 22.0) * 0.004
		if s < bs:
			bs = s
			mejor = {"p": r["position"], "n": n, "yaw": pl._yaw, "k": 0.0, "pitch": pl._pitch}
	if mejor.is_empty():
		return
	_pared = mejor
	apoyado = true
	ev.sosten["Right"] = "apoya"
	_hecho("apoya")
	ZarekSonido.en(juego, "impacto_tela", mejor["p"], -19.0, 4.0, 0.8)

func _suelta_pared() -> void:
	if not apoyado:
		return
	apoyado = false
	_t_apoya = _rng.randf_range(14.0, 30.0)
	if ev.sosten.get("Right", "") == "apoya":
		ev.sosten.erase("Right")

func _pared_tick(delta: float, pl: AetherPlayerFP, v: float) -> void:
	if _pared.is_empty():
		return
	var de_paso: bool = _pared.get("marco", false)
	if de_paso and apoyado:
		# al cruzar: la mano se queda en el marco mientras el cuerpo pasa, y lo suelta cuando queda atrás
		var o: Vector3 = pl.camera.global_position - (_pared["p"] as Vector3)
		_pared["t"] = float(_pared.get("t", 0.0)) + delta
		if v > 1.9 or o.length() > 0.74 or o.dot(_pared["n"]) < 0.30 or float(_pared["t"]) > 2.2 or v < 0.1 and float(_pared["t"]) > 1.2:
			_suelta_pared()
	if apoyado and (v > (1.9 if de_paso else 0.5) or absf(wrapf(pl._yaw - float(_pared["yaw"]), -PI, PI)) > 0.5 or absf(pl._pitch - float(_pared["pitch"])) > 0.45 or pl.crouching or ev.gesto.has("Right") or mano.gesticula or ev.sosten.get("Right", "") != "apoya" or not mano.raiz.visible):
		_suelta_pared()
	var k := move_toward(float(_pared["k"]), 1.0 if apoyado else 0.0, delta * (2.6 if apoyado else 4.5))
	_pared["k"] = k
	ev.en_pared("Right", _pared["p"], _pared["n"], smoothstep(0.0, 1.0, k))
	if k <= 0.0:
		_pared = {}

# ================================================================================================== tropezar
## Corriendo un buen rato fuera del camino, una raíz. Avisa el propio monte: solo pasa si no se para nunca. Con alguien pisándole los talones, no:
## sería morir por un dado.
func _tropieza_tick(delta: float, pl: AetherPlayerFP, pa: GwPartida, v: float) -> void:
	if _trop >= 0.0:
		_trop += delta
		var baja := smoothstep(0.0, 0.40, _trop) * (1.0 - smoothstep(0.86, 1.50, _trop))
		pl.caida = 1.02 * baja
		pl.caida_giro = _trop_giro * baja
		pl.pies_quietos = _trop < 0.95
		if _trop > 0.95:
			pl.speed_mult *= 0.55
		if _trop > 1.75:
			_trop = -1.0
			pl.caida = 0.0
			pl.caida_giro = 0.0
		return
	var monte: bool = not juego._dentro and pl.global_position.y > -0.5 and not juego.en_camino(pl.global_position)
	_corrido = _corrido + delta if pl.running and v > 3.5 and monte else maxf(0.0, _corrido - delta * 3.0)
	if forzar != "tropieza":
		if _corrido < 5.0 or _t_trop > 0.0 or pa == null or pa.explorar or _acoso() < 9.0 or not libre() or not pl.is_on_floor() or pa.relato.activa and not pa.relato.caza.cogido.is_empty():
			return
		if _rng.randf() > delta * [0.05, 0.09, 0.12, 0.15][pa.dif]:
			return
	elif not libre():
		return
	tropieza()

func tropieza() -> void:
	var pl: AetherPlayerFP = juego.player
	_trop = 0.0
	_corrido = 0.0
	_t_trop = _rng.randf_range(170.0, 300.0)
	_trop_giro = clampf(deg_to_rad(50.0) + pl._pitch, 0.0, 1.2)
	_suelta_pared()
	for l in ["Left", "Right"]:
		ev.gesto.erase(l)
	if juego.flash.visible and ev._que.get("Left", "") == "linterna":
		ev.haz("tropieza", 0.10)
	else:                        # sin linterna en la mano, solo la derecha al suelo
		ev.haz("tropieza", 0.10)
		ev.gesto.erase("Left")
	_hecho("tropieza")
	ZarekSonido.en(juego, "gw_rama" if ZarekSonido.hay("gw_rama") else "crujido", pl.global_position, -4.0, 9.0, 0.9)
