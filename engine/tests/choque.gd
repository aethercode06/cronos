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
	if OS.get_environment("FANTASMAS") != "":
		# cuerpos de choque de modelos que no se ven (el modelo se quitó o está oculto): paredes invisibles
		var n := 0
		for sb in m.find_children("*", "StaticBody3D", true, false):
			var pa := sb.get_parent() as Node3D
			if pa == null or pa.scene_file_path == "":
				continue
			var se_ve := pa.is_visible_in_tree()
			var mallas := 0
			for mi in pa.find_children("*", "MeshInstance3D", true, false):
				if (mi as MeshInstance3D).is_visible_in_tree():
					mallas += 1
			if not se_ve or mallas == 0:
				n += 1
				print("FANTASMA ", pa.name, " ", pa.scene_file_path.get_file(), " en ", (sb as Node3D).global_position, " visible ", se_ve, " mallas ", mallas, " metas ", pa.get_meta_list())
		print("FANTASMAS ", n)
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
			if pa is Node3D:
				var cad := ""
				var nn: Node = pa
				for k in 4:
					if nn == null:
						break
					cad += "/" + String(nn.name)
					nn = nn.get_parent()
				desc += " [padre en %s visible %s escala %s cadena %s top %s]" % [str((pa as Node3D).global_position), str((pa as Node3D).is_visible_in_tree()), str((pa as Node3D).scale), cad, str((o as Node3D).top_level if o is Node3D else "")]
				for c in (o as Node).get_children():
					if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
						desc += " caja %s en %s" % [str(((c as CollisionShape3D).shape as BoxShape3D).size), str((c as CollisionShape3D).global_position)]
			nombres.append(desc)
		print("CHOQUE ", p, " -> ", nombres)
	get_tree().quit()
