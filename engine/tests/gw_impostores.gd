extends Node3D
## Las fotos de los árboles lejanos (greywood/impostores/): GW_HORNEA_IMPOSTORES=<carpeta> ZAREK_MOVIL=1, con pantalla y como dibuja el teléfono
## (--rendering-driver vulkan --rendering-method mobile). Después: python3 tools/greywood/impostores.py <carpeta> . Rehacerlas si cambia un árbol.
func _ready() -> void:
	var b := GwBosque.new()
	add_child(b)
	b.construir(JSON.parse_string(FileAccess.get_file_as_string("res://greywood/bosque.json")), self)
	await b.crear_impostores()
	print("IMPOSTORES ", b._imp_cache.size())
	get_tree().quit()
