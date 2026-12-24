extends "res://tests/gw_rutina.gd"
## Los gestos de la casa, uno por uno: cada tarea de Damian en su sitio exacto y lo de la madre con el plato. TA_SOLO=cortar,olla,…
func _parte1() -> void:
	await _prepara()
	pa.explorar = false
	pa.dif = 1
	var dm: GwDamian = gw.damian
	var ma: GwMadre = gw.madre
	carga(GwRelato.F.CORTAR, {"tomas": true})
	var ru: GwRutina = re.rutina
	ru.en_prueba = true
	ma.libre_en_prueba = true
	dm.set_meta("no_ve", true)
	var solo := OS.get_environment("TA_SOLO")
	var S := solo.split(",") if solo != "" else PackedStringArray(["cortar", "olla", "friega", "cadena", "recoge", "luz", "cierra", "madre", "golpea", "corta"])
	# [anim, segundos en que se mira]
	var M := {"cortar": ["corta", 0.4, 0.64, 3.2], "olla": ["llena", 0.55, 2.2], "friega": ["friega", 1.0, 3.9], "cadena": ["jala", 0.72], "recoge": ["recoge", 1.9, 3.2]}
	for que in S:
		pl.global_position = Vector3(-9.0, 0.85, 0.0)
		if M.has(que):
			var k := -1
			for i in dm.dia.size():
				if String(dm.dia[i][3]) == que:
					k = i
			dm.vivir(k)
			dm.tregua = 0.0
			if que == "recoge":
				ru.vacio.visible = true
			if que == "friega":
				dm.coge_carga(GwRutina.CARGA["friega"][0], 0.24)
			if String(M[que][0]) in ["llena", "friega"]:
				await espera(func(): return dm._cur == "posa" and dm.model.anim.current_animation_position > 0.85, 12.0)
				await _dos(dm, que + "_posa", 1.0)
			for x in M[que].slice(1):
				var ok: bool = await espera(func(): return dm.model.anim.current_animation == M[que][0] and dm.model.anim.current_animation_position >= x and dm.model.anim.current_animation_position < x + 0.12, 14.0)
				dice(ok, "%s: segundo %.2f de «%s» en %s" % [que, x, M[que][0], dm.global_position.snapped(Vector3.ONE * 0.01)])
				await _dos(dm, "%s_%d" % [que, int(x * 100)], 1.05 if que != "recoge" else 0.6)
			dm.tarea["t"] = minf(float(dm.tarea.get("t", 0.0)), 0.1)
			var fin: bool = await espera(func(): return dm._banco.is_empty(), 12.0)
			dice(fin and not dm.model.posada and dm.model._der == null, "%s: acaba y se aparta (%s, arma «%s» posada %s, carga %s)" % [que, dm.global_position.snapped(Vector3.ONE * 0.01), dm.model.arma, dm.model.posada, dm.carga.get_file()])
			await espera(func(): return false, 0.6)
			dice(dm.model._nodo_arma != null and not dm.model._nodo_arma.top_level, "%s: el arma vuelve a la mano" % que)
		elif que == "luz":
			dm.vivir(1)
			var it: Dictionary = {}
			for x in gw.elec.interruptores:
				var q: Vector3 = x["pos"]
				if q.y > 1.5 and q.y < 2.6 and (it.is_empty() or q.distance_to(dm.global_position) < (it["pos"] as Vector3).distance_to(dm.global_position)):
					var n: Vector3 = x["normal"]
					var a := q + n * 0.9
					if dm.camino.recto("0", Vector2(a.x, a.z), Vector2(a.x, a.z)):
						it = x
			var n2: Vector3 = it["normal"]
			dm.global_position = Vector3(it["pos"].x + n2.x * 1.1, dm.global_position.y, it["pos"].z + n2.z * 1.1)
			dm.tarea = {}
			dm._banco = {}
			dm._cita = dm._cita_de(dm.dia[2])
			var antes: bool = gw.elec.sala_encendida(it["c"])
			dm._a_la_luz(it)
			dice(String(dm._cita["que"]) == "luz", "va al interruptor de %s" % it["c"])
			var ok: bool = await espera(func(): return dm._cur == "apaga" and dm.model.anim.current_animation_position > 0.6, 9.0)
			dice(ok, "luz: la mano en el interruptor (%s; interruptor %s; mano %s)" % [dm.global_position.snapped(Vector3.ONE * 0.01), (it["pos"] as Vector3).snapped(Vector3.ONE * 0.01), dm.model.mano_mundo("Left").snapped(Vector3.ONE * 0.01)])
			await _dos(dm, "luz", 1.2)
			await espera(func(): return dm._banco.is_empty() and dm.tarea.is_empty(), 6.0)
			dice(gw.elec.sala_encendida(it["c"]) != antes, "luz: cambia")
			dice(String(dm._cita.get("que", "")) == "servir", "luz: sigue con lo que iba a hacer (%s)" % dm._cita.get("que", ""))
		elif que == "cierra":
			for lado in [1.0, -1.0]:
				for d in gw.puertas.puertas:
					if String(d["id"] if d.has("id") else "") != "" and d["nodos"].size() == 1 and absf(float(d["y0"]) - 0.8) < 0.1 and not String(d["k"]) in ["secreta", "blindada"] and not d.has("llave"):
						dm.vivir(1)
						dm.tarea = {}
						dm._banco = {}
						var c: Vector3 = gw.puertas.centro(d)
						var nn: Vector3 = Vector3(float(d["n"][0]), 0, float(d["n"][1])).normalized() * lado
						var q: Vector3 = c + nn * 1.35
						if not dm.camino.recto("0", Vector2(q.x, q.z), Vector2(q.x, q.z)):
							continue
						gw.puertas.abrir(d, true, c - nn * lado)
						await espera(func(): return false, 1.0)
						dm.tarea = {}
						dm._banco = {}
						dm.global_position = Vector3(q.x, dm.global_position.y, q.z)
						dm._cita = dm._cita_de(dm.dia[2])
						if not dm.va_a_cerrar(d, 10.0):
							print("NO %s vuelta %s banco %s pausa %.1f carga %s esc %s" % [d["id"], dm._vuelta, dm._banco, dm._pausa, dm.carga, dm._esc])
							gw.puertas.abrir(d, false)
							continue
						var an := String(dm._cita["anim"])
						var ok: bool = await espera(func(): return dm._cur == an and dm.model.anim.current_animation_position > 0.75, 9.0)
						dice(ok, "cierra (%s) %s" % [an, d.get("id", "")])
						await _dos(dm, "cierra_%d" % int(lado), 1.2)
						await espera(func(): return dm._banco.is_empty() and dm.tarea.is_empty(), 6.0)
						dice(not d["abierta"], "queda cerrada")
						break
		elif que == "madre":
			dm.vivir(0)
			ru.vacio.visible = false
			ru.lleno.visible = true
			ru.lleno.global_position = GwRutina.FUERA_LL
			ma.global_position = GwRutina.SITIO + Vector3(-1.0, 0, 0)
			ru.fase_m = "va"
			for x in [["abre", 1.9], ["abre", 3.1], ["abre", 5.8], ["lleva", 1.0], ["come", 1.4]]:
				var ok: bool = await espera(func(): return ru.fase_m == x[0] and ru._t >= x[1], 30.0)
				dice(ok, "madre: %s %.1f · anim %s · plato %s · mano %s" % [x[0], x[1], ma.anim.current_animation, ru.lleno.global_position.snapped(Vector3.ONE * 0.01), ma.model.mano("Right").snapped(Vector3.ONE * 0.01)])
				await _dos(ma, "madre_%s_%d" % [x[0], int(x[1] * 10)], 0.9 if x[0] == "lleva" else 0.45)
			await espera(func(): return ru._h == 2, 6.0)
			ru._t = 72.0
			for x in [["come", 1.0], ["saca", 0.8], ["saca", 1.9], ["saca", 3.9]]:
				var ok: bool = await espera(func(): return ru.fase_m == x[0] and (ru._h == 3 or x[0] == "saca" and ru._h == 5) and ru._t >= x[1] and ru._t < x[1] + 0.5, 30.0)
				dice(ok, "madre: %s %.1f · anim %s · plato %s" % [x[0], x[1], ma.anim.current_animation, ru.vacio.global_position.snapped(Vector3.ONE * 0.01)])
				await _dos(ma, "madre_f_%s_%d" % [x[0], int(x[1] * 10)], 0.6)
			await espera(func(): return ru.fase_m == "", 8.0)
			dice(ru.hay_vacio(), "el plato vacío queda fuera (%s)" % ru.vacio.global_position.snapped(Vector3.ONE * 0.01))
		elif que == "golpea":
			dm.vivir(1)
			ma.global_position = Vector3(-7.0, 4.4, 5.6)
			ru.fase_m = ""
			ru.hambre = 1.2
			ru._t_golpes = 0.0
			var ok: bool = await espera(func(): return ru._golpea > 1.4, 20.0)
			dice(ok, "golpea el suelo (él: %s)" % dm._cita.get("que", ""))
			await _dos(ma, "golpea_1", 0.6)
			await espera(func(): return ru._golpea > 2.34, 3.0)
			await _dos(ma, "golpea_2", 0.6)
			dice(await espera(func(): return ru._golpea <= 0.0, 8.0), "se levanta (%s)" % ma.anim.current_animation)
		elif que == "corta":
			# le interrumpen con el arma apoyada
			dm.vivir(8)
			await espera(func(): return String(dm._banco.get("fase", "")) == "hace", 12.0)
			dice(dm.model.posada, "friega con el arma apoyada")
			dm.objetivo = Vector3(9.0, 0.8, -5.0)
			dm._poner(GwDamian.S.INVESTIGA)
			await espera(func(): return false, 1.0)
			dice(not dm.model.posada and not dm.model._nodo_arma.top_level and dm.model._cosa == null, "le interrumpen: arma en la mano, plato fuera")
			dm._poner(GwDamian.S.PATRULLA)

func _dos(n: Node3D, nom: String, alto: float) -> void:
	if dir == "":
		return
	await _foto_de(n.global_position + Vector3(0, alto, 0), nom, 2.0)
