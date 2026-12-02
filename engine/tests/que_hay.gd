extends Node
## Lista lo que hay dentro de una sala (modelos, mallas múltiples) con su posición: QUE_SALA="Torre" QUE_NIVEL=0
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
	g._jugar(1)
	while g.state == "intro":
		g._saltar_intro = true
		await get_tree().physics_frame
	for k in 60:
		await get_tree().physics_frame
	var m: ZarekMansion = g.mansion
	var nivel := int(OS.get_environment("QUE_NIVEL")) if OS.get_environment("QUE_NIVEL") != "" else 0
	var rect := Rect2()
	for r in m.rooms:
		if String(r.name) == OS.get_environment("QUE_SALA") and int(r.level) == nivel:
			rect = r.rect
	print("QUE sala ", rect)
	for n in m.find_children("*", "Node3D", true, false):
		var nd := n as Node3D
		var p := nd.global_position
		if not rect.grow(float(OS.get_environment("QUE_MARGEN")) if OS.get_environment("QUE_MARGEN") != "" else 0.0).has_point(Vector2(p.x, p.z)) or absf(p.y - m.lvl_y(nivel)) > 3.0:
			continue
		if nd.scene_file_path != "":
			print("QUE modelo ", nd.scene_file_path.get_file(), " ", p)
		elif nd is MultiMeshInstance3D:
			print("QUE multimalla ", nd.name, " ", (nd as MultiMeshInstance3D).multimesh.instance_count)
	for mi in m.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := mi as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var ab := gi.global_transform * gi.get_aabb()
		var cc := ab.get_center()
		if ab.size.length() > 6.0 or not rect.has_point(Vector2(cc.x, cc.z)) or absf(cc.y - m.lvl_y(nivel) - 0.5) > 1.0:
			continue
		var tex := ""
		var mt = gi.material_override
		if mt == null and gi is MeshInstance3D and (gi as MeshInstance3D).mesh and (gi as MeshInstance3D).mesh.get_surface_count() > 0:
			mt = (gi as MeshInstance3D).get_active_material(0)
		if mt is StandardMaterial3D and (mt as StandardMaterial3D).albedo_texture:
			tex = (mt as StandardMaterial3D).albedo_texture.resource_path.get_file()
		print("QUE geo ", gi.get_class(), " ", gi.name, " tex=", tex, " centro ", cc, " tam ", ab.size, " padre ", gi.get_parent().name, " ", gi.get_parent().scene_file_path.get_file())
	if OS.get_environment("QUE_PUNTO") != "":
		var v := OS.get_environment("QUE_PUNTO").split(",")
		var pt := Vector3(float(v[0]), float(v[1]), float(v[2]))
		for mm in m.get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi2 := mm as MultiMeshInstance3D
			for i in mmi2.multimesh.instance_count:
				var ti := mmi2.global_transform * mmi2.multimesh.get_instance_transform(i)
				if ti.origin.distance_to(pt) < 4.0:
					print("QUE cerca ", mmi2.get_path(), " ", mmi2.multimesh.mesh.resource_name if mmi2.multimesh.mesh else "?", " origen ", ti.origin, " escala ", ti.basis.get_scale(), " aabb ", mmi2.multimesh.mesh.get_aabb() if mmi2.multimesh.mesh else AABB())
	for mm in m.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := mm as MultiMeshInstance3D
		var mab := mmi.multimesh.mesh.get_aabb() if mmi.multimesh.mesh else AABB()
		for i in mmi.multimesh.instance_count:
			var ti := mmi.global_transform * mmi.multimesh.get_instance_transform(i)
			var ab := ti * mab
			var r2 := Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z)
			if r2.intersects(rect) and ab.position.y < m.lvl_y(nivel) + 2.5 and ab.end.y > m.lvl_y(nivel):
				print("QUE toca ", mmi.name, " ", mmi.multimesh.mesh.resource_name if mmi.multimesh.mesh else "?", " origen ", ti.origin, " caja ", ab)
			var o: Vector3 = ti.origin
			if rect.grow(float(OS.get_environment("QUE_MARGEN")) if OS.get_environment("QUE_MARGEN") != "" else 0.0).has_point(Vector2(o.x, o.z)) and absf(o.y - m.lvl_y(nivel)) < 3.0:
				print("QUE instancia ", mmi.multimesh.mesh.resource_name if mmi.multimesh.mesh else "?", " ", o)
	get_tree().quit()
