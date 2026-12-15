extends Node
## Abre el juego de Zarek, espera al título, pulsa «GREYWOOD (CASA NUEVA)» y comprueba que se abre Greywood.
func _ready() -> void:
	await get_tree().process_frame
	var z: Node = load("res://zarek/zarek.tscn").instantiate()
	get_tree().root.add_child(z)
	get_tree().current_scene = z
	var t0 := Time.get_ticks_msec()
	for i in 20000:
		await get_tree().process_frame
		if i % 200 == 0:
			print("GWB espera %d · %.0f s · escena %s" % [i, (Time.get_ticks_msec() - t0) / 1000.0, str(get_tree().current_scene)])
		for b in get_tree().root.find_children("*", "Button", true, false):
			if (b as Button).text == "GREYWOOD (CASA NUEVA)" and b.is_visible_in_tree():
				print("GWB boton encontrado tras %d fotogramas" % i)
				(b as Button).pressed.emit()
				for j in 600:
					await get_tree().process_frame
					var cs := get_tree().current_scene
					if cs and cs.name == "Greywood" and cs.get_node_or_null("Evan"):
						print("GWB OK: Greywood abierta")
						get_tree().quit()
						return
				print("GWB MAL: no se abre Greywood (escena %s)" % str(get_tree().current_scene))
				get_tree().quit()
				return
	print("GWB MAL: no aparece el botón")
	get_tree().quit()
