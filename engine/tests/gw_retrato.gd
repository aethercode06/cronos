extends Node3D
## Primeros planos de los dos, a media luz, para las láminas y la portada: RT_FOTOS=carpeta [RT_SOLO=nombre,…]
## [nombre, quién, animación, segundo, gesto, cámara x y z, mira x y z, fov, luz (x y z)]
const T := [
	["damian_cara", "damian", "quieto", 1.0, "", [0.16, 1.62, 0.95, 0.0, 1.66, 0.0, 40.0], [1.1, 2.3, 0.5]],
	["damian_frente", "damian", "quieto", 1.0, "", [0.06, 1.58, 0.85, 0.02, 1.67, 0.0, 38.0], [0.75, 2.2, 1.2]],
	["damian_icono", "damian", "quieto", 1.0, "", [0.03, 1.60, 0.72, 0.03, 1.665, 0.0, 30.0], [0.85, 2.05, 1.0]],
	["damian_golpe", "damian", "golpe_2", 1.15, "", [0.05, 1.05, 2.1, 0.0, 1.5, 0.0, 58.0], [0.9, 1.6, 2.2]],
	["madre_cara", "madre", "quieta", 1.0, "grito", [0.02, 1.5, 0.78, 0.02, 1.6, 0.0, 42.0], [-0.8, 1.9, 1.2]],
	["madre_alcanza", "madre", "atrapa", 0.42, "grito", [0.0, 1.5, 1.15, 0.0, 1.5, 0.0, 66.0], [0.7, 1.9, 1.5]],
	["madre_sonrie", "madre", "quieta", 1.0, "sonrisa", [0.02, 1.52, 0.72, 0.02, 1.61, 0.0, 40.0], [0.8, 2.0, 0.9]],
]
func _ready() -> void:
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color.BLACK
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.4, 0.45, 0.55)
	we.environment.ambient_light_energy = 0.06
	we.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(we)
	var cam := Camera3D.new()
	add_child(cam)
	var l := SpotLight3D.new()
	add_child(l)
	l.light_energy = 6.0
	l.spot_angle = 34.0
	l.spot_range = 8.0
	l.shadow_enabled = true
	var b := SpotLight3D.new()
	add_child(b)
	b.light_energy = 3.0
	b.light_color = Color(0.6, 0.75, 1.0)
	b.spot_angle = 40.0
	b.spot_range = 8.0
	var solo := OS.get_environment("RT_SOLO").split(",", false)
	for x in T:
		if solo.size() > 0 and not x[0] in solo:
			continue
		var m: Node3D
		if x[1] == "madre":
			m = GwMadreModelo.new()
		else:
			m = GwDamianModelo.new()
		add_child(m)
		if x[1] == "damian":
			m.toma("hacha")
		m.haz(x[2])
		if x[4] != "":
			m.gesto(x[4], 20.0)
		var c: Array = x[5]
		cam.position = Vector3(c[0], c[1], c[2])
		cam.look_at(Vector3(c[3], c[4], c[5]))
		cam.fov = c[6]
		l.position = Vector3(x[6][0], x[6][1], x[6][2])
		l.look_at(Vector3(0, 1.45, 0))
		b.position = Vector3(-float(x[6][0]) * 1.2, 2.0, -1.3)
		b.look_at(Vector3(0, 1.5, 0))
		RenderingServer.render_loop_enabled = false
		var t := 0.0
		while t < float(x[3]):
			await get_tree().process_frame
			t += get_process_delta_time()
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("RT_FOTOS"), x[0]], 0.95)
		print("RT ", x[0])
		m.queue_free()
		await get_tree().process_frame
	get_tree().quit()
