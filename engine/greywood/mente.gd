class_name GwMente
extends Node
## La cabeza de Damian. No sabe dónde está Evan: sabe lo que ha visto, lo que ha oído y lo que echa en falta, y con eso saca
## conclusiones, se equivoca y aprende. Los pies siguen siendo de cazador.gd; aquí se decide.
## - ÁNIMO (ira, sospecha, rencor): cambia cómo anda, qué hace al pararse y si golpea la pared.
## - RECUERDA por dónde huye Evan, cuánto se esconde y cuántas veces le ha engañado con un ruido.
## - PLANES (estado ACECHA): corta (le espera por donde siempre huye), finge (se va haciendo ruido y se queda callado), vigila (sabe qué
##   ha cogido y adónde va: apaga la luz de esa sala, o la deja encendida de cebo, y espera).
## Todo plan tiene una pista que se oye o se ve antes, y nunca dos seguidos.

var dm: GwDamian
var juego: Node3D
var en_prueba := false
var en_partida := false      # la partida simulada (gw_persona)

# lo que siente (0-1)
var ira := 0.0
var sospecha := 0.0
var rencor := 0.0            # le has empujado o robado: mira a su espalda
# lo que ha aprendido (va en el guardado)
var enganos := 0.0
var escondidas := 0
var huidas := {}             # "sala A>sala B" → [veces, x, y, z]
var hechos := {}             # cuántas veces ha hecho cada cosa
# lo que sabe ahora
var falta := {}              # {p, fase, t}: algo que Evan ha cogido y él todavía no ha visto que falta
var sabe := -1               # la fase para la que ya ha deducido adónde va Evan
var plan := {}
var _t_plan := 60.0
var _t_visto := -999.0
var _t_duda := 12.0
var _sala := ""
var _t_sala := 0.0
var _fase := -1
var _cebo := Vector3.INF
var _esc_antes := false
var _t_puerta := 0.0
var _probado := false
var _rng := RandomNumberGenerator.new()

func construir(d: GwDamian, j: Node3D) -> void:
	dm = d
	juego = j
	_rng.randomize()

func activa() -> bool:
	return dm.vive and dm.partida != null and dm.partida.relato.activa and (en_prueba or en_partida or not dm.partida.prueba) and dm.prisa <= 1.0 and not dm.has_meta("no_ve_mente")

func estado() -> Dictionary:
	return {"ira": ira, "sospecha": sospecha, "rencor": rencor, "enganos": enganos, "escondidas": escondidas, "huidas": huidas, "hechos": hechos, "sabe": sabe}

func aplicar(s: Dictionary) -> void:
	ira = float(s.get("ira", 0.0))
	sospecha = float(s.get("sospecha", 0.0))
	rencor = float(s.get("rencor", 0.0))
	enganos = float(s.get("enganos", 0.0))
	escondidas = int(s.get("escondidas", 0))
	huidas = (s.get("huidas", {}) as Dictionary).duplicate(true)
	hechos = (s.get("hechos", {}) as Dictionary).duplicate()
	sabe = int(s.get("sabe", -1))
	plan = {}
	falta = {}
	_fase = -1
	_t_plan = 60.0

func _dif() -> int:
	return dm.partida.dif if dm.partida else 1

func _apunta(q: String) -> void:
	hechos[q] = int(hechos.get(q, 0)) + 1
	if OS.get_environment("GW_VER_MENTE") != "" or en_prueba or en_partida:
		print("MENTE %.0f %s · ira %.2f sospecha %.2f rencor %.2f · engaños %.1f · en %s" % [dm.t_reloj, q, ira, sospecha, rencor, enganos, dm.global_position.snapped(Vector3.ONE * 0.1)])

## Lo que le pasa le cambia el humor.
func siente(que: String) -> void:
	match que:
		"perdido":
			ira = minf(1.0, ira + 0.22)
			sospecha = minf(1.0, sospecha + 0.15)
		"empujon":
			ira = minf(1.0, ira + 0.4)
			rencor = 1.0
		"robo":
			ira = minf(1.0, ira + 0.5)
			rencor = 1.0
		"engano":
			ira = minf(1.0, ira + 0.25)
			enganos += 1.0
		"pista":
			sospecha = minf(1.0, sospecha + 0.25)
		"falta":
			sospecha = minf(1.0, sospecha + 0.4)
		"comida":
			ira = minf(1.0, ira + 0.6)
			sospecha = minf(1.0, sospecha + 0.3)

func tick(delta: float, pj: Vector3, escondido: bool) -> void:
	ira = maxf(0.0, ira - delta / 260.0)
	sospecha = maxf(0.0, sospecha - delta / 170.0)
	rencor = maxf(0.0, rencor - delta / 280.0)
	enganos = maxf(0.0, enganos - delta / 480.0)
	_t_puerta -= delta
	if not activa():
		return
	if dm.le_ve:
		_t_visto = dm.t_reloj
	if not plan.is_empty() and not dm.estado in [GwDamian.S.ACECHA, GwDamian.S.ESCALERA]:
		plan = {}
	_t_plan -= delta
	# cuántas veces se le escapa metiéndose en un sitio
	if escondido and not _esc_antes and dm.t_reloj - _t_visto < 25.0 and pj.distance_to(dm.global_position) < 16.0:
		escondidas += 1
	_esc_antes = escondido
	_recuerda_huida(delta, pj)
	_echa_en_falta()
	_duda(delta)
	if dm.estado == GwDamian.S.PATRULLA and sabe == int(dm.partida.relato.fase) and _t_plan <= 0.0:
		_planea_vigilar(pj)

# ================================================================================================== por dónde huye
func _recuerda_huida(delta: float, pj: Vector3) -> void:
	if not dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE] and (dm.t_reloj - _t_visto > 5.0 or dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.FUERA]):
		_sala = ""
		_probado = false
		return
	if dm.le_ve:
		_probado = false
	_t_sala -= delta
	if _t_sala > 0.0:
		return
	_t_sala = 0.3
	var s := String(juego._donde(pj)).get_slice(" · ", 0)
	if s == "" or s == _sala:
		return
	if _sala != "":
		var k := "%s>%s" % [_sala, s]
		var v: Array = huidas.get(k, [0, pj.x, pj.y, pj.z])
		huidas[k] = [int(v[0]) + 1, pj.x, pj.y, pj.z]
	_sala = s

## Le ha perdido de vista en una sala de la que siempre sale por el mismo lado: no va detrás, va a esperarle allí por otro camino.
func corta() -> bool:
	if _probado or not activa() or _t_plan > 0.0 or dm.t_sin_ver < 1.0 or not dm._esc.is_empty() or dm.camino == null:
		return false
	_probado = true
	var a := String(juego._donde(dm.visto)).get_slice(" · ", 0)
	var total := 0
	var mejor := ""
	var n := 0
	for k: String in huidas:
		if k.begins_with(a + ">"):
			total += int(huidas[k][0])
			if int(huidas[k][0]) > n:
				n = int(huidas[k][0])
				mejor = k
	if mejor == "" or n < [4, 3, 2, 2][_dif()] or float(n) / total < 0.5 or _rng.randf() > [0.35, 0.6, 0.75, 0.9][_dif()] and not en_prueba:
		return false
	var h: Array = huidas[mejor]
	var q := Vector3(float(h[1]), float(h[2]), float(h[3]))
	if absf(q.y - dm.global_position.y) > 1.6:
		return false
	var r := dm.camino.ruta_sin(dm.planta, dm.global_position, q, dm.visto, 1.7)
	if r.size() < 2:
		return false
	var l := 0.0
	for i in range(1, r.size()):
		l += r[i].distance_to(r[i - 1])
		if r[i].distance_to(Vector2(dm.visto.x, dm.visto.z)) < 1.3:
			return false
	if l > 24.0:
		return false
	_empieza({"modo": "corta", "p": Vector3(r[r.size() - 1].x, q.y, r[r.size() - 1].y), "ruta": r, "i": 1, "mira": dm.visto, "dura": 6.5}, [240.0, 170.0, 130.0, 90.0][_dif()])
	dm.partida.consejo("corta", "Ha dejado de seguirte: sus pasos van por otro lado. Ya se sabe por dónde huyes. Cambia de camino.")
	return true

# ================================================================================================== finge que se va
## Ha buscado y no ha encontrado nada, pero sabe que te escondes. Se va andando fuerte… y se para.
func finge() -> bool:
	var e: Dictionary = juego.historia.escondido
	if not activa() or e.is_empty() or _t_plan > 0.0 or dm.carga != "" or dm.ruge() or dm.camino == null or not dm._esc.is_empty():
		return false
	var o: Vector3 = e.get("salida", e["pos"])
	if absf(o.y - dm.global_position.y) > 1.5 or o.distance_to(dm.global_position) > 11.0:
		return false
	if not en_prueba and (escondidas < [4, 2, 1, 1][_dif()] or dm.t_reloj - _t_visto > 90.0 or _rng.randf() > [0.3, 0.55, 0.7, 0.85][_dif()]):
		return false
	var p := _puesto(o + Vector3(0, 1.4, 0), o, 4.6, 9.0, false)
	if p == Vector3.INF:
		return false
	_empieza({"modo": "finge", "p": p, "mira": o, "dura": [8.0, 11.0, 14.0, 17.0][_dif()]}, [520.0, 330.0, 240.0, 170.0][_dif()])
	ZarekSonido.en(dm, "damian_gruñe", dm.global_position + Vector3(0, 1.7, 0), 2.0, 24.0, 0.8)
	return true

# ================================================================================================== sabe qué has cogido
## Cada vez que la historia avanza, algo ha cambiado donde está Evan. Damian no lo sabe hasta que pasa por allí y lo ve.
func _echa_en_falta() -> void:
	var f := int(dm.partida.relato.fase)
	if f != _fase:
		if _fase >= 0:
			falta = {"p": juego.player.global_position, "fase": f, "t": dm.t_reloj}
		_fase = f
	if falta.is_empty() or dm.estado != GwDamian.S.PATRULLA or not dm._esc.is_empty():
		return
	if int(falta["fase"]) != f or dm.t_reloj - float(falta["t"]) > 420.0:
		falta = {}
		return
	var p: Vector3 = falta["p"]
	if dm.t_reloj - float(falta["t"]) < 7.0 or absf(p.y - dm.global_position.y) > 1.6 or p.distance_to(dm.global_position) > 6.5 or dm._sosp > 0.0 or dm._pausa > 0.0:
		return
	if not dm._ve_punto(dm._ojos(), p + Vector3(0, 1.0, 0)) or not dm._banco.is_empty() or dm.carga != "":
		return
	falta = {}
	sabe = f
	siente("falta")
	_t_plan = minf(_t_plan, 6.0)
	_apunta("echa_en_falta")
	dm.tarea = {}
	dm._cur = ""
	dm.piensa(p, "rasca", 5.0)
	dm.partida.consejo("falta", "Ha visto que falta algo. Se ha parado a pensar: ahora sabe qué buscas y puede ir a esperarte.")

func _planea_vigilar(pj: Vector3) -> void:
	_t_plan = 8.0            # si ahora no puede, lo piensa otra vez dentro de un rato
	if dm.carga != "" or String(dm._cita.get("que", "")) == "olla" or not dm._esc.is_empty() or dm._sosp > 0.0 or dm._pausa > 0.0 or not dm._banco.is_empty() or dm._me_buscan() or dm._vuelta.has("cita") or dm.model.arma == "motosierra":
		return
	var meta := dm._meta_de_evan()
	if meta == Vector3.INF:
		sabe = -1
		return
	if String(GwRelato.PASOS[dm.partida.relato.fase][5]).begins_with("Vestíbulo"):       # el vestíbulo es la puerta de la cadena
		meta = Vector3(GwRelato.CADENA.x, 0.8, GwRelato.CADENA.z - 0.8)
	var lv := dm.planta_p(meta + Vector3(0, 0.1, 0))
	if not lv in ["-1", "0", "1", "2"] or lv != dm.planta and dm.sig_escalera(dm.planta, lv) < 0:
		sabe = -1
		return
	if pj.distance_to(meta) < 9.0 and absf(pj.y - meta.y) < 2.0:       # ya está allí: no aparece encima de él
		return
	var luz := {}
	var sala := String(juego._donde(meta + Vector3(0, 0.1, 0))).get_slice(" · ", 0)
	for it in juego.elec.interruptores:
		if String(it["c"]) == "%s|%s" % [lv, sala] and not juego.interior.todas_fundidas(it["c"]):
			luz = it
			break
	var dada: bool = not luz.is_empty() and juego.elec.sala_encendida(luz["c"]) and juego.elec.corriente
	var cebo: bool = not luz.is_empty() and not dada and juego.elec.corriente and _rng.randf() < 0.5
	var p := _puesto(meta + Vector3(0, 1.3, 0), meta, 2.6, 7.5, not cebo, lv)
	if p == Vector3.INF and cebo:
		cebo = false
		p = _puesto(meta + Vector3(0, 1.3, 0), meta, 2.6, 7.5, true, lv)
	if p == Vector3.INF:
		sabe = -1
		return
	var pl := {"modo": "vigila", "p": p, "lv": lv, "mira": meta, "dura": [18.0, 28.0, 36.0, 45.0][_dif()], "cebo": cebo}
	if dada or cebo:
		pl["luz"] = luz
	sabe = -1
	_empieza(pl, [620.0, 420.0, 300.0, 210.0][_dif()])

## Un sitio donde ponerse: a la vista del punto (a_la_vista) o al otro lado de una esquina, al que se llegue andando.
func _puesto(ojo: Vector3, centro: Vector3, r0: float, r1: float, a_la_vista: bool, lv := "") -> Vector3:
	if lv == "":
		lv = dm.planta
	var mejor := Vector3.INF
	var bd := -1.0
	for i in 40:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(r0, r1)
		var q := Vector2(centro.x + sin(a) * r, centro.z + cos(a) * r)
		if not dm.camino.recto(lv, q, q) or not dm.camino.recto(lv, q + Vector2(0.25, 0.25), q - Vector2(0.25, 0.25)):
			continue
		var p := Vector3(q.x, dm.camino.altura(lv, q, centro.y), q.y)
		if absf(p.y - centro.y) > 0.9 or dm.planta_p(p + Vector3(0, 0.1, 0)) != lv:
			continue
		var don := String(juego._donde(p + Vector3(0, 0.1, 0)))
		if don == "" or don.begins_with("Fuera") or "orche" in don:
			continue
		if dm._ve_punto(ojo, p + Vector3(0, 1.5, 0)) != a_la_vista:
			continue
		var ru := dm.camino.ruta(lv, p, centro)
		if ru.size() < 2 or ru[ru.size() - 1].distance_to(Vector2(centro.x, centro.z)) > 1.2:
			continue
		var l := 0.0
		for k in range(1, ru.size()):
			l += ru[k].distance_to(ru[k - 1])
		if l > r1 * 1.9:
			continue
		# a la vista: cuanto más en un rincón, mejor (que no tape el paso); si no, cuanto más cerca de la esquina, mejor
		var v := 0.0
		if a_la_vista:
			for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				if not dm.camino.recto(lv, q, q + d * 0.8):
					v += 1.0
			v += _rng.randf() * 0.5
		else:
			v = 20.0 - l
		if v > bd:
			bd = v
			mejor = p
	return mejor

# ================================================================================================== hace lo que ha pensado
func _empieza(p: Dictionary, descanso: float) -> void:
	_t_plan = descanso
	plan = p
	plan["t"] = 0.0
	plan["fase"] = "luz" if p.has("luz") else "va"
	_apunta(String(p["modo"]))
	dm._poner(GwDamian.S.ACECHA)

func callado() -> bool:
	return not plan.is_empty() and String(plan["fase"]) in ["espera", "luz_toca"]

func _acaba() -> void:
	plan = {}
	dm.tregua = maxf(dm.tregua, [110.0, 75.0, 45.0, 20.0][_dif()])      # después de una jugada suya, un rato de verdad para ti
	dm._cur = ""
	dm._poner(GwDamian.S.VUELVE)

func acecha(delta: float) -> void:
	if plan.is_empty():
		dm._poner(GwDamian.S.VUELVE)
		return
	plan["t"] = float(plan["t"]) + delta
	var t := float(plan["t"])
	var modo := String(plan["modo"])
	var lv := String(plan.get("lv", dm.planta))
	if lv != dm.planta:
		var k := dm.sig_escalera(dm.planta, lv)
		if k < 0 or t > 90.0:
			_acaba()
			return
		dm._hacia_escalera(k, dm.ANDA * 1.15, delta, GwDamian.S.ACECHA)
		return
	match String(plan["fase"]):
		"luz":
			var it: Dictionary = plan["luz"]
			var n: Vector3 = it["normal"]
			var pies: Vector3 = it["pos"] + n * 0.46 - Vector3.UP.cross(-n) * 0.055
			pies.y = dm.global_position.y
			var p2 := Vector2(pies.x, pies.z)
			var cerca := Vector2(dm.global_position.x, dm.global_position.z).distance_to(p2) < 0.95
			if t > 60.0:
				_fase_plan("va")
			elif plan.get("arrima", false) or cerca or dm._ir(pies, dm.ANDA * 1.15, delta):
				plan["arrima"] = true
				if Vector2(dm.global_position.x, dm.global_position.z).distance_to(p2) > 1.6:
					_fase_plan("va")      # no llega al interruptor: sin luz ni cebo
				elif dm._arrima(p2, p2 - Vector2(n.x, n.z), delta):
					_fase_plan("luz_toca")
					dm.model.otra_vez("apaga", 0.25)
					dm._cur = "apaga"
		"luz_toca":
			dm.velocity = Vector3.ZERO
			if t >= 0.62 and not plan.get("hecho", false):
				plan["hecho"] = true
				juego.elec.pulsar_interruptor(plan["luz"])
			if t > dm.model.dura("apaga") - 0.05:
				_fase_plan("va")
		"va":
			var p: Vector3 = plan["p"]
			var llega := false
			if modo == "corta":
				llega = _sigue_ruta(delta)
			else:
				llega = dm._ir(p, dm.ANDA * (1.0 if modo == "finge" else 1.15), delta)
			if llega or t > (12.0 if modo == "corta" else 45.0):
				_fase_plan("espera")
				dm.velocity = Vector3.ZERO
				if modo == "finge":
					dm.partida.consejo("finge", "Los pasos se han cortado de golpe. No se ha ido: está ahí fuera, esperando a que salgas.")
		"espera":
			_espera(delta, t, modo)
		"duda":
			dm.velocity = Vector3.ZERO
			if t > 4.6:
				_acaba()

func _fase_plan(f: String) -> void:
	plan["fase"] = f
	plan["t"] = 0.0

func _sigue_ruta(delta: float) -> bool:
	var r: PackedVector2Array = plan["ruta"]
	var i := int(plan["i"])
	var a := Vector2(dm.global_position.x, dm.global_position.z)
	# el punto más avanzado que ya tiene al lado (al ir recto se salta los de en medio)
	for k in range(mini(r.size() - 1, i + 10), i - 1, -1):
		if a.distance_to(r[k]) < 0.55:
			i = mini(k + 1, r.size() - 1)
			break
	plan["i"] = i
	# de dos metros en dos metros: por el camino que ha elegido, no por el más corto
	var j := mini(r.size() - 1, i + 9)
	while j > i and not dm.camino.recto(dm.planta, a, r[j]):
		j -= 1
	dm._ir(Vector3(r[j].x, dm.global_position.y, r[j].y), dm.corre_v() * 0.94, delta)
	return a.distance_to(r[r.size() - 1]) < 0.6

## Quieto, a oscuras y sin gruñir. Lo único que le delata es la respiración, y que la casa se ha callado.
func _espera(delta: float, t: float, modo: String) -> void:
	dm.velocity = Vector3.ZERO
	var m: Vector3 = plan["mira"]
	dm.rotation.y = dm.inercia.giro(dm.rotation.y, atan2(m.x - dm.global_position.x, m.z - dm.global_position.z) + PI, 3.0, delta)
	dm._animar("idle")
	plan["resp"] = float(plan.get("resp", 1.6)) - delta
	var d: float = juego.player.global_position.distance_to(dm.global_position)
	if float(plan["resp"]) <= 0.0:
		plan["resp"] = _rng.randf_range(2.9, 3.9)
		ZarekSonido.en(dm, "damian_resp", dm.global_position + Vector3(0, 1.7, 0), -7.0 if modo == "finge" else -1.0, 13.0, _rng.randf_range(0.72, 0.8))
	if modo == "vigila" and d < 9.0:
		dm.partida.consejo("vigila", "Alguien respira ahí delante, a oscuras. Te está esperando. Deja pasar un rato, o haz ruido en otro sitio para que se vaya.")
	if t > float(plan["dura"]):
		if modo == "corta":
			dm.objetivo = plan["p"]
			dm._revisado = false
			plan = {}
			dm._poner(GwDamian.S.INVESTIGA)
			return
		# no ha salido nadie: se rasca la cabeza y se va de verdad
		sospecha = maxf(0.0, sospecha - 0.35)
		_fase_plan("duda")
		dm._animar("rasca")
		_rasca()

func _rasca() -> void:
	for i in 3:
		get_tree().create_timer(1.2 + i * 0.75, false).timeout.connect(func():
			if dm._cur == "rasca":
				ZarekSonido.en(dm, "gw_rascar", dm.global_position + Vector3(0, 1.75, 0), -4.0, 14.0, 1.3))

# ================================================================================================== los ruidos
## Un ruido lejos de Evan: puede ser suyo o puede ser un engaño. A partir de la segunda vez que va para nada, sospecha.
func ruido(p: Vector3) -> bool:
	if not activa():
		return false
	var pj: Vector3 = juego.player.global_position
	_cebo = Vector3.INF
	if pj.distance_to(p) < 4.5 or absf(pj.y - p.y) > 2.0:
		return false
	if enganos < float([3.0, 1.6, 0.9, 0.8][_dif()]) or not dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE, GwDamian.S.INVESTIGA, GwDamian.S.ACECHA] or dm._t_sordo > 0.0:
		_cebo = p
		return false
	# ya no cae: mira hacia el ruido, y luego va hacia donde cree que lo han tirado
	enganos = maxf(0.0, enganos - 1.0)
	_apunta("no_cae")
	var a := _rng.randf() * TAU
	var g := pj + Vector3(sin(a), 0, cos(a)) * float([5.0, 3.6, 2.6, 2.0][_dif()])
	dm._cita_corta()
	dm.piensa(p, "olfatea", 2.6)
	dm.partida.consejo("no_cae", "Ha oído el ruido y no ha ido. Ya no se cree tus trucos: busca en el lado contrario. Muévete.")
	get_tree().create_timer(2.6, false).timeout.connect(func():
		if dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] and dm._esc.is_empty():
			dm.objetivo = g
			dm._revisado = false
			dm._registra = 1
			dm._poner(GwDamian.S.INVESTIGA))
	return true

## Ha ido a mirar y no había nada. true = se le ocurre otra cosa y no vuelve todavía a lo suyo.
func nada() -> bool:
	if not activa():
		return false
	var pj: Vector3 = juego.player.global_position
	if _cebo != Vector3.INF:
		if dm.global_position.distance_to(_cebo) < 3.5 and pj.distance_to(_cebo) > 3.5:
			siente("engano")
			_apunta("engañado")
			_cebo = Vector3.INF
			dm._t_rabia = true
			return false
		_cebo = Vector3.INF
	return finge()

# ================================================================================================== cómo se mueve
## Andando por la casa, el humor se le nota.
func andar() -> String:
	if ira > 0.45 and dm.model.arma == "hacha" and dm.planta != "ext":
		return "arrastra"        # quiere que le oigas
	if sospecha > 0.35:
		return "anda"
	return ""

## Desconfiado, se para a oler y a mirar. Tranquilo, a veces se rasca.
func _duda(delta: float) -> void:
	if dm.estado != GwDamian.S.PATRULLA or not dm.tarea.is_empty() or not dm._banco.is_empty() or not dm._esc.is_empty() or dm._pausa > 0.0 or dm._sosp > 0.0 or dm.carga != "" or not dm._abre.is_empty() or dm.velocity.length() < 0.3 or String(dm._cita.get("que", "")) == "rabia":
		return
	_t_duda -= delta * (0.35 + sospecha * 1.6)
	if _t_duda > 0.0:
		return
	_t_duda = _rng.randf_range(9.0, 16.0)
	if sospecha > 0.3:
		var o := _rng.randf() < 0.6
		dm.piensa(Vector3.INF, "olfatea" if o else "buscar", 4.6 if o else 3.2)
		_apunta("duda")
		if o:
			ZarekSonido.en(dm, "damian_olfatea", dm.global_position + Vector3(0, 1.7, 0), -2.0, 20.0)
	elif ira < 0.3 and _rng.randf() < 0.5:
		dm.piensa(Vector3.INF, "rasca", 5.0)
		_rasca()

## Trabajando de espaldas después de que le hayas hecho algo: deja de hacer ruido y se vuelve de golpe.
var _t_atras := 9.0
var atras := 0.0
var _yaw := 0.0
var _lado := 1.0
func se_vuelve(delta: float) -> bool:
	if atras <= 0.0:
		if rencor < 0.15 or not activa() or dm._me_buscan() or not dm.trabaja() or String(dm.tarea["que"]) == "cena" or not dm._banco.is_empty() and String(dm._banco["fase"]) != "hace":
			return false
		_t_atras -= delta
		if _t_atras > 0.0:
			return false
		_t_atras = _rng.randf_range(24.0, 40.0)
		if _rng.randf() > rencor + 0.2 and not en_prueba:
			return false
		atras = 3.0
		rencor = maxf(0.0, rencor - 0.28)      # tres o cuatro veces, y se le pasa
		_yaw = dm.rotation.y
		_lado = 1.0 if _rng.randf() < 0.5 else -1.0
		_apunta("se_vuelve")
		dm.partida.consejo("atras", "El ruido del cuchillo ha parado. Se va a dar la vuelta: desde que le hiciste algo, no se fía de su espalda.")
	atras -= delta
	dm.velocity = Vector3.ZERO
	if atras > 2.3:            # medio segundo largo de silencio: es la pista
		dm.model.anim.speed_scale = 0.0
		return true
	dm._animar("idle")
	var meta := _yaw + PI * 0.92 * _lado if atras > 0.75 else _yaw
	dm.rotation.y = dm.inercia.giro(dm.rotation.y, meta, 7.0, delta)
	if atras <= 0.0:
		atras = 0.0
		dm.rotation.y = _yaw
		dm._cur = ""
	return true

## Delante de una puerta cerrada, si desconfía, pega la oreja antes de abrir.
func escucha_puerta(d: Dictionary) -> float:
	if not activa() or _t_puerta > 0.0 or dm.carga != "" or not dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE, GwDamian.S.INVESTIGA]:
		return 0.0
	var pj: Vector3 = juego.player.global_position
	var cerca := absf(pj.y - dm.global_position.y) < 1.6 and pj.distance_to(juego.puertas.centro(d)) < 6.5
	if _rng.randf() > (0.75 if cerca else 0.0) + sospecha * 0.6:
		return 0.0
	_t_puerta = 55.0
	_apunta("oreja")
	return 2.4

## Un armario que ya se sabe de memoria: antes de escuchar, llama con los nudillos.
func llama_al_armario(n: int) -> bool:
	if not activa() or n < 3 or ira > 0.7 or _rng.randf() > 0.6 and not en_prueba:
		return false
	_apunta("nudillos")
	return true
