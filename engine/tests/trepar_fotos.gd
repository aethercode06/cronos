extends Node
## Fotos de la vista de Sofía mientras cruza un paso (escalera de mano, pozo, trampilla, pasadizo):
## PASO="texto del paso" TIEMPOS="0.5,1.5,2.5" (segundos desde que empieza). Salida en /tmp/pf/trepar_<n>.png
var g: ZarekJuego
func _ready() -> void:
	g = load("res://zarek/zarek.tscn").instantiate()
	g.set_meta("diag", true)
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().process_frame
	while g.elena == null or g.player == null:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	# modo explorar: sin Damián, sin cadena en el tobillo, todo abierto
	g._explorar()
	while g.state != "juego":
		g._saltar_intro = true
		await get_tree().physics_frame
	for i in 40:
		await get_tree().physics_frame
	var m: ZarekMansion = g.mansion
	if OS.get_environment("PF_LIGERO") != "":
		for l in g.find_children("*", "Light3D", true, false):
			(l as Light3D).shadow_enabled = false
		get_viewport().positional_shadow_atlas_size = 1024
	for cl in g.find_children("*", "CanvasLayer", true, false):
		if cl != g.black.get_parent():
			(cl as CanvasLayer).visible = false
	DirAccess.make_dir_recursive_absolute("/tmp/pf")
	# PASO="ventana": se rompe antes una ventana de la planta baja
	if OS.get_environment("PASO").contains("ventana"):
		for w in m.ventanas_info:
			if not w.get("tapiada", false) and m.level_of((w.c as Vector3).y + 0.3) == 0 and (w.inward as Vector3) != Vector3.ZERO:
				g.sig.completar("romper", w)
				break
	var buscado := OS.get_environment("PASO")
	var pt: Dictionary = {}
	for p in m.portals:
		if String(p.text).contains(buscado):
			pt = p
			break
	if pt.is_empty():
		print("TREPAR no encuentro el paso ", buscado)
		get_tree().quit()
		return
	# libre: sin cadena, sin cepos
	g.player.pies_quietos = false
	g.player.frozen = false
	g.player.global_position = (pt.pos as Vector3) + Vector3(0, 0.05, 0)
	for f in 20:
		await get_tree().physics_frame
	var luz := OmniLight3D.new()
	luz.omni_range = 7.0
	luz.light_energy = 1.4
	g.player.camera.add_child(luz)
	g._use_portal(pt)
	var t := 0.0
	var tiempos := Array(OS.get_environment("TIEMPOS").split(",", false)).map(func(x): return float(x))
	var k := 0
	while k < tiempos.size() and t < 20.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if t >= float(tiempos[k]):
			RenderingServer.render_loop_enabled = true
			for f in 3:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/pf/trepar_%d.png" % k)
			RenderingServer.render_loop_enabled = false
			print("TREPAR foto %d t=%.2f pos %s ojo %.2f negro %.2f" % [k, t, g.player.global_position, g.player.head.position.y, g.black.color.a])
			k += 1
	while g.trepando:
		await get_tree().physics_frame
	print("TREPAR final ", g.player.global_position, " destino ", pt.to)
	get_tree().quit()
