extends "res://tests/gw_relato.gd"
## La medida del teléfono que se hace en la carga (GwMedida), suelta y con la casa entera: que acabe, con los dibujos de más que no se enseñan.
## Con Vulkan por software (como «vk» en tools/bots/gw.sh) y GW_APRIETA=2: es lo más parecido al teléfono que hay aquí.
func _parte1() -> void:
	await _prepara()
	RenderingServer.render_loop_enabled = true
	gw.set_process(true)
	var t := Time.get_ticks_msec()
	await get_tree().process_frame
	print("VK primer fotograma en %.0f s" % ((Time.get_ticks_msec() - t) / 1000.0))
	t = Time.get_ticks_msec()
	await GwMedida.haz(gw)
	print("VK MEDIDA OK · %.0f s · %s · dibujos %d" % [(Time.get_ticks_msec() - t) / 1000.0, GwMedida.texto(), Engine.get_frames_drawn()])
	get_tree().quit()
