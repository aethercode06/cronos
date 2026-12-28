extends Node3D
## Banco de las manos, sin casa (segundos): cada postura de los gestos cogiendo una bola, un palo o apoyada en una tabla. MB_FOTOS=carpeta
## MB="postura,modo,x,y,z[,ex,ey,ez];…" (en metros, desde los ojos: x derecha, y arriba, z hacia atrás). El eje, el del palo o la cara de la tabla.
func _ready() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 84.0
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.near = 0.03
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.12, 0.13, 0.14)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.7
	we.environment = e
	add_child(we)
	var ev := GwEvanBrazos.new()
	cam.add_child(ev)
	await get_tree().process_frame
	for l in ev.luces:
		(l as Light3D).light_energy = 1.3
	var dir := OS.get_environment("MB_FOTOS")
	var n := 0
	for q in OS.get_environment("MB").split(";", false):
		var a := q.split(",")
		var p := cam.to_global(Vector3(float(a[2]), float(a[3]), float(a[4])))
		var ej := Vector3.ZERO
		if a.size() > 7:
			ej = Vector3(float(a[5]), float(a[6]), float(a[7])).normalized()
		var mi := MeshInstance3D.new()
		var cy: Mesh
		if ej != Vector3.ZERO and a[1] != "palma":
			cy = CylinderMesh.new()
			cy.top_radius = 0.012
			cy.bottom_radius = 0.012
			cy.height = 0.35
		elif a[1] == "palma":
			cy = BoxMesh.new()
			cy.size = Vector3(0.3, 0.01, 0.3)
		else:
			cy = SphereMesh.new()
			cy.radius = 0.006
			cy.height = 0.012
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.7, 0.3, 0.1)
		cy.material = m
		mi.mesh = cy
		add_child(mi)
		mi.global_position = p
		if ej != Vector3.ZERO:
			mi.global_basis = Basis(Quaternion(Vector3.UP, ej))
			if a[1] == "palma":
				mi.global_position -= ej * 0.005
		ev.ajuste.modo = {"Right": a[1], "Left": a[1]}
		ev.ajuste.codo = 0.95
		ev.ajuste._fi = {}
		var iz := float(a[8]) if a.size() > 8 else 0.0            # la izquierda, en el mismo palo a tantos metros
		ev.anim.play(a[0] if iz != 0.0 else "quieto")
		ev.anim_d.play(a[0])
		for i in 14:
			ev.a_punto("Right", p, 1.0, ej)
			if iz != 0.0:
				ev.a_punto("Left", p + ej * iz, 1.0, ej)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%02d_%s_%s.jpg" % [dir, n, a[0], a[1]], 0.9)
		mi.queue_free()
		n += 1
	get_tree().quit()
