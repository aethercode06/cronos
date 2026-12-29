extends Node3D
## Los brazos de Evan con la malla de siempre y con la afinada (ligero.gd): BM=carpeta. Con xvfb + opengl3.
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OS.get_environment("BM"))
	var en := Environment.new()
	en.background_mode = Environment.BG_COLOR
	en.background_color = Color(0.2, 0.22, 0.25)
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color(1, 1, 1)
	en.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = en
	add_child(we)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.6, 0)
	cam.fov = 84.0
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	add_child(cam)
	cam.make_current()
	var ev := GwEvanBrazos.new()
	cam.add_child(ev)
	for vuelta in 2:
		for p in ["linterna", "llave", "cerilla"]:
			ev.pone(p) if ev.has_method("pone") else null
			for i in 20:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [OS.get_environment("BM"), p, "antes" if vuelta == 0 else "luego"])
			print("BM ", p, " asoma ", ev.asoma)
		if vuelta == 0:
			GwLigero.empieza()
			await GwLigero.haz(self, func(_k): await get_tree().process_frame, [], [ev])
			for m: MeshInstance3D in ev.find_children("*", "MeshInstance3D", true, false):
				if m.skin:
					print("BM ", m.name, " ", GwLigero.triangulos(m.mesh))
	get_tree().quit()
