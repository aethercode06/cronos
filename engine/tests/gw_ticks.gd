extends "res://tests/gw_relato.gd"
## Quién se lleva el tiempo de cada fotograma: cada sistema del juego, medido por separado (microsegundos, media de 40 llamadas), en varios sitios.
func _cro(n: String, f: Callable, l: Array) -> void:
	var t0 := Time.get_ticks_usec()
	for i in 40:
		f.call()
	l.append([(Time.get_ticks_usec() - t0) / 40.0, n])

func _parte1() -> void:
	await _prepara()
	var d := 0.0166
	for q in [["cocina", 14, Vector3(8.0, 0.85, -7.0)], ["segunda", 19, Vector3(0, 4.45, 2)], ["sótano", 24, Vector3(1.0, -2.55, 2.0)], ["bosque", 10, Vector3(24, 0.1, -30)]]:
		carga(q[1], {"nora": true, "hoja": true, "abel": true})
		pa.recuerda = q[1] >= 22
		re.recolocar()
		pl.global_position = q[2]
		for i in 90:
			await get_tree().process_frame
		var sala: String = gw.lbl_sala.text.get_slice(" · ", 0)
		var de: bool = gw._dentro
		var p := pl.global_position
		var l := []
		_cro("interactuar", func(): gw._interactuar(), l)
		_cro("linterna", func(): gw._linterna_tick(), l)
		_cro("evan", func(): gw.evan.tick(d, false), l)
		_cro("ambiente", func(): gw.ambiente.tick(d), l)
		_cro("oido", func(): gw.oido.tick(d), l)
		_cro("elec", func(): gw.elec.tick(d), l)
		_cro("miedo_tick", func(): gw._miedo_tick(d), l)
		_cro("bosque", func(): gw.bosque.actualizar(p, d, false), l)
		_cro("interior", func(): gw.interior.actualizar(p, de, d, false, sala), l)
		_cro("luz", func(): gw.luz.tick(), l)
		_cro("vida", func(): gw.vida.tick(p, pl.camera, de, sala, d), l)
		_cro("damian.tick", func(): gw.damian.tick(d, de, sala), l)
		_cro("damian.fis", func(): gw.damian._physics_process(d), l)
		_cro("madre.tick", func(): gw.madre.tick(d, sala), l)
		_cro("madre._process", func(): gw.madre._process(d), l)
		_cro("bichos", func(): gw.bichos.tick(d, de, sala), l)
		_cro("rastros", func(): gw.rastros.tick(d, sala), l)
		_cro("clima", func(): gw.clima.tick(d, de, p), l)
		_cro("fisica", func(): gw.fisica._physics_process(d), l)
		_cro("jugador.fis", func(): pl._physics_process(d), l)
		_cro("partida.acciones", func(): pa._acciones(d), l)
		_cro("partida.ella", func(): pa._ella_tick(d), l)
		_cro("partida.agacha", func(): pa._agacha_tick(d); pa._aliento_tick(d), l)
		_cro("partida.empuje", func(): pa._empuje_tick(d), l)
		_cro("partida.revisar", func(): pa._revisar(), l)
		_cro("marca+panico", func(): pa.marca.tick(d); pa.panico.tick(d), l)
		_cro("relato", func(): re.tick(d), l)
		for s in ["corte", "gesto", "ojos", "caza", "abel", "parte5", "parte6", "mis", "alma", "preguntas", "sierra", "rutina"]:
			var o: Object = re.get(s)
			_cro("  " + s, func(): o.tick(d), l)
		_cro("  miedo._process", func(): re.miedo._process(d), l)
		for x in [["mision", pa.mision], ["telas", gw.get("telas")], ["color", pa.get("color")], ["diario", pa.diario], ["musica", gw.musica], ["lleno", gw.lleno], ["paranormal", gw.paranormal]]:
			if x[1]:
				var o: Object = x[1]
				_cro(x[0] + "._process", func(): o._process(d), l)
		for x in ["armas", "trampas", "inventos", "acecho", "lugares", "refugio", "bloqueos"]:
			var o: Object = pa.get(x)
			_cro("  " + x, func(): o.tick(d), l)
		for x in [["e", gw.elec], ["p", gw.puertas], ["h", gw.historia], ["f", gw.fisica], ["c", gw.coches], ["r", gw.registro], ["g", pa]]:
			var o: Object = x[1]
			_cro("  buscar " + x[0], func(): o.buscar(pl.camera), l)
		_cro("  re.puntos", func(): re.puntos(), l)
		l.sort_custom(func(a, b): return a[0] > b[0])
		var t0 := Time.get_ticks_usec()
		for i in 120:
			await get_tree().process_frame
		var med := (Time.get_ticks_usec() - t0) / 120.0
		print("TI %s: fotograma entero %.0f µs · %s" % [q[0], med, l.slice(0, 26).map(func(x): return "%s %.0f" % [x[1], x[0]])])
