extends "res://tests/gw_relato.gd"
## Quitarle la llave del cinto como lo haría una persona: entra por la puerta de la antecocina, de pie y andando, con la linterna encendida, y sin
## trucos (él ve y oye). También por el comedor, y arrancándosela con un empujón. LL_N repeticiones.
func _parte1() -> void:
	await _prepara()
	pa.explorar = false
	pa.prueba = false
	var dm: GwDamian = gw.damian
	for caso in ["cortar", "servir", "empujon"]:
		for dif in [1, 2]:
			carga(GwRelato.F.LLAVE)
			pa.dif = dif
			dm.remove_meta("no_ve")
			pa.salud = 100.0
			pl.crouching = false
			pa.acecho._t_cuenta = -1.0
			dm.tregua = 0.0
			pa._t_empuje = 0.0
			dm._t_calma = 0.0
			re.miedo.hechos["m1"] = true
			await pon(Vector3(-9.0, 0.85, 0.0))
			dm.set_meta("no_ve", true)
			var t := 0.0
			var que := "cortar" if caso == "empujon" else String(caso)
			while t < 260.0 and not (dm.trabaja() and dm.planta == "0" and String(dm.tarea["que"]) == que):
				await get_tree().process_frame
				t += 1.0 / 60.0
				pl.global_position = Vector3(-9.0, pl.global_position.y, 0.0)
				pa.salud = 100.0
				if fmod(t, 20.0) < 0.017:
					print("RE   %.0f s: %s en %s, planta %s, cita %s, tarea %s, tregua %.0f, guion %s" % [t, GwDamian.S.keys()[dm.estado], dm.global_position.snapped(Vector3.ONE * 0.1), dm.planta, dm._cita.get("que", "-"), dm.tarea.get("que", "-"), dm.tregua, re.miedo.guion])
			dice(dm.trabaja(), "%s dif %d: se pone a trabajar a los %.0f s" % [caso, dif, t])
			await espera(func(): return false, 3.0)
			dm.remove_meta("no_ve")
			var puerta: Vector3 = Vector3(9.5, 0.85, -0.2) if que == "cortar" else Vector3(8.0, 0.85, 1.4)
			await pon(puerta)
			await _abre_cerca()
			if dif == 1 and caso != "empujon":
				mira(dm.global_position + Vector3(0, 1.1, 0))
				await foto("%s_puerta" % caso)
			var t0 := 0.0
			var cerca := false
			var visto := false
			if caso == "empujon":
				dm._poner(GwDamian.S.PERSIGUE)
				await espera(func(): return pa._puede_empujar(dm), 12.0)
				pa.empujar()
				dice(await espera(func(): return re.fase == GwRelato.F.TALLER, 3.0), "empujon dif %d: la llave en la mano" % dif)
				continue
			while re.fase == GwRelato.F.LLAVE and t0 < 16.0 and not pa.preso:
				var v := dm.global_position - pl.global_position
				mira(dm.global_position + Vector3(0, 1.0, 0))
				var o: Dictionary = pa.buscar(pl.camera)
				if String(o.get("k", "")) == "robar":
					if dif == 1 and not cerca:
						cerca = true
						await foto("%s_cerca" % caso)
					pa.usar(o)
					pl.move_override = Vector2.ZERO
				elif Vector2(v.x, v.z).length() > 1.0:
					pl.move_override = Vector2(0, -0.98)
				else:
					pl.move_override = Vector2.ZERO
				if dm.estado == GwDamian.S.PERSIGUE:
					visto = true
				await get_tree().process_frame
				t0 += 1.0 / 60.0
			pl.move_override = Vector2.ZERO
			dice(re.fase == GwRelato.F.TALLER and not visto, "%s dif %d: se la quita andando desde la puerta en %.1f s (le ve: %s)" % [caso, dif, t0, visto])
	pa.prueba = true

func _abre_cerca() -> void:
	for d in gw.puertas.puertas:
		if String(d["lv"]) == "0" and gw.puertas.centro(d).distance_to(pl.global_position) < 2.6:
			gw.puertas.abrir(d, true, pl.global_position)
	await espera(func(): return false, 0.8)
