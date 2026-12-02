extends Node
## Fotos de la escalera de caracol con la cámara de Sofía (linterna, HUD): desde la planta baja mirándola, desde
## arriba junto al hueco (como en una partida), y a mitad de subida y de bajada. Salida en /tmp/caracol/.
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1170x540 --fixed-fps 60 res://tests/caracol_fotos.tscn
var g: ZarekJuego
var m: ZarekMansion

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/caracol")
	g = load("res://zarek/zarek.tscn").instantiate()
	g.set_meta("diag", true)
	g.set_meta("bot", true)
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().process_frame
	while g.elena == null or g.player == null:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	g._jugar(1)
	while g.state == "intro":
		g._saltar_intro = true
		await get_tree().physics_frame
	m = g.mansion
	g.elena.set_state(ZarekElena.S.DORMANT, 99999.0)
	g.elena.visible = false
	g.elena.global_position = Vector3(0, -50, 0)
	g.elena.set_physics_process(false)
	if g.huida:
		g.huida.completar("clavo")
		g.huida.completar("argolla")
		g.huida.completar("cerradura")
	if g.tut:
		g.tut.queue_free()
		g.tut = null
	for x in [g.enc, g.get("tension")]:
		if x is Node:
			(x as Node).set_process(false)
	for k in 30:
		await get_tree().physics_frame
	for mm in m.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := mm as MultiMeshInstance3D
		var ab := mmi.global_transform * mmi.get_aabb()
		if ab.grow(0.5).has_point(Vector3(86.0, 0.5, 97.5)):
			var n_dentro := 0
			for i in mmi.multimesh.instance_count:
				var o := (mmi.global_transform * mmi.multimesh.get_instance_transform(i)).origin
				if Rect2(84.0, 93.6, 7.2, 7.2).has_point(Vector2(o.x, o.z)):
					n_dentro += 1
					if n_dentro < 4:
						print("CARACOL mm dentro ", mmi.name, " ", mmi.multimesh.mesh.resource_name if mmi.multimesh.mesh else "?", " ", o)
			print("CARACOL mm ", mmi.get_path(), " instancias ", mmi.multimesh.instance_count, " dentro ", n_dentro, " aabb ", ab)
	if OS.get_environment("OCULTAR_MM") != "":
		for mm in m.find_children("*", "MultiMeshInstance3D", true, false):
			(mm as Node3D).visible = false
	if OS.get_environment("SOLO_1") != "":
		pass
	var sube: Dictionary = {}
	var baja: Dictionary = {}
	for pt in m.portals:
		if pt.has("helice") and sube.is_empty() and pt.sube:
			sube = pt
		if pt.has("helice") and baja.is_empty() and not pt.sube:
			baja = pt
	var h: Dictionary = sube.helice
	var c: Vector3 = h.c
	print("CARACOL centro ", c, " y0 ", h.y0, " y1 ", h.y1, " a0 ", h.a0, " a1 ", h.a1)
	# 1: desde abajo, a 3,2 m de la escalera mirándola
	var e: Vector3 = sube.pos
	var desde := c + (e - c).normalized() * 3.0
	desde.y = h.y0
	await _foto_desde("1_abajo", desde, c + Vector3(0, 1.4, 0))
	if OS.get_environment("SOLO_1") != "":
		get_tree().quit()
		return
	# 2: arriba junto al hueco, mirando abajo al hueco
	var ar: Vector3 = sube.to
	await _foto_desde("2_arriba", ar + (ar - c).normalized() * 0.3, c + Vector3(0, h.y1 - 1.2 - c.y, 0) - Vector3(0, 0, 0), true)
	# 3: a mitad de subida
	g.player.global_position = e + Vector3(0, 0.05, 0)
	g._use_portal(sube)
	for k in int(60 * 1.7):
		await get_tree().physics_frame
	await _foto("3_subiendo")
	for k in int(60 * 4.0):
		await get_tree().physics_frame
	print("CARACOL llegada ", g.player.global_position, " esperada ", sube.to, " en_caracol ", g.en_caracol)
	await _foto("4_llegada")
	print("CARACOL OK")
	get_tree().quit()

func _foto_desde(nombre: String, p: Vector3, mira: Vector3, abajo := false) -> void:
	g.player.global_position = p + Vector3(0, 0.05, 0)
	var to := mira - (p + Vector3(0, 1.6, 0))
	var yaw := atan2(-to.x, -to.z)
	var pitch := atan2(to.y, Vector2(to.x, to.z).length())
	g.player.set_look(yaw, clampf(pitch, -1.2, 1.2) if abajo else clampf(pitch, -0.6, 0.6))
	for k in 20:
		await get_tree().physics_frame
	await _foto(nombre)

func _foto(nombre: String) -> void:
	RenderingServer.render_loop_enabled = true
	for f in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("/tmp/caracol/%s.jpg" % nombre, 0.88)
	RenderingServer.render_loop_enabled = false
	print("FOTO ", nombre)
