extends Node
## Repite la prueba de la captura (Damián a 4 m del recibidor) e imprime cada 0,3 s dónde está, su estado y su ruta.
func _ready() -> void:
	var g: ZarekJuego = load("res://zarek/zarek.tscn").instantiate()
	g.autotest = true
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or g.player == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for k in 30:
		await get_tree().physics_frame
	var m := g.mansion
	var inside := g.respawn_pos
	g.player.global_position = inside
	await get_tree().create_timer(0.3).timeout
	g.elena.timer = 0.0
	await get_tree().create_timer(1.0).timeout
	for lp in m.lamps:
		m.set_lamp(lp, false)
	g.defensa.set_meta("sin_manos", true)
	var desp := Vector3(0, 0, -4.0)
	if OS.get_environment("DESP") != "":
		var c := OS.get_environment("DESP").split(",")
		desp = Vector3(float(c[0]), float(c[1]), float(c[2]))
	g.player.global_position = inside
	g.elena.global_position = inside + desp
	g.elena.set_state(ZarekElena.S.CHASE)
	var lives0 := g.lives
	var t := 0.0
	while t < 9.0:
		await get_tree().create_timer(0.3).timeout
		t += 0.3
		var e := g.elena
		var pth := ""
		for k in mini(e.path.size(), 4):
			pth += str((e.path[k] as Vector3).snapped(Vector3(0.1, 0.1, 0.1))) + " "
		print("CAZA t=%.1f pos=%s estado=%s dist=%.2f vidas=%d saliendo=%s puerta=%s ruta=%s sala=%s" % [t, e.global_position.snapped(Vector3(0.01, 0.01, 0.01)), e.state_name(), e.global_position.distance_to(g.player.global_position), g.lives, e.saliendo, str(not e._puerta.is_empty()), pth, m.room_name(e.global_position + Vector3(0, 0.5, 0))])
		if g.lives != lives0:
			print("CAZA atrapada en t=", t)
			break
	# lo que hay entre los dos
	var sp := m.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(g.elena.global_position + Vector3(0, 1.0, 0), g.player.global_position + Vector3(0, 1.0, 0))
	q.collision_mask = 0xFFFF
	q.exclude = [g.player.get_rid()]
	var h := sp.intersect_ray(q)
	if not h.is_empty():
		var co: Node = h.collider
		print("CAZA entre los dos: ", co.name, " ", co.get_parent().name if co.get_parent() else "", " en ", (h.position as Vector3).snapped(Vector3(0.01, 0.01, 0.01)))
	get_tree().quit()
