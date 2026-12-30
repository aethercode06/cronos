extends Node
## Las versiones ligeras de unas mallas (VE=trozo del nombre,otro): triángulos y error de cada una, y las de su sombra.
func _ready() -> void:
	var gw: Node3D = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null:
		await get_tree().process_frame
	var ya := {}
	for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
		var m: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
		if not m is ArrayMesh or ya.has(m): continue
		var p := String(g.get_path()) + "|" + m.resource_path
		var si := false
		for x in OS.get_environment("VE").split(",", false):
			si = si or x in p
		if not si: continue
		ya[m] = true
		var es := g.global_transform.basis.get_scale().abs()
		print("VE %s · malla «%s» · caja %s · escala %.3f · bias %.2f · blend %d" % [String(g.get_path()).right(90), m.resource_path.right(60), m.get_aabb().size, es.x, g.lod_bias, m.get_blend_shape_count()])
		for i in m.get_surface_count():
			for q in [m, (m as ArrayMesh).shadow_mesh]:
				if q == null: continue
				var s := RenderingServer.mesh_get_surface(q.get_rid(), i)
				var l := []
				var w := 4 if int(s["vertex_count"]) > 65535 else 2
				for x in s.get("lods", []):
					l.append("%d (%.4f)" % [(x["index_data"] as PackedByteArray).size() / w / 3, x["edge_length"]])
				print("VE      %d%s: %d triángulos, %d vértices → %s" % [i, "" if q == m else " sombra", int(s.get("index_count", 0)) / 3, s["vertex_count"], ", ".join(l)])
	get_tree().quit()
