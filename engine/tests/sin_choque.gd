extends Node
## Muebles de pie dentro de la casa que no tienen choque (se atraviesan): nombre, sala, tamaño.
## godot --headless --path . --fixed-fps 60 res://tests/sin_choque.tscn   (ZAREK_SEMILLA para otra casa)
func _ready() -> void:
	var g: ZarekJuego = load("res://zarek/zarek.tscn").instantiate()
	g.autotest = true
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or g.player == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for k in 20:
		await get_tree().physics_frame
	var m := g.mansion
	var por_nombre := {}
	var n_sin := 0
	var n_con := 0
	var n_fis := 0
	for e in m._raices_glb(true):
		var n: Node3D = e[0]
		var ab: AABB = e[1]
		var nombre: String = e[2]
		var pl := ZarekMansion.planta_de(ab.position.y + 0.05)
		var suelo := m.lvl_y(pl)
		if ab.position.y > suelo + 0.35 or ab.size.y < 0.3 or ab.size.x * ab.size.z < 0.06:
			continue
		if n.get_parent() is RigidBody3D:
			n_fis += 1
			continue
		if n.find_children("*", "CollisionObject3D", true, false).size() > 0:
			n_con += 1
			continue
		n_sin += 1
		var a: Array = por_nombre.get(nombre, [0, Vector3.ZERO, ""])
		a[0] += 1
		a[1] = ab.size
		a[2] = m.room_name(ab.get_center())
		por_nombre[nombre] = a
	print("SINCHOQUE con choque %d, con física %d, SIN choque %d" % [n_con, n_fis, n_sin])
	var kk := por_nombre.keys()
	kk.sort_custom(func(x, y): return por_nombre[x][0] > por_nombre[y][0])
	for k in kk:
		print("SINCHOQUE %3d  %-40s %s  (%s)" % [por_nombre[k][0], k, str((por_nombre[k][1] as Vector3).snapped(Vector3.ONE * 0.01)), por_nombre[k][2]])
	get_tree().quit()
