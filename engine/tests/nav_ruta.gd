extends Node
## Rutas de la navegación entre pares de puntos: PARES="x,y,z>x,y,z;..."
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
	var map := m.get_world_3d().navigation_map
	for par in OS.get_environment("PARES").split(";", false):
		var ab := par.split(">")
		var v := []
		for t in ab:
			if t == "INICIO":
				v.append(g.respawn_pos)
				continue
			var c := t.split(",")
			v.append(Vector3(float(c[0]), float(c[1]), float(c[2])))
		var pa := NavigationServer3D.map_get_closest_point(map, v[0])
		var pb := NavigationServer3D.map_get_closest_point(map, v[1])
		var r := NavigationServer3D.map_get_path(map, pa, pb, true)
		var txt := ""
		for q in r:
			txt += str(q.snapped(Vector3(0.1, 0.1, 0.1))) + " "
		print("RUTA %s -> %s | cerca %s %s | %s" % [v[0], v[1], pa.snapped(Vector3(0.1,0.1,0.1)), pb.snapped(Vector3(0.1,0.1,0.1)), txt])
	if OS.get_environment("MATS") != "":
		for mi in g.elena.find_children("*", "MeshInstance3D", true, false):
			var me := (mi as MeshInstance3D).mesh
			if me == null:
				continue
			for si in me.get_surface_count():
				var mt := me.surface_get_material(si)
				if mt is BaseMaterial3D:
					print("MAT %s %s transp=%d ruta=%s nombre=%s" % [mi.name, si, (mt as BaseMaterial3D).transparency, mt.resource_path, mt.resource_name])
	var space := m.get_world_3d().direct_space_state
	for t in OS.get_environment("QUE").split(";", false):
		var c := t.split(",")
		var p := Vector3(float(c[0]), float(c[1]), float(c[2]))
		var q := PhysicsShapeQueryParameters3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(1.2, 1.0, 1.2)
		q.shape = bx
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.7, 0))
		q.collision_mask = 1
		var txt := ""
		for hit in space.intersect_shape(q, 16):
			var o: Node = hit.collider
			var nombre := ""
			var q0: Node = o
			for k in 5:
				if q0 == null:
					break
				if q0.scene_file_path != "":
					nombre = q0.scene_file_path.get_file()
					break
				if q0.get_script() != null:
					nombre = str(q0.get_script().resource_path.get_file()) + ":" + String(q0.name)
					break
				q0 = q0.get_parent()
			nombre += " [" + String(o.get_parent().name) + "/" + String(o.name) + " metas " + str(o.get_meta_list()) + str(o.get_parent().get_meta_list()) + "]"
			var sh = (o as CollisionObject3D).shape_owner_get_shape(0, 0) if (o as CollisionObject3D).get_shape_owners().size() > 0 else null
			if sh is BoxShape3D:
				nombre += " forma" + str((sh as BoxShape3D).size)
			var mi0 := o.get_parent() as MeshInstance3D
			if mi0 and mi0.mesh:
				nombre += " malla" + str(mi0.mesh.get_aabb().size) + " rot" + str(mi0.global_rotation)
			if nombre == "":
				var mi := o.get_parent() as MeshInstance3D
				nombre = "caja " + (str(mi.mesh.get_aabb().size) if mi and mi.mesh else String(o.get_parent().name))
			txt += "%s@(%.1f,%.1f,%.1f)  " % [nombre, (o as Node3D).global_position.x, (o as Node3D).global_position.y, (o as Node3D).global_position.z]
		print("QUE ", p, ": ", txt)
	get_tree().quit()
