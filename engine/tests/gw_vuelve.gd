extends Node
## ¿Se puede salir a la portada y volver a entrar sin que se rompa nada?
func _ready() -> void:
	_va.call_deferred()
func _va() -> void:
	var arbol := get_tree()
	arbol.current_scene = null      # esta prueba no se va al cambiar de escena
	for v in 2:
		arbol.change_scene_to_file("res://greywood/greywood.tscn")
		for i in 3:
			await arbol.process_frame
		var g: Node = arbol.current_scene
		while g.get("partida") == null or g._carga != null or g.partida.menu == null:
			await arbol.process_frame
		await g.partida._empezar("relato")
		for i in 120:
			await arbol.process_frame
		print("VUELVE %d · %s · memoria %d MB · nodos %d" % [v, g.partida.jugando, OS.get_static_memory_usage() / 1048576, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	arbol.quit()
