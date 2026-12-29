extends "res://tests/gw_relato.gd"
## Anda por la casa y por fuera como una persona y dice qué fotogramas cuestan más que los demás y por qué (con GwMide, quién).
var _r: Node
func _parte1() -> void:
	await _prepara()
	carga(8, {})
	re.recolocar()
	pa.prueba = false
	gw.autotest = false
	var ti := []
	if OS.get_environment("TI_VE") != "":
		for vez in 2:
			for k in gw.interior.plantas:
				var n: Node3D = gw.interior.plantas[k]
				var antes := n.visible
				var t0 := Time.get_ticks_usec()
				n.visible = not antes
				var t1 := Time.get_ticks_usec()
				n.visible = antes
				print("TI planta %s · %d nodos · %.2f ms / %.2f ms" % [k, n.find_children("*", "", true, false).size(), (t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0])
			for m in [2, 0, 1, 0]:
				var t2 := Time.get_ticks_usec()
				gw.bosque.pon_modo(m)
				print("TI bosque modo %d · %.2f ms" % [m, (Time.get_ticks_usec() - t2) / 1000.0])
		return
	var v := {}
	for q in [["casa", [Vector3(0, 0.85, 6.0), Vector3(0, 0, 0.5), Vector3(0, 0, -2.5), Vector3(4.5, 0, -2.3), Vector3(8, 0, -2.3), Vector3(4.5, 0, -2.3), Vector3(0, 0, -2.5), Vector3(0, 0, 6.0)]],
			["bosque", [Vector3(0, 0.3, 16.0), Vector3(-6, 0, 24.0), Vector3(-18, 0, 34.0), Vector3(-6, 0, 24.0), Vector3(0, 0, 16.0)]]]:
		pl.global_position = q[1][0]
		for i in 200:
			await get_tree().process_frame
		for vuelta in (3 if OS.get_environment("TI_CORTO") == "" else 1):
			for p in (q[1] as Array).slice(1):
				var ini := pl.global_position
				var t := 0.0
				while Vector2(pl.global_position.x - p.x, pl.global_position.z - p.z).length() > 0.4 and t < 14.0:
					var w: Vector3 = p - pl.global_position
					pl.set_look(atan2(-w.x, -w.z), 0.0)
					pl.move_override = Vector2(0, -0.98)
					pass
					var a := Time.get_ticks_usec()
					await get_tree().process_frame
					var us := Time.get_ticks_usec() - a
					t += get_process_delta_time()
					ti.append([us, q[0], vuelta, {}])
				pl.move_override = Vector2.ZERO
				for i in 40:
					await get_tree().process_frame
	if gw.cal.tirones:
		var que := {}
		for x in gw.cal.tirones.l:
			for y in x[4]:
				que[y] = que.get(y, 0) + 1
		print("TI apuntados %d · %s · sombreados %d de golpe, %d al cargar, %d especiales" % [gw.cal.tirones.l.size(), que, Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE), Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)])
	for z in ["casa", "bosque"]:
		var l: Array = ti.filter(func(x): return x[1] == z)
		l.sort_custom(func(a, b): return a[0] > b[0])
		var m := 0.0
		for x in l: m += x[0]
		print("TI %s · %d fotogramas · media %.2f ms · mediana %.2f · p99 %.2f · peor %.2f" % [z, l.size(), m / l.size() / 1000.0, l[l.size() / 2][0] / 1000.0, l[l.size() / 100][0] / 1000.0, l[0][0] / 1000.0])
		for x in l.slice(0, 22):
			var ks: Array = x[3].keys()
			ks.sort_custom(func(a, b): return x[3][a] > x[3][b])
			print("TI    %.1f ms v%d  %s" % [x[0] / 1000.0, x[2], "  ".join(ks.slice(0, 6).map(func(k): return "%s %.1f" % [k, x[3][k] / 1000.0]))])
