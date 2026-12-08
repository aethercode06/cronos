extends Node
## Lista los muebles que se registran y qué pieza se movería al abrirlos (cajón, puerta, tapa o nada).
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
	var cuenta := {}
	for x in g.muebles_reg:
		var n: Node3D = x.nodo
		if not is_instance_valid(n):
			continue
		var base := n.scene_file_path.get_file().get_basename()
		var partes := {}
		for c in n.find_children("*", "MeshInstance3D", true, false):
			var nm := String(c.name).to_lower()
			for t in ["drawer", "door", "lid"]:
				if t in nm and not (t == "door" and "doors" in nm):
					partes[t] = int(partes.get(t, 0)) + 1
		var k := base + " " + str(partes)
		cuenta[k] = int(cuenta.get(k, 0)) + 1
	for k in cuenta:
		print("REG ", cuenta[k], " × ", k)
	print("REG total ", g.muebles_reg.size())
	get_tree().quit()
