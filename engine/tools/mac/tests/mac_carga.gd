extends "res://tests/gw_relato.gd"
## Recién puesta la actualización (sin nada preparado): qué hace la carga, y a cómo va la partida nada más empezar y después.
var _t0 := Time.get_ticks_msec()
var _ult := 0
var _us := 0
var _ds := []
func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	super()

func _c() -> Array:
	return [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW,
		Performance.PIPELINE_COMPILATIONS_SPECIALIZATION].map(func(x): return int(Performance.get_monitor(x)))

func _process(d: float) -> void:
	super(d)
	var t := Time.get_ticks_usec()
	if _us > 0: _ds.append((t - _us) / 1000.0)
	_us = t
	if Time.get_ticks_msec() - _ult > 4000 and _ds.size() > 0:
		_ult = Time.get_ticks_msec()
		_ds.sort()
		printerr("MACG %s t %.0f s · %s · fotograma %.1f ms, peor %.0f · %.0f MB · %s" % [OS.get_environment("MAC_QUE"), (Time.get_ticks_msec() - _t0) / 1000.0, _c(), _ds[_ds.size() / 2], _ds[-1],
			OS.get_static_memory_usage() / 1048576.0, gw._carga_txt.text if gw and gw.get("_carga") != null and is_instance_valid(gw._carga_txt) else "jugando"])
		_ds = []

func _parte1() -> void:
	printerr("MACG %s empieza la partida · %.0f s · %s" % [OS.get_environment("MAC_QUE"), (Time.get_ticks_msec() - _t0) / 1000.0, _c()])
	await _prepara()
	gw.cal.midiendo = true
	RenderingServer.render_loop_enabled = false
	var vp := get_viewport()
	vp.scaling_3d_scale = sqrt(1.6e6 / (vp.size.x * vp.size.y))
	var si := []
	var por := {"0": 10, "1": 6, "2": 3, "-1": 5}
	for s in _sitios_de(por): si.append(s)
	for vuelta in 3:
		var todo := []
		var a := _c()
		for s in si:
			var l := []
			for k in 4:
				gw.flash.visible = k != 3
				for i in 10:
					pl.global_position = s[1]
					pl.velocity = Vector3.ZERO
					pl.set_look(k * PI * 0.5 + 0.02 * i, -0.1)
					await get_tree().process_frame
					var t := Time.get_ticks_usec()
					RenderingServer.force_draw(false)
					l.append((Time.get_ticks_usec() - t) / 1000.0)
			todo.append_array(l)
			l.sort()
			if vuelta != 1:
				printerr("MACG %s vuelta %d %s: %.1f ms, peor %.0f · %s" % [OS.get_environment("MAC_QUE"), vuelta, s[0], l[l.size() / 2], l[-1], _c()])
			if vuelta == 0 and s[0] in ["Cocina", "Vestíbulo y escalera principal", "Comedor"]:
				vp.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [OS.get_environment("MAC_FOTOS"), OS.get_environment("MAC_QUE"), String(s[0]).left(6)], 0.85)
		todo.sort()
		var b := _c()
		printerr("MACG %s VUELTA %d a los %.0f s: mediana %.1f ms · una de cada veinte pasa de %.1f · peor %.0f · preparados jugando %s" % [OS.get_environment("MAC_QUE"), vuelta, (Time.get_ticks_msec() - _t0) / 1000.0,
			todo[todo.size() / 2], todo[todo.size() * 95 / 100], todo[-1], range(5).map(func(i): return b[i] - a[i])])
	get_tree().quit()

func _sitios_de(cuantas: Dictionary) -> Array:
	var l := [["fuera", Vector3(0, 0.3, 22.0)], ["fuera", Vector3(24, 0.1, -30)]]
	for lv in cuantas:
		var salas := []
		for s in gw.datos["suelos"]:
			if String(s["lv"]) != lv or s.get("ext", false):
				continue
			var po := PackedVector2Array()
			var c := Vector2.ZERO
			for q in s["p"]:
				po.append(Vector2(float(q[0]), float(q[1])))
				c += po[-1] / float((s["p"] as Array).size())
			if not Geometry2D.is_point_in_polygon(c, po):
				continue
			var a := 0.0
			for i in po.size():
				a += po[i].cross(po[(i + 1) % po.size()]) * 0.5
			salas.append([absf(a), String(s["n"]), Vector3(c.x, float(s["y"]) + 0.05, c.y)])
		salas.sort_custom(func(x, y): return x[0] > y[0])
		for s in salas.slice(0, cuantas[lv]):
			l.append([s[1], s[2]])
	return l

