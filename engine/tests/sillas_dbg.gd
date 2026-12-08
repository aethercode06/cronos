extends Node
## Sillas, taburetes, sofás y bancos que no tocan el suelo (ni otro mueble) tras unos segundos de física.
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
	g._explorar()
	while g.state != "juego":
		g._saltar_intro = true
		await get_tree().physics_frame
	for i in 600:
		await get_tree().physics_frame
	var m: ZarekMansion = g.mansion
	var esp := m.get_world_3d().direct_space_state
	var n := 0
	for c in m.find_children("*", "Node3D", true, false):
		var nd := c as Node3D
		if nd.scene_file_path == "":
			continue
		var nom := nd.scene_file_path.get_file().get_basename().to_lower()
		if not (nom.contains("chair") or nom.contains("stool") or nom.contains("sofa") or nom.contains("bench") or nom.contains("silla") or nom.contains("armchair")):
			continue
		var ab := m._caja_mallas(nd)
		if ab.size == Vector3.ZERO:
			continue
		var ex: Array[RID] = []
		for co in nd.find_children("*", "CollisionObject3D", true, false):
			ex.append((co as CollisionObject3D).get_rid())
		if nd.get_parent() is RigidBody3D:
			ex.append((nd.get_parent() as RigidBody3D).get_rid())
		var peor := 0.0
		var hay_suelo := 0
		for off in [Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7), Vector2(0.7, 0.7), Vector2(0.5, 0.5)]:
			var p := Vector3(ab.position.x + ab.size.x * off.x, ab.position.y + 0.05, ab.position.z + ab.size.z * off.y)
			var q := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 3.0, 0))
			q.exclude = ex
			q.collision_mask = 1 | 8
			var h := esp.intersect_ray(q)
			if h.is_empty():
				continue
			hay_suelo += 1
			var gap := ab.position.y - (h.position as Vector3).y
			peor = maxf(peor, gap) if hay_suelo == 1 else minf(peor, gap)
		if hay_suelo > 0 and peor > 0.06:
			n += 1
			print("SILLA_AIRE %s %.2f m @%s sala %s padre %s rb %s congelada %s quien %s" % [nom, peor, str(ab.get_center().snapped(Vector3.ONE * 0.1)),
				m.room_name(ab.get_center()), nd.get_parent().name, nd.get_parent() is RigidBody3D,
				(nd.get_parent() as RigidBody3D).freeze if nd.get_parent() is RigidBody3D else false, nd.get_meta("quien", "")])
	print("SILLAS_AIRE ", n)
	get_tree().quit()
