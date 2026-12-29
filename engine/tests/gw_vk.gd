extends "res://tests/gw_gpu.gd"
## Fotos y cuentas con el dibujo del teléfono (Vulkan móvil por software: muy lento y con mucha memoria). VK_FOTOS=carpeta VK_SITIOS=vestibulo,porche
## VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run … --rendering-driver vulkan --rendering-method mobile
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	super._ready()

func _parte1() -> void:
	var de := OS.get_environment("VK_FOTOS") if OS.get_environment("VK_FOTOS") != "" else OS.get_environment("RE_FOTOS")
	DirAccess.make_dir_recursive_absolute(de)
	await _prepara()
	RenderingServer.render_loop_enabled = false
	var vp := get_viewport()
	gw.cal.midiendo = true
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	for s in OS.get_environment("VK_SITIOS").split(",", false):
		var q: Array = SITIOS[s]
		Engine.time_scale = 1.0
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		for i in 150:
			if i < 100:
				pl.global_position = q[1]
				pl.velocity = Vector3.ZERO
			mira(q[2])
			gw._t_rayo = 9999.0
			gw._rayo = 0.0
			await get_tree().physics_frame
		gw.cal.pon(int(OS.get_environment("VK_N")) if OS.get_environment("VK_N") != "" else 1)
		vp.scaling_3d_scale = 0.75
		Engine.time_scale = 0.0
		var t0 := Time.get_ticks_msec()
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await RenderingServer.frame_post_draw
			print("VK %s fotograma %d · %d ms · gráfica %.0f ms · %s" % [s, i, Time.get_ticks_msec() - t0, RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()), gw.cal.texto() if gw.cal.g > 0.0 else ""])
			t0 = Time.get_ticks_msec()
		var ll := []
		for tipo in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS]:
			ll.append("%d (%dk)" % [RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), tipo, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), tipo, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000])
		print("VK %s: vista %s · sombras %s · pantalla %s" % [s, ll[0], ll[1], ll[2]])
		vp.get_texture().get_image().save_png("%s/%s.png" % [de, s])
		RenderingServer.render_loop_enabled = false
	print("VK LISTO")
	get_tree().quit()
