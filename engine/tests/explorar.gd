extends Node
## Prueba del modo EXPLORAR LA CASA: Damián fuera, puertas abiertas, no se muere y el viaje del mapa lleva a cada
## sala (y fuera) con los pies en el suelo. Imprime «EXPLORAR OK» o los fallos.
var fallos := 0
func _ok(c: bool, t: String) -> void:
	print(("  ok   " if c else "  FALLO ") + t)
	if not c:
		fallos += 1

func _ready() -> void:
	var g: ZarekJuego = load("res://zarek/zarek.tscn").instantiate()
	g.autotest = true
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or g.player == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().process_frame
	for k in 20:
		await get_tree().physics_frame
	var m := g.mansion
	g._explorar()
	for k in 10:
		await get_tree().physics_frame
	_ok(g.explorar and g.elena.fuera_de_juego and not g.elena.visible, "Damián fuera de juego")
	var cerradas := 0
	for d in m.doors:
		if d.get("locked", false) or d.get("echado", false):
			cerradas += 1
	_ok(cerradas == 0, "todas las puertas abiertas (%d cerradas)" % cerradas)
	_ok(m.room_name(g.player.global_position + Vector3(0, 0.3, 0)) == "recibidor", "empieza en el recibidor (" + m.room_name(g.player.global_position + Vector3(0, 0.3, 0)) + ")")
	_ok(g._salas_vistas.size() >= m.rooms.size(), "el mapa enseña todas las salas")
	var vidas := g.lives
	g._on_caught()
	await get_tree().create_timer(0.5).timeout
	_ok(g.lives == vidas and g.state == "juego", "no se muere al ser atrapada")
	# Damián no vuelve aunque lo llame algo
	g.elena.set_state(ZarekElena.S.CHASE)
	g.elena.hear(g.player.global_position, 999.0)
	_ok(g.elena.state == ZarekElena.S.DORMANT and not g.elena.visible, "nada despierta a Damián")
	# viaje a cada sala
	var mal: Array[String] = []
	var n := 0
	for r in m.rooms:
		if String(r.type) in ["jardin", "tunel", "roca", "agua"]:
			continue
		var rc: Rect2 = r.rect
		g.ir_a_punto(Vector3(rc.get_center().x, 0.0, rc.get_center().y), int(r.id))
		for k in 12:
			await get_tree().physics_frame
		n += 1
		var pp := g.player.global_position
		var donde := m.room_at(pp + Vector3(0, 0.3, 0))
		var en_suelo := absf(pp.y - float(r.y)) < 0.9
		if donde != int(r.id) or not en_suelo:
			mal.append("%s → %s y=%.2f" % [r.name, (m.rooms[donde].name if donde >= 0 else "fuera"), pp.y])
	for t in mal:
		print("  VIAJE_MAL ", t)
	_ok(mal.size() <= 2, "viaje a %d salas (%d mal)" % [n, mal.size()])
	# fuera: a cada zona del plano de fuera (salvo el bosque entero) y sin caer
	var C := ZarekMansion.CELL
	var caidas: Array[String] = []
	var nz := 0
	for z in m.plan.exterior.zonas:
		var nm := String(z[0])
		if nm.begins_with("Bosque") or nm.begins_with("Terrenos") or nm.begins_with("MANSIÓN"):
			continue
		var r2 := Rect2(float(z[2]) * C, float(z[3]) * C, float(z[4]) * C, float(z[5]) * C)
		g.ir_a_punto(Vector3(r2.get_center().x, 0.0, r2.get_center().y))
		for k in 30:
			await get_tree().physics_frame
		nz += 1
		var p2 := g.player.global_position
		if p2.y < -3.0 or p2.y > 6.0 or Vector2(p2.x - r2.get_center().x, p2.z - r2.get_center().y).length() > 6.0:
			caidas.append("%s → (%.1f, %.1f, %.1f)" % [nm, p2.x, p2.y, p2.z])
	for t in caidas:
		print("  FUERA_MAL ", t)
	_ok(caidas.size() <= 2, "viaje a %d zonas de fuera (%d mal)" % [nz, caidas.size()])
	# el toque en el mapa (planta baja, en el centro de la cocina)
	g.diario.abrir("mapa")
	g.diario._planta = 0
	g.diario.refrescar()
	for k in 4:
		await get_tree().process_frame
	var mp = g.diario._mapa
	if mp._marco.is_empty():
		print("  (el mapa no se ha dibujado sin pantalla: el toque no se prueba)")
	else:
		var coc := m._sala_por_nombre("Cocina")
		var caja: Rect2 = mp._marco[0]
		var esc: float = mp._marco[1]
		var off: Vector2 = mp._marco[2]
		var cc: Vector2 = (coc.rect as Rect2).get_center()
		var ev := InputEventScreenTouch.new()
		ev.pressed = true
		ev.position = off + (cc - caja.position) * esc
		mp._gui_input(ev)
		for k in 12:
			await get_tree().physics_frame
		_ok(m.room_name(g.player.global_position + Vector3(0, 0.3, 0)) == "cocina", "tocar la cocina en el mapa lleva a la cocina (" + m.room_name(g.player.global_position + Vector3(0, 0.3, 0)) + ")")
	# la línea de abajo dice la casa y lo que hay en el centro de la pantalla (mirando a la mesa del comedor)
	var com := m._sala_por_nombre("Comedor formal")
	g.ir_a_punto(Vector3((com.rect as Rect2).get_center().x, 0.0, (com.rect as Rect2).get_center().y), int(com.id))
	for k in 12:
		await get_tree().physics_frame
	g.player.set_look(0.0, -0.6)
	var t1 := Time.get_ticks_msec()
	g._t_lbl_pos = 0.0
	g._update_hud()
	print("  apunta (%d ms la primera vez): %s" % [Time.get_ticks_msec() - t1, g.lbl_pos.text.replace("\n", " | ")])
	for mira in [[0.0, -0.75], [1.57, -0.5], [3.14, -0.5], [-1.57, -0.4], [0.6, -0.9]]:
		g.player.set_look(mira[0], mira[1])
		await get_tree().physics_frame
		print("  apunta ", mira, ": ", g._exp_apunta())
	t1 = Time.get_ticks_usec()
	for k in 20:
		g._exp_apunta()
	print("  apunta: %.2f ms cada vez" % ((Time.get_ticks_usec() - t1) / 20000.0))
	_ok(g.lbl_pos.text.contains("casa ") and g.lbl_pos.text.contains("apunta a:"), "la línea de abajo dice la casa y lo que se mira")
	print("EXPLORAR OK" if fallos == 0 else "EXPLORAR: %d fallos" % fallos)
	get_tree().quit()
