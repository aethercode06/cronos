extends Node
## ¿Las normales de las mallas (fusionadas o no) dentro de una caja miran hacia donde mira su cara?
## NORM_CAJA="x0,y0,z0,x1,y1,z1". Imprime por malla: triángulos, cuántos tienen la normal al revés y un ejemplo.
func _ready() -> void:
	var g: ZarekJuego = load("res://zarek/zarek.tscn").instantiate()
	g.set_meta("diag", true)
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().process_frame
	for k in 30:
		await get_tree().physics_frame
	var v := OS.get_environment("NORM_CAJA").split(",")
	var caja := AABB(Vector3(float(v[0]), float(v[1]), float(v[2])), Vector3(float(v[3]) - float(v[0]), float(v[4]) - float(v[1]), float(v[5]) - float(v[2])))
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var ab := m.global_transform * m.get_aabb()
		if not ab.intersects(caja):
			continue
		for s in m.mesh.get_surface_count():
			if m.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arr := m.mesh.surface_get_arrays(s)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns = arr[Mesh.ARRAY_NORMAL]
			var ix = arr[Mesh.ARRAY_INDEX]
			var tiene_n: bool = ns != null and (ns as PackedVector3Array).size() == vs.size()
			var nidx: int = (ix as PackedInt32Array).size() if ix != null else vs.size()
			var tri := 0
			var reves := 0
			var sin_largo := 0
			var ejemplo := ""
			var i := 0
			while i + 2 < nidx:
				var ia: int = (ix as PackedInt32Array)[i] if ix != null else i
				var ib: int = (ix as PackedInt32Array)[i + 1] if ix != null else i + 1
				var ic: int = (ix as PackedInt32Array)[i + 2] if ix != null else i + 2
				i += 3
				var a := m.global_transform * vs[ia]
				var b := m.global_transform * vs[ib]
				var c := m.global_transform * vs[ic]
				var cen := (a + b + c) / 3.0
				if not caja.has_point(cen):
					continue
				tri += 1
				# Godot: cara delantera = horario visto de frente → normal geométrica = −(b−a)×(c−a)
				var geo := -((b - a).cross(c - a))
				if geo.length() < 1e-9:
					continue
				geo = geo.normalized()
				if not tiene_n:
					continue
				var nv: Vector3 = (m.global_transform.basis * ((ns as PackedVector3Array)[ia] + (ns as PackedVector3Array)[ib] + (ns as PackedVector3Array)[ic]))
				if nv.length() < 1e-6:
					sin_largo += 1
					continue
				if nv.normalized().dot(geo) < -0.2:
					reves += 1
					if ejemplo == "":
						ejemplo = "centro %s geo %s normal %s" % [cen.snapped(Vector3(0.01, 0.01, 0.01)), geo.snapped(Vector3(0.01, 0.01, 0.01)), nv.normalized().snapped(Vector3(0.01, 0.01, 0.01))]
			if tri > 0:
				var mat = m.material_override if m.material_override else m.get_active_material(s)
				var tex := ""
				if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture:
					tex = (mat as StandardMaterial3D).albedo_texture.resource_path.get_base_dir().get_file()
				print("NORM ", m.name, " sup ", s, " tex ", tex, " normales ", tiene_n, " tri ", tri, " al revés ", reves, " sin largo ", sin_largo, " ", ejemplo)
	get_tree().quit()
