extends SceneTree
## Lo usa tools/parche.py: hace un .pck con los archivos sueltos de un pedido.json ({sale, van: [[ruta en res://, archivo]]}).
func _init() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var p := PCKPacker.new()
	var e := p.pck_start(d["sale"])
	for x in d["van"]:
		e = e if e != OK else p.add_file(x[0], x[1])
	e = e if e != OK else p.flush()
	quit(0 if e == OK else 1)
