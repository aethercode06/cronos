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
	if OS.get_environment("FOTO_PUERTAS") != "":
		# delante de varias puertas cerradas (no arcos), a 1,8 m, mirándolas
		var n_f := 0
		var salto := int(OS.get_environment("FOTO_SALTO")) if OS.get_environment("FOTO_SALTO") != "" else 1
		var idx := -1
		for d in g.mansion.doors:
			if d.get("arco", false) or n_f >= int(OS.get_environment("FOTO_PUERTAS")):
				continue
			idx += 1
			if idx % salto != 0 or (d.get("locked", false)):
				continue
			if absf((d.pos as Vector3).y - g.player.global_position.y) > 4.0 and n_f > 0:
				pass
			g.mansion.set_door(d, false, false)
			if OS.get_environment("FOTO_ABIERTA") != "":
				g.mansion.set_door(d, true, false, (d.pos as Vector3) + Vector3(0, 0, 3) .rotated(Vector3.UP, float(d.base)))
			var hor: bool = d.horiz
			var dp: Vector3 = d.pos
			var fd := float(OS.get_environment("FOTO_DIST")) if OS.get_environment("FOTO_DIST") != "" else 1.8
			var off := Vector3(0, 0, fd) if hor else Vector3(fd, 0, 0)
			var sitio: Vector3 = dp + off
			if g.mansion.room_at(sitio + Vector3(0, 0.5, 0)) < 0:
				sitio = dp - off
			g.player.global_position = sitio + Vector3(0, 0.05, 0)
			var to: Vector3 = dp - sitio
			g.player.set_look(atan2(-to.x, -to.z), 0.0)
			for f in (180 if OS.get_environment("FOTO_ABIERTA") != "" else 30):
				await get_tree().physics_frame
			for mi in (d.pivot as Node3D).find_children("*", "MeshInstance3D", true, false):
				var mm := mi as MeshInstance3D
				var mt := mm.get_active_material(0) as BaseMaterial3D
				print("PUERTA ", mm.name, " vis ", mm.is_visible_in_tree(), " aabb ", mm.global_transform * mm.get_aabb(), " rango ", mm.visibility_range_end, " capas ", mm.layers, " transp ", mt.transparency if mt else -1, " alb ", mt.albedo_color if mt else Color(), " tex ", mt.albedo_texture if mt else null, " cull ", mt.cull_mode if mt else -1)
			if pantalla:
				RenderingServer.render_loop_enabled = true
				for f in 4:
					await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("/tmp/puerta_%d.jpg" % n_f, 0.9)
				RenderingServer.render_loop_enabled = false
			n_f += 1
		get_tree().quit()
		return
	if OS.get_environment("MIRAR_PUERTA") != "":
		var d: Dictionary = g.mansion.door_near(g.player.global_position, 8.0, true)
		if not d.is_empty():
			var to: Vector3 = (d.pos as Vector3) - g.player.global_position
			g.player.set_look(atan2(-to.x, -to.z), -0.05)
	if OS.get_environment("OCULTAR") == "reales":
		g.brazos.reales_modelo.visible = false
	elif OS.get_environment("OCULTAR") == "todo":
		g.brazos.raiz.visible = false
		g.brazos.raiz.set_meta("no_ver", true)
	var armas := ["", "hacha", "cuchillo", "martillo", "atizador", "palanca", "golpe"]
	if OS.get_environment("ARMAS") != "":
		armas = Array(OS.get_environment("ARMAS").split(","))
	for n in armas.size():
		var a: String = armas[n]
		var cuadros_a := -1
		if ":" in a:
			# «disparo:18» = dispara y foto a los 18 fotogramas; «golpe:10»; «saca_martillo:6»
			cuadros_a = int(a.split(":")[1])
			a = a.split(":")[0]
		if a == "disparo":
			g.defensa.escopeta = true
			g.defensa.cartuchos = 3
			g.defensa.disparar()
			for f in cuadros_a:
				await get_tree().physics_frame
		elif a.begins_with("saca_"):
			g.defensa.arma = a.substr(5)
			g.defensa.usos = 5
			for f in cuadros_a:
				await get_tree().physics_frame
		elif a == "golpe" and cuadros_a >= 0:
			g.defensa.golpear()
			for f in cuadros_a:
				await get_tree().physics_frame
		elif a == "escopeta":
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
			var c3: Camera3D = null
			if OS.get_environment("CAM3P") != "" and OS.get_environment("CAM3P").split(";")[n % OS.get_environment("CAM3P").split(";").size()] != "-":
				# vista de fuera: desde la derecha y algo por encima de los ojos, mirando a los brazos
				var pc: Camera3D = g.player.camera
				c3 = Camera3D.new()
				c3.fov = 60
				c3.near = 0.01
				g.add_child(c3)
				var lista := OS.get_environment("CAM3P").split(";")
				var t := lista[n % lista.size()].split(",")
				var desde: Vector3 = pc.global_transform * Vector3(float(t[0]), float(t[1]), float(t[2]))
				c3.global_position = desde
				var mira := Vector3(-0.1, -0.15, -0.35)
				if OS.get_environment("CAM3P_MIRA") != "":
					var ml := OS.get_environment("CAM3P_MIRA").split(";")
					var mm := ml[n % ml.size()].split(",")
					mira = Vector3(float(mm[0]), float(mm[1]), float(mm[2]))
				c3.look_at(pc.global_transform * mira, pc.global_basis.y)
				c3.fov = float(OS.get_environment("CAM3P_FOV")) if OS.get_environment("CAM3P_FOV") != "" else 60.0
				c3.make_current()
			RenderingServer.render_loop_enabled = true
			for f in int(OS.get_environment("CUADROS") if OS.get_environment("CUADROS") != "" else "4"):
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("/tmp/juego_%d_%s.jpg" % [n, (a if a != "" else "linterna") + ("_%d" % cuadros_a if cuadros_a >= 0 else "")], 0.9)
			if c3:
				c3.queue_free()
				g.player.camera.make_current()
			RenderingServer.render_loop_enabled = false
		var b = g.brazos
		var ci: Transform3D = g.player.camera.global_transform.affine_inverse()
		if b is ZarekEnMano:
			print("FOTO ", a, " sin manos, lente ", b.lente())
			continue
		if b.retarget and b._mango_l:
			var tl: Transform3D = b.linterna.global_transform
			print("CAMARA fov ", g.player.camera.fov, " keep ", g.player.camera.keep_aspect, " raiz_rel ", g.player.camera.global_transform.affine_inverse() * g.brazos.raiz.global_transform, " skel_rel ", g.player.camera.global_transform.affine_inverse() * g.brazos.skel.global_transform, " reales ", g.player.camera.global_transform.affine_inverse() * g.brazos.reales_modelo.global_transform)
			print("LINTERNA eje_cam ", ci.basis * tl.basis.x.normalized(), " cola ", ci * (tl * Vector3(b._mango_l.x0, 0, 0)), " cristal ", ci * (tl * b._mango_l.lente), " vis ", b.linterna.is_visible_in_tree(), " mallas ", b.linterna.find_children("*", "MeshInstance3D", true, false).size(), " esc ", tl.basis.get_scale())
		if b.retarget:
			for L in ["L", "R"]:
				if not (b.retarget.medida[L] as Dictionary).is_empty():
					print("AGARRE ", a, ",juego,0 ", L, " ", JSON.stringify(b.retarget.medida[L]))
		var _ih: int = g.brazos.skel.find_bone(g.brazos._hueso("Hand_L"))
		var _ip: int = g.brazos.skel.find_bone(g.brazos._hueso("pec"))
		var _iu: int = g.brazos.skel.find_bone(g.brazos._hueso("UpperArm_L"))
		print("HOMBRO ", g.player.camera.global_transform.affine_inverse() * (g.brazos.skel.global_transform * g.brazos.skel.get_bone_global_pose(_iu)).origin, " raiz ", g.brazos.raiz.position, " pos ", g.brazos.ap_izq.current_animation_position, " moving ", g.player.moving)
		print("MANO_L ", g.player.camera.global_transform.affine_inverse() * (g.brazos.skel.global_transform * g.brazos.skel.get_bone_global_pose(_ih)).origin, " pec ", g.player.camera.global_transform.affine_inverse() * (g.brazos.skel.global_transform * g.brazos.skel.get_bone_global_pose(_ip)).origin, " izq ", g.brazos.ap_izq.is_playing(), " ", g.brazos.ap_izq.current_animation, " cam_esc ", g.player.camera.global_transform.basis.get_scale())
		if b._escopeta:
			var o: Node3D = b._escopeta.get_child(0).get_child(0)
			var _ihr: int = b.skel.find_bone(b._hueso("Hand_R"))
			print("ESCOPETA vis ", b._escopeta.is_visible_in_tree(), " pos ", ci * o.global_position, " z ", ci.basis * b._escopeta.global_transform.basis.z.normalized(), " esc ", o.global_transform.basis.get_scale(), " mano_r ", ci * (b.skel.global_transform * b.skel.get_bone_global_pose(_ihr)).origin, " peso_r ", b.mano_r.peso, " palma_a ", ci * b.mano_l.palma_a)
		print("FOTO ", a, " pegada ", b.pegada, " esc ", b._escala, " lente ", b.lente(), " linterna ", ci * b.linterna.global_position, " vis ", b.linterna.is_visible_in_tree(), " largo_mano ", b.mano_l.largo_mano, " raiz ", b.raiz.position, " anim ", b.ap.current_animation, " una_vez ", b._una_vez, " oculto ", b._oculta_r.oculto)
	get_tree().quit()
