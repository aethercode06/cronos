extends "res://tests/gw_relato.gd"
## El modo 120: en un teléfono que llega, se queda; en uno que no, vuelve a 60 con la imagen que tenía (nunca se hunde). Y «Medir la velocidad» acaba.
## Sin --fixed-fps: aquí el tiempo tiene que ser el de verdad. Con GW_RITMO=1, además, el ritmo como en Android (62 para que lo marque la pantalla; aquí no
## hay pantalla que lo marque, así que tiene que darse cuenta y volver a 60 justos).
var _lento := 0
func _process(_d: float) -> void:
	if _lento > 0:
		OS.delay_msec(_lento)

func _segundos(s: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < s * 1000.0:
		await get_tree().process_frame

func _hasta(f: Callable, s: float) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < s * 1000.0:
		if f.call():
			return true
		await get_tree().process_frame
	return f.call()

func _parte1() -> void:
	await _prepara()
	OS.set_environment("GW_MEDIR", "1")
	var ca: GwCalidad = gw.cal
	gw.autotest = false
	pa.jugando = true
	ca.elige(2)
	ca.objetivo(60)
	pa.ajustes.v["fluidez"] = 60
	if ca.ritmo:         # GW_RITMO=1, como en Android
		await _segundos(0.7)
		dice(Engine.max_fps == 62, "el ritmo, a la pantalla: %d" % Engine.max_fps)
		Engine.max_fps = 7          # al rehacer la ventana se pierde lo pedido
		await _segundos(0.8)
		dice(Engine.max_fps == 62, "se vuelve a pedir solo: %d" % Engine.max_fps)
		dice(await _hasta(func(): return not ca.ritmo, 15.0), "aquí la pantalla no marca el ritmo: se nota (%.1f FPS)" % ca.fps)
		await _segundos(0.6)
		dice(Engine.max_fps == 60, "y entonces, 60 justos: %d" % Engine.max_fps)
	ca.g_prueba = 5.0
	await _segundos(2.0)
	var im := [ca.esc, ca.nivel]
	pa.ajustes.v["fluidez"] = 120
	dice(await _hasta(func(): return ca.obj == 120, 12.0), "le sobra: prueba 120 (max %d) · %s" % [Engine.max_fps, ca.texto()])
	await _segundos(1.0)
	_lento = 28          # el de el vídeo: 30 y pico milisegundos por fotograma
	ca.g_prueba = 30.0
	var t := Time.get_ticks_msec()
	dice(await _hasta(func(): return ca.obj == 60, 10.0), "no llega: vuelve a 60 en %.1f s" % ((Time.get_ticks_msec() - t) / 1000.0))
	dice(ca.esc == im[0] and ca.nivel == im[1], "y con la imagen que tenía: %s → %s" % [im, [ca.esc, ca.nivel]])
	dice(Engine.max_fps == 60 and Engine.physics_ticks_per_second == 60, "todo a 60")
	_lento = 0
	ca.g_prueba = 9.0
	await _segundos(8.0)
	dice(ca.obj == 60, "no lo vuelve a probar enseguida")
	pa.ajustes.v["fluidez"] = 60
	await _segundos(1.5)
	pa.ajustes.v["fluidez"] = 120
	ca.g_prueba = 17.0
	await _segundos(6.0)
	dice(ca.obj == 60, "con la gráfica a 17 ms ni lo intenta")
	pa.ajustes.v["fluidez"] = 0
	ca.g_prueba = -1.0
	for q in [gw.damian, pa, pa.lugares]:
		dice(not q._negro.visible, "lámina transparente sin dibujar")
	gw.damian._negro.color.a = 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	dice(gw.damian._negro.visible, "el fundido a negro sale cuando toca")
	gw.damian._negro.color.a = 0.0
	dice(not pa._velo.visible, "sano: el velo no se dibuja")
	pa._rojo = 0.8
	await get_tree().process_frame
	await get_tree().process_frame
	dice(pa._velo.visible, "con un golpe, sí")
	# un teléfono ya medido que no llega a 120 ni con la imagen más basta: un intento y ya
	pa.ajustes.v["fluidez"] = 60
	await _segundos(1.5)
	ca._lineas = 700.0
	ca._lineas120 = 0.0
	ca.g_prueba = 5.0
	pa.ajustes.v["fluidez"] = 120
	dice(await _hasta(func(): return ca.obj == 120, 12.0), "medido y sin llegar a 120: lo prueba una vez")
	_lento = 28
	ca.g_prueba = 30.0
	dice(await _hasta(func(): return ca.obj == 60, 10.0), "vuelve a 60")
	_lento = 0
	ca.g_prueba = 5.0
	dice(ca._no120, "y no insiste")
	pa.ajustes.v["fluidez"] = 0
	ca.g_prueba = -1.0
	await ca.medir()
	dice(not ca.midiendo, "acaba de medir")
