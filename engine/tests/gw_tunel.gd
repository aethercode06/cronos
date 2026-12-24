extends Node
## Cuánto sitio hay a cada lado del camino de Damian por el túnel (para que vaya por el medio).
func _ready() -> void:
	var g: Node = load("res://greywood/greywood.tscn").instantiate()
	add_child(g)
	while g.get("_carga") != null and is_instance_valid(g.get("_carga")):
		await get_tree().process_frame
	for i in 60:
		await get_tree().process_frame
	var dm: GwDamian = g.damian
	var esp: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	for k in GwDamian.ESCALERAS.size():
		var t: Array = dm.tramo(k)["p"]
		for i in range(1, t.size() - 1):
			var p: Vector3 = t[i]
			var d: Vector3 = t[i + 1] - t[i - 1]
			d.y = 0.0
			d = d.normalized()
			var n := Vector3(d.z, 0, -d.x)
			var m := [9.0, 9.0]
			for s in 2:
				for h in [0.45, 0.8, 1.2, 1.6]:
					var a := p + Vector3(0, h, 0)
					var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + n * (1.5 if s == 0 else -1.5), 1, [dm.get_rid(), g.player.get_rid()]))
					if not r.is_empty():
						m[s] = minf(m[s], a.distance_to(r["position"]))
			var c := esp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p + Vector3(0, 3.0, 0), 1))
			var s := esp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p + Vector3(0, -1.0, 0), 1))
			if minf(m[0], m[1]) < 0.55:
				var cen: Vector3 = p + n * ((m[0] - m[1]) * 0.5 if maxf(m[0], m[1]) < 5.0 else (0.55 - m[1] if m[1] < 0.55 else m[0] - 0.55))
				print("TUN %d/%d %s · libre %.2f / %.2f · techo %.2f · suelo %.2f → medio %s" % [k, i, p, m[0], m[1], (c["position"].y - p.y) if not c.is_empty() else 9.0, (s["position"].y - p.y) if not s.is_empty() else -9.0, cen])
	get_tree().quit()
