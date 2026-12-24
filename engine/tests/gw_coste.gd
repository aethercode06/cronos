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
		print("RE coste %s: lógica %.1f ms (máx. %.1f) · física %.1f ms" % [q[0], a / 400.0, ma, b / 400.0])
