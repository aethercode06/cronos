extends Node
## Lista las mallas de GREYWOOD cuya caja contiene un punto (GW_PUNTO="x,y,z").
func _ready() -> void:
	var g: Node = load("res://greywood/greywood.tscn").instantiate()
	add_child(g)
	while g.get("_carga") != null and is_instance_valid(g.get("_carga")):
		await get_tree().process_frame
	for i in 60:
		await get_tree().process_frame
	var v := OS.get_environment("GW_PUNTO").split(",")
	var p := Vector3(float(v[0]), float(v[1]), float(v[2]))
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var b := m.global_transform * m.get_aabb()
		if b.grow(0.05).has_point(p):
			print("QUE ", m.get_path(), " · ", m.mesh.resource_name, " · ", b)
	get_tree().quit()
