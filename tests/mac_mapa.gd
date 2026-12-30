extends "res://tests/mac_gpu5.gd"
## Mapa de lo que cuesta cada sitio: la gráfica a 900 y a 520 líneas, con la linterna moviéndose, desde cientos de puntos de vista de la casa y del bosque,
## para saber en cuáles se pasa del tiempo de un fotograma. Al final, cuánto tarda el fotograma en que cambia la resolución. MM_N=n MM_SEMILLA=n
var _rng := RandomNumberGenerator.new()

func _sitio(j: int) -> Array:
	var sa: GwSalas = gw.salas
	if j % 6 == 5:                                   # fuera: alrededor de la casa, el camino y el bosque
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(14.0, 46.0)
		return [Vector3(cos(a) * r, 0.1, sin(a) * r), _rng.randf() * TAU]
	for k in 400:
		var s: Array = sa.salas[_rng.randi() % sa.salas.size()]
		var ca: Rect2 = (s[5] as Rect2).grow(-0.5)
		if ca.size.x <= 0.2 or ca.size.y <= 0.2: continue
		var p := ca.position + Vector2(_rng.randf(), _rng.randf()) * ca.size
		if not Geometry2D.is_point_in_polygon(p, s[2]): continue
		# mirando hacia lo más hondo de la sala, como quien entra; una de cada tres, a cualquier lado
		var c: Vector2 = (s[5] as Rect2).get_center() - p
		return [Vector3(p.x, float(s[3]) + 0.02, p.y), atan2(-c.x, -c.y) + _rng.randf_range(-0.6, 0.6) if j % 3 > 0 and c.length() > 0.6 else _rng.randf() * TAU]
	return [Vector3(0, 0.85, 3.2), 0.0]

func _pon(q: Array, n: int) -> void:
	Engine.time_scale = 1.0
	var t := Time.get_ticks_msec()
	var i := 0
	while i < n or Time.get_ticks_msec() - t < 480:      # (hay cosas que se rehacen cada tres o cuatro décimas)
		pl.global_position = q[0]
		pl.velocity = Vector3.ZERO
		pl.set_look(q[1], -0.08)
		i += 1
		await get_tree().process_frame
	Engine.time_scale = 0.0

func _info() -> Array:
	var vp := get_viewport().get_viewport_rid()
	var l := []
	for tipo in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		l.append(RenderingServer.viewport_get_render_info(vp, tipo, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		l.append(RenderingServer.viewport_get_render_info(vp, tipo, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000)
	return l

func _parte1() -> void:
	await _prepara()
	var vp := get_viewport()
	gw.cal.midiendo = true
	_rng.seed = int(OS.get_environment("MM_SEMILLA")) if OS.get_environment("MM_SEMILLA") != "" else 11
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	for i in 5: await get_tree().process_frame
	get_window().size = Vector2i(3088, 1440)
	for i in 20: await get_tree().process_frame
	printerr("MAC ventana ", vp.size, " · ", RenderingServer.get_video_adapter_name(), " · móvil ", GwCalidad.movil())
	carga(14, {"nora": true, "hoja": true, "abel": true})
	re.recolocar()
	gw.damian.set_meta("foto", true)
	gw.madre.set_meta("foto", true)
	for i in 60: await get_tree().process_frame
	for q in [gw.partida, gw.damian, gw.partida.lugares]:
		if q and q.get("_negro") is ColorRect:
			(q.get("_negro") as ColorRect).color.a = 0.0
			(q.get("_negro") as ColorRect).visible = false
	gw.cal.pon(1)
	mueve = true
	RenderingServer.render_loop_enabled = false
	var alto := float(vp.size.y)
	var n := int(OS.get_environment("MM_N")) if OS.get_environment("MM_N") != "" else 240
	var l := []
	for j in n:
		var q := _sitio(j)
		await _pon(q, 14)
		vp.scaling_3d_scale = 900.0 / alto
		var a := _t(5, 3)
		var cp := RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()
		vp.scaling_3d_scale = 520.0 / alto
		var b := _t(5, 3)
		var i := _info()
		var x := [a, b, cp, gw._donde(q[0]), q, i, j]
		l.append(x)
		printerr("MAPA %d;%s;%.2f;%.2f;%.2f;%.1f;%.2f;%.2f;%.2f;%d;%d;%d;%d" % [j, x[3], q[0].x, q[0].y, q[0].z, rad_to_deg(q[1]), a, b, cp, i[0], i[1], i[2], i[3]])
	l.sort_custom(func(x, y): return x[0] > y[0])
	var ms := l.map(func(x): return x[0])
	printerr("MAPA a 900 líneas: mediana %.1f ms · una de cada diez %.1f · una de cada veinte %.1f · peor %.1f" % [ms[n / 2], ms[n / 10], ms[n / 20], ms[0]])
	# ---- cuánto tarda el fotograma en que cambia la resolución
	await _pon([Vector3(0.0, 0.85, 3.2), 0.0], 14)
	for par in [[0.625, 0.56], [0.625, 0.36]]:
		var dif := []
		for k in 16:
			vp.scaling_3d_scale = par[k % 2]
			for i in 3: _dib()
			RenderingServer.force_sync()
			var t0 := Time.get_ticks_usec()
			_dib()
			var t1 := Time.get_ticks_usec()
			vp.scaling_3d_scale = par[(k + 1) % 2]
			_dib()
			var t2 := Time.get_ticks_usec()
			_dib()
			var t3 := Time.get_ticks_usec()
			_dib()
			var t4 := Time.get_ticks_usec()
			dif.append("%.1f→%.1f,%.1f,%.1f" % [(t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, (t4 - t3) / 1000.0])
		printerr("MAPA cambiar de %.2f a %.2f (ms: antes → el del cambio, los dos siguientes): %s" % [par[0], par[1], " · ".join(PackedStringArray(dif))])
	for k in mini(14, n):
		var x: Array = l[k]
		await _pon(x[4], 14)
		vp.scaling_3d_scale = 0.625
		_dib()
		_dib()
		printerr("MAPA foto %d: %s %.1f ms" % [k, x[3], x[0]])
		vp.get_texture().get_image().save_jpg("%s/mapa_%02d_%d.jpg" % [OS.get_environment("MAC_FOTOS"), k, int(x[0] * 10.0)], 0.8)
	printerr("MAC FIN")
	get_tree().quit()
