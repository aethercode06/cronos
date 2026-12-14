extends Node
## Fotos desde un punto mirando a otro: FOTOS="nombre,cx,cy,cz,lx,ly,lz;..." (coordenadas del mundo). Salida en /tmp/pf.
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
	# sin dibujar mientras no se hace una foto (con el dibujo por software cada fotograma tarda segundos)
	RenderingServer.render_loop_enabled = false
	print("PF jugar")
	g._jugar(1)
	while g.state == "intro":
		g._saltar_intro = true
		await get_tree().physics_frame
	for i in 40:
		await get_tree().physics_frame
	print("PF en juego")
	var m: ZarekMansion = g.mansion
	g.elena.visible = false
	if OS.get_environment("DAMIAN") != "":
		var dv := OS.get_environment("DAMIAN").split(",")
		g.elena.visible = true
		g.elena.set_physics_process(false)
		g.elena.global_position = Vector3(float(dv[0]), float(dv[1]), float(dv[2]))
		g.elena.rotation.y = float(dv[3])
	# PF_LIGERO=1: sin sombras (con el dibujo por software, en salas con muchas luces se quedaba sin memoria)
	if OS.get_environment("PF_LIGERO") != "":
		for l in g.find_children("*", "Light3D", true, false):
			(l as Light3D).shadow_enabled = false
		get_viewport().positional_shadow_atlas_size = 1024
	var cam := Camera3D.new()
	m.add_child(cam)
	cam.fov = 70
	if OS.get_environment("PF_LIGERO") != "":
		cam.far = 14.0   # menos cosas a la vista: menos sombreadores que compilar
	# PF_LEJOS=60: hasta dónde ve la cámara (para la fachada desde fuera); PF_SIN_HIERBA=1 quita la hierba y las
	# matas (multimallas: con el dibujo por software se quedaba sin memoria fuera); PF_SOL=1.5 añade una luz de
	# día desde detrás de la cámara para ver bien las formas
	if OS.get_environment("PF_LEJOS") != "":
		cam.far = float(OS.get_environment("PF_LEJOS"))
	if OS.get_environment("PF_SIN_HIERBA") != "":
		for mm in g.find_children("*", "MultiMeshInstance3D", true, false):
			(mm as MultiMeshInstance3D).visible = false
	var sol: DirectionalLight3D = null
	if OS.get_environment("PF_SOL") != "":
		sol = DirectionalLight3D.new()
		sol.light_energy = float(OS.get_environment("PF_SOL"))
		sol.shadow_enabled = false
		m.add_child(sol)
	# luz de la cámara: un foco ancho que mira hacia delante (como una linterna). Con una luz omnidireccional, las
	# mallas fusionadas (celdas de 28 m con muchas lámparas) la dejaban fuera de sus 8 luces y salían negras
	var luz := SpotLight3D.new()
	luz.spot_range = 9.0
	luz.spot_angle = 55.0
	luz.spot_attenuation = 0.6
	luz.light_energy = float(OS.get_environment("PF_LUZ")) if OS.get_environment("PF_LUZ") != "" else 2.0
	m.add_child(luz)
	for cl in g.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	DirAccess.make_dir_recursive_absolute("/tmp/pf")
	# ABRIR="x,y,z;…": abre del todo la puerta más cercana a cada punto antes de las fotos
	for t2 in OS.get_environment("ABRIR").split(";", false):
		var a := t2.split(",")
		var d: Dictionary = m.door_near(Vector3(float(a[0]), float(a[1]), float(a[2])), 3.0, true)
		if not d.is_empty():
			d.locked = false
			m.set_door(d, true, false, Vector3(float(a[0]), float(a[1]), float(a[2])))
	if OS.get_environment("ABRIR") != "":
		for i in 120:
			await get_tree().physics_frame
	for t in OS.get_environment("FOTOS").split(";", false):
		var v := t.split(",")
		cam.global_position = Vector3(float(v[1]), float(v[2]), float(v[3]))
		cam.look_at(Vector3(float(v[4]), float(v[5]), float(v[6])), Vector3.UP)
		cam.make_current()
		luz.global_transform = cam.global_transform
		luz.global_position += Vector3(0, 0.25, 0)
		if sol:
			sol.global_transform = cam.global_transform
			sol.rotate_object_local(Vector3.RIGHT, -0.35)
			sol.rotate_y(0.5)
		RenderingServer.render_loop_enabled = true
		for f in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/pf/%s.png" % v[0])
		RenderingServer.render_loop_enabled = false
		print("FOTO ", v[0])
	print("FOTOS OK")
	get_tree().quit()
