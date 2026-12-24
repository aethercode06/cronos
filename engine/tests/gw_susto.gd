extends "res://tests/gw_relato.gd"
## El miedo de la historia y la madre que se deja ver: SU_SOLO=sustos,cruza,fondo,marco,agarre,m1,m2,m3,m4,m5,m6 RE_FOTOS=carpeta.
var ma: GwMadre
var mi: GwMiedo
func _toca(id: String) -> bool:
	var so := OS.get_environment("SU_SOLO")
	return so == "" or id in so.split(",")

func _pon2(p: Vector3, m: Vector3, n := 30) -> void:
	pl.global_position = p
	pl.velocity = Vector3.ZERO
	for i in n:
		mira(m)
		await get_tree().process_frame

func _sigue(seg: float, que := Callable()) -> void:
	var t := 0.0
	while t < seg:
		if que.is_valid():
			mira(que.call())
		await get_tree().process_frame
		t += 1.0 / 60.0

func _suelta(p := Vector3(-8.2, 4.4, 4.2)) -> void:
	pa.recuerda = true
	re.recolocar()
	ma.global_position = p
	ma.t_proxima = 0.0
	ma._t_cita = 99.0
	pa.marca_ella = 0.0
	pa._t_tocado = -99.0

func _abre_todo() -> void:
	for x in gw.puertas.puertas:
		if not x["abierta"] and (x["cerrojo"] as Dictionary).is_empty() and String(x["k"]) == "puerta":
			gw.puertas._poner(x, 1.5 * (1.0 if x["id"].length() % 2 == 0 else -1.0))
			x["abierta"] = true

func _parte1() -> void:
	ma = gw.madre
	mi = re.miedo
	await _prepara()
	gw.damian.set_physics_process(false)
	gw.damian.global_position = Vector3(9.0, -2.57, -7.6)
	gw.damian.set_meta("no_ve", true)
	pa.explorar = false
	pa.sin_linterna = false
	gw.flash.visible = true
	pa.salud = 100.0
	print("RE   prueba %s · autotest %s" % [pa.prueba, gw.autotest])
	mi.hechos = {"m1": 1, "m2": 1, "m3": 1, "m4": 1, "m5": 1, "m6": 1}
	if _toca("sustos"):
		carga(GwRelato.F.CASA, {"nora": true, "hoja": true})
		mi.hechos = {"m1": 1}
		var sitios := [Vector3(-0.5, 0.85, 3.0), Vector3(-9.0, 0.85, 6.0), Vector3(9.0, 0.85, 4.0), Vector3(-10.0, 0.85, -5.0), Vector3(0.0, 4.45, 0.5), Vector3(7.0, 0.85, -7.0), Vector3(-1.0, -2.55, 2.0)]
		for s in ["mecedora", "pomo", "grifo", "caer", "pelota", "cajones", "cruces", "golpes", "silla_ruedas", "cucarachas", "goteo", "silla", "cuadros", "triciclo", "huellas", "sillas", "puerta", "platos", "golpes_siguen", "frio", "bombilla", "levitar", "manos", "ojos", "portazo"]:
			var ok := false
			for q in sitios:
				for a in 3:
					await _pon2(q, q + Vector3(0, 1.5, 5).rotated(Vector3.UP, a * TAU / 3.0), 14)
					ok = mi.hacer(s)
					if ok:
						break
				if ok:
					break
			dice(ok, "susto %s" % s)
			if ok:
				await _sigue(1.6)
		# fuera
		await _pon2(Vector3(20, 0.1, -14), Vector3(20, 1.5, -25), 40)
		for s in ["pasos_detras", "rama", "bicicleta"]:
			dice(mi.hacer(s), "susto %s" % s)
			await _sigue(2.0)
		# solo: silencio, y luego algo; nunca pegados
		carga(GwRelato.F.CASA, {"nora": true, "hoja": true})
		await _pon2(Vector3(-0.5, 0.85, 3.0), Vector3(-0.5, 2.0, 8.0), 20)
		mi._t_sig = 0.5
		var antes := mi.cuenta
		dice(await espera(func(): return mi._callando > 0.0, 5.0) and gw.ambiente.calla(), "antes, el silencio")
		dice(await espera(func(): return mi.cuenta > antes or mi._ult_nada, 40.0) and mi._t_sig > 30.0, "luego pasa algo y descansa %.0f s" % mi._t_sig)
	for n in ["cruza", "fondo", "marco"]:
		if not _toca(n):
			continue
		carga(GwRelato.F.INES, {"nora": true, "hoja": true, "abel": true})
		_abre_todo()
		var veces := 0
		for vuelta in 3:
			var hecho := false
			for q in [Vector3(0.0, 4.45, 0.5), Vector3(-9.0, 0.85, 5.0), Vector3(9.0, 0.85, 4.0), Vector3(-0.5, 0.85, 3.0), Vector3(7.5, 4.45, 0.5), Vector3(-10.0, 0.85, -5.0), Vector3(1.0, -2.55, 4.0), Vector3(-7.6, -2.55, -4.4)]:
				for a in 4:
					_suelta()
					ma.avistadas = vuelta
					ma.dominio = [["1", Vector2(-8.2, 4.2), Vector2(-9.6, 4.2), "mece", 60.0]]
					await _pon2(q, q + Vector3(0, 1.6, 5).rotated(Vector3.UP, (a + vuelta) * TAU / 4.0), 6)
					ma.forzado = n
					ma.t_proxima = 0.0
					ma._t_cita = 0.0
					ma._por = {}
					if not await espera(func(): return ma.forzado == "", 0.5):
						if OS.get_environment("SU_VER") != "":
							print("RE   %s en %s/%d: cita %.1f prox %.1f caza %s pantalla %s fuera %s · %s" % [n, q, a, ma._t_cita, ma.t_proxima, GwMadre.C.keys()[ma.caza], ma._en_pantalla(), gw._donde(pl.global_position), ma._por])
						continue
					hecho = true
					break
				if hecho:
					break
			if not hecho:
				continue
			veces += 1
			dice(n == "marco" or not ma._en_pantalla(), "%s: nadie la ve llegar (a %.1f m)" % [n, ma.global_position.distance_to(pl.global_position)])
			if n == "cruza":
				var visto := await espera(func(): return ma._ci.has("visto"), 9.0)
				dice(visto, "cruza: se la ve pasar")
				await _sigue(0.35)
				await foto("cruza_%d" % vuelta)
				await _sigue(0.8)
				await foto("cruza_%db" % vuelta)
				await _sigue(5.0)
				dice(pa.fin == "" and ma.caza == GwMadre.C.VAGA and not ma._en_pantalla(), "y sigue su camino")
			elif n == "fondo":
				await _sigue(1.0)
				await _sigue(0.4, func(): return ma.global_position + Vector3(0, 1.4, 0))
				dice(ma._hito >= 1, "fondo: al darse la vuelta, está")
				await foto("fondo_%da" % vuelta)
				await _sigue(1.7, func(): return ma.global_position + Vector3(0, 1.4, 0))
				await foto("fondo_%db" % vuelta)
				await _sigue(2.4, func(): return ma.global_position + Vector3(0, 1.4, 0))
				await foto("fondo_%dc" % vuelta)
				await _sigue(5.0, func(): return ma.global_position + Vector3(0, 1.4, 0))
				dice(ma.caza == GwMadre.C.VAGA and not ma.activa, "y se va")
			else:
				await _sigue(3.6, func(): return ma.global_position + Vector3(0, 1.4, 0))
				await foto("marco_%d" % vuelta)
				await _sigue(4.0)
				dice(not ma.activa, "se mete otra vez")
		dice(veces >= 2, "%s: sale %d de 3" % [n, veces])
	if _toca("agarre"):
		carga(GwRelato.F.INES, {"nora": true, "hoja": true, "abel": true})
		for caso in ["suelta", "marca", "quieto"]:
			_suelta(Vector3(-0.5, 0.82, 7.4))
			if caso == "marca":
				pa.marca_ella = 100.0
			var antes: int = pa.muertes_ella
			await _pon2(Vector3(-0.5, 0.85, 6.0), Vector3(-0.5, 2.3, 7.4), 10)
			ma._planta = "0"
			ma.forzado = "mata"
			ma._poner(GwMadre.C.VIENE)
			ma._corre = true
			dice(await espera(func(): return pa.matando, 6.0), "%s: te coge" % caso)
			var t := 0.0
			while pa.matando and t < 14.0:
				if caso == "suelta" and ma.mata._forcejea and ma.mata._capa and ma.mata._capa.visible and Engine.get_process_frames() % 9 == 0:
					ma.mata.toque()
				if t > 1.7 and t < 1.72 or t > 2.6 and t < 2.62:
					await foto("agarre_" + caso)
				await get_tree().process_frame
				t += 1.0 / 60.0
			if caso == "suelta":
				dice(pa.muertes_ella == antes and pa.marca_ella > 0.0, "te sueltas en %.1f s" % t)
				await _sigue(0.5)
				await foto("agarre_libre")
				await _sigue(4.0)
				await foto("agarre_libre2")
			else:
				await espera(func(): return pa._negro.color.a < 0.05 and not pl.frozen, 8.0)
				dice(pa.muertes_ella == antes + 1, "%s: no se suelta (%.1f s)" % [caso, t])
			ma.forzado = ""
			ma.calmar(50.0)
			pa.salud = 100.0
	if _toca("m1"):
		carga(GwRelato.F.PUERTA)
		mi.hechos = {}
		pa.recuerda = false
		re.recolocar()
		gw.damian.set_physics_process(true)
		gw.damian.vivir(0)
		gw.damian.global_position = Vector3(1.0, -2.57, 4.6)
		await _pon2(Vector3(-0.5, 0.85, 4.0), Vector3(-0.5, 3.4, 8.0), 20)
		mi._t_fase = 20.0
		dice(await espera(func(): return mi.guion, 14.0), "arriba embiste la puerta")
		await _sigue(4.9)
		await foto("m1")
		dice(await espera(func(): return not mi.guion, 14.0), "acaba")
		dice(await espera(func(): return gw.damian.estado in [GwDamian.S.INVESTIGA, GwDamian.S.ESCALERA], 6.0), "Damian va (%s)" % GwDamian.S.keys()[gw.damian.estado])
		gw.damian.set_physics_process(false)
		gw.damian.vivir(0)
		gw.damian.global_position = Vector3(9.0, -2.57, -7.6)
	if _toca("m2"):
		carga(GwRelato.F.CORTAR)
		mi.hechos = {"m1": 1}
		var g: Vector3 = re._tomas.global_position
		await _pon2(Vector3(g.x + 2.2, -2.55, g.z + 0.6), g - Vector3(0, 0.6, 0), 30)
		dice(await espera(func(): return mi.guion, 5.0), "Tomás: empieza")
		await foto("m2_antes")
		await espera(func(): return mi.oscuro > 0.0, 4.0)
		await _sigue(0.8)
		await foto("m2_negro")
		await espera(func(): return not mi.guion, 9.0)
		await _sigue(0.3)
		await foto("m2_despues")
		dice(re.mira_tomas != INF, "y te mira")
	if _toca("m3"):
		carga(GwRelato.F.AGUA, {"nora": true, "hoja": true, "cuerda_pozo": true})
		mi.hechos = {}
		await _pon2(GwMundo.POZO + Vector3(0.2, -8.5, 0), GwMundo.POZO + Vector3(0.0, 0.5, 0.1), 10)
		gw.flash.visible = false
		mi.pozo()
		var arriba := func(): return GwMundo.POZO + Vector3(0.0, 1.2, 0.05)
		await _sigue(5.6, arriba)
		await foto("m3_a")
		await _sigue(2.6, arriba)
		await foto("m3_b")
		dice(await espera(func(): mira(arriba.call()); return not mi.guion, 12.0), "tapa el pozo")
		await foto("m3_c")
		gw.flash.visible = true
		dice(not gw.damian.escena, "Damian vuelve a lo suyo")
	if _toca("m4"):
		carga(GwRelato.F.INES, {"nora": true, "hoja": true, "abel": true})
		pa.recuerda = true
		re.recolocar()
		ma.global_position = Vector3(-3.0, 4.4, 3.0)
		ma._planta = "1"
		await _pon2(Vector3(5.0, 4.45, 0.5), Vector3(0.0, 5.8, 0.6), 10)
		mi.sube_a_verte()
		ma.t_proxima = 45.0
		dice(await espera(func(): return ma.activa, 30.0), "sube a verte (a %.1f m)" % ma.global_position.distance_to(pl.global_position))
		await _sigue(2.2, func(): return ma.global_position + Vector3(0, 1.4, 0))
		await foto("m4")
		await _sigue(4.0)
		dice(not ma.activa and pa.fin == "", "y sigue")
	if _toca("m5"):
		for e in gw.historia.escondites:
			if String(e["tipo"]) != "armario" or absf((e["pos"] as Vector3).y - 0.82) > 2.0 and absf((e["pos"] as Vector3).y - 4.4) > 0.5:
				continue
			carga(GwRelato.F.INES, {"nora": true, "hoja": true, "abel": true})
			_suelta()
			ma.t_proxima = 30.0
			mi.hechos = {}
			mi.en_prueba = true
			var s := String(gw._donde(e["pos"]))
			var q: Vector3 = e["pos"]
			var hueco := Vector3.INF
			for k in 8:
				var x := q + Vector3(1.0, 0.1, 0).rotated(Vector3.UP, k * TAU / 8.0)
				if ma._libre(x + Vector3(0, 1.0, 0), x - Vector3(0, 0.05, 0)) and ma._libre(q + Vector3(0, 1.4, 0), x + Vector3(0, 1.4, 0)):
					hueco = x
					break
			if hueco == Vector3.INF:
				continue
			pl.global_position = hueco
			ma.global_position = Vector3(-8.2, 4.4, 4.2) if q.y < 3.0 else Vector3(8.0, 0.82, 4.0)
			await _pon2(hueco, q + Vector3(0, 1.4, 0), 10)
			gw.damian.global_position = Vector3(q.x + 5.0, q.y, q.z + 3.0)
			gw.damian.estado = GwDamian.S.PERSIGUE
			ma.forzado = "mata"
			gw.historia.esconderse(e)
			dice(mi.guion, "armario %s: ella está dentro" % s)
			if not mi.guion:
				gw.historia.salir()
				continue
			dice(await espera(func(): return pa.matando or not mi.guion, 9.0) and pa.matando, "la cara (%s · escondido %s · caza %s)" % [mi.guion, not gw.historia.escondido.is_empty(), GwMadre.C.keys()[ma.caza]])
			await _sigue(1.7)
			await foto("m5")
			var t := 0.0
			while pa.matando and t < 12.0:
				if Engine.get_process_frames() % 9 == 0:
					ma.mata.toque()
				await get_tree().process_frame
				t += 1.0 / 60.0
			await _sigue(0.25)
			await foto("m5_fuera")
			dice(gw.historia.escondido.is_empty() and not pl.frozen and pa.salud > 0.0, "fuera, vivo (salud %.0f)" % pa.salud)
			dice(gw.damian.estado != GwDamian.S.PERSIGUE, "Damian se va")
			dice(mi.cerrado(e["pos"]) and not ma.visible, "ella sigue dentro, y ahí no se vuelve")
			pl.global_position = Vector3(9.0, 0.85, 4.0) if q.x < 0.0 else Vector3(-9.0, 0.85, 5.0)
			dice(await espera(func(): return ma.caza != GwMadre.C.SE_VA and ma.visible, 25.0), "sale cuando nadie mira (%s · visible %s · a %.1f m)" % [GwMadre.C.keys()[ma.caza], ma.visible, ma.global_position.distance_to(pl.global_position)])
			ma.forzado = ""
			break
	if _toca("m6"):
		carga(GwRelato.F.JUEGA, {"nora": true, "hoja": true, "abel": true, "es_el": true})
		_suelta(Vector3(-0.5, 0.82, 0.0))
		mi.hechos = {}
		for e in gw.interior.luces:
			if e["elec"] and String(e["lv"]) == "-1" and not e["fundida"] and String(e["tipo"]) != "fallo":
				var lp: Vector3 = (e["luz"] as OmniLight3D).global_position
				if ma._pisa(Vector3(lp.x, -2.55, lp.z)) or true:
					await _pon2(Vector3(lp.x + 0.7, -2.55, lp.z + 0.7), lp + Vector3(-2, -1, -2), 30)
					break
		var cid := "-1|" + mi._sala()
		gw.interior.circ_on[cid] = true
		gw.elec.circuitos[cid]["on"] = true
		gw.interior.aplicar_estado()
		await _sigue(0.6)
		dice(gw.interior.sala_con_luz(mi._sala()), "abajo, luz en %s (corriente %s solo %s)" % [mi._sala(), gw.interior.corriente, gw.interior.solo_lv])
		await foto("m6_antes")
		dice(mi.revienta(), "la bombilla estalla")
		await _sigue(0.6)
		dice(not gw.interior.sala_con_luz(mi._sala()), "a oscuras")
		await foto("m6_despues")
		dice(not mi.revienta(), "solo una vez")
		carga(GwRelato.F.DESPENSA, {"nora": true, "hoja": true, "abel": true, "es_el": true})
		_suelta(Vector3(-0.5, 0.82, 7.2))
		mi.hechos = {}
		await _pon2(Vector3(-0.5, 0.85, 4.4), Vector3(-0.5, 2.3, 7.4), 10)
		gw.flash.visible = false
		pa.inventos.llevo["cerillas"] = 3
		pa.encender_cerilla()
		await _sigue(0.6)
		ma._planta = "0"
		ma.forzado = "mata"
		ma._poner(GwMadre.C.VIENE)
		var que := func(): return ma.global_position + Vector3(0, 1.45, 0)
		var t := 0.0
		while t < 11.0 and not mi.hechos.has("m6"):
			pa._t_cerilla = maxf(pa._t_cerilla, 5.0)
			pa._soplo = -1.0
			pa._t_soplo = 5.0
			mira(que.call())
			await get_tree().process_frame
			t += 1.0 / 60.0
		dice(mi.hechos.has("m6"), "se inclina hacia la cerilla (%.1f s, a %.1f m)" % [t, ma.global_position.distance_to(pl.global_position)])
		await _sigue(0.7, que)
		await foto("m6_sopla")
		dice(await espera(func(): mira(que.call()); return pa._t_cerilla <= 0.0, 3.0), "y la sopla")
		await foto("m6_negro")
		dice(await espera(func(): return pa.matando, 8.0), "y viene")
		while pa.matando:
			if Engine.get_process_frames() % 7 == 0:
				ma.mata.toque()
			await get_tree().process_frame
		ma.forzado = ""
		gw.flash.visible = true
	mi.en_prueba = false
	dice(true, "SUSTO acaba")
	print("SUSTO OK" if mal == 0 else "SUSTO MAL %d" % mal)
