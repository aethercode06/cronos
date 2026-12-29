extends "res://tests/gw_mis.gd"
## Qué hay en lo negro: tras la bomba, la misma vista sin sombra, sin oclusores, y qué toca el rayo de cada punto de la pantalla.
func _parte1() -> void:
	await super()
	var cam: Camera3D = pl.camera
	print("QB cam ", cam.global_position, " dir ", -cam.global_basis.z, " foco ", gw.flash.global_position)
	var vs := get_viewport().get_visible_rect().size
	var ge := []
	for g: MeshInstance3D in gw.find_children("*", "MeshInstance3D", true, false):
		if g.is_visible_in_tree() and g.mesh and g.layers != 0:
			ge.append(g)
	for fy in [0.08, 0.2, 0.35, 0.5]:
		for fx in [0.05, 0.2, 0.35, 0.5, 0.65]:
			var o := cam.project_ray_origin(Vector2(fx, fy) * vs)
			var d := cam.project_ray_normal(Vector2(fx, fy) * vs)
			var r := gw.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 9.0, 0xFFFFFF, [pl.get_rid()]))
			var sh := ""
			if not r.is_empty():
				var ow = r["collider"].shape_owner_get_owner(r["collider"].shape_find_owner(r["shape"]))
				sh = "%s/%s a %.2f en %s" % [r["collider"].name, ow.name, o.distance_to(r["position"]), r["position"]]
			print("QB (%.2f %.2f) %s" % [fx, fy, sh])
	await foto("a_todo")
	gw.flash.shadow_enabled = false
	await foto("b_sin_sombra")
	get_viewport().use_occlusion_culling = false
	await foto("c_sin_oclusores")
	gw.alcance.set_process(false)
	gw.alcance.todo()
	await foto("d_sin_alcance")
