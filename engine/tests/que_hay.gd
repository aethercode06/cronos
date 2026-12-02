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
	for k in 30:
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
		if not rect.has_point(Vector2(p.x, p.z)) or absf(p.y - m.lvl_y(nivel)) > 3.0:
			continue
		if nd.scene_file_path != "":
			print("QUE modelo ", nd.scene_file_path.get_file(), " ", p)
		elif nd is MultiMeshInstance3D:
			print("QUE multimalla ", nd.name, " ", (nd as MultiMeshInstance3D).multimesh.instance_count)
	for mm in m.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := mm as MultiMeshInstance3D
		for i in mmi.multimesh.instance_count:
			var o: Vector3 = mmi.global_transform * mmi.multimesh.get_instance_transform(i).origin
			if rect.has_point(Vector2(o.x, o.z)) and absf(o.y - m.lvl_y(nivel)) < 3.0:
				print("QUE instancia ", mmi.multimesh.mesh.resource_name if mmi.multimesh.mesh else "?", " ", o)
	get_tree().quit()
