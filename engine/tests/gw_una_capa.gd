extends "res://tests/gw_relato.gd"
## Las capas de pantalla, juntas y sueltas, tienen que pintar exactamente lo mismo. UC=carpeta (xvfb + opengl3).
func _foto(n: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OS.get_environment("UC"), n])
func _par(n: String) -> void:
	get_tree().paused = true
	Engine.time_scale = 0.0
	for i in 4: await get_tree().process_frame
	await _foto(n + "_juntas")
	gw.capas.free()
	gw.capas = null
	await _foto(n + "_sueltas")
	gw.capas = GwCapas.new()
	gw.add_child(gw.capas)
	gw.capas.construir()
	await _foto(n + "_juntas2")
	get_tree().paused = false
	Engine.time_scale = 1.0
func _parte1() -> void:
	RenderingServer.render_loop_enabled = true
	DirAccess.make_dir_recursive_absolute(OS.get_environment("UC"))
	var mm := gw.find_children("*", "Node3D", false, false)
	await _par("armario")
	await _prepara()
	carga(2, {})
	re.recolocar()
	pl.global_position = Vector3(0.0, 0.85, 3.2)
	pa.jugando = true
	for i in 40: await get_tree().process_frame
	await _par("vestibulo")
	pa._rojo = 0.7
	for i in 3: await get_tree().process_frame
	await _par("golpe")
	pa.pausa()
	for i in 20: await get_tree().process_frame
	await _par("pausa")
