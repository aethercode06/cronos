extends Node
## Pone la actualización encima del APK (como el teléfono) y abre la prueba.
func _ready() -> void:
	var p := OS.get_environment("MAC_PCK")
	if p != "":
		printerr("MAC paquete ", ProjectSettings.load_resource_pack(p, true))
	Engine.set_meta("gw_contenido", 20)
	get_tree().change_scene_to_file.call_deferred(OS.get_environment("MAC_ESCENA"))
