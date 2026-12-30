extends "res://tests/gw_relato.gd"
## Después de preparar los sombreados en la carga, ¿cuántos quedan por preparar jugando? Pasa por todas las salas mirando alrededor, con y sin
## linterna, y cuenta. Solo vale con Vulkan (en el banco: «vk gw_calienta GW_CALIENTA=1»).
func _parte1() -> void:
	await _prepara()
	gw.cal.midiendo = true
	RenderingServer.render_loop_enabled = true
	var mon := [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]
	var c := func() -> Array: return mon.map(func(x): return int(Performance.get_monitor(x)))
	var a: Array = c.call()
	print("VK preparados al empezar (pantalla, malla, material, urgentes, por luces): ", a)
	if DisplayServer.get_name() == "headless":
		print("VK sin pantalla: solo la carga")
		get_tree().quit()
		return
	gw.set_process(true)
	var antes := a
	for s in GwCalienta._sitios(gw, GwCalienta.TODAS):
		for k in 4:
			for i in 3:
				pl.global_position = s[1]
				pl.velocity = Vector3.ZERO
				pl.set_look(k * PI * 0.5, -0.1)
				gw.flash.visible = k != 3
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
		var b: Array = c.call()
		print("VK %s: %s nuevos" % [s[0], range(5).map(func(i): return b[i] - antes[i])])
		antes = b
	var f: Array = c.call()
	print("VK en total, jugando: %s" % [range(5).map(func(i): return f[i] - a[i])])
	get_tree().quit()
