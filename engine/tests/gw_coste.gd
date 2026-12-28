extends "res://tests/gw_relato.gd"
## Milisegundos de lógica y física por fotograma en varios sitios (sin pantalla).
func _parte1() -> void:
	await _prepara()
	for q in [["vestíbulo", 14, Vector3(-0.5, 0.85, 4.0)], ["vestíbulo otra vez", 14, Vector3(-0.5, 0.85, 4.0)], ["salón", 14, Vector3(-9, 0.85, 4.0)], ["cocina", 14, Vector3(8.0, 0.85, -7.0)], ["segunda", 19, Vector3(0, 4.45, 2)], ["sótano con ella", 24, Vector3(1.0, -2.55, 2.0)], ["bosque", 10, Vector3(24, 0.1, -30)], ["sello", 34, Vector3(-0.5, -7.9, -30)]]:
		carga(q[1], {"nora": true, "hoja": true, "abel": true})
		pa.recuerda = q[1] >= 22
		re.recolocar()
		pl.global_position = q[2]
		for i in 90:
			await get_tree().process_frame
		var a := 0.0
		var b := 0.0
		var ma := 0.0
		for i in 400:
			await get_tree().process_frame
			var x := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			a += x
			ma = maxf(ma, x)
			b += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		if OS.get_environment("CO_PARTES") != "":      # quién se lleva el tiempo: cada script, y parando nodos del motor
			var por := {}
			for n in gw.find_children("*", "", true, false) + [gw]:
				if n.get_script() and n.is_processing() and n.has_method("_process") and n.can_process():
					var t0 := Time.get_ticks_usec()
					for k in 10:
						n._process(0.0001)
					var kk := String(n.get_script().resource_path).get_file()
					por[kk] = float(por.get(kk, 0.0)) + (Time.get_ticks_usec() - t0) / 10000.0
			var ks := por.keys()
			ks.sort_custom(func(x, y): return por[x] > por[y])
			print("RE    scripts ", ks.slice(0, 9).map(func(x): return "%s %.2f" % [x, por[x]]))
			var cl := {}
			for n in gw.find_children("*", "", true, false):
				if n.is_processing_internal() or n.is_physics_processing_internal():
					cl[n.get_class()] = int(cl.get(n.get_class(), 0)) + 1
			print("RE    motor ", cl)
		if OS.get_environment("CO_ESQ") != "":         # cuánto cuesta cada esqueleto (con sus modificadores): encendido y apagado, por turnos
			for sk: Skeleton3D in gw.find_children("*", "Skeleton3D", true, false):
				var md := sk.get_children().filter(func(c): return c is SkeletonModifier3D and c.active)
				if md.is_empty():
					continue
				var tt := [0.0, 0.0]
				for v in 8:
					for on in 2:
						for m in md:
							m.active = on == 1
						await get_tree().process_frame
						await get_tree().process_frame
						var t0 := Time.get_ticks_usec()
						for z in 12:
							await get_tree().process_frame
						tt[on] += (Time.get_ticks_usec() - t0) / 1000.0 / 96.0
				print("RE    esqueleto ", str(gw.get_path_to(sk)).left(60), " se ve ", sk.is_visible_in_tree(), " con %.1f sin %.1f ms · " % [tt[1], tt[0]], md.map(func(m): return m.get_class() if m.get_script() == null else String(m.get_script().resource_path).get_file()))
		print("RE coste %s: lógica %.1f ms (máx. %.1f) · física %.1f ms" % [q[0], a / 400.0, ma, b / 400.0])
