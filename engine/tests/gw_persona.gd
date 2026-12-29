extends "res://tests/gw_relato.gd"
## Como gw_relato, pero andando: el robot va por los pasillos y las escaleras, y Damian y la madre le ven, le persiguen y le cogen. Si ve a
## Damian cerca se esconde o corre, y espera. Sirve para medir el equilibrio: cuánto dura cada parte, cuántas veces le persiguen y le cogen.
## PE_EXPLORA=n: antes de cada cosa mira n salas al azar, como quien no sabe dónde está. PE_DIF=0..3
var _dentro_pon := false
var medidas := {}
var _parte_t := 0.0
var _persig := false
var _ult_fase := -1
var _tele := 0
var _t_cerca := 0.0
var _escond := 0
var _golpes := 0
var _sal := 100.0
var _det := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = int(OS.get_environment("PE_SEMILLA")) if OS.get_environment("PE_SEMILLA") != "" else 3
	super()

var _quemadas := 0
var _ult_enc := -999.0
func _m(k: String, v: float) -> void:
	var f := "%02d" % int(re.fase)
	if not medidas.has(f):
		medidas[f] = {"t": 0.0, "persecuciones": 0.0, "capturas": 0.0, "golpes": 0.0, "escondites": 0.0, "cerca": 0.0, "tele": 0.0, "muertes": 0.0, "hundido": 0.0, "empujones": 0.0, "encuentros": 0.0, "junto": 0.0}
	medidas[f][k] = float(medidas[f][k]) + v

var atr = preload("res://tests/atraviesa.gd").new()
var _t_atr := 0.0
var anims := {}
## ¿Se mete alguien en algo? Cada décima, los dos cuerpos, el arma y los ojos de Evan.
func _atraviesa(delta: float) -> void:
	_t_atr -= delta
	if _t_atr > 0.0:
		return
	_t_atr = 0.1
	var dm: GwDamian = gw.damian
	var fuera: Array[RID] = [pl.get_rid(), dm.get_rid()]
	for q in [["D", dm, 1.2], ["M", gw.madre, 1.2]]:      # qué animaciones salen, y cuáles se ven de verdad en pantalla
		if q[1].visible and q[1].model:
			var k := "%s %s" % [q[0], q[1].model.anim.current_animation]
			if not anims.has(k):
				anims[k] = [0.0, 0.0]
			anims[k][0] += 0.1
			var c: Vector3 = q[1].global_position + Vector3(0, q[2], 0)
			if pl.camera.current and pl.camera.is_position_in_frustum(c) and c.distance_to(pl.camera.global_position) < 18.0 and gw.terror._visible(c, pl.camera):
				anims[k][1] += 0.1
	if dm.visible and dm.model and not dm._esc.is_empty():
		var qe: Vector3 = dm.punto(int(dm._esc["k"]), float(dm._esc["s"]))
		var se := Vector2(qe.x - dm.global_position.x, qe.z - dm.global_position.z).length()
		if se > 0.6:
			print("PE   fuera de la escalera %d: %.1f m, en %s, estado %d" % [dm._esc["k"], se, dm.global_position, dm.estado])
	if dm.visible and dm.model and dm._esc.is_empty() and dm.estado != GwDamian.S.FUERA and not dm.escena and dm.planta != "ext":
		var hy: float = dm.model.global_position.y - dm.y_de(dm.planta)
		if absf(hy) > 0.12 and pl.global_position.distance_to(dm.global_position) < 24.0:
			_m("hundido", 0.1)
	var cp: Vector3 = pl.camera.global_position
	if dm.visible and dm.model and dm.global_position.distance_to(cp) < 24.0:
		atr.mira("Damian", dm.model.esqueleto, fuera, "%s · e%d" % [dm.model.anim.current_animation, dm.estado], dm.model._nodo_arma, {"hacha": 0.55, "machete": 0.5, "motosierra": 0.5}.get(dm.model.arma, 0.4))
	var ma: GwMadre = gw.madre
	if ma.visible and ma.model and ma.global_position.distance_to(cp) < 24.0:
		atr.mira("Madre", ma.model.esqueleto, fuera, "%s · e%d" % [ma.model.anim.current_animation, ma.caza])
	if pl.camera.current:
		atr.muestras["Evan"] = int(atr.muestras.get("Evan", 0)) + 1
		var q := PhysicsPointQueryParameters3D.new()
		q.position = pl.camera.global_position
		q.collision_mask = 1
		q.exclude = fuera
		for r in pl.get_world_3d().direct_space_state.intersect_point(q, 3):
			atr.apunta("Evan", "ojos", r["collider"], 0.1, q.position, "agachado" if pl.crouching else "de pie")

var _cap := 0
var _mue := 0
var _t_toque := 0.0
func _process(delta: float) -> void:
	if pa and pa.matando and gw.madre.mata._forcejea:      # se suelta como cualquiera: cinco o seis toques por segundo
		_t_toque -= delta
		if _t_toque <= 0.0 and gw.madre.mata._capa and gw.madre.mata._capa.visible:
			_t_toque = 0.18
			gw.madre.mata.toque()
	super(delta)
	if re == null or not pa.jugando:
		return
	var dm: GwDamian = gw.damian
	gw.madre.libre_en_prueba = true
	dm.mente.en_partida = true
	pa.aguanta.auto = 1.0          # sujeta la puerta como haría cualquiera
	if gw.madre.has_meta("foto"):
		gw.madre.remove_meta("foto")
	if dm.has_meta("no_ve"):
		dm.remove_meta("no_ve")
	if OS.get_environment("PE_DIF") != "":
		pa.dif = int(OS.get_environment("PE_DIF"))
	if FileAccess.file_exists("/tmp/pe.stop"):
		get_tree().quit()
	_m("t", delta)
	_atraviesa(delta)
	if OS.get_environment("PE_TRAZA") != "" and Engine.get_process_frames() % 30 == 0 and dm.estado != GwDamian.S.PATRULLA and dm.global_position.distance_to(pl.global_position) < 14.0:
		print("TR %.1f · %s · %.1f m · salud %.0f · ve %s sosp %.2f sv %.1f · esc %s · v %.1f · aire %.1f · %s" % [pa.tiempo, GwDamian.S.keys()[dm.estado], dm.global_position.distance_to(pl.global_position), pa.salud, dm.le_ve, dm._sosp, dm.t_sin_ver, not gw.historia.escondido.is_empty(), Vector2(pl.velocity.x, pl.velocity.z).length(), pl.stamina, pl.global_position.snapped(Vector3.ONE * 0.1)])
	if OS.get_environment("PE_HASTA") != "" and pa.tiempo > float(OS.get_environment("PE_HASTA")):
		get_tree().quit()
	var pe: bool = dm.estado == GwDamian.S.PERSIGUE
	if pe and pa.tiempo - _ult_enc > 60.0:
		_m("encuentros", 1)
	if pe:
		_ult_enc = pa.tiempo
	if pe and not _persig:
		_m("persecuciones", 1)
		print("PE   le persigue %.0f s, paso %d, a %.1f m, %s" % [pa.tiempo, re.fase, dm.global_position.distance_to(pl.global_position), gw.lbl_sala.text])
	_persig = pe
	if pa._puede_empujar(dm) and dm.global_position.distance_to(pl.global_position) < 1.9:
		pa.empujar()
		_m("empujones", 1)
	if dm.visible and dm.global_position.distance_to(pl.global_position) < 12.0:
		_m("cerca", delta)
		if absf(dm.global_position.y - pl.global_position.y) < 2.2:
			_m("junto", delta)
	if pa.capturas > _cap:
		_m("capturas", pa.capturas - _cap)
		print("PE   ¡COGIDO! %.0f s, paso %d, %s" % [pa.tiempo, re.fase, gw.lbl_sala.text])
	_cap = pa.capturas
	if pa.muertes_ella > _mue:
		_m("muertes", pa.muertes_ella - _mue)
		print("PE   ELLA lo mata %.0f s, paso %d, %s" % [pa.tiempo, re.fase, gw.lbl_sala.text])
	_mue = pa.muertes_ella
	if pa.salud < _sal - 5.0:
		_m("golpes", 1)
		print("PE   daño %.0f → %.0f · %.0f s · paso %d · %s · Damian a %.1f m (%s) · en %s · cepo %s" % [_sal, pa.salud, pa.tiempo, re.fase, gw.lbl_sala.text, dm.global_position.distance_to(pl.global_position), GwDamian.S.keys()[dm.estado], pl.global_position.snapped(Vector3.ONE * 0.1), not re.caza.cogido.is_empty()])
	_sal = pa.salud
	if pa.marca.v > 0.5 and pa.marca.puede() and pa.salud > 40.0:      # como cualquiera: si puede, se la quema
		_quemadas += 1
		pa.marca.quema()
	elif pa.marca.v > 0.5 and pa.salud > 40.0 and int(pa.inventos.llevo["cerillas"]) > 0 and pa._t_cerilla <= 0.0 and not _peligro() and gw.historia.escondido.is_empty() and not pa.preso and randf() < delta * 0.05:
		pa.encender_cerilla()
	if pa.vendas > 0 and pa.salud < 60.0 and dm.estado != GwDamian.S.PERSIGUE:
		pa.curar()

func _exit_tree() -> void:
	if re:
		print("PE miedo %s · momentos y sustos %s · sierra %s · vistas %d · cazas %d · se suelta %d" % [re.miedo.cuenta, re.miedo.hechos.keys(), re.sierra.hechos.keys(), gw.madre.avistadas, gw.madre.cazas, pa.libradas])
	print("PE ratas avisan ", gw.vida.ratas_avisan)
	print("PE mente ", gw.damian.mente.hechos, " · huidas ", gw.damian.mente.huidas.size(), " · escondidas ", gw.damian.mente.escondidas)
	print("PE marca %.2f · golpes de cuerda %d · tirones %d · quemada %s" % [pa.marca.v, pa.panico.golpes, pa.panico.saltos, _quemadas])
	print("PE ella ", gw.madre.mente.hechos, " · quemaduras ", gw.madre.mente.quemas.size(), " · flashes ", gw.madre.mente.flashes)
	print("PERSONA salud %.0f · capturas %d · muertes por ella %d · tiempo %.0f min" % [pa.salud, pa.capturas, pa.muertes_ella, pa.tiempo / 60.0])
	var tot := {}
	for f in medidas:
		var m: Dictionary = medidas[f]
		print("PE paso %s  %s" % [f, " · ".join(PackedStringArray(m.keys().map(func(k): return "%s %.0f" % [k, m[k]])))])
		for k in m:
			tot[k] = float(tot.get(k, 0.0)) + float(m[k])
	print("PE total  ", tot)
	atr.dice()
	var ks := anims.keys()
	ks.sort()
	for k in ks:
		print("ANI %-20s sale %5.0f s · se ve %5.1f s" % [k, anims[k][0], anims[k][1]])

func _ella() -> bool:
	var ma: GwMadre = gw.madre
	return ma.visible and not ma.mansa and ma.caza in [GwMadre.C.VIENE, GwMadre.C.ATACA, GwMadre.C.TECHO, GwMadre.C.CAMA, GwMadre.C.ESPALDA] and ma.global_position.distance_to(pl.global_position) < 10.0 and re.fase < GwRelato.F.ESLABON

func _peligro() -> bool:
	var dm: GwDamian = gw.damian
	if _ella():
		return true
	if not dm.visible or dm.escena or re.fase <= GwRelato.F.SALIR:
		return false
	var d := dm.global_position.distance_to(pl.global_position)
	if dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE] and d < 22.0:
		return true
	if d > 8.5 or absf(dm.global_position.y - pl.global_position.y) > 2.0:
		return false
	var f := Vector3(sin(dm.rotation.y + PI), 0, cos(dm.rotation.y + PI))
	var v := (pl.global_position - dm.global_position).normalized()
	return dm._ve_punto(dm._ojos(), pl.camera.global_position) and f.dot(v) > -0.2 and dm.tarea.is_empty()

func _suelta() -> void:
	var t := 0.0
	while pa.preso and t < 90.0:
		if fmod(t, 0.24) < 0.02:
			pa.tirar()
		await get_tree().process_frame
		t += 1.0 / 60.0
	for i in 240:
		await get_tree().process_frame

func _si_cae() -> bool:
	if pa.preso:
		await _suelta()
		return true
	if not pa.jugando and pa.menu != null and pa.fin != "" and re.fase < GwRelato.F.CUEVA:
		for i in 60:
			await get_tree().process_frame
		pa._reintentar()
		for i in 120:
			await get_tree().process_frame
		return true
	return false

## Huye: al escondite más a mano que Damian no esté viendo; y dentro, sin respirar mientras lo tenga cerca.
var _malos := {}
func _huye() -> void:
	var dm: GwDamian = gw.damian
	await get_tree().physics_frame
	if _ella():
		# la mira de frente; a cinco metros, el flash. Si no queda, al escondite
		var t2 := 0.0
		while _ella() and t2 < 14.0 and not pa.preso and pa.jugando:
			var ma: GwMadre = gw.madre
			mira(ma.global_position + Vector3(0, 1.4 if ma.caza != GwMadre.C.TECHO else 2.0, 0))
			if ma.global_position.distance_to(pl.global_position) < 4.6 and ma.caza in [GwMadre.C.VIENE, GwMadre.C.ATACA]:
				if pa.bombillas <= 0:
					break
				pa.flash()
			await get_tree().process_frame
			t2 += 1.0 / 60.0
		if not _ella():
			return
	var lv := dm.planta_p(pl.global_position)
	var mejor := {}
	var bd := 1e9
	for e in gw.historia.escondites:
		var q: Vector3 = e["pos"]
		if dm.planta_p(q) != lv or absf(q.y - pl.global_position.y) > 1.8:
			continue
		var d := q.distance_to(pl.global_position)
		var s := d - 0.9 * minf(12.0, q.distance_to(dm.global_position))
		if _malos.has(e["t"] + str(q)):
			s += 14.0
		if dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]:      # no por delante de él
			for z in dm.camino.ruta(lv, pl.global_position, q):
				if (z as Vector2).distance_to(Vector2(dm.global_position.x, dm.global_position.z)) < 1.5:
					s += 20.0
					break
		if s < bd and d < 22.0:
			bd = s
			mejor = e
	var t := 0.0
	if not mejor.is_empty():
		pl.run_override = true
		var ok := await _camina(mejor["pos"], 0.9, true, 14.0)
		pl.run_override = false
		if pa.preso or not pa.jugando:
			return
		if (ok or pl.global_position.distance_to(mejor["pos"]) < 1.7) and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE] and dm.t_sin_ver < 0.7 and dm.global_position.distance_to(pl.global_position) < 9.0 and _malos.size() < 5:
			# le está viendo: aquí no; sigue hasta otro
			_malos[mejor["t"] + str(mejor["pos"])] = true
			return
		if _malos.size() > 5:
			_malos = {}
		if ok or pl.global_position.distance_to(mejor["pos"]) < 1.7:
			gw.historia.esconderse(mejor)
			_m("escondites", 1)
			while t < 60.0 and not gw.historia.escondido.is_empty():
				var d := dm.global_position.distance_to(pl.global_position)
				# debajo de algo, se aparta de él cuando se agacha a mirar
				if dm.estado == GwDamian.S.REVISA and String(gw.historia.escondido["tipo"]) == "cama":
					var w: Vector3 = pl.global_basis.inverse() * (pl.global_position - dm.global_position)
					pl.move_override = Vector2(w.x, w.z).normalized()
				else:
					pl.move_override = Vector2.ZERO
				if t > 4.0 and d > 7.0 and dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE]:
					break
				await get_tree().process_frame
				t += 1.0 / 60.0
			pl.move_override = Vector2.ZERO
			if not gw.historia.escondido.is_empty():
				gw.historia.salir()
			else:
				_malos[mejor["t"] + str(mejor["pos"])] = true      # de este le han sacado: a otro
			return
	# sin escondite: a correr lejos
	pl.run_override = true
	var f := pl.global_position + (pl.global_position - dm.global_position).normalized() * 9.0
	await _camina(f, 1.2, true, 5.0)
	pl.run_override = false

## Anda hasta p en la misma planta. `huyendo` no se para por nada.
var _cerradas := {}
func _camina(p: Vector3, cerca: float, huyendo := false, tope := 60.0) -> bool:
	var dm: GwDamian = gw.damian
	var lv := dm.planta_p(pl.global_position)
	var ru: PackedVector2Array = dm.camino.ruta(lv, pl.global_position, p)
	if ru.is_empty():
		return false
	var i := 0
	var t := 0.0
	var a := pl.global_position
	var quieto := 0.0
	while i < ru.size() and t < tope:
		if pa.preso or not pa.jugando:
			break
		if not huyendo and _peligro():
			break
		var me := Vector2(pl.global_position.x, pl.global_position.z)
		if me.distance_to(Vector2(p.x, p.z)) < cerca:
			pl.move_override = Vector2.ZERO
			return true
		while i < ru.size() - 1 and me.distance_to(ru[i]) < 0.5:
			i += 1
		var j := mini(i + 3, ru.size() - 1)
		if not dm.camino.recto(lv, me, ru[j]):
			j = i
		var v := ru[j] - me
		if i >= ru.size() - 1 and v.length() < 0.3:
			break
		pl.set_look(atan2(-v.x, -v.y), 0.0)
		pl.move_override = Vector2(0, -0.98)
		for d in gw.puertas.puertas:
			if not d["abierta"] and not _cerradas.has(d["id"]) and gw.puertas.centro(d).distance_to(pl.global_position + Vector3(0, 1.0, 0)) < 1.5:
				gw.puertas.usar({"d": d}, pl.global_position)
				if re.gesto.abierto:      # la que está cerrada pide la ganzúa: no iba a eso
					_cerradas[d["id"]] = true
					re.gesto.cerrar()
		await get_tree().physics_frame
		t += 1.0 / 60.0
		quieto += 1.0 / 60.0
		if pl.global_position.distance_to(a) > 0.35:
			a = pl.global_position
			quieto = 0.0
		if quieto > 1.6:      # algo estorba: medio paso a un lado
			pl.global_position = Vector3(ru[i].x, pl.global_position.y + 0.05, ru[i].y)
			quieto = 0.0
	pl.move_override = Vector2.ZERO
	return Vector2(pl.global_position.x - p.x, pl.global_position.z - p.z).length() < maxf(cerca, 0.7)

func _sube(k: int, hacia: String) -> void:
	var dm: GwDamian = gw.damian
	var e: Dictionary = GwDamian.ESCALERAS[k]
	var l := float(dm.tramo(k)["l"])
	var s := 0.0 if String(e["b"]) == hacia else l
	var d := 1.0 if s == 0.0 else -1.0
	var vuelta := false
	while s >= 0.0 and s <= l and not pa.preso and pa.jugando:
		pl.global_position = dm.punto(k, s) + Vector3(0, 0.03, 0)
		pl.velocity = Vector3.ZERO
		var q: Vector3 = dm.punto(k, clampf(s + d * 0.5, 0.0, l)) - dm.punto(k, s)
		if q.length() > 0.05:
			pl.set_look(atan2(-q.x, -q.z), 0.0)
		await get_tree().physics_frame
		# él viene por la misma escalera: media vuelta, y corriendo
		if not vuelta and dm.visible and dm.global_position.distance_to(pl.global_position) < 7.0 and (not dm._esc.is_empty() and int(dm._esc["k"]) == k or dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]) and (dm.global_position - pl.global_position).dot(q) > 0.0:
			d = -d
			vuelta = true
		s += d * (3.6 if vuelta else 1.9) / 60.0

func pon(p: Vector3) -> void:
	if re.fase <= GwRelato.F.SALIR or _dentro_pon:
		await super(p)
		return
	_dentro_pon = true
	var dm: GwDamian = gw.damian
	var n := int(OS.get_environment("PE_EXPLORA"))
	if n > 0 and int(re.fase) != _ult_fase and re.fase < GwRelato.F.DESPENSA:
		_ult_fase = int(re.fase)
		var l := dm.planta_p(p)
		var salas: Array = gw.datos["suelos"].filter(func(x): return String(x["lv"]) in ["0", "1", "-1"] and not x.get("ext", false)) if l != "ext" else []
		for i in (n if not salas.is_empty() else 0):
			var x: Dictionary = salas[_rng.randi() % salas.size()]
			var c := Vector2.ZERO
			for q in x["p"]:
				c += Vector2(q[0], q[1])
			c /= (x["p"] as Array).size()
			await _ve(Vector3(c.x, float(x["y"]) + 0.02, c.y), 1.6, 70.0)
			for k in 300:
				await get_tree().process_frame
				if _peligro() or pa.preso:
					break
	await _ve(p, 0.5, 240.0)
	if Vector2(pl.global_position.x - p.x, pl.global_position.z - p.z).length() > 0.8 or absf(pl.global_position.y - p.y) > 1.2:
		_m("tele", 1)
		_tele += 1
	_dentro_pon = false
	await super(p)

func _ve(p: Vector3, cerca: float, tope: float) -> void:
	var dm: GwDamian = gw.damian
	var t0: float = pa.tiempo
	while pa.tiempo - t0 < tope:
		if await _si_cae():
			continue
		if not pa.jugando:
			return
		if _peligro():
			await _huye()
			continue
		var a := dm.planta_p(pl.global_position)
		var b := dm.planta_p(p)
		if a == b:
			if await _camina(p, cerca):
				return
			if not _peligro() and not pa.preso:
				return
			continue
		if a == "ext" or b == "ext" or a == "-2" or b == "-2":
			return      # por ahí se pasa con un paso de la historia
		var k: int = dm.sig_escalera(a, b)
		if k < 0:
			return
		var sg: String = GwDamian.PLANTAS[GwDamian.PLANTAS.find(a) + signi(GwDamian.PLANTAS.find(b) - GwDamian.PLANTAS.find(a))]
		var pie: Vector3 = dm.punto(k, 0.0 if sg == String(GwDamian.ESCALERAS[k]["b"]) else float(dm.tramo(k)["l"]))
		if await _camina(pie, 0.6):
			await _sube(k, sg)
		elif not _peligro() and not pa.preso:
			return

func espera(que: Callable, seg: float) -> bool:
	var t := 0.0
	while t < seg:
		if que.call():
			return true
		if not _dentro_pon and await _si_cae():
			return que.call()
		await get_tree().process_frame
		t += 1.0 / 60.0
	return que.call()

## Con Damian encima, suelta lo que hace, se esconde, y vuelve.
var _u := ["", Vector3.ZERO]
func usa(id: String, desde: Vector3) -> bool:
	_u = [id, desde]
	for i in 5:
		if await super(id, desde):
			return true
		if not (await _si_cae()) and not _peligro():
			return false
	return false

func _interrumpe() -> bool:
	return _peligro() or pa.preso or not pa.jugando
func _a_salvo() -> void:
	await _si_cae()
	if _peligro():
		await _huye()

func gesto(seg := 30.0) -> bool:
	for i in 5:
		var t := 0.0
		while re.gesto.abierto and t < seg and not _peligro() and not pa.preso:
			_mueve_gesto(t)
			await get_tree().process_frame
			t += 1.0 / 60.0
		if not re.gesto.abierto and not pa.preso and pa.jugando:
			return true
		if re.gesto.abierto:
			re.gesto.cerrar()
		await _si_cae()
		if _peligro():
			await _huye()
		var x: Array = _u.duplicate()
		if not await usa(x[0], x[1]):
			return not re.gesto.abierto
	return false

func fuerza(id: String, desde: Vector3) -> bool:
	var d: Dictionary = gw.puertas.por_id(id)
	for i in 7:
		if bool(d.get("libre", false)):
			return true
		await _si_cae()
		if _peligro():
			await _huye()
		await pon(desde)
		mira(gw.puertas.centro(d))
		gw.puertas.usar({"d": d}, pl.global_position)
		await espera(func(): return re.gesto.abierto, 1.0)
		var g: GwGesto = re.gesto
		var t := 0.0
		while g.abierto and t < 60.0 and not _peligro() and not pa.preso and pa.jugando:
			g.apoya = true
			if not g._gz.is_empty():
				var e: float = float(g._gz["bien"]) - float(g._gz["a"])
				if absf(e) > 0.03:
					g.mover(Vector2(clampf(e, -0.015, 0.015), 0))
			await get_tree().process_frame
			t += 1.0 / 60.0
		if g.abierto:
			g.cerrar()
	return bool(d.get("libre", false))

func acertijo(id: String, desde: Vector3) -> bool:
	for i in 14:
		if await super(id, desde):
			return true
		if not (await _si_cae()) and not _peligro():
			return false
		if _peligro():
			await _huye()
	return false

## Si una parte se queda a medias (le cogieron en mal momento), se sigue desde el principio de la siguiente.
func _tras(f: int) -> void:
	await _si_cae()
	if re.fase < f:
		print("PE   se queda en el paso %d; sigue desde el %d" % [re.fase, f])
		if f >= GwRelato.F.INES:
			pa.recuerda = true
			gw.madre.suelta = true
		carga(f, re.hechos.duplicate())
		for i in 60:
			await get_tree().process_frame
func _parte2() -> void:
	await super()
	await _tras(GwRelato.F.ROTA)
func _parte3() -> void:
	await super()
	await _tras(GwRelato.F.CASA)
func _parte4() -> void:
	await super()
	await _tras(GwRelato.F.INES)
func _parte5() -> void:
	await super()
	await _tras(GwRelato.F.ZAPATO)
## La despensa se intenta hasta que lo entiende: si él aparece justo ahí, huye y vuelve, como haría cualquiera.
func _parte6() -> void:
	for i in 8:
		if re.fase != GwRelato.F.DESPENSA:
			break
		await _si_cae()
		if _peligro():
			await _huye()
		await pon(Vector3(0.0, 0.82, -7.0))
		if await anda([Vector3(2.4, 0, -7.0), Vector3(3.8, 0, -7.0), Vector3(4.4, 0, -6.9)]):
			mira(Vector3(4.7, 1.7, -5.6))
			await espera(func(): return re.fase != GwRelato.F.DESPENSA, 20.0)
	await super()
