extends Node
## Qué mallas hay dentro de una caja del mundo: CAJA="x0,y0,z0,x1,y1,z1" (con su padre y quién lo puso: VER_QUIEN=1).
func _ready() -> void:
	var g: ZarekJuego = load("res://zarek/zarek.tscn").instantiate()
	g.set_meta("diag", true)
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().process_frame
	for k in 30:
		await get_tree().physics_frame
	var v := OS.get_environment("CAJA").split(",")
	var caja := AABB(Vector3(float(v[0]), float(v[1]), float(v[2])), Vector3(float(v[3]) - float(v[0]), float(v[4]) - float(v[1]), float(v[5]) - float(v[2])))
	for mi in g.find_children("*", "GeometryInstance3D", true, false):
		var gi := mi as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var ab := gi.global_transform * gi.get_aabb()
		if not ab.intersects(caja):
			continue
		if ab.size.length() > 8.0:
			# (mallas fusionadas: se mira si algún vértice cae dentro de la caja)
			if not (gi is MeshInstance3D) or (gi as MeshInstance3D).mesh == null:
				continue
			var me := (gi as MeshInstance3D).mesh
			var dentro := 0
			for si in me.get_surface_count():
				var vs: PackedVector3Array = me.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
				for vv in vs:
					if caja.has_point(gi.global_transform * vv):
						dentro += 1
			if dentro == 0:
				continue
			var mt = (gi as MeshInstance3D).material_override
			if mt == null and me.get_surface_count() > 0:
				mt = me.surface_get_material(0)
			var tx := ""
			if mt is StandardMaterial3D and (mt as StandardMaterial3D).albedo_texture:
				tx = (mt as StandardMaterial3D).albedo_texture.resource_path.get_file()
			print("CAJA_FUSIONADA ", gi.name, " vértices dentro ", dentro, " tex ", tx, " color ", (mt as StandardMaterial3D).albedo_color if mt is StandardMaterial3D else "?")
			continue
		var cad := ""
		var q: Node = gi
		for k in 5:
			if q == null:
				break
			cad += String(q.name) + ("[%s]" % (q as Node).scene_file_path.get_file() if (q as Node).scene_file_path != "" else "") + " < "
			q = q.get_parent()
		var quien := ""
		q = gi
		while q and quien == "":
			quien = String(q.get_meta("quien", ""))
			q = q.get_parent()
		print("CAJA ", gi.get_class(), " centro ", ab.get_center().snapped(Vector3.ONE * 0.01), " tam ", ab.size.snapped(Vector3.ONE * 0.01), " ", cad, " quien ", quien)
	get_tree().quit()
