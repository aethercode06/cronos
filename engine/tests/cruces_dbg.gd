extends Node
## Qué hay en unos puntos (para ver por qué dos cosas se cruzan): CRUCES_PUNTOS="x,y,z;x,y,z" [CRUCES_R=1.2]
## Por cada modelo suelto cerca: nombre, caja, si cuenta como fijo y por qué, quién es su padre; escondites y
## chimeneas cercanos, y la sala.
var g: ZarekJuego
func _ready() -> void:
	g = load("res://zarek/zarek.tscn").instantiate()
	g.set_meta("diag", true)
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or g.player == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().process_frame
	for k in 120:
		await get_tree().physics_frame
	var m: ZarekMansion = g.mansion
	var radio := float(OS.get_environment("CRUCES_R")) if OS.get_environment("CRUCES_R") != "" else 1.2
	var raices := m._raices_glb(true)
	for txt in OS.get_environment("CRUCES_PUNTOS").split(";", false):
		var v := txt.split(",")
		var p := Vector3(float(v[0]), float(v[1]), float(v[2]))
		var id := m.room_at(p)
		print("CRU === punto ", p, " sala ", (String(m.rooms[id].name) if id >= 0 else "-"), (" rect " + str(m.rooms[id].rect) if id >= 0 else ""))
		for e in raices:
			var ab: AABB = e[1]
			if ab.grow(radio).has_point(p):
				var n: Node3D = e[0]
				var por := ""
				for w in m.wardrobes:
					if (w.pos as Vector3).distance_to(n.global_position) < 0.9:
						por += " cerca_escondite(" + String(w.get("tipo", "armario")) + ")"
				var quien := String(n.get_meta("quien", "")) if n.has_meta("quien") else (String(n.get_child(0).get_meta("quien", "")) if n.get_child_count() > 0 and n.get_child(0).has_meta("quien") else "")
				print("CRU   ", e[2], " fijo=", e[3], por, " origen ", n.global_position, " caja ", ab, " padre ", n.get_parent().name, " es_escondite=", m._es_escondite(ab), " puesto por ", quien)
		for w in m.wardrobes:
			if (w.pos as Vector3).distance_to(p) < 3.0:
				print("CRU   escondite ", w.get("tipo", "armario"), " pos ", w.pos, " dentro ", w.inside)
		for c in m.chimeneas:
			if (c.pos as Vector3).distance_to(p) < 3.0:
				print("CRU   chimenea ", c.pos, " atrás ", c.back)
		for d in m.doors:
			if (d.pos as Vector3).distance_to(p) < 2.5:
				print("CRU   puerta ", d.pos, " arco=", d.get("arco", false), " abierta=", d.get("open", false), " ang=", d.get("ang", 0.0), " abre=", d.get("abre", 0.0))
				# ¿la hoja choca de verdad con algo? (su forma de choque contra lo demás)
				var cs = d.get("shape")
				if cs is CollisionShape3D and (cs as CollisionShape3D).shape:
					var q := PhysicsShapeQueryParameters3D.new()
					q.shape = (cs as CollisionShape3D).shape
					q.transform = (cs as CollisionShape3D).global_transform
					q.collision_mask = 1
					var ex: Array[RID] = []
					var cuerpo := (cs as CollisionShape3D).get_parent()
					if cuerpo is CollisionObject3D:
						ex.append((cuerpo as CollisionObject3D).get_rid())
					q.exclude = ex
					for h in m.get_world_3d().direct_space_state.intersect_shape(q, 8):
						var co: Object = h.collider
						var nm := ""
						if co is Node:
							var x: Node = co
							while x and nm == "":
								if x is Node3D and (x as Node3D).scene_file_path != "":
									nm = (x as Node3D).scene_file_path.get_file()
								x = x.get_parent()
							if nm == "":
								nm = String((co as Node).name)
						print("CRU     la hoja toca ", nm)
	var cem := m._zone("Cementerio familiar")
	print("CRU cementerio ", cem)
	for c in m.find_children("*", "Node3D", true, false):
		var n := c as Node3D
		var nm := n.scene_file_path.get_file().get_basename()
		if nm == "t_cripta" or nm == "t_verja_hierro":
			var ab := m._caja_mallas(n)
			if nm == "t_cripta" or absf(ab.get_center().x - cem.position.x) < 1.0:
				print("CRU   ", nm, " origen ", n.global_position, " giro ", n.global_rotation, " caja ", ab)
	get_tree().quit()
