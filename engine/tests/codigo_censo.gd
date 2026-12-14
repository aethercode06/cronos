extends Node
## Censo de lo hecho por código (cajas y cilindros): quién lo pone, cuántas piezas y cuánta superficie. CENSO_CODIGO=1.
func _ready() -> void:
	var g: ZarekJuego = load("res://zarek/zarek.tscn").instantiate()
	g.autotest = true
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or g.player == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().process_frame
	for k in 30:
		await get_tree().physics_frame
	var c: Dictionary = g.mansion.censo
	var claves := c.keys()
	claves.sort_custom(func(a, b): return float(c[a][1]) > float(c[b][1]))
	var tot := 0
	var area := 0.0
	for k in claves:
		tot += int(c[k][0])
		area += float(c[k][1])
	print("CENSO total piezas %d, superficie %.0f m²" % [tot, area])
	for k in claves:
		print("CENSO %6d piezas  %8.1f m²  %s" % [int(c[k][0]), float(c[k][1]), k])
	get_tree().quit()
