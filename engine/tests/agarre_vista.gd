extends Node
## Fotos de Sofía cogiendo cosas con la mano de verdad (en el juego, dentro de la casa).
## AGARRE="nombre_modelo,altura;…" (altura del objeto sobre el suelo) → /tmp/agarre_<n>_<k>.png
func _ready() -> void:
	var g: ZarekJuego = load("res://zarek/zarek.tscn").instantiate()
	g.autotest = true
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or g.player == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for k in 30:
		await get_tree().process_frame
	g.autotest = false   # que _a_la_mano use los brazos
	var m := g.mansion
	var r := m._sala_por_nombre("Biblioteca")
	var rc: Rect2 = r.rect
	var p0 := Vector3(rc.get_center().x, float(r.y), rc.get_center().y)
	var nav := NavigationServer3D.map_get_closest_point(m.get_world_3d().navigation_map, p0)
	g.player.global_position = nav + Vector3(0, 0.05, 0)
	g.player.set_look(0.0, -0.2)
	g.elena.set_state(ZarekElena.S.DORMANT, 999.0)
	var casos := OS.get_environment("AGARRE").split(";", false)
	if casos.is_empty():
		casos = PackedStringArray(["s_llave_coche,0.0", "s_gasolina,0.0", "s_pilas,0.75", "s_cuerda,0.0"])
	for n in casos.size():
		var c := casos[n].split(",")
		g.player.set_look(0.0, -0.2)
		await get_tree().create_timer(0.4).timeout
		var obj := Node3D.new()
		m.add_child(obj)
		var fw := -g.player.global_basis.z
		obj.global_position = g.player.global_position + fw * 0.85 + Vector3(0, float(c[1]), 0)
		if m.objeto_real(c[0], obj, Vector3.ZERO, 0.6) == null:
			var bx := MeshInstance3D.new()
			bx.mesh = BoxMesh.new()
			(bx.mesh as BoxMesh).size = Vector3(0.1, 0.05, 0.25)
			obj.add_child(bx)
		g._a_la_mano(obj)
		for k in 4:
			await get_tree().create_timer([0.5, 0.35, 0.3, 0.25][k]).timeout
			for f in 2:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/agarre_%d_%d.png" % [n, k])
		await get_tree().create_timer(0.4).timeout
		print("AGARRE ", casos[n])
	get_tree().quit()
