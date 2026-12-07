extends Node
## Fotos del modo EXPLORAR: el título con su botón, la partida con la posición abajo y el mapa (planta baja y fuera).
## Salida en /tmp/pf/exp_*.png. Con xvfb + opengl3.
var g: ZarekJuego
func _foto(nombre: String) -> void:
	RenderingServer.render_loop_enabled = true
	for f in 5:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/pf/%s.png" % nombre)
	RenderingServer.render_loop_enabled = false
	print("FOTO ", nombre)

func _ready() -> void:
	g = load("res://zarek/zarek.tscn").instantiate()
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().process_frame
	while g.elena == null or g.player == null:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	for l in g.find_children("*", "Light3D", true, false):
		(l as Light3D).shadow_enabled = false
	get_viewport().positional_shadow_atlas_size = 1024
	DirAccess.make_dir_recursive_absolute("/tmp/pf")
	for i in 20:
		await get_tree().physics_frame
	await _foto("exp_titulo")
	g._explorar()
	for i in 60:
		await get_tree().physics_frame
	await _foto("exp_juego")
	g.diario.abrir("mapa")
	g.diario._planta = 0
	g.diario.refrescar()
	await _foto("exp_mapa_baja")
	g.diario._planta = ZarekDiario.PLANTA_FUERA
	g.diario.refrescar()
	await _foto("exp_mapa_fuera")
	g.diario._planta = ZarekDiario.PLANTA_BOSQUE
	g.diario.refrescar()
	await _foto("exp_mapa_bosque")
	g.diario._planta = 2
	g.diario.refrescar()
	await _foto("exp_mapa_atico")
	print("FOTOS OK")
	get_tree().quit()
