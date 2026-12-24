extends Node
## Lista las mallas de GREYWOOD cuya caja contiene un punto (GW_PUNTO="x,y,z;x,y,z", GW_R = radio) y los choques que hay.
func _ready() -> void:
	var g: Node = load("res://greywood/greywood.tscn").instantiate()
	add_child(g)
	while g.get("_carga") != null and is_instance_valid(g.get("_carga")):
		await get_tree().process_frame
	for i in 60:
		await get_tree().process_frame
	var r := maxf(0.05, float(OS.get_environment("GW_R")))
	var todas := g.find_children("*", "MeshInstance3D", true, false)
	for q in OS.get_environment("GW_PUNTO").split(";"):
		var v := q.split(",")
		var p := Vector3(float(v[0]), float(v[1]), float(v[2]))
		print("QUE == ", p)
		for mi in todas:
			var m := mi as MeshInstance3D
			if m.mesh == null or not m.is_visible_in_tree() and OS.get_environment("GW_OCULTAS") == "":
				continue
			var b := m.global_transform * m.get_aabb()
			if b.grow(r).has_point(p) and (b.size.length() < 6.0 or OS.get_environment("GW_GRANDES") != ""):
				var pa: Node = m
				while pa and pa.scene_file_path == "":
					pa = pa.get_parent()
				print("QUE ", m.get_path().get_concatenated_names().right(70), " · ", pa.scene_file_path if pa else "", " · ", b)
		var s := SphereShape3D.new()
		s.radius = r
		var qs := PhysicsShapeQueryParameters3D.new()
		qs.shape = s
		qs.transform.origin = p
		for h in (g as Node3D).get_world_3d().direct_space_state.intersect_shape(qs, 12):
			print("QUE choque ", (h["collider"] as Node).name, " ", (h["collider"] as Node).get_class(), " ", (h["collider"] as CollisionObject3D).collision_layer)
	get_tree().quit()
