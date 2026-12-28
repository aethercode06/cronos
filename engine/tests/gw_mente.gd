extends "res://tests/gw_tareas.gd"
## La cabeza de Damian (mente.gd) y la comida de ella: cada idea, una por una. ME_SOLO=falta,finge,corta,enganos,atras,oreja,nudillos,carne,plato,cebo
var dm: GwDamian
var me: GwMente
func _pon_evan(p: Vector3) -> void:
	pl.global_position = p
	pl.velocity = Vector3.ZERO
func _limpia() -> void:
	if not gw.historia.escondido.is_empty():
		gw.historia.salir()
	pa.salud = 100.0
	dm._poner(GwDamian.S.VUELVE)
	dm._esc = {}
	dm.tregua = 0.0
	dm._pausa = 0.0
	dm._t_sordo = 0.0
	dm._t_calma = 0.0
	me.plan = {}
	me.falta = {}
	me._fase = -1
	me.sabe = -1
	me._t_plan = 0.0
	me.ira = 0.0
	me.sospecha = 0.0
	me.rencor = 0.0
	me.enganos = 0.0
func _armario(lv_y: float, cerca: Vector3, tipo := "armario") -> Dictionary:
	var e := {}
	for x in gw.historia.escondites:
		if String(x["tipo"]) == tipo and absf((x["pos"] as Vector3).y - lv_y) < 1.6 and (e.is_empty() or (x["pos"] as Vector3).distance_to(cerca) < (e["pos"] as Vector3).distance_to(cerca)):
			e = x
	return e
func _parte1() -> void:
	await _prepara()
	pa.explorar = false
	pa.dif = 1
	dm = gw.damian
	me = dm.mente
	var ma: GwMadre = gw.madre
	carga(GwRelato.F.CORTAR, {"tomas": true})
	var ru: GwRutina = re.rutina
	ru.en_prueba = true
	ma.libre_en_prueba = true
	me.en_prueba = true
	pa.prueba = true
	var solo := OS.get_environment("ME_SOLO")
	var S := solo.split(",") if solo != "" else PackedStringArray(["falta", "finge", "corta", "enganos", "atras", "oreja", "nudillos", "carne", "plato", "cebo", "ratas"])
	for que in S:
		_limpia()
		_pon_evan(Vector3(-9.0, 0.85, 0.0))
		dm.set_meta("no_ve", true)
		match que:
			"falta":
				dm.vivir(0)
				await espera(func(): return false, 1.0)
				me._fase = 1
				me.falta = {}
				pl.global_position = GwRelato.MESA_SEG + Vector3(0, 0.1, 0)
				me._echa_en_falta()
				dice(not me.falta.is_empty(), "queda apuntado lo que falta en %s" % GwRelato.MESA_SEG)
				_pon_evan(Vector3(12.0, 0.85, 7.0))
				dice(await espera(func(): return me.hechos.has("echa_en_falta"), 60.0), "al pasar, lo echa en falta")
				await espera(func(): return dm._cur == "rasca", 2.0)
				await _dos(dm, "falta_piensa", 1.2)
				dice(await espera(func(): return me.hechos.has("vigila"), 60.0), "decide ir a vigilar (%s)" % [me.plan.get("p", "")])
				var luz: bool = me.plan.has("luz")
				var ceb: bool = me.plan.get("cebo", false)
				dice(await espera(func(): return String(me.plan.get("fase", "")) == "espera", 100.0), "llega y espera a oscuras en %s (luz %s, cebo %s)" % [dm.global_position.snapped(Vector3.ONE * 0.1), luz, ceb])
				await _dos(dm, "falta_espera", 1.2)
				dice(await espera(func(): return dm.estado in [GwDamian.S.VUELVE, GwDamian.S.PATRULLA], 60.0), "se cansa y se va")
			"finge", "nudillos":
				var e := _armario(0.8, Vector3(0, 0.8, 3))
				_pon_evan(e.get("salida", e["pos"]))
				gw.historia.esconderse(e)
				e = gw.historia.escondido
				var o: Vector3 = e["salida"]
				dm.vivir(3)
				dm.global_position = Vector3(o.x, dm.y_de("0"), o.z) + (o - (e["pos"] as Vector3)).normalized() * 0.8
				me.escondidas = 3
				me._t_visto = dm.t_reloj
				if que == "finge":
					dm.objetivo = o
					dm._revisado = true
					dm._registra = 0
					dm._poner(GwDamian.S.INVESTIGA)
					dice(await espera(func(): return me.hechos.has("finge"), 20.0), "no encuentra nada y finge que se va, a %s" % [me.plan.get("p", "")])
					var d0 := dm.global_position.distance_to(o)
					dice(await espera(func(): return String(me.plan.get("fase", "")) == "espera", 40.0), "se para callado a %.1f m (antes %.1f)" % [dm.global_position.distance_to(o), d0])
					await _dos(dm, "finge", 1.2)
					dice(me.callado(), "sin gruñir")
					dice(await espera(func(): return dm._cur == "rasca", 25.0), "se rasca la cabeza")
					dice(await espera(func(): return me.plan.is_empty(), 10.0), "y se va de verdad")
				else:
					pa.usos["%s|%.0f" % [e["t"], (e["pos"] as Vector3).x]] = 4
					pa.conteniendo = true
					dm._t_revisa = 0.0
					dm._poner(GwDamian.S.REVISA)
					dice(await espera(func(): pa.conteniendo = true; return dm._cur == "llama", 15.0), "llama con los nudillos")
					await espera(func(): pa.conteniendo = true; return dm.model.anim.current_animation_position > 0.95, 4.0)
					await _dos(dm, "nudillos", 1.2)
			"corta":
				dm.vivir(3)
				var a := Vector3(-0.5, 0.8, 4.0)
				var b := Vector3(8.0, 0.8, 1.0)
				var r := dm.camino.ruta("0", a, b)
				var sa := String(gw._donde(a)).get_slice(" · ", 0)
				var q := b
				for z in r:
					if String(gw._donde(Vector3(z.x, 0.85, z.y))).get_slice(" · ", 0) != sa:
						q = Vector3(z.x, 0.85, z.y)
						break
				# las tres primeras veces, por esa puerta
				me.huidas = {"%s>%s" % [sa, String(gw._donde(q)).get_slice(" · ", 0)]: [4, q.x, q.y, q.z]}
				dm.visto = a
				var va := false
				for z in [Vector3(9.3, 0.83, -3.0), Vector3(9.3, 0.83, 3.0), Vector3(-2.0, 0.83, -7.0), Vector3(7.5, 0.83, -2.6)]:
					dm.global_position = z
					me._probado = false
					me._t_plan = 0.0
					dm._poner(GwDamian.S.PERSIGUE)
					dm.t_sin_ver = 1.5
					va = me.corta()
					if va:
						break
				dice(va, "le corta el paso: de %s a %s (%d puntos)" % [dm.global_position.snapped(Vector3.ONE * 0.1), q.snapped(Vector3.ONE * 0.1), (me.plan.get("ruta", []) as Array).size() if me.plan.has("ruta") else 0])
				if OS.get_environment("ME_TRAZA") != "":
					for i in 24:
						await espera(func(): return false, 0.5)
						print("TR ", dm.global_position.snapped(Vector3.ONE * 0.1), " ", GwDamian.S.keys()[dm.estado], " i=", me.plan.get("i", -1), " ", me.plan.get("fase", ""), " abre=", dm._abre.keys(), " ", dm._cur, " pausa=", dm._pausa)
				dice(await espera(func(): return String(me.plan.get("fase", "")) == "espera", 14.0) and dm.global_position.distance_to(q) < 1.6, "llega a la puerta antes (a %.1f m)" % dm.global_position.distance_to(q))
				await _dos(dm, "corta", 1.2)
				dice(await espera(func(): return dm.estado == GwDamian.S.INVESTIGA, 9.0), "no llega nadie: sale a buscar")
			"enganos":
				dm.vivir(1)
				await espera(func(): return false, 1.0)
				for i in 2:
					_pon_evan(Vector3(12.0, 0.85, 7.0))
					dm._atento = 2.0
					dm._ult_ruido = -9.0
					dm.global_position = Vector3(0.5, 0.83, 1.0)
					dm.oir(Vector3(-2.0, 0.8, 3.0), 14.0)
					dice(dm.estado == GwDamian.S.INVESTIGA, "va hacia el ruido (%d)" % (i + 1))
					dice(await espera(func(): return dm.estado in [GwDamian.S.VUELVE, GwDamian.S.PATRULLA], 30.0), "no había nadie: engaños %.1f" % me.enganos)
				var rab: bool = await espera(func(): return dm._cur == "rabia", 14.0)
				dice(rab, "lo paga con la pared")
				if rab:
					await espera(func(): return dm.model.anim.current_animation_position > 0.6, 2.0)
					await _dos(dm, "rabia", 1.3)
				dm.tarea = {}
				dm._poner(GwDamian.S.VUELVE)
				_pon_evan(Vector3(12.0, 0.85, 7.0))
				dm.global_position = Vector3(5.0, 0.83, 1.0)
				dm.oir(Vector3(0.0, 0.8, 1.0), 14.0)
				dice(me.hechos.has("no_cae"), "a la tercera no cae")
				await espera(func(): return dm._cur == "olfatea", 1.0)
				await _dos(dm, "no_cae", 1.2)
				dice(await espera(func(): return dm.estado == GwDamian.S.INVESTIGA, 4.0) and dm.objetivo.distance_to(pl.global_position) < 5.5, "busca donde cree que está (a %.1f m de Evan)" % dm.objetivo.distance_to(pl.global_position))
			"ratas":
				# Evan quieto en un salón; Damian viene andando por el pasillo: las ratas salen antes de que se le vea
				var va := false
				for z in [Vector3(-9.0, 0.85, 6.0), Vector3(9.0, 0.85, 4.0), Vector3(-0.5, 0.85, 3.0), Vector3(7.0, 0.85, -7.0), Vector3(-10.0, 0.85, -5.0)]:
					gw.vida._t_huye = 0.0
					var n0: int = gw.vida.ratas_avisan
					_pon_evan(z)
					dm.tarea = {}
					dm.global_position = Vector3(1.0, 0.83, -3.0) if z.x < 0.0 or z.z > 0.0 else Vector3(-2.0, 0.83, 3.0)
					dm.objetivo = z
					dm._revisado = false
					dm._poner(GwDamian.S.INVESTIGA)
					va = await espera(func(): return gw.vida.ratas_avisan > n0, 22.0)
					print("RE   ratas %s: él en %s est %s v %.2f gesto %s ani %s" % [z, dm.global_position, dm.estado, dm._v_real, dm.gestos.que, dm._cur])
					if va:
						break
				dice(va, "las ratas huyen con Damian a %.1f m" % dm.global_position.distance_to(pl.global_position))
				if va:
					await _dos(gw.vida._ratas[0]["nodo"], "ratas", 1.2)
			"atras":
				dm.vivir(1)
				me.siente("empujon")
				me._t_atras = 99.0
				await espera(func(): return String(dm._banco.get("fase", "")) == "hace", 40.0)
				me._t_atras = 1.0
				var y0 := dm.rotation.y
				var ok: bool = await espera(func(): me._t_atras = minf(me._t_atras, 0.5); return me.atras > 0.8 and me.atras < 1.4, 12.0)
				dice(ok and absf(wrapf(dm.rotation.y - y0, -PI, PI)) > 2.0, "se vuelve (%.1f rad)" % wrapf(dm.rotation.y - y0, -PI, PI))
				await _dos(dm, "atras", 1.2)
				me.rencor = 0.0
				dice(await espera(func(): return me.atras <= 0.0 and dm._cur == "corta", 4.0) and absf(wrapf(dm.rotation.y - y0, -PI, PI)) < 0.2, "y sigue cortando")
			"oreja":
				me.sospecha = 1.0
				var hizo := false
				for i in 5:
					dm.vivir([1, 3, 2, 5, 1][i])
					me._t_puerta = 0.0
					me.sospecha = 1.0
					for d in gw.puertas.puertas:
						if d["nodos"].size() == 1 and d["abierta"] and (d["cerrojo"] as Dictionary).is_empty():
							gw.puertas._poner(d, 0.0)
							d["abierta"] = false
					dm.manda([3, 1, 8, 2, 2][i])
					hizo = await espera(func(): me.sospecha = 1.0; return me.hechos.has("oreja"), 40.0)
					if hizo:
						break
				dice(hizo, "pega la oreja a la puerta (%s)" % dm._cur)
				await espera(func(): return false, 0.9)
				await _dos(dm, "oreja", 1.2)
				dice(await espera(func(): return dm._abre.is_empty(), 8.0), "y luego la abre")
			"carne":
				dm.vivir(2)
				ru.carne.visible = true
				ru.robada = false
				dice(ru.puntos().size() == 1, "se puede coger la carne")
				_pon_evan(ru.carne.global_position + Vector3(0, -0.8, 1.2))
				ru.usar(ru.puntos()[0])
				dice(gw.fisica.llevado == ru.cebo and not ru.carne.visible and ru.robada, "la lleva en la mano")
				gw.fisica.soltar(false)
				_pon_evan(Vector3(-9.0, 0.85, 0.0))
				dm.vivir(4)
				dice(await espera(func(): return String(dm.tarea.get("que", "")) == "falta" and dm._cur == "rasca", 20.0), "llega y no hay carne: se queda pensando")
				await _dos(dm, "sin_carne", 1.2)
				dice(await espera(func(): return dm.i_dia == 0, 12.0), "tiene que volver al taller a por más (luego %s)" % dm._cita.get("que", ""))
				if String(dm._cita.get("que", "")) == "rabia":
					dice(await espera(func(): return dm._cur == "rabia", 12.0), "antes, dos golpes a la pared")
			"plato":
				dm.vivir(8)
				ru.lleno.global_position = GwRutina.FUERA_LL
				ru.lleno.visible = true
				ru.ciclos = 0
				ma.global_position = Vector3(-7.0, 4.4, 5.6)
				ru.ha_llamado()
				dice(await espera(func(): return false, 6.0) == false and ru.fase_m == "va", "ella tarda en salir (%s, espera %.0f)" % [ru.fase_m, ru._espera])
				_pon_evan(GwRutina.FUERA_LL + Vector3(1.0, 0.0, 0.0))
				var ps := ru.puntos()
				dice(ps.size() == 1 and ps[0]["id"] == "rut_plato", "se puede coger el plato")
				ru.usar(ps[0])
				dice(gw.fisica.llevado == ru.cebo, "lo lleva en la mano")
				_pon_evan(Vector3(-9.0, 0.85, 0.0))
				dice(await espera(func(): return ru._golpea > 1.0, 45.0), "ella golpea el suelo")
				dice(String(dm._cita.get("que", "")) == "olla", "él va a la cocina (%s)" % dm._cita.get("que", ""))
			"cebo":
				if ru.cebo == null:
					ru.usar(re._pt("rut_plato", GwRutina.FUERA_LL, ""))
				gw.fisica.soltar(false)
				dm.vivir(1)
				ru._pasa("")
				ru.cebo.global_position = Vector3(9.5, 4.75, -4.0)
				ru.cebo.linear_velocity = Vector3.ZERO
				ru.cebo.sleeping = false
				_pon_evan(Vector3(-9.0, 0.85, 0.0))
				pa.recuerda = true
				ma.mansa = false
				ma.global_position = Vector3(-2.0, 4.4, 3.0)
				ru.hambre = 0.9
				ma.t_proxima = 60.0
				ma._mo = {}
				dice(await espera(func(): return ru.fase_m == "cebo", 10.0), "huele la carne (cebo en %s)" % ru.cebo.global_position.snapped(Vector3.ONE * 0.1))
				dice(await espera(func(): return ru.fase_m == "come_cebo" and ru._h == 2, 60.0), "llega y come en %s" % ma.global_position.snapped(Vector3.ONE * 0.1))
				await espera(func(): return ma.anim.current_animation_position > 1.3, 4.0)
				await _dos(ma, "cebo", 0.45)
				ru._t = 60.0
				dice(await espera(func(): return ru.fase_m == "" and ru.cebo == null, 8.0), "se lo acaba (enfado %d)" % ru.enfado)
