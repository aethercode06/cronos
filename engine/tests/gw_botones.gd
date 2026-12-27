extends "res://tests/gw_relato.gd"
## Cada botón de la pantalla, tocado con el dedo de verdad: que haga lo que dice. (AGACHAR estuvo meses puesto sin que nadie lo escuchara.)
func _s(t: float) -> void:
	await espera(func(): return false, t)
func _toque(p: Vector2, baja: bool, i := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = get_viewport().get_screen_transform() * p
	e.pressed = baja
	Input.parse_input_event(e)
func _tap(p: Vector2) -> void:
	_toque(p, true)
	await _s(0.08)
	_toque(p, false)
	await _s(0.05)
func _tira(p: Vector2, dx: float) -> void:
	_toque(p, true)
	for k in 6:
		await get_tree().process_frame
		var e := InputEventScreenDrag.new()
		e.index = 0
		e.position = get_viewport().get_screen_transform() * (p + Vector2(dx * (k + 1) / 6.0, 0))
		e.relative = Vector2(dx / 6.0, 0)
		Input.parse_input_event(e)
func _bot(a: String) -> TouchScreenButton:
	for b in gw.touch._btns:
		if b.action == a:
			return b
	return null
func _pulsa(a: String, t := 0.1) -> bool:
	var b := _bot(a)
	if b == null or not b.visible:
		dice(false, "el botón %s no está a la vista" % a)
		return false
	var r: float = (b.shape as CircleShape2D).radius
	_toque(b.position + Vector2(r, r), true, 1)
	await _s(t)
	_toque(b.position + Vector2(r, r), false, 1)
	await _s(0.1)
	return true
func _limpia() -> void:
	pa.mision._cola = {}
	pa.mision._t_cartel = -1.0
func _parte1() -> void:
	await _prepara()
	pa.explorar = false
	pa.prueba = false
	pa.dif = 1
	gw.damian.set_meta("no_ve", true)
	gw.madre.set_meta("foto", true)
	pa._guia = -1
	carga(GwRelato.F.LLAVE, {})
	pl.global_position = Vector3(-0.5, 0.85, 3.0)
	pl.set_look(0.3, 0.0)
	pl.frozen = false
	await _s(1.0)
	_limpia()
	# agacharse: quieto, andando con el otro pulgar, y levantarse
	var alto: float = pl.head.position.y
	await _pulsa("agachar")
	await _s(0.8)
	dice(pl.crouching and pl.head.position.y < alto - 0.5, "AGACHAR agacha (ojos de %.2f a %.2f m)" % [alto, pl.head.position.y])
	dice((gw.touch._labels["agachar"] as Label).text == "LEVANTAR", "y el botón pasa a decir LEVANTAR")
	await _pulsa("agachar")
	await _s(0.8)
	dice(not pl.crouching and pl.head.position.y > alto - 0.06, "LEVANTAR levanta (%.2f m)" % pl.head.position.y)
	_toque(Vector2(250, 520), true, 0)
	await _s(0.05)
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = get_viewport().get_screen_transform() * Vector2(250, 440)
	e.relative = Vector2(0, -80)
	Input.parse_input_event(e)
	await _s(0.4)
	var p0 := pl.global_position
	await _pulsa("agachar")
	await _s(0.6)
	dice(pl.crouching and pl.global_position.distance_to(p0) > 0.3, "también andando, con el otro dedo en el mando (%.1f m)" % pl.global_position.distance_to(p0))
	# con el pulgar en el mando, el DIARIO y la pausa
	var bd: Button = pa.diario._boton
	_toque(bd.get_global_rect().get_center(), true, 1)
	await _s(0.1)
	_toque(bd.get_global_rect().get_center(), false, 1)
	await _s(0.5)
	dice(pa.diario.abierto, "DIARIO se abre aunque estés andando")
	pa.diario.cerrar()
	await _s(0.8)
	var bp: Button = pa._btn_pausa
	_toque(bp.get_global_rect().get_center(), true, 1)
	await get_tree().create_timer(0.2, true).timeout
	_toque(bp.get_global_rect().get_center(), false, 1)
	dice(pa.menu != null, "la pausa también")
	pa._seguir()
	_toque(Vector2(250, 440), false, 0)
	await _s(0.4)
	if pl.crouching:
		await _pulsa("agachar")
	# la luz
	var l: bool = gw.flash.visible
	await _pulsa("linterna")
	await _s(1.2)
	dice(gw.flash.visible != l, "LUZ apaga y enciende")
	await _s(0.6)
	await _pulsa("linterna")
	await _s(1.2)
	dice(gw.flash.visible == l, "y otra vez")
	var nv: int = pa.vib_n
	await _pulsa("agachar")
	dice(pa.vib_n > nv, "los botones vibran (%d ms, fuerza %.2f)" % [pa._vib_t - Time.get_ticks_msec(), pa._vib_a])
	await _pulsa("agachar")
	# escondido
	gw.historia.esconderse(GwRelato.ARMARIO)
	await _s(1.5)
	dice(not _bot("agachar").visible and not _bot("aliento").visible, "escondido no salen ni AGACHAR ni el de respirar")
	_limpia()
	await _pulsa("usar")
	await _s(2.5)
	dice(gw.historia.escondido.is_empty(), "USAR sale del escondite")
	# lo que da el juego por el camino
	pa.vendas = 1
	pa.salud = 40.0
	await _s(0.4)
	await _pulsa("curar")
	await _s(6.0)
	dice(pa.salud > 41.0, "VENDAR cura (%.0f)" % pa.salud)
	pa.inventos.llevo["cerillas"] = 3
	await _s(0.4)
	if _bot("cerilla").visible:
		await _pulsa("cerilla")
		await _s(2.5)
		dice(pa._t_cerilla > 0.0, "CERILLA la enciende")
