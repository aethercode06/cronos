extends "res://tests/gw_relato.gd"
## Los cortaalambres (misión de las alarmas), con el dedo de verdad y fotos de cada momento: llegar, meter la boca, apretar, cortar y bajar la lata.
func _parte1() -> void:
	await _prepara()
	dedo = PruebaDedo.new()
	add_child(dedo)
	dedo.g = re.gesto
	dedo.modo = OS.get_environment("MI_MODO") if OS.get_environment("MI_MODO") != "" else "dedo"
	carga(GwRelato.F.LLAVE, {"tomas": true})
	pa._inv = 1.0
	gw.damian.set_meta("no_ve", true)
	await espera(func(): return false, 0.6)
	var a: Dictionary = re.mis.a._al[0]
	var p: Vector3 = (a["p"] as Vector3) + (a["n"] as Vector3) * -1.0
	pl.global_position = p + Vector3(0, 0.1, 0)
	mira((a["p"] as Vector3) + Vector3(0, 0.8, 0))
	await espera(func(): return false, 0.5)
	await foto("ristra")
	var hecho := [false]
	re.mis.a._desmonta(func(): hecho[0] = true, 0)
	await espera(func(): return false, 0.75)
	await foto("empieza")
	var g: GwGesto = re.gesto
	var t := 0.0
	var ya := 0
	var f := 0
	while g.abierto and t < 60.0:
		dedo._uno(1.0 / 60.0)
		await get_tree().process_frame
		t += 1.0 / 60.0
		if f == 0 and g._co_i >= 0 and g._co_k > 0.3:
			f = 1
			await foto("aprieta")
			if OS.get_environment("CO_VAR") != "":
				var n := 0
				for v in [[1.0, {}, Vector3(0.35, 0.9, -0.05)], [1.0, {"Right": Vector2(1.2, 0.3)}, Vector3(0.35, 0.9, -0.05)], [1.0, {}, Vector3(0.3, 0.85, 0.35)], [1.0, {}, Vector3(0.6, 0.75, 0.0)], [-1.0, {"Right": Vector2(1.2, 0.3)}, Vector3(0.3, 0.85, 0.35)], [1.0, {"Right": Vector2(0.7, 0.9)}, Vector3(0.1, 0.9, 0.3)]]:
					g._g["sg"] = v[0]
					g._g["cej"] = v[2]
					gw.evan.mano.ev.ajuste._fi.clear()
					g._as = [[], []]
					gw.evan.mano.ev.ajuste.desde = v[1]
					for i in 25:
						g._co_k = 0.5
						await get_tree().process_frame
					await foto("var_%d" % n)
					n += 1
				return
		elif f == 1 and g._co_ya.size() == 1 and g._co_t < 0.25:
			f = 2
			await foto("cortada")
		elif f == 2 and g._co_ya.size() == 1 and g._co_i < 0 and g._co_t <= 0.0:
			f = 3
			await foto("a_por_otra")
		elif f == 3 and g._co_ya.size() == 3 and g._co_k > 0.5:
			f = 4
			await foto("cuarta")
	dedo._suelta()
	dice(hecho[0] and a["nodo"] == null, "la alarma queda quitada en %.1f s" % t)
