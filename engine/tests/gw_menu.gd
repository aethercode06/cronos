extends Node
## Los menús de GREYWOOD como en el teléfono (sin modo de prueba): portada → nueva partida → jugar → guardar → pausa →
## volver a cargar → continuar → explorar. Imprime «GW MENU OK».
var mal := []
func _ready() -> void:
	Aether.save.set_value("gw_partida", {})
	var g = await _cargar()
	var p: GwPartida = g.partida
	_ve(p.menu != null and not p.jugando and g.player.frozen, "sale la portada")
	_ve(_textos(p) == ["NUEVA PARTIDA", "EXPLORAR LA CASA", "SALIR"], "sin partida no hay CONTINUAR %s" % [_textos(p)])
	await _pulsa(p, "NUEVA")
	await _pulsa(p, "NORMAL")
	_ve(p.jugando and p.menu == null and not g.player.frozen and g.player.global_position.distance_to(p.INICIO) < 1.0, "empieza junto al coche")
	await get_tree().create_timer(2.5).timeout
	_ve(p.cap == 1 and int((Aether.save.get_value("gw_partida", {}) as Dictionary).get("cap", 0)) == 1, "capítulo 1 guardado")
	g.player.global_position = Vector3(-0.5, 0.9, 4.0)
	await get_tree().create_timer(2.0).timeout
	for ob in g.historia.objetos:
		if ob["id"] == "llave de la torre":
			g.historia._coger(ob)
			break
	await get_tree().create_timer(1.0).timeout
	p.pausa()
	_ve(get_tree().paused and p.menu != null, "pausa: %s" % [_textos(p)])
	await _pulsa(p, "VIBRACIÓN")
	await _pulsa(p, "SEGUIR")
	_ve(not get_tree().paused and p.menu == null, "seguir")
	# atrapado de verdad, con todo en marcha
	p.salud = 5.0
	p.danar(36.0, "damian")
	await get_tree().create_timer(5.5).timeout
	_ve(p.preso, "atado en el taller")
	for i in 40:
		if p.preso:
			Input.action_press("usar")
			await get_tree().process_frame
			await get_tree().process_frame
			Input.action_release("usar")
			await get_tree().process_frame
			await get_tree().process_frame
	_ve(not p.preso, "se suelta tocando USAR")
	await get_tree().create_timer(1.0).timeout
	p.salud = 1.0
	p.capturas = 2
	p._inv = 0.0
	p.danar(36.0, "damian")
	await get_tree().create_timer(3.0).timeout
	_ve(p.fin == "derrota" and p.menu != null, "derrota: %s" % [_textos(p)])
	await _pulsa(p, "VOLVER")
	_ve(p.jugando and p.salud >= 60.0, "vuelve al último punto %s" % g.player.global_position.snapped(Vector3.ONE * 0.1))
	g.queue_free()
	await get_tree().create_timer(1.0).timeout
	g = await _cargar()
	p = g.partida
	_ve(_textos(p)[0].begins_with("CONTINUAR"), "al volver hay CONTINUAR (%s)" % _textos(p)[0].replace("\n", " "))
	await _pulsa(p, "CONTINUAR")
	_ve(p.jugando and p.cap >= 2 and g.historia.tiene("llave de la torre"), "sigue donde estaba: capítulo %d, lleva %s" % [p.cap, g.historia.llevo])
	print("GW MENU ", "OK" if mal.is_empty() else "MAL %s" % [mal])
	get_tree().quit()

func _cargar() -> Node:
	var g: Node = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(g)
	while g.partida == null or g.partida.menu == null:
		await get_tree().process_frame
	await get_tree().create_timer(1.5).timeout
	return g

func _ve(c: bool, q: String) -> void:
	print("GW menú: %s %s" % ["bien ·" if c else "MAL ···", q])
	if not c:
		mal.append(q)

func _botones(p: GwPartida) -> Array:
	return p._col.get_children().filter(func(x): return x is Button) if p.menu else []

func _textos(p: GwPartida) -> Array:
	return _botones(p).map(func(b): return String(b.text).get_slice("\n", 0))

func _pulsa(p: GwPartida, t: String) -> void:
	await get_tree().create_timer(0.4, true).timeout
	for b in _botones(p):
		if String(b.text).begins_with(t):
			b.pressed.emit()
			await get_tree().create_timer(0.4, true).timeout
			return
	mal.append("no hay botón " + t)
