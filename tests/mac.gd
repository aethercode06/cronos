extends Node
## Pone la actualización encima del APK (como el teléfono) y abre la prueba. La gráfica del Mac de GitHub solo admite 16 lectores de textura y el del
## filtro anisótropo es el 17: los sombreados que lo usan (paredes, suelos, muebles… la casa entera) no se dibujaban. Aquí van sin él.
const CON_ANI := ["greywood/paredes", "greywood/suelo_mezcla", "greywood/mugre", "greywood/desgaste", "greywood/vegetacion", "greywood/retrato_ojos", "greywood/suelo",
	"greywood/madre/pelo", "greywood/luz/material", "greywood/pelo/pelo", "greywood/damian/pelo", "greywood/evan/mano", "zarek/fachada", "zarek/torre", "zarek/suelo", "zarek/vegetacion"]
func _ready() -> void:
	var p := OS.get_environment("MAC_PCK")
	if p != "":
		printerr("MAC paquete ", ProjectSettings.load_resource_pack(p, true))
	var pk := PCKPacker.new()
	pk.pck_start("user://ani.pck")
	var n := 0
	for r in CON_ANI:
		var ru := "res://%s.gdshader" % r
		if not FileAccess.file_exists(ru): continue
		var t := FileAccess.get_file_as_string(ru)
		if not "_anisotropic" in t: continue
		var u := "user://ani_%d.gdshader" % n
		var f := FileAccess.open(u, FileAccess.WRITE)
		f.store_string(t.replace("_anisotropic", ""))
		f.close()
		pk.add_file(ru, ProjectSettings.globalize_path(u))
		n += 1
	pk.flush()
	printerr("MAC sin anisótropo: %d sombreados · %s" % [n, ProjectSettings.load_resource_pack("user://ani.pck", true)])
	Engine.set_meta("gw_contenido", 20)
	get_tree().change_scene_to_file.call_deferred(OS.get_environment("MAC_ESCENA"))
