extends Node3D
func _ready() -> void:
	var c := Camera3D.new(); add_child(c); c.position = Vector3(0, 1.5, 3)
	for m: Node3D in [GwDamianModelo.new(), GwMadreModelo.new()]:
		add_child(m)
		m.haz("quieto" if m is GwDamianModelo else "quieta")
		var v: GwVivo = m.vivo
		for q in [1.0, 0.0]:
			var t := 0
			for i in 60: await get_tree().process_frame
			v.dedos = {"Left": q, "Right": q}
			for i in 400:
				var a := Time.get_ticks_usec()
				v._process_modification_with_delta(0.016)
				t += Time.get_ticks_usec() - a
			print("%s dedos %.0f: %.3f ms" % [m.get_script().resource_path.get_file(), q, t / 400.0 / 1000.0])
	get_tree().quit()
