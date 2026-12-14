extends Node
## ¿A qué altura queda el techo de cada sala y a qué altura sus manchas? TECHO_SALA="Estudio del padre"
var g: ZarekJuego
func _ready() -> void:
	g = load("res://zarek/zarek.tscn").instantiate()
	g.set_meta("diag", true)
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().process_frame
	var m: ZarekMansion = g.mansion
	var sala := OS.get_environment("TECHO_SALA")
	var rect := Rect2()
	var y0 := 0.0
	for r in m.rooms:
		if String(r.name) == sala:
			rect = r.rect
			y0 = float(r.y)
	print("TECHO sala ", sala, " ", rect, " y ", y0)
	var c := rect.get_center()
	var desde := Vector3(c.x, y0 + 2.0, c.y)
	# rayo de dibujo: la malla más baja que tapa el centro de la sala por encima de 2 m
	for mi in m.get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var gi := mi as MeshInstance3D
		if gi.mesh == null or not gi.is_visible_in_tree():
			continue
		var ab := gi.global_transform * gi.get_aabb()
		if ab.position.y > y0 + 4.5 or ab.end.y < y0 + 3.5:
			continue
		if not Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z).grow(0.01).has_point(Vector2(c.x, c.y)):
			continue
		var tex := ""
		var mt = gi.material_override
		if mt == null and gi.mesh.get_surface_count() > 0:
			mt = gi.get_active_material(0)
		if mt is StandardMaterial3D and (mt as StandardMaterial3D).albedo_texture:
			tex = (mt as StandardMaterial3D).albedo_texture.resource_path.get_file()
		var caras := 0
		var y_min := 99.0
		var y_max := -99.0
		for s in gi.mesh.get_surface_count():
			var arr := gi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for v in vs:
				var w := gi.global_transform * v
				if absf(w.x - c.x) < 0.6 and absf(w.z - c.y) < 0.6:
					caras += 1
					y_min = minf(y_min, w.y)
					y_max = maxf(y_max, w.y)
		print("TECHO malla ", gi.name, " tex=", tex, " aabb y ", snappedf(ab.position.y, 0.001), "..", snappedf(ab.end.y, 0.001), " vertices cerca ", caras, " y ", snappedf(y_min, 0.001), "..", snappedf(y_max, 0.001))
	# triángulos que tapan el centro de la sala entre 3,5 y 4,5 m (lo que se ve al mirar arriba)
	var punto := Vector2(c.x + 0.37, c.y + 0.23)
	for mi in m.get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var gi := mi as MeshInstance3D
		if gi.mesh == null or not gi.is_visible_in_tree():
			continue
		var ab := gi.global_transform * gi.get_aabb()
		if ab.position.y > y0 + 4.5 or ab.end.y < y0 + 3.5 or not Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z).grow(0.01).has_point(punto):
			continue
		for s in gi.mesh.get_surface_count():
			if gi.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arr := gi.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var n := ix.size() if ix.size() > 0 else vs.size()
			var mt = gi.get_active_material(s)
			var tex := ""
			if mt is StandardMaterial3D and (mt as StandardMaterial3D).albedo_texture:
				tex = (mt as StandardMaterial3D).albedo_texture.resource_path.get_base_dir().get_file() + "/" + (mt as StandardMaterial3D).albedo_texture.resource_path.get_file()
			var i := 0
			while i + 2 < n:
				var a := gi.global_transform * vs[ix[i] if ix.size() > 0 else i]
				var b := gi.global_transform * vs[ix[i + 1] if ix.size() > 0 else i + 1]
				var d := gi.global_transform * vs[ix[i + 2] if ix.size() > 0 else i + 2]
				i += 3
				if a.y < y0 + 3.5 or a.y > y0 + 4.5:
					continue
				if Geometry2D.point_is_inside_triangle(punto, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(d.x, d.z)):
					var nn := (b - a).cross(d - a).normalized()
					print("TECHO tri ", gi.name, " tex=", tex, " y ", snappedf((a.y + b.y + d.y) / 3.0, 0.001), " normal ", nn.snapped(Vector3(0.01, 0.01, 0.01)))
	for mi in m.get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var gi := mi as MeshInstance3D
		if gi.mesh is QuadMesh and rect.has_point(Vector2(gi.global_position.x, gi.global_position.z)) and gi.global_position.y > y0 + 3.0:
			var mt := gi.material_override as StandardMaterial3D
			print("TECHO calco ", mt.albedo_texture.resource_path.get_file() if mt and mt.albedo_texture else "?", " y ", snappedf(gi.global_position.y, 0.001), " normal ", gi.global_transform.basis.z)
	get_tree().quit()
