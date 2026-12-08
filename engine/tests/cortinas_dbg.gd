extends Node
## Por qué una ventana no sirve de escondite (con VER_CORTINAS=1) y cuántos escondites hay de cada tipo.
func _ready() -> void:
	var g: ZarekJuego = load("res://zarek/zarek.tscn").instantiate()
	g.set_meta("diag", true)
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().process_frame
	while g.elena == null or g.player == null:
		await get_tree().process_frame
	g._jugar(1)
	while g.state == "intro":
		g._saltar_intro = true
		await get_tree().physics_frame
	for i in 30:
		await get_tree().physics_frame
	var tipos := {}
	for w in g.mansion.wardrobes:
		var t := String(w.get("tipo", "armario"))
		tipos[t] = int(tipos.get(t, 0)) + 1
	print("CORT tipos ", tipos)
	var n := 0
	for w in g.mansion.ventanas_info:
		if w.get("tapiada", false) or (w.inward as Vector3) == Vector3.ZERO:
			continue
		var c: Vector3 = w.c
		var id := g.mansion.room_at(c + (w.inward as Vector3) * 1.2 + Vector3(0, 0.5, 0))
		if id >= 0 and String(g.mansion.rooms[id].type) in ["salon", "dormitorio", "comedor", "biblioteca", "estudio"]:
			n += 1
			print("CORT ventana ", c, " ", g.mansion.rooms[id].name)
	print("CORT ventanas que valdrían: ", n)
	get_tree().quit()
