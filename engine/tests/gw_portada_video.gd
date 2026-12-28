extends "res://tests/gw_interfaz.gd"
## La primera pantalla en movimiento, a 15 fotogramas por segundo en RE_FOTOS. PV=n: el trozo n de PV_DE (varias máquinas a la vez; siempre igual).
## 0 s el título · 8 s cruza Damian · 14 s nadie toca nada y viene ella · 44 s se apagan las velas y empieza la partida.
const DURA := 46.0
func _va() -> void:
	seed(4)
	DirAccess.make_dir_recursive_absolute(dir)
	Aether.save.set_value("gw_aviso", true)
	Aether.save.set_value(GwPartida.CLAVE, {})
	RenderingServer.render_loop_enabled = false
	gw = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null or gw.partida.viva == null or not gw.partida.viva._listo:
		await get_tree().process_frame
	pa = gw.partida
	seed(4)
	var v: GwPortada = pa.viva
	gw._t_rayo = 6.0
	var total := int(DURA * 15.0)
	var de := int(OS.get_environment("PV"))
	var n := maxi(1, int(OS.get_environment("PV_DE")))
	var a := total * de / n
	var b := total * (de + 1) / n
	for i in b:
		if i == 14 * 15:
			v._t_dam = 999.0
			v._quieto = 40.0
		if i == 44 * 15:
			pa._se_apaga()
		for k in 3:
			await get_tree().process_frame
		if i < a:
			await get_tree().process_frame
			continue
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [dir, i], 0.9)
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
