extends Node
## Solo el bosque, sin la casa: qué se dibuja en unos cuantos sitios (llamadas y triángulos dentro de la vista, y de sombra). Diez segundos.
## BS_LISTA=n las capas que más pesan. godot --headless --path . res://tests/gw_bosque_solo.tscn
func _ready() -> void:
	var b := GwBosque.new()
	add_child(b)
	var cu := Node3D.new()
	add_child(cu)
	b.construir(JSON.parse_string(FileAccess.get_file_as_string("res://greywood/bosque.json")), cu)
	if OS.get_environment("BS_FOTOS") != "":      # como si ya estuvieran hechas las fotos de los árboles
		for esp in b._imp_pend:
			for c in b.capas:
				if c.g.id == esp and float(c.desde) > 0.0:
					c.hasta = b.corte
			var q := QuadMesh.new()
			b._capa(b._grupos[esp], q, b.corte, b.fin, false)["clase"] = GwBosque.FOTO
			b.capas[-1]["tri"] = 4
			b._imp_cache[esp] = q
	var sitios := {"porche": [Vector3(0, 0, 22), Vector2(0, -1)], "bosque": [Vector3(24, 0, -30), Vector2(16, -14)], "camino": [Vector3(-30, 0, 71), Vector2(1, -1)], "cabaña": [Vector3(-52, 0, 80), Vector2(1, 0.4)], "verja": [Vector3(-14, 0, 60), Vector2(0.4, -1)]}
	for s in sitios:
		b.actualizar(sitios[s][0], 1.0, true)
		var cen := Vector2(sitios[s][0].x, sitios[s][0].z)
		var mira: Vector2 = (sitios[s][1] as Vector2).normalized()
		var ll := 0
		var tr := 0
		var ls := 0
		var ts := 0
		var li := []
		for c in b.capas:
			for q in 4:
				var n := int(c.n[q])
				if n == 0:
					continue
				var mmi: MultiMeshInstance3D = c.mmi[q]
				var sup: int = mmi.multimesh.mesh.get_surface_count()
				var buf := mmi.multimesh.buffer
				# ¿entra en la vista la caja de este cuarto?
				var a := Rect2(buf[3], buf[11], 0, 0)
				for k in n:
					a = a.expand(Vector2(buf[k * 12 + 3], buf[k * 12 + 11]))
				a = a.grow(1.5)
				var si := a.has_point(cen)
				for k in 21:
					var d := mira.rotated(lerpf(-0.73, 0.73, k / 20.0))
					for m in [2.0, 5.0, 10.0, 16.0, 24.0, 40.0, 70.0, 110.0]:
						si = si or a.has_point(cen + d * m)
				var solo_s: bool = mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				if mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					ls += sup
					ts += n * int(c.tri)
				if si and not solo_s:
					ll += sup
					tr += n * int(c.tri)
					li.append([n * int(c.tri), "%s [%d-%d m] q%d %d × %d" % [c.g.id, c.desde, c.hasta, q, n, c.tri]])
		li.sort_custom(func(x, y): return x[0] > y[0])
		print("BS %-8s a la vista %3d llamadas %4dk triángulos · sombra %3d y %4dk" % [s, ll, tr / 1000, ls, ts / 1000])
		for x in li.slice(0, int(OS.get_environment("BS_LISTA"))):
			print("BS     %6d %s" % x)
	get_tree().quit()
