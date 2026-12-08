extends Node
## Fotos de muebles abiertos con ZarekRegistro.abrir: REG_FOTOS="treasure_chest,GothicCabinet_01" (el primero de
## cada modelo, o el más cercano a REG_CERCA="x,y,z"). Salida en /tmp/pf/reg_<modelo>.png
func _ready() -> void:
	var g: ZarekJuego = load("res://zarek/zarek.tscn").instantiate()
	g.set_meta("diag", true)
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
	for i in 40:
		await get_tree().physics_frame
	var m: ZarekMansion = g.mansion
	g.elena.visible = false
	for l in g.find_children("*", "Light3D", true, false):
		(l as Light3D).shadow_enabled = false
	for cl in g.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	var cam := Camera3D.new()
	m.add_child(cam)
	cam.fov = 60
	cam.far = 14.0
	var luz := OmniLight3D.new()
	luz.omni_range = 6.0
	luz.light_energy = 2.5
	m.add_child(luz)
	DirAccess.make_dir_recursive_absolute("/tmp/pf")
	var cerca := Vector3.INF
	if OS.get_environment("REG_CERCA") != "":
		var c := OS.get_environment("REG_CERCA").split(",")
		cerca = Vector3(float(c[0]), float(c[1]), float(c[2]))
	for nombre in OS.get_environment("REG_FOTOS").split(",", false):
		var elegido: Dictionary = {}
		var bd := INF
		for x in g.muebles_reg:
			var n: Node3D = x.nodo
			if not is_instance_valid(n) or n.scene_file_path.get_file().get_basename() != nombre:
				continue
			var d := 0.0 if cerca == Vector3.INF else n.global_position.distance_to(cerca)
			if d < bd:
				bd = d
				elegido = x
		if elegido.is_empty():
			print("REGF no hay ", nombre)
			continue
		var nd: Node3D = elegido.nodo
		var ab := m._caja_mallas(nd)
		var centro := ab.get_center()
		# delante del mueble (su frente de verdad), un poco de lado y por encima
		var piezas := []
		for c in nd.find_children("*", "MeshInstance3D", true, false):
			if (c as MeshInstance3D).mesh != null:
				piezas.append(c)
		var fr: Array = ZarekRegistro._frente(m, nd, piezas[0], ZarekRegistro.sabana_de(nd), Vector3.ZERO)
		var frente: Vector3 = fr[0]
		var dist := 1.3 + maxf(ab.size.x, ab.size.z) * 0.5
		var ojo := centro + frente * dist + Vector3(0, 0.7, 0) + Vector3.UP.cross(frente) * 0.5
		cam.global_position = ojo
		cam.look_at(centro, Vector3.UP)
		cam.make_current()
		luz.global_position = ojo + Vector3(0, 0.4, 0)
		if OS.get_environment("REG_ANTES") != "":
			RenderingServer.render_loop_enabled = true
			for f in 4:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/pf/reg_%s_antes.png" % nombre)
			RenderingServer.render_loop_enabled = false
		var que := ZarekRegistro.abrir(m, elegido, ojo)
		for i in 60:
			await get_tree().physics_frame
		for c in nd.find_children("*", "MeshInstance3D", true, false):
			if c.has_meta("abierto"):
				var mi := c as MeshInstance3D
				print("REGF   pieza ", mi.name, " caja ", mi.global_transform * mi.mesh.get_aabb(), " padre ", mi.get_parent().name, " giro ", (mi.get_parent() as Node3D).basis.get_euler())
		for c in nd.find_children("*", "MeshInstance3D", true, false):
			var nm := String(c.name).to_lower()
			if "door" in nm or "drawer" in nm or "lid" in nm:
				print("REGF   parte ", c.name, " ", (c as MeshInstance3D).global_transform * (c as MeshInstance3D).mesh.get_aabb())
		RenderingServer.render_loop_enabled = true
		for f in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/pf/reg_%s.png" % nombre)
		RenderingServer.render_loop_enabled = false
		print("REGF ", nombre, " → ", que, " en ", nd.global_position)
	print("REGF OK")
	get_tree().quit()
