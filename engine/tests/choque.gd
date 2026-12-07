extends Node
## Qué choca en unos puntos: CHOQUE="x,y,z;..." (esfera de 0,35 m)
func _ready() -> void:
	var g: ZarekJuego = load("res://zarek/zarek.tscn").instantiate()
	g.autotest = true
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or g.player == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for k in 10:
		await get_tree().physics_frame
	var m := g.mansion
	var space := m.get_world_3d().direct_space_state
	var sph := SphereShape3D.new()
	sph.radius = float(OS.get_environment("CHOQUE_R")) if OS.get_environment("CHOQUE_R") != "" else 0.35
	for t in OS.get_environment("CHOQUE").split(";", false):
		var v := t.split(",")
		var p := Vector3(float(v[0]), float(v[1]), float(v[2]))
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sph
		q.transform = Transform3D(Basis(), p)
		q.collision_mask = 1
		var res := space.intersect_shape(q, 16)
		var nombres: Array = []
		for r in res:
			var o: Node = r.collider
			var n3 := o as Node3D
			var desc := "%s@%s" % [o.name, str(n3.global_position) if n3 else "?"]
			var pa := o.get_parent()
			if pa:
				desc += " padre " + String(pa.name) + (" " + pa.scene_file_path.get_file() if pa.scene_file_path != "" else "")
				if pa.get_parent() and pa.get_parent().scene_file_path != "":
					desc += " " + pa.get_parent().scene_file_path.get_file()
			nombres.append(desc)
		print("CHOQUE ", p, " -> ", nombres)
	get_tree().quit()
