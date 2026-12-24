extends Node3D
## Fotos del final: la máscara y el abrazo (y las cosas que hace Damian en casa). AF_FOTOS=carpeta [AF_SOLO=mascara,abrazo]
func _ready() -> void:
	var dir := OS.get_environment("AF_FOTOS")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.05, 0.06)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.52, 0.6)
	env.environment.ambient_light_energy = 0.5
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(env)
	for q in [[Vector3(1.6, 2.4, 1.6), Color(1, 0.75, 0.5), 5.0], [Vector3(-1.8, 1.4, 0.2), Color(1, 0.7, 0.45), 3.0]]:
		var l := OmniLight3D.new()
		l.light_color = q[1]
		l.light_energy = q[2]
		l.omni_range = 6.0
		add_child(l)
		l.position = q[0]
	var su := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	su.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.2, 0.18, 0.17)
	su.material_override = sm
	add_child(su)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	var d := GwDamianModelo.new()
	add_child(d)
	d.position = Vector3(0, 0, 0.4)
	d.rotation.y = PI
	var solo := OS.get_environment("AF_SOLO").split(",", false)
	if solo.is_empty() or "abrazo" in solo or "mascara" in solo:
		d.haz("mascara", 0.0)
	await _espera(0.1)
	var n := 0
	if solo.is_empty() or "mascara" in solo:
		for x in [1.4, 2.4, 2.5, 3.2, 4.2, 5.55]:
			d.anim.seek(x, true)
			if x > 2.45:
				d.quitar_mascara()
			await _espera(0.12)
			d.anim.speed_scale = 0.0
			cam.global_position = Vector3(0.55, 1.6, -1.5)
			cam.look_at(Vector3(0, 1.45, 0.3))
			await _foto("%s/mascara_%d.jpg" % [dir, n])
			n += 1
	if solo.is_empty() or "abrazo" in solo:
		d.quitar_mascara()
		d.anim.seek(5.5, true)
		await _espera(0.1)
		d.suelta_mascara(0.0)
		var m := GwMadreModelo.new()
		add_child(m)
		m.gesto({"neutra": 1.0, "pena": 0.7}, 9.0)
		for x in [0.6, 1.3, 2.15]:
			d.otra_vez("abraza", 0.0, 0.0, x)
			m.haz("abraza", 0.0)
			m.anim.seek(x, true)
			m.anim.speed_scale = 0.0
			await _espera(0.6)
			for v in [[Vector3(2.2, 1.5, -0.6), "a"], [Vector3(-1.9, 1.7, -0.9), "b"], [Vector3(1.0, 1.75, 1.7), "c"]]:
				if x < 2.0 and v[1] != "a":
					continue
				cam.global_position = v[0]
				cam.look_at(Vector3(0, 1.15, 0.2))
				await _foto("%s/abrazo_%d%s.jpg" % [dir, n, v[1]])
			n += 1
		m.queue_free()
	for q in ["sentado:0.75", "sentado:3.6", "afila:1.0", "sirve:1.1", "deja:1.7"]:
		var k: String = q.get_slice(":", 0)
		if not solo.is_empty() and not k in solo:
			continue
		if d.mascara == null:
			d.toma("hacha")
		d.lleva("greywood/hogar/radio_mano", 0.22, false, Vector3(0, 0.055, 0.012)) if k == "sentado" else (d.lleva("greywood/hogar/plato_guiso", 0.24, true) if k == "deja" else d.lleva(""))
		d.otra_vez(k, 0.0, 0.0, float(q.get_slice(":", 1)))
		await _espera(0.6)
		cam.global_position = Vector3(1.3, 1.5, -1.9)
		cam.look_at(Vector3(0, 0.55 if k in ["sentado", "deja"] else 1.05, 0.3))
		await _foto("%s/%s_%d.jpg" % [dir, k, n])
		n += 1
	get_tree().quit()

func _espera(s: float) -> void:
	for i in int(s * 60.0):
		await get_tree().process_frame

func _foto(r: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(r, 0.92)
	print("FOTO ", r)
