extends Node
## Fotos dentro del juego con los brazos: sin arma y con cada arma (ARMAS="hacha,cuchillo,…"), y un golpe.
## → /tmp/juego_<n>_<arma>.jpg
func _ready() -> void:
	var g = load("res://zarek/zarek.tscn").instantiate()
	g.set_meta("bot", true)
	add_child(g)
	while g.mansion == null or not g.mansion.nav_ready or g.player == null:
		await get_tree().process_frame
	var pantalla: bool = DisplayServer.get_name() != "headless"
	if pantalla:
		RenderingServer.render_loop_enabled = false
	g._jugar(1)
	while g.state == "intro":
		g._saltar_intro = true
		await get_tree().physics_frame
	for i in 120:
		await get_tree().physics_frame
	if g.huida:
		g.huida.completar("clavo")
		g.huida.completar("argolla")
	var armas := ["", "hacha", "cuchillo", "martillo", "atizador", "palanca", "golpe"]
	if OS.get_environment("ARMAS") != "":
		armas = Array(OS.get_environment("ARMAS").split(","))
	for n in armas.size():
		var a: String = armas[n]
		if a == "escopeta":
			g.defensa.arma = ""
			g.brazos.sacar_escopeta(30.0)
			for f in 40:
				await get_tree().physics_frame
		elif a == "golpe":
			g.defensa.golpear()
			for f in 28:
				await get_tree().physics_frame
		else:
			g.defensa.arma = a
			g.defensa.usos = 5
			for f in 40:
				await get_tree().physics_frame
		if pantalla:
			RenderingServer.render_loop_enabled = true
			for f in 4:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("/tmp/juego_%d_%s.jpg" % [n, a if a != "" else "linterna"], 0.9)
			RenderingServer.render_loop_enabled = false
		var b = g.brazos
		var ci: Transform3D = g.player.camera.global_transform.affine_inverse()
		var _ih: int = g.brazos.skel.find_bone(g.brazos._hueso("Hand_L"))
		var _ip: int = g.brazos.skel.find_bone(g.brazos._hueso("pec"))
		print("MANO_L ", g.player.camera.global_transform.affine_inverse() * (g.brazos.skel.global_transform * g.brazos.skel.get_bone_global_pose(_ih)).origin, " pec ", g.player.camera.global_transform.affine_inverse() * (g.brazos.skel.global_transform * g.brazos.skel.get_bone_global_pose(_ip)).origin, " izq ", g.brazos.ap_izq.is_playing(), " ", g.brazos.ap_izq.current_animation, " cam_esc ", g.player.camera.global_transform.basis.get_scale())
		if b._escopeta:
			var o: Node3D = b._escopeta.get_child(0).get_child(0)
			var _ihr: int = b.skel.find_bone(b._hueso("Hand_R"))
			print("ESCOPETA vis ", b._escopeta.is_visible_in_tree(), " pos ", ci * o.global_position, " z ", ci.basis * b._escopeta.global_transform.basis.z.normalized(), " esc ", o.global_transform.basis.get_scale(), " mano_r ", ci * (b.skel.global_transform * b.skel.get_bone_global_pose(_ihr)).origin, " peso_r ", b.mano_r.peso, " palma_a ", ci * b.mano_l.palma_a)
		print("FOTO ", a, " pegada ", b.pegada, " esc ", b._escala, " lente ", b.lente(), " linterna ", ci * b.linterna.global_position, " vis ", b.linterna.is_visible_in_tree(), " largo_mano ", b.mano_l.largo_mano, " raiz ", b.raiz.position, " anim ", b.ap.current_animation, " una_vez ", b._una_vez, " oculto ", b._oculta_r.oculto)
	get_tree().quit()
