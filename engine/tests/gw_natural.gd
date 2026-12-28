extends "res://tests/gw_trato.gd"
## Que no parezcan máquinas (damian_gestos.gd y madre_gestos.gd): cada gesto con su porqué.
## SU_SOLO=jadea,rie,sacude,atras,puerta_d,escalofrio,tareas,andares,cuarto,ladea,convulsion,medias,frente
var dg: GwDamianGestos
var dm: GwDamian
const VEST := Vector3(2.6, 0.8, 5.0)
func _pon_d(p := VEST) -> void:
	dm.set_physics_process(true)
	dm.set_meta("no_ve", true)
	dm.escena = false
	dm.vivir(0)
	dm._poner(GwDamian.S.PATRULLA)
	dm.planta = dm._planta_de(p.y + 0.2)
	dm.global_position = p
	dm._esc = {}
	dm.tarea = {}
	dm._banco = {}
	dm._pausa = 0.0
	dm._t_escucha = 0.0
	dm._atento = 0.0
	dm.deja_carga()
	dg.corta()
	dg.descanso = 0.0
	dg.frio = {}
	dg.pendiente = ""
	dg.cansado = 0.0
	dg._caza = 0.0
	dg._estado = int(dm.estado)

func _ge(q: String, seg: float, txt: String) -> bool:
	var ok := await espera(func(): return dg.que == q, seg)
	dice(ok, txt + " (%s · %s)" % [q, String(dm.model.anim.current_animation)])
	return ok

func _tira(quien: Node3D, n: String, tt: Array) -> void:
	if dir == "":
		await espera(func(): return false, float(tt[-1]))
		return
	var t := 0.0
	for x: float in tt:
		await _sigue(maxf(0.0, x - t), func(): return quien.global_position + Vector3(0, 1.15, 0))
		t = x
		await foto("%s_%02d" % [n, int(x * 10)])

func _parte1() -> void:
	ma = gw.madre
	mi = re.miedo
	tr = ma.trato
	dm = gw.damian
	dg = dm.gestos
	await _prepara()
	pa.explorar = false
	pa.dif = 1
	carga(GwRelato.F.CORTAR, {"tomas": true})
	pa.prueba = true
	_abre_todo()
	var lado := Vector3(0.2, 0.05, -2.6)
	if _toca("jadea"):
		_pon_d()
		pl.global_position = VEST + lado
		dg._estado = GwDamian.S.PERSIGUE
		dg._caza = 9.0
		if await _ge("jadea", 2.0, "después de correr, se dobla a coger aire"):
			await _tira(dm, "jadea", [1.6])
		await espera(func(): return dg.que == "" and dm.velocity.length() > 0.3, 9.0)
		dice(dm._cur == "anda_2", "y sigue andando cansado (%s a %.2f m/s)" % [dm._cur, dm._v_real])
		await _tira(dm, "cansado", [1.0])
	if _toca("rie"):
		for i in 12:
			_pon_d()
			pl.global_position = VEST + lado
			dm.objetivo = VEST + Vector3(0.4, 0, 0)
			dm._poner(GwDamian.S.INVESTIGA)
			dg._estado = GwDamian.S.PERSIGUE
			if await espera(func(): return dg.que == "rie", 0.4):
				break
		await _ge("rie", 0.1, "te pierde muy cerca y se ríe")
		await _tira(dm, "rie", [2.3])
	if _toca("sacude"):
		_pon_d()
		pl.global_position = VEST + lado
		dg.mancho = true
		dg._estado = GwDamian.S.GOLPE
		await _ge("sacude", 2.0, "te ha dado: sacude la sangre del hacha")
		await _tira(dm, "sacude", [0.36, 0.55])
	if _toca("atras"):
		_pon_d(Vector3(2.4, 4.4, -5.6))
		dm._cita = {"lv": "1", "p": Vector3(2.4, 4.4, -7.4), "m": Vector2(2.4, -9.0), "que": "mirar", "t": 4.0}
		pl.global_position = Vector3(2.4, 4.45, -1.6)
		dm.rotation.y = 0.0
		dg.hace("espera_2")
		dm.remove_meta("no_ve")
		await espera(func(): return dg.t > 1.0, 2.0)
		dice(not dm._ve_a_evan(), "al pararse todavía no te ve")
		await espera(func(): return dg.t > 2.2 or dg.que == "", 2.0)
		print("RE   que %s t %.1f · visto %s · linea %s · evan %s él %s · sosp %.2f · sordo %.1f · tregua %.0f · frente %s" % [dg.que, dg.t, dm._ve_a_evan(), dm._ve_punto(dm._ojos(), pl.camera.global_position), pl.global_position, dm.global_position, dm._sosp, dm._t_sordo, dm.tregua, -dm.global_basis.z])
		var vio := dm._ve_a_evan() or dm.estado == GwDamian.S.PERSIGUE or dm._sosp > 0.0
		dice(vio, "y al mirar atrás, sí")
		dm.set_meta("no_ve", true)
		_pon_d(Vector3(2.4, 4.4, -4.0))
		dm.rotation.y = 0.0
		pl.global_position = Vector3(2.4, 4.45, -0.8)
		dg.hace("espera_2")
		await _tira(dm, "atras", [2.4])
	if _toca("puerta_d"):
		for d in gw.puertas.puertas:
			if not d["abierta"] or String(d["k"]) != "puerta":
				continue
			var c0: Vector3 = gw.puertas.centro(d) - Vector3(0, 1.1, 0)
			var n0 := Vector3(float(d["n"][0]), 0, float(d["n"][1])).normalized()
			var ru := dm.camino.ruta(dm._planta_de(c0.y + 0.2), c0 + n0 * 2.4, c0 - n0 * 2.0)
			var lar := 0.0
			for k in range(1, ru.size()):
				lar += ru[k].distance_to(ru[k - 1])
			if lar < 4.0 or lar > 5.2:
				continue
			_pon_d(c0 + n0 * 2.4)
			pl.global_position = Vector3(-12.0, 8.2, 0.0)
			dm.objetivo = c0 - n0 * 2.0
			dm._poner(GwDamian.S.INVESTIGA)
			dm._t_invest = 60.0
			dg._estado = int(dm.estado)
			if await espera(func(): return dg.que == "asoma_d", 6.0):
				break
			print("RE   por %s no" % d["id"])
		await _ge("asoma_d", 0.1, "sospecha: antes de entrar, asoma la cabeza (en %s)" % dm.global_position)
		pl.global_position = dm.global_position + dm.global_basis.z * 2.0 + dm.global_basis.x * 0.8
		await _tira(dm, "asoma", [1.7])
		await espera(func(): return dg.que == "", 5.0)
		await espera(func(): return dm._v_real > 0.4, 2.0)
		dice(dm._cur in ["anda_3", "furia"], "y anda con cuidado (%s a %.2f m/s)" % [dm._cur, dm._v_real])
	if _toca("escalofrio"):
		_pon_d()
		pl.global_position = VEST + lado
		ma.mansa = false
		ma.visible = true
		var antes := ma.global_position
		ma.global_position = VEST + Vector3(-3.5, 0, 1.0)
		await _ge("escalofrio", 2.0, "su madre anda cerca: un escalofrío")
		ma.global_position = antes
		await _tira(dm, "escalofrio", [1.9])
		ma.mansa = true
	if _toca("tareas"):
		for q: Array in [["cortar", ["limpia_arma", "seca_cara"]], ["afilar", ["truena", "espera_1"]], ["friega", ["seca_cara", "espera_1"]]]:
			var visto := ""
			for i in 8:
				_pon_d()
				dg.acaba(q[0])
				if dg.pendiente == "":
					continue
				await espera(func(): return dg.que != "", 1.0)
				visto = dg.que
				break
			dice(visto in q[1], "al acabar de %s: %s" % [q[0], visto])
		for q: Array in [["limpia_arma", [1.6, 3.4]], ["seca_cara", [1.4]], ["truena", [1.3]], ["espera_1", [1.8]], ["espera_3", [3.4]]]:
			_pon_d()
			pl.global_position = VEST + lado
			dm.rotation.y = 0.0
			dg.hace(q[0])
			await _tira(dm, q[0], q[1])
	if _toca("evan"):
		dm.set_physics_process(false)
		dm.global_position = Vector3(9.0, -2.57, -7.6)
		var cam := pl.camera
		var ge: GwGestos = gw.evan.mano.gestos
		pl.global_position = VEST + Vector3(0, 0.06, 0)
		pl.set_look(0.0, 0.0)
		await espera(func(): return false, 0.6)
		var y0 := cam.position.y
		# arranca, corre un poco y para
		var baja := 0.0
		var cab := 0.0
		var t2 := 0.0
		var v1 := 0.0
		while t2 < 2.4:
			pl.move_override = Vector2(0, -1) if t2 < 1.1 else Vector2.ZERO
			await get_tree().physics_frame
			t2 += get_physics_process_delta_time()
			if t2 < 0.12:
				v1 = Vector2(pl.velocity.x, pl.velocity.z).length()
			cab = maxf(cab, absf(cam.rotation.x))
			baja = maxf(baja, absf(cam.position.y - y0))
		dice(v1 < pl.walk_speed * 0.75, "tarda en arrancar (a 0,1 s va a %.2f m/s)" % v1)
		dice(cab > 0.006 and cab < 0.08 and baja < 0.12, "la vista cabecea sin marear (%.3f rad, %.0f mm)" % [cab, baja * 1000.0])
		# cruza despacio varias puertas: la mano en el marco
		var manos_ := 0
		var rozes := [0]
		pl.roza.connect(func(_l): rozes[0] += 1)
		for d in gw.puertas.puertas:
			if String(d["k"]) != "puerta" or not d["abierta"]:
				continue
			var c3: Vector3 = gw.puertas.centro(d) - Vector3(0, 1.05, 0)
			var n3 := Vector3(float(d["n"][0]), 0, float(d["n"][1])).normalized()
			pl.global_position = c3 + n3 * 1.5 + n3.cross(Vector3.UP) * 0.12
			pl.velocity = Vector3.ZERO
			mira(c3 - n3 * 3.0 + Vector3(0, 1.4, 0))
			ge._t_marco = 0.0
			ge._t_apoya = 9.0
			ge.hechos.erase("marco")
			var t3 := 0.0
			var hubo := false
			while t3 < 3.2:
				pl.move_override = Vector2(0, -0.5)
				await get_tree().physics_frame
				t3 += get_physics_process_delta_time()
				if ge.apoyado and not hubo:
					hubo = true
					manos_ += 1
					if dir != "" and manos_ <= 3:
						await _sigue(0.35)
						await foto("marco_%d" % manos_)
						await _sigue(0.3)
						await foto("marco_%db" % manos_)
			pl.move_override = Vector2.ZERO
			if manos_ >= 4:
				break
		print("RE   mano en el marco: %d puertas · hombro %d" % [manos_, rozes[0]])
		dice(rozes[0] > 0, "el hombro roza los marcos")
	# ------------------------------------------------------------ ella
	dm.set_physics_process(false)
	dm.global_position = Vector3(9.0, -2.57, -7.6)
	if _toca("cuarto"):
		carga(GwRelato.F.CASA, {"nora": true, "hoja": true})
		for q: Array in [["balancea", [1.7]], ["manos", [2.6]], ["arana", [1.7]]]:
			_pon_t(B)
			tr._libre = 99.0
			ma.set_process(true)
			ma._ci = {"lv": "1", "p": ma.global_position, "m": A, "que": "quieta", "t": 9.0}
			ma._t_act = 9.0
			pl.global_position = B + Vector3(-0.3, 0.05, -4.2)
			pa._t_tocado = pa.tiempo
			ma.model.haz(q[0], 0.3)
			await _tira(ma, q[0], q[1])
			dice(ma.anim.current_animation == q[0], "%s: %s" % [q[0], ma.anim.current_animation])
			if q[0] != "balancea":
				await espera(func(): return ma.anim.current_animation != q[0], 9.0)
				await espera(func(): return false, 0.1)
				dice(ma.anim.current_animation in ["quieta", "balancea"], "y al acabar no se queda congelada (%s)" % ma.anim.current_animation)
	if _toca("ladea"):
		carga(GwRelato.F.CASA, {"nora": true, "hoja": true})
		_pon_t(B)
		ma.libre_en_prueba = true
		tr.en_prueba = true
		pl.global_position = B + Vector3(0, 0.05, -5.0)
		ma.gestos.frio = {}
		var ok2 := await espera(func(): _cara_a(); return ma.anim.current_animation == "ladea", 12.0)
		dice(ok2, "te mira quieta y ladea la cabeza (fase %s, ira %.2f)" % [tr.fase, tr.ira])
		await _tira(ma, "ladea", [2.6, 4.7])
		await espera(func(): _cara_a(); return ma._t_arranca >= 0.0 or ma._corre, 20.0)
		if _toca("convulsion"):
			dice(ma.anim.current_animation == "convulsion", "antes de correr, algo se le mueve dentro (%s)" % ma.anim.current_animation)
			await _tira(ma, "convulsion", [0.45])
	if _toca("medias"):
		carga(GwRelato.F.CASA, {"nora": true, "hoja": true})
		var me: GwMadreMente = ma.mente
		_pon_t(B)
		ma.libre_en_prueba = true
		tr._libre = 99.0
		ma.gestos.frio = {}
		pl.global_position = Vector3(2.4, 4.45, -7.6)
		ma.global_position = Vector3(2.4, 4.4, 1.6)
		me._t_som = 0.0
		me._t_acude = 99.0
		me.miedo = 0.9
		pl.set_look(0.0, 0.0)
		dice(await espera(func(): return not me.som.is_empty(), 3.0), "le sigue")
		me.som["dura"] = 60.0
		me.som["parado"] = 0.0
		await anda([Vector3(2.4, 4.45, -6.2), Vector3(2.4, 4.45, -7.6), Vector3(2.4, 4.45, -6.4)])
		print("RE   som %s a %.1f m" % [me.som, ma.global_position.distance_to(pl.global_position)])
		dice(await espera(func(): return ma.anim.current_animation == "a_medias", 6.0), "te paras y se queda con el pie en el aire (%s)" % ma.anim.current_animation)
		await _tira(ma, "a_medias", [1.7])
	if _toca("frente"):
		carga(GwRelato.F.CASA, {"nora": true, "hoja": true})
		for d in gw.puertas.puertas:
			if d["abierta"] and String(d["k"]) == "puerta":
				gw.puertas._poner(d, 0.0)
				d["abierta"] = false
		for x in 5:
			await get_tree().physics_frame
		var probadas := 0
		var bien := 0
		for d in gw.puertas.puertas:
			if String(d["k"]) != "puerta" or bien >= 2:
				continue
			for s: float in [1.0, -1.0]:
				var c: Vector3 = gw.puertas.centro(d)
				if c.y < 1.0 and c.y > -1.0 or bien >= 2:
					continue
				_pon_t(B)
				tr._libre = 0.0
				ma.libre_en_prueba = true
				pl.crouching = true
				pl.global_position = Vector3(c.x, c.y - 1.05, c.z) + Vector3(float(d["n"][0]), 0, float(d["n"][1])) * 2.2 * s
				await espera(func(): return false, 0.3)
				mira(c)
				probadas += 1
				if not ma.gestos.tras_la_puerta():
					continue
				bien += 1
				var ok3 := await espera(func(): return ma.anim.current_animation == "frente", 2.0)
				dice(ok3, "al otro lado de %s, apoya la frente (a %.2f m)" % [d["id"], ma.global_position.distance_to(Vector3(c.x, ma.global_position.y, c.z))])
				if bien == 1 and dir != "":
					var p0 := pl.global_position
					await espera(func(): return ma.anim.current_animation_position > 2.6, 4.0)
					pl.global_position = ma.global_position - ma.global_basis.z * 0.9 + ma.global_basis.x * 1.0
					mira(ma.global_position + Vector3(0, 1.3, 0))
					ma.set_process(false)
					ma.set_physics_process(false)
					await _tira(ma, "frente", [0.1])
					ma.set_process(true)
					ma.set_physics_process(true)
					pl.global_position = p0
				if bien == 1:
					var c1: int = ma.cazas
					await espera(func(): return ma.anim.current_animation != "frente", 9.0)
					dice(ma.cazas == c1 and not d["abierta"], "quieto: se va sin abrir (%s)" % ma.anim.current_animation)
				else:
					await espera(func(): return false, 1.0)
					pl.crouching = false
					ma.gestos._oido = 0.95
					var fin := await espera(func(): pl.velocity = Vector3(2.0, 0, 0); return d["abierta"], 3.0)
					dice(fin and ma.caza == GwMadre.C.VIENE, "si te oye moverte, abre (%s)" % GwMadre.C.keys()[ma.caza])
		print("RE   puertas probadas %d, valen %d" % [probadas, bien])
