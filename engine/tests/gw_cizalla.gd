extends "res://tests/gw_relato.gd"
## Cortar la cadena con el dedo de verdad (eventos de pantalla): el dedo quieto, encima de donde están los botones de la derecha, y moviéndolo.
func _toca(p: Vector2, si: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = get_viewport().get_final_transform() * p
	e.pressed = si
	Input.parse_input_event(e)
func _parte1() -> void:
	await _prepara()
	print("RE   pantalla %s · ventana %s" % [get_viewport().get_visible_rect().size, get_window().size])
	var vs := get_viewport().get_visible_rect().size
	if gw.touch == null:
		print("RE   (sin capa táctil)")
	for caso in [["quieto en el centro", vs * 0.5, false], ["quieto sobre los botones", Vector2(vs.x - 260, vs.y - 150), false], ["moviéndolo", vs * Vector2(0.7, 0.4), true]]:
		carga(GwRelato.F.CORTAR, {"tomas": true})
		re.corte.i = 0
		re.corte.hecho = [0.0, 0.0, 0.0]
		re.corte.nueva = false
		await pon(Vector3(-0.5, 0.85, 7.6))
		mira(GwRelato.CADENA)
		pa._inv = 1.0
		dice(await usa("cortar", Vector3(-0.5, 0.85, 7.6)), "%s: se pone a cortar" % caso[0])
		await espera(func(): return false, 0.7)
		if caso[0].begins_with("moviéndolo"):
			await foto("empieza")
		_toca(caso[1], true)
		var t := 0.0
		while re.corte.abierto and t < 25.0:
			if caso[2]:
				var e := InputEventScreenDrag.new()
				e.position = caso[1] + Vector2(0, sin(t * 9.0) * 90.0)
				e.relative = Vector2(0, cos(t * 9.0) * 14.0)
				Input.parse_input_event(e)
			await get_tree().process_frame
			t += 1.0 / 60.0
			if caso[2] and (absf(t - 0.5) < 0.01 or absf(t - 2.0) < 0.01):
				await foto("corta")
			if caso[2] and re.corte._clac > 0.02 and not has_meta("clac"):
				set_meta("clac", true)
				await foto("clac")
		_toca(caso[1], false)
		dice(re.corte.i == 1 and not re.corte.abierto, "%s: el eslabón cede en %.1f s" % [caso[0], t])
		dice(gw.touch == null or gw.touch.visible, "vuelven los botones")
	# y dejarlo a medias
	await usa("cortar", Vector3(-0.5, 0.85, 7.6))
	await espera(func(): return false, 0.8)
	_toca(Vector2(80, 180), true)
	await espera(func(): return not re.corte.abierto, 1.0)
	_toca(Vector2(80, 180), false)
	dice(not re.corte.abierto, "SOLTAR lo deja")
