extends "res://tests/gw_relato.gd"
## Las burbujas, con el dedo de verdad (toques de pantalla). RE_FOTOS=carpeta para verlas. BU=mision,guia,aviso,buzon,hecho,consejo
func _quiere(n: String) -> bool:
	var s := OS.get_environment("BU")
	return s == "" or n in s.split(",")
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
func _parte1() -> void:
	await _prepara()
	pa.explorar = false
	pa.prueba = false
	pa.dif = 1
	var F := GwRelato.F
	var bu: GwBurbujas = pa.burbujas
	var mi: GwMision = pa.mision
	gw.damian.set_meta("no_ve", true)
	gw.madre.set_meta("foto", true)
	bu.paso_guia = -1
	carga(F.MESA, {})
	pl.global_position = Vector3(-0.5, 0.85, 3.0)
	pl.set_look(0.3, 0.0)
	pl.frozen = false
	if _quiere("mision"):
		await espera(func(): return mi._t_cartel > 0.12, 9.0)
		await foto("m_entra")
		await _s(1.6)
		await foto("m_cartel")
		await _s(6.0)
		dice(mi._t_cartel > 6.0 and mi._cartel.modulate.a > 0.9, "la misión se queda hasta que la quitas (%.1f s)" % mi._t_cartel)
		await _tap(mi._cartel.position + mi._cartel.size * 0.5)
		dice(gw.touch._look_id == -1 and gw.touch._move_id == -1, "tocarla no mueve la vista ni saca el mando")
		await _s(0.15)
		await foto("m_vuela")
		await _s(1.0)
		dice(mi._t_cartel < 0.0 and mi._flecha.visible and not mi._tarjeta.visible, "se guarda en su globo")
		await _tap(mi._flecha.position + Vector2(37, 37))
		await _s(8.0)
		dice(mi._tarjeta.visible, "abierta se queda abierta")
		await foto("m_abierta")
		await foto("m_dos")
		await _tap(mi._tarjeta.position + Vector2(mi._tarjeta.size.x * 0.6, 40))
		await _s(0.6)
		dice(not mi._tarjeta.visible, "y se cierra al tocarla")
	mi._cola = {}
	mi._t_cartel = -1.0
	mi._cartel.modulate.a = 0.0
	bu.cola.clear()
	if bu.arriba:
		bu.arriba.vete(0)
		bu.arriba = null
	bu._descanso = 0.0
	await _s(3.0)
	mi._cola = {}
	mi._t_cartel = -1.0
	mi._cartel.modulate.a = 0.0
	bu._descanso = 0.0
	if _quiere("aviso"):
		gw.aviso("La cabeza me da vueltas. Estoy dentro de un armario y no sé cuánto rato llevo aquí.")
		await _s(0.13)
		await foto("a_salta")
		await _s(0.1)
		await foto("a_abre")
		await _s(0.4)
		await foto("a_escribe")
		await _s(1.6)
		await foto("a_entera")
		var g = bu.abajo
		await _tap(g.position + g.size * 0.5)
		dice(bu.abajo == null, "el mensaje se quita al tocarlo")
		await _s(0.08)
		await foto("a_se_va")
		await _s(0.12)
		await foto("a_revienta")
		gw.aviso("No hay corriente.")
		await _s(1.0)
		g = bu.abajo
		await _tira(g.position + g.size * 0.5, 260.0)
		await foto("a_tirando")
		_toque(g.position + g.size * 0.5, false)
		await _s(0.1)
		dice(bu.abajo == null, "o tirando de él")
		dice(gw.touch._look_id == -1 and gw.touch._move_id == -1, "sin mover la vista")
	if _quiere("buzon"):
		gw.aviso("Huele a carne.")
		await _s(0.8)
		gw.aviso("La puerta está cerrada con llave.")
		await _s(13.0)
		dice(bu.abajo == null and bu._buzon.visible and bu.sin_leer == 2, "lo que no tocas se guarda en el buzón (%d)" % bu.sin_leer)
		await foto("b_buzon")
		await _tap(bu._buzon.position + Vector2(31, 31))
		await _s(0.6)
		await foto("b_lista")
		dice(bu._lista.visible and bu.sin_leer == 0, "el buzón se abre")
		await _tap(bu._lista.position + Vector2(200, 40))
		await _s(0.2)
		dice(not bu._lista.visible and not bu._buzon.visible, "y se cierra")
	if _quiere("guia"):
		bu.empieza_guia()
		pa.sin_linterna = false
		await _s(1.6)
		await foto("g_mira")
		dice(bu.arriba != null and bu.paso_guia == 0, "la guía empieza")
		pl.rotation.y += 0.9
		await _s(0.25)
		await foto("g_hecho")
		await _s(3.0)
		dice(bu.paso_guia == 1, "al hacerlo pasa al siguiente")
		await foto("g_anda")
		await _tap(bu.arriba.position + bu.arriba.size * 0.5)
		await _s(3.0)
		dice(bu.paso_guia == 2, "y al quitarlo también")
		await _tap(bu.arriba.position + bu.arriba.size * 0.5)
		await _s(3.0)
		await foto("g_luz")
		await _tap(bu.arriba.position + bu.arriba.size * 0.5)
		await _s(3.0)
		await foto("g_agachar")
		bu.arriba.vete(0)
		bu.arriba = null
		bu.paso_guia = -1
		bu._g = {}
	if _quiere("consejo"):
		pa._consejos = []
		pa.consejo("prueba_x", "AGACHAR cuando oigas sus pasos: agachado casi no haces ruido.")
		await _s(12.0)
		dice(bu.arriba != null, "el consejo no se va solo")
		await foto("c_consejo")
		gw.damian.estado = GwDamian.S.PERSIGUE
		await _s(0.3)
		dice(bu.arriba == null and bu.cola.size() == 1, "si te persiguen se aparta")
		gw.damian.estado = GwDamian.S.PATRULLA
		await _s(4.0)
		if bu.arriba:
			await _tap(bu.arriba.position + bu.arriba.size * 0.5)
	if _quiere("hecho"):
		mi._dicha = mi.meta()["t"]
		mi._id = mi._dicha
		mi._fase_v = re.fase
		mi._t_cartel = -1.0
		mi._cola = {}
		re._a(F.RADIO)
		await espera(func(): return mi._t_hecho > 0.55, 3.0)
		await foto("h_tacha")
		await _s(0.7)
		await foto("h_visto")
		dice(mi._t_hecho > 0.0, "la cumplida se tacha")
		await espera(func(): return mi._t_cartel > 1.4, 9.0)
		dice(mi._t_cartel > 0.0, "y sale la nueva")
		await foto("h_nueva")
