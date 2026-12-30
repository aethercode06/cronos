extends "res://tests/mac_gpu4.gd"
## De qué está hecho lo que no depende de la finura ni de los triángulos. Dos números por renglón: lo que tarda un fotograma tras otro, y «pedirlo» =
## lo que tarda el procesador en pedirlo con la gráfica parada (si son iguales, frena el procesador; si pedirlo es mucho menos, la gráfica).
var _b0 := 0.0
var _c0 := 0.0

func _pide() -> float:
	var l := []
	for i in 24:
		OS.delay_msec(12)
		var t0 := Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		l.append((Time.get_ticks_usec() - t0) / 1000.0)
	l.sort()
	return l[6]

func _q6(n: String, pon: Callable, quita: Callable) -> void:
	pon.call()
	await _asienta()
	var t := _t(10, 6)
	var c := _pide()
	quita.call()
	await _asienta()
	var b := _t(10, 6)
	var cb := _pide()
	printerr("MACG   %-44s %5.2f ms · pedirlo %5.2f   (todo: %.2f/%.2f → %.2f/%.2f)" % [n, t, c, _b0, _c0, b, cb])
	_b0 = b
	_c0 = cb

func _clases(s: String) -> void:
	var vp := get_viewport()
	var sa: Variant = gw.get("salas")
	if sa: sa.fija = true
	var cal: GwCalidad = gw.cal
	cal.pon(1)
	vp.scaling_3d_scale = 0.36
	vp.msaa_3d = Viewport.MSAA_2X
	await _asienta()
	_b0 = _t(10, 6)
	_c0 = _pide()
	printerr("MACG --- %s a 0.36: %.2f ms · pedirlo %.2f · oclusión %s · mallas en la escena %d" % [s, _b0, _c0, vp.use_occlusion_culling, gw.find_children("*", "GeometryInstance3D", true, false).size()])
	var en: Environment = gw.env
	var vis := func(l: Array, si: bool):
		for g in l: g.visible = si
	var bg := en.background_mode
	var am := en.ambient_light_source
	var rf := en.reflected_light_source
	await _q6("sin cielo", func():
		en.background_mode = Environment.BG_COLOR
		en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		en.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED, func():
		en.background_mode = bg
		en.ambient_light_source = am
		en.reflected_light_source = rf)
	if en.sky:
		var pm := en.sky.process_mode
		await _q6("el cielo no se rehace a trozos (QUALITY)", func(): en.sky.process_mode = Sky.PROCESS_MODE_QUALITY, func(): en.sky.process_mode = pm)
		var rs := en.sky.radiance_size
		await _q6("el cielo reflejado, a 32", func(): en.sky.radiance_size = Sky.RADIANCE_SIZE_32, func(): en.sky.radiance_size = rs)
	var oc := vp.use_occlusion_culling
	await _q6("sin el recorte por oclusión del motor", func(): vp.use_occlusion_culling = false, func(): vp.use_occlusion_culling = oc)
	var pa_ := gw.find_children("*", "GPUParticles3D", true, false) + gw.find_children("*", "CPUParticles3D", true, false)
	pa_ = pa_.filter(func(x): return x.is_visible_in_tree())
	await _q6("sin partículas (%d)" % pa_.size(), func(): vis.call(pa_, false), func(): vis.call(pa_, true))
	var gente: Array = [gw.damian, gw.madre].filter(func(x): return x and x.visible)
	await _q6("sin Damian ni ella", func(): vis.call(gente, false), func(): vis.call(gente, true))
	var br: Variant = gw.evan.mano.brazos if gw.get("evan") and gw.evan.get("mano") and gw.evan.mano.get("brazos") else null
	if br is Node3D:
		await _q6("sin manos", func(): br.visible = false, func(): br.visible = true)
	await _q6("sin tabla de color", func(): en.adjustment_enabled = false, func(): en.adjustment_enabled = true)
	await _q6("sin suavizar bordes", func(): vp.msaa_3d = Viewport.MSAA_DISABLED, func(): vp.msaa_3d = Viewport.MSAA_2X)
	var hd := vp.use_hdr_2d
	await _q6("sin HDR en 2D", func(): vp.use_hdr_2d = false, func(): vp.use_hdr_2d = hd)
	var at := vp.positional_shadow_atlas_size
	await _q6("sombras a 512", func(): vp.positional_shadow_atlas_size = 512, func(): vp.positional_shadow_atlas_size = at)
	var con: Array = gw.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree() and x.shadow_enabled)
	await _q6("sin ninguna sombra (%d)" % con.size(), func(): for x in con: x.shadow_enabled = false, func(): for x in con: x.shadow_enabled = true)
	var capas: Array = gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x.visible)
	await _q6("sin capas de pantalla (%d)" % capas.size(), func(): vis.call(capas, false), func(): vis.call(capas, true))
	for no in ["BosqueReal", "casa", "Interior", "terreno", "Molduras", "Puertas"]:
		var h: Node3D = gw.get_node_or_null(NodePath(no))
		if h == null: h = gw.find_child(no, false, false)
		if h and h.visible: await _q6("sin " + no, func(): h.visible = false, func(): h.visible = true)
	var todo: Array = gw.get_children().filter(func(x): return x is Node3D and x.visible and x != pl)
	await _q6("con 3D pero sin nada (%d nodos fuera)" % todo.size(), func(): vis.call(todo, false), func(): vis.call(todo, true))
	await _q6("sin 3D", func(): vp.disable_3d = true, func(): vp.disable_3d = false)
	await _q6("sin 3D ni capas", func():
		vp.disable_3d = true
		vis.call(capas, false), func():
		vp.disable_3d = false
		vis.call(capas, true))
	# en qué se va el tiempo del procesador
	OS.create_process("/usr/bin/sudo", ["/usr/bin/sample", str(OS.get_process_id()), "6", "1", "-file", OS.get_environment("MAC_FOTOS") + "/muestra_%s.txt" % s])
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 10000:
		RenderingServer.force_draw(false)
	OS.create_process("/usr/bin/sudo", ["/bin/chmod", "-R", "a+r", OS.get_environment("MAC_FOTOS")])
	if sa: sa.fija = false
