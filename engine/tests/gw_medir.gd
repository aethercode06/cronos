extends "res://tests/gw_relato.gd"
## La pantalla de «Medir la velocidad», elegir 120 a mano y que la resolución no cambie sola parado.
func _parte1() -> void:
	await _prepara()
	OS.set_environment("GW_MEDIR", "1")
	var e0: int = gw.cal.esc
	for i in 600:
		await get_tree().process_frame
	dice(gw.cal.esc <= e0 + 3, "resolución: escalón %d → %d" % [e0, gw.cal.esc])
	pa.ajustes.v["fluidez"] = 120
	dice(await espera(func(): return gw.cal.obj == 120, 4.0), "elegido 120, va a por 120 (%d)" % Engine.max_fps)
	print(gw.cal.texto())
	pa.ajustes.v["fluidez"] = 60
	dice(await espera(func(): return gw.cal.obj == 60, 4.0), "elegido 60, vuelve a 60 (%d)" % Engine.max_fps)
	pa.ajustes.v["fluidez"] = 0
	await gw.cal.medir()
	dice(not gw.cal.midiendo, "acaba de medir")
