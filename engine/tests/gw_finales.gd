extends "res://tests/gw_relato.gd"
## Los otros finales y volver a empezar: huida (irse por la carretera), sello (morir abajo), y que te cojan o te maten en cada parte y se
## pueda seguir. Falla si algo se queda a medias.
func _listo() -> void:
	await _prepara()
	pa.explorar = false

func _parte1() -> void:
	await _listo()
	# ---- que te coja en cada parte: atado, se suelta, y el objetivo sigue siendo el mismo
	for f in [GwRelato.F.LLAVE, GwRelato.F.CORTAR, GwRelato.F.CASA, GwRelato.F.CAJA, GwRelato.F.LUZ, GwRelato.F.GENERADOR, GwRelato.F.ZAPATO, GwRelato.F.ESLABON]:
		carga(f, {"nora": true, "hoja": true, "abel": true})
		await espera(func(): return false, 0.6)
		await pon(Vector3(-0.5, 0.85, 2.0))
		var obj: String = pa.objetivo()
		pa.salud = 100.0
		pa._inv = 0.0
		pa.capturas = 0
		pa.capturar()
		dice(await espera(func(): return pa.preso and pa._negro.color.a < 0.3, 14.0), "paso %d: despierta atado" % f)
		var t := 0.0
		while pa.preso and t < 60.0:
			if fmod(t, 0.2) < 0.02:
				pa.tirar()
			await get_tree().process_frame
			t += 1.0 / 60.0
		await espera(func(): return not pl.frozen and not pl.altura_fija, 8.0)
		dice(not pa.preso and re.fase == f and pa.objetivo() == obj and not pl.frozen and pl.camera.current, "paso %d: se suelta y sigue igual (%.0f s · %s)" % [f, t, pa.objetivo()])
		dice(not pa.sin_linterna or pa._linterna_mesa != null, "paso %d: la linterna está en algún sitio" % f)
		pa.sin_linterna = false
		pa.linterna.quita()
		pa._linterna_en_mesa(false)
	# ---- morir y volver al último punto
	for f in [GwRelato.F.BOSQUE, GwRelato.F.FLASH, GwRelato.F.CUNA, GwRelato.F.BATERIA, GwRelato.F.DESPENSA, GwRelato.F.ABAJO]:
		carga(f, {"nora": true, "hoja": true, "abel": true})
		pa.guardar()
		await espera(func(): return false, 0.6)
		pa.derrota("madre" if f in [GwRelato.F.CUNA, GwRelato.F.ABAJO] else "damian")
		await espera(func(): return not pa.jugando, 6.0)
		await espera(func(): return false, 2.0)
		pa._reintentar()
		await espera(func(): return pa.jugando, 6.0)
		await espera(func(): return false, 1.0)
		dice(pa.jugando and pa.fin == "" and re.fase == f and pl.camera.current and not pl.frozen and pa.salud > 0.0, "paso %d: muere y vuelve (fase %d, salud %.0f)" % [f, re.fase, pa.salud])

func _parte2() -> void:
	await _listo()
	# ---- irse: la puerta abierta, el camino y no mirar atrás
	carga(GwRelato.F.DECIDE, {"nora": true, "hoja": true, "abel": true, "desp": true, "verdad": true})
	re.parte6.montar_fase()
	await espera(func(): return false, 1.0)
	pl.global_position = Vector3(-0.5, 0.85, 7.0)
	dice(gw.puertas.por_id(GwRelato.PUERTA)["abierta"], "la puerta principal está abierta")
	var pts := OS.get_environment("GF_CAMINO").split_floats(",") if OS.get_environment("GF_CAMINO") != "" else PackedFloat64Array()
	var ruta := [Vector3(-0.5, 0, 9.5), Vector3(-0.5, 0, 12.5), Vector3(-0.5, 0, 17.0)]
	for i in range(0, pts.size(), 2):
		ruta.append(Vector3(pts[i], 0, pts[i + 1]))
	dice(await anda(ruta), "sale andando (%s)" % pl.global_position.snapped(Vector3.ONE * 0.1))
	for a in [Vector3(-4, 0, 30), Vector3(-14.8, 0, 60.8), Vector3(-30.2, 0, 71.2), Vector3(-52, 0, 80.8), Vector3(-70, 0, 88)]:
		if pa.fin != "" or not pa.jugando:
			break
		pl.global_position = a + Vector3(0, 0.6, 0)
		for i in 90:
			await get_tree().physics_frame
	dice(await espera(func(): return pa.fin != "", 20.0), "final: %s (%s)" % [pa.fin, pl.global_position.snapped(Vector3.ONE * 0.1)])
	dice(pa.fin == "huida", "es la huida")

func _parte3() -> void:
	await espera(func(): return false, 3.0)
	print("RE sello")
	pa.fin = ""
	pa.jugando = true
	carga(GwRelato.F.ATRAE, {"nora": true, "hoja": true, "abel": true, "apartada": true, "regueros": 3, "viene": true})
	re.parte6.montar_fase()
	await pon(GwSeis.C + Vector3(0, 0.05, -3.0))
	pa.guardar()
	pa.derrota("sello")
	dice(await espera(func(): return not pa.jugando, 6.0), "muere abajo")
	await espera(func(): return false, 3.0)
	dice(pa.menu != null, "sale el final del sello")
	pa._reintentar()
	await espera(func(): return pa.jugando, 6.0)
	dice(re.fase in [GwRelato.F.ATRAE, GwRelato.F.PREPARA] and pa.jugando, "y se puede volver a intentar (fase %d)" % re.fase)

func _parte4() -> void:
	pass
func _parte5() -> void:
	pass
func _parte6() -> void:
	pass
