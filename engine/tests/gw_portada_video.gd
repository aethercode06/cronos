extends "res://tests/gw_interfaz.gd"
## La primera pantalla en movimiento: fotogramas sueltos a 15 por segundo en RE_FOTOS. PV=inicio|ella, PV_S=segundos.
func _va() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	Aether.save.set_value("gw_aviso", true)
	Aether.save.set_value(GwPartida.CLAVE, {})
	RenderingServer.render_loop_enabled = false
	gw = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null or gw.partida.viva == null or not gw.partida.viva._listo:
		await get_tree().process_frame
	pa = gw.partida
	var v: GwPortada = pa.viva
	seed(4)
	gw._t_rayo = 5.0
	if OS.get_environment("PV") == "ella":
		await espera(6.0)
		v._t_dam = 999.0
		v._quieto = 40.0
	for i in int(float(OS.get_environment("PV_S")) * 15.0):
		for k in 3:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [dir, i], 0.9)
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
