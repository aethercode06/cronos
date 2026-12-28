extends SceneTree
## godot --headless --path . -s tools/greywood/luz/a_res.gd : capas.bin → capas.res (un parche solo lleva recursos)
func _init() -> void:
	var r := Resource.new()
	r.set_meta("b", FileAccess.get_file_as_bytes("res://greywood/luz/capas.bin"))
	print("capas.res ", ResourceSaver.save(r, "res://greywood/luz/capas.res"))
	quit()
