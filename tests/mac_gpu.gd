extends "res://tests/mac_perf.gd"
## Lo que tarda la gráfica de verdad, sin esperar a la pantalla: dibuja muchos fotogramas seguidos sin enseñarlos (force_draw).
func _d(n: String, veces := 60) -> float:
	var vp := get_viewport().get_viewport_rid()
	for i in 6: RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var t0 := Time.get_ticks_usec()
	var c := 0.0
	var g := 0.0
	for i in veces:
		RenderingServer.force_draw(false)
		c += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	var me := (Time.get_ticks_usec() - t0) / 1000.0 / veces
	var ll := []
	for tipo in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		ll.append("%d/%dk" % [RenderingServer.viewport_get_render_info(vp, tipo, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp, tipo, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000])
	printerr("MACG   %-34s %6.2f ms   procesador %5.2f   reloj de la gráfica %5.2f   %s + sombras %s" % [n, me, c / veces, g / veces, ll[0], ll[1]])
	await get_tree().process_frame
	return me

func _mide(s: String) -> void:
	var vp := get_viewport()
	var cal: GwCalidad = gw.cal
	for q in [gw.partida, gw.damian, gw.partida.lugares]:
		if q and q.get("_negro") is ColorRect: (q.get("_negro") as ColorRect).color.a = 0.0
	for i in 240: await get_tree().process_frame      # que se acaben los fundidos y los sombreados
	for q in [gw.partida, gw.damian, gw.partida.lugares]:
		if q and q.get("_negro") is ColorRect: (q.get("_negro") as ColorRect).visible = false
	Engine.time_scale = 0.0
	RenderingServer.render_loop_enabled = false
	var NAT := Vector2(vp.size)
	var ESC := sqrt(576000.0 / float(vp.size.x * vp.size.y))
	for N in [3, 1]:
		cal.pon(N)
		vp.scaling_3d_scale = ESC
		vp.msaa_3d = Viewport.MSAA_2X
		for i in 30: RenderingServer.force_draw(false)
		await get_tree().process_frame
		printerr("MACG %s · N%d · 3D %s de %s" % [s, N, NAT * ESC, NAT])
		if N == 3 and OS.get_environment("MAC_FOTOS") != "":
			vp.scaling_3d_scale = 0.75
			RenderingServer.force_draw(false)
			vp.get_texture().get_image().save_jpg(OS.get_environment("MAC_FOTOS") + "/" + s + ".jpg", 0.85)
			vp.scaling_3d_scale = ESC
		await _d("todo")
		var tl := vp.mesh_lod_threshold
		for e in [0.72, 1.0, 1.5, 2.0]:
			vp.scaling_3d_scale = e
			await _d("a %.1f millones de puntos" % (NAT.x * NAT.y * e * e / 1e6), 40)
		vp.msaa_3d = Viewport.MSAA_DISABLED
		await _d("a 2.0 sin suavizar", 40)
		vp.msaa_3d = Viewport.MSAA_2X
		vp.scaling_3d_scale = ESC
		vp.disable_3d = true
		await _d("sin nada 3D")
		vp.disable_3d = false
		var cl := gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x.visible)
		for x in cl: x.visible = false
		await _d("sin capas de pantalla (%d)" % cl.size())
		vp.disable_3d = true
		await _d("sin nada de nada")
		vp.disable_3d = false
		for x in cl: x.visible = true
		vp.mesh_lod_threshold = 0.0
		await _d("con todo el detalle", 40)
		vp.mesh_lod_threshold = 60.0
		await _d("con el mínimo detalle", 40)
		vp.mesh_lod_threshold = tl
		var lz: Array = gw.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree() and x.shadow_enabled)
		for x in lz: x.shadow_enabled = false
		await _d("sin sombras (%d luces)" % lz.size())
		for x in lz: x.shadow_enabled = true
		var li := StandardMaterial3D.new()
		li.albedo_color = Color(0.4, 0.4, 0.4)
		var antes := []
		for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
			antes.append([g, g.material_override])
			g.material_override = li
		await _d("material liso")
		vp.scaling_3d_scale = 2.0
		await _d("material liso, a 2.0", 40)
		vp.scaling_3d_scale = ESC
		for a in antes:
			if is_instance_valid(a[0]): a[0].material_override = a[1]
		await _d("todo otra vez")
	RenderingServer.render_loop_enabled = true
	Engine.time_scale = 1.0
