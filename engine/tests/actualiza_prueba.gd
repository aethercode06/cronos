extends Node
## La descarga por trozos contra un servidor local (ZAREK_ACTUALIZA=http://127.0.0.1:8099/parche.json).
func _ready() -> void:
	for r in [ZarekActualiza.NUEVA, ZarekActualiza.TROZOS, ZarekActualiza.LISTO]:
		if FileAccess.file_exists(r):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	var a := ZarekActualiza.empieza(get_tree())
	a.cambia.connect(func(t): print("ACT ", t))
	for i in 1200:
		await get_tree().process_frame
		if a.texto.contains("lista"):
			break
	var f := FileAccess.open(ZarekActualiza.LISTO, FileAccess.READ)
	print("ACT resultado ", f.get_length() if f else -1, " ", FileAccess.get_md5(ZarekActualiza.LISTO))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ZarekActualiza.LISTO))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ZarekActualiza.NUEVA))
	get_tree().quit()
