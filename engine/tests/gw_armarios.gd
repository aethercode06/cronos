extends Node
## Busca sitios para armarios que se puedan echar encima de alguien (inventos.gd): contra la pared, con 2,7 m libres
## delante, sin puertas ni escaleras. Uso: GW_TEST_SOLO=nada … tests/gw_armarios.tscn
func _ready() -> void:
	var g = load("res://greywood/greywood.tscn").instantiate()
	add_child(g)
	while not g.is_inside_tree() or g.partida == null or g.partida.inventos == null:
		await get_tree().process_frame
	for i in 20:
		await get_tree().physics_frame
	var sp: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var W := 1.25
	var D := 0.62
	var H := 1.95
	for s in g.datos["suelos"]:
		var sala := String(s["n"])
		if not ("asillo" in sala or sala in ["Vestíbulo y escalera principal", "Comedor", "Salón", "Biblioteca", "Dormitorio", "Archivo", "Buhardilla", "Almacén", "Taller de Damian", "Instalaciones", "Antecocina"]):
			continue
		var y := float(s["y"])
		var hechos := []
		var pg: Array = s["p"]
		for i in pg.size():
			var a := Vector2(pg[i][0], pg[i][1])
			var b := Vector2(pg[(i + 1) % pg.size()][0], pg[(i + 1) % pg.size()][1])
			var u := (b - a).normalized()
			var n := Vector2(-u.y, u.x)
			var pv := PackedVector2Array()
			for q in pg:
				pv.append(Vector2(q[0], q[1]))
			if not Geometry2D.is_point_in_polygon((a + b) * 0.5 + n * 0.1, pv):
				n = -n
			var t := 0.7
			while t < a.distance_to(b) - 0.7:
				var o := a + u * t
				t += 0.25
				# la pared de verdad
				var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(o.x + n.x * 0.9, y + 1.0, o.y + n.y * 0.9), Vector3(o.x - n.x * 0.4, y + 1.0, o.y - n.y * 0.4), 1))
				if r.is_empty():
					continue
				var w := Vector2(r["position"].x, r["position"].z)
				var bs := BoxShape3D.new()
				bs.size = Vector3(W, 1.7, D + 2.65)
				var q2 := PhysicsShapeQueryParameters3D.new()
				q2.shape = bs
				q2.collision_mask = 1
				q2.exclude = [g.player.get_rid()]
				var c := w + n * ((D + 2.65) * 0.5 + 0.04)
				q2.transform = Transform3D(Basis(Vector3.UP, atan2(n.x, n.y)), Vector3(c.x, y + 0.15 + 0.85, c.y))
				if not sp.intersect_shape(q2, 1).is_empty():
					continue
				# todo con suelo
				var bien := true
				for k in [[-W * 0.5, 0.1], [W * 0.5, 0.1], [-W * 0.5, D + 2.5], [W * 0.5, D + 2.5], [0.0, 1.5]]:
					var e: Vector2 = w + u * k[0] + n * k[1]
					var z := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(e.x, y + 0.4, e.y), Vector3(e.x, y - 0.2, e.y), 1))
					if z.is_empty() or absf(z["position"].y - y) > 0.06:
						bien = false
				for d in g.puertas.puertas:
					if absf(float(d["y0"]) - y) < 0.5:
						var m := Vector2(d["m"][0], d["m"][1])
						if m.distance_to(w) < W * 0.5 + float(d["w"]) * 0.5 + 0.55 or m.distance_to(w + n * (D + H * 0.5)) < H * 0.5 + 0.5:
							bien = false
				if not bien or hechos.any(func(x): return x.distance_to(w) < 1.4):
					continue
				hechos.append(w)
				print("SITIO %s · %s · pared (%.3f, %.3f) normal (%.0f, %.0f)" % [s["lv"], sala, w.x, w.y, n.x, n.y])
	get_tree().quit()
