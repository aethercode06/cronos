extends Node3D
## Lo que cuesta por píxel cada sombreado, en el dibujo del teléfono (Vulkan móvil, por software): un plano que llena la pantalla. Dos veces: tal
## cual y en su versión para teléfono. Vale la proporción, no los milisegundos.
func _ready() -> void:
	GwLuz.prepara()
	RenderingServer.global_shader_parameter_add("evan_pos", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, -99, 0, 0.7))
	var img := Image.create(1176, 1038, false, Image.FORMAT_RGBAH)
	img.fill(Color(0.3, 0.3, 0.3, 1.0))
	RenderingServer.global_shader_parameter_set("gi_atlas", ImageTexture.create_from_image(img))
	var c := Camera3D.new()
	add_child(c)
	c.position = Vector3(0, 1.6, 1.6)
	var l := SpotLight3D.new()
	add_child(l)
	l.position = c.position
	var ru := load("res://greywood/texturas/ruido.png")
	var q := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.orientation = PlaneMesh.FACE_Z
	pm.size = Vector2(6, 6)
	q.mesh = pm
	q.position = Vector3(0, 1.6, 0)
	add_child(q)
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var pbr := {"tex_color": "res://zarek/texturas/WoodFloor043/color.jpg", "tex_normal": "res://zarek/texturas/WoodFloor043/normal.jpg", "tex_rough": "res://zarek/texturas/WoodFloor043/rough.jpg", "tex_ao": "res://zarek/texturas/WoodFloor043/ao.jpg", "capas_color": "res://greywood/texturas/papeles_color.jpg", "capas_normal": "res://greywood/texturas/papeles_normal.jpg", "mapa": "res://greywood/texturas/mapa_casa.png", "t_color": "res://zarek/texturas/Wood066/color.jpg", "t_normal": "res://zarek/texturas/Wood066/normal.jpg"}
	var base := await _mide(q, null)
	print("SC   liso 1.00 (%.0f ms)" % base)
	for r in ["desgaste", "paredes", "mugre", "suelo_mezcla"]:
		var li := []
		for mo in [0, 1]:
			GwCalidad._movil = mo
			var m := ShaderMaterial.new()
			m.shader = GwCalidad.sombreado("res://greywood/%s.gdshader" % r)
			for p in m.shader.get_shader_uniform_list():
				var n := String(p["name"])
				if n == "ruido":
					m.set_shader_parameter(n, ru)
				elif pbr.has(n) and ResourceLoader.exists(pbr[n]):
					m.set_shader_parameter(n, load(pbr[n]))
				elif r == "suelo_mezcla" and n.length() == 2 and n[0] in "cnhar":
					m.set_shader_parameter(n, load("res://zarek/texturas/ScatteredLeaves009/%s.jpg" % {"c": "color", "n": "normal", "h": "height", "a": "ao", "r": "rough"}[n[0]]))
			for x in [["con_alturas", true], ["max_pasos", 4.0], ["trat_a", [Vector4(0, -1, 0, 0.5)]], ["trat_b", [Vector4(1, 1, 1, 2.0)]], ["planta_o", [Vector4(-20, -20, -8, 3), Vector4(-20, -20, -2.6, 3), Vector4(-20, -20, 0.8, 3), Vector4(-20, -20, 4.4, 3), Vector4(-20, -20, 7.9, 3)]], ["normal_k", 1.0], ["por_plantas", 1.0], ["goteras", 0.7]]:
				m.set_shader_parameter(x[0], x[1])
			li.append(await _mide(q, m))
		print("SC   %-14s completo %.2f · teléfono %.2f  (%d%% menos)" % [r, li[0] / base, li[1] / base, int(100 * (1.0 - li[1] / li[0]))])
	q.visible = false
	for mo in [0, 1]:
		GwCalidad._movil = mo
		var cl := CanvasLayer.new()
		var cr := ColorRect.new()
		cr.set_anchors_preset(Control.PRESET_FULL_RECT)
		var m := ShaderMaterial.new()
		m.shader = GwCalidad.sombreado("res://greywood/post.gdshader")
		m.set_shader_parameter("lineal", true)
		cr.material = m
		cl.add_child(cr)
		add_child(cl)
		print("SC   acabado %s %.2f" % [["completo", "teléfono"][mo], (await _mide(q, null)) / base])
		cl.queue_free()
	get_tree().quit()

func _mide(q: MeshInstance3D, m: Material) -> float:
	q.material_override = m if m else StandardMaterial3D.new()
	for i in 6:
		await RenderingServer.frame_post_draw
	var t := Time.get_ticks_usec()
	for i in 20:
		await RenderingServer.frame_post_draw
	return (Time.get_ticks_usec() - t) / 20000.0
