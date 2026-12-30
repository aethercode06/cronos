extends "res://tests/gw_relato.gd"
## La casa dibujándose de verdad en un Mac M1 (gráfica por baldosas, como la del teléfono), con los ajustes del teléfono.
const SITIOS := {"vestibulo": [2, Vector3(0.0, 0.85, 3.2), Vector3(0.0, 1.6, -4)], "cocina": [14, Vector3(8.0, 0.85, -7.0), Vector3(4.5, 1.6, -4.0)],
	"salon": [14, Vector3(-6.5, 0.85, 5.5), Vector3(-9.5, 1.5, 1.0)], "segunda": [19, Vector3(0, 4.45, 2), Vector3(0, 5.8, -6)],
	"sotano": [24, Vector3(1.0, -2.55, 2.0), Vector3(-6, -1.2, -2)], "bosque": [10, Vector3(24, 0.1, -30), Vector3(40, 1.6, -44)], "porche": [2, Vector3(0, 0.1, 22), Vector3(0, 4, 0)]}
var _b := [0.0]
func _m(n: String, base := true) -> float:
	var vp := get_viewport().get_viewport_rid()
	for i in 12:
		await get_tree().process_frame
	var ms := []
	var c := 0.0
	var t0 := Time.get_ticks_usec()
	var ini := t0
	while Time.get_ticks_usec() - ini < 1200000 or ms.size() < 12:
		await get_tree().process_frame
		var t := Time.get_ticks_usec()
		ms.append((t - t0) / 1000.0)
		t0 = t
		c += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	var me := 0.0
	for x in ms: me += x
	me /= ms.size()
	ms.sort()
	var ll := []
	for tipo in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		ll.append("%d/%dk" % [RenderingServer.viewport_get_render_info(vp, tipo, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp, tipo, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000])
	printerr("MAC   %-26s %6.1f ms (mediana %6.1f)  dibujo-procesador %5.1f  %s + sombras %s%s" % [n, me, ms[ms.size() / 2], c / ms.size(), ll[0], ll[1], "" if base else "   → %+.1f ms" % (me - _b[0])])
	return me

func _parte1() -> void:
	await _prepara()
	var vp := get_viewport()
	gw.cal.midiendo = true
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if OS.get_environment("MAC_GRANDE") != "":      # los puntos de la pantalla del teléfono, aunque no quepan en la del Mac
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		for i in 5: await get_tree().process_frame
		get_window().size = Vector2i(3088, 1440)
		for i in 20: await get_tree().process_frame
	printerr("MAC ventana ", vp.size, " · ", RenderingServer.get_video_adapter_name(), " · móvil ", GwCalidad.movil())
	var cuales := OS.get_environment("MAC_SITIOS").split(",", false) if OS.get_environment("MAC_SITIOS") != "" else PackedStringArray(SITIOS.keys())
	for s in cuales:
		var q: Array = SITIOS[s]
		Engine.time_scale = 1.0
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		pl.global_position = q[1]
		mira(q[2])
		for i in 60:
			await get_tree().process_frame
		pl.global_position = q[1]
		mira(q[2])
		await _mide(s)
	printerr("MAC FIN")

func _mide(s: String) -> void:
	var vp := get_viewport()
	var cal: GwCalidad = gw.cal
	Engine.time_scale = 0.0
	cal.pon(3)
	var E0 := sqrt(576000.0 / float(vp.size.x * vp.size.y))
	vp.scaling_3d_scale = E0
	vp.msaa_3d = Viewport.MSAA_2X
	for i in 120:      # que acabe de preparar los sombreados
		await get_tree().process_frame
	printerr("MAC ", s, " · N3 · 3D ", Vector2(vp.size) * vp.scaling_3d_scale, " · sombreados ", Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW), "/", Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE), "/", Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))
	var dirf := OS.get_environment("MAC_FOTOS")
	if dirf != "":
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_jpg(dirf + "/" + s + ".jpg", 0.85)
	_b[0] = await _m("todo (como en el vídeo)")
	for k in [0.25, 0.5, 1.5, 2.0]:
		vp.scaling_3d_scale = minf(2.0, E0 * k)
		await _m("resolución ×%.2f" % (vp.scaling_3d_scale / E0), false)
	vp.scaling_3d_scale = E0
	vp.msaa_3d = Viewport.MSAA_DISABLED
	await _m("sin suavizar", false)
	vp.msaa_3d = Viewport.MSAA_2X
	vp.disable_3d = true
	await _m("sin nada 3D", false)
	vp.disable_3d = false
	var fl := [gw.flash, gw.flash_halo, gw.flash_rebote].filter(func(f): return f and f.visible)
	for f in fl: f.visible = false
	await _m("sin linterna", false)
	for f in fl: f.visible = true
	gw.flash.shadow_enabled = false
	await _m("linterna sin sombra", false)
	gw.flash.shadow_enabled = true
	var lv: bool = gw.luna.visible
	gw.luna.visible = false
	await _m("sin luna", false)
	gw.luna.visible = lv
	var ls := gw.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree() and not x in fl and x != gw.luna)
	for x in ls: x.visible = false
	await _m("sin otras luces (%d)" % ls.size(), false)
	for x in ls: x.visible = true
	var cl := gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x.visible)
	for x in cl: x.visible = false
	await _m("sin capas de pantalla", false)
	for x in cl: x.visible = true
	vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	await _m("sin iluminar", false)
	vp.debug_draw = Viewport.DEBUG_DRAW_DISABLED
	var li := StandardMaterial3D.new()
	li.albedo_color = Color(0.4, 0.4, 0.4)
	var antes := []
	for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
		antes.append([g, g.material_override])
		g.material_override = li
	await _m("todo con material liso", false)
	vp.scaling_3d_scale = E0 * 0.25
	await _m("liso y a un cuarto", false)
	vp.scaling_3d_scale = E0
	for a in antes: a[0].material_override = a[1]
	var e: Environment = gw.env
	e.fog_enabled = false
	await _m("sin niebla", false)
	e.fog_enabled = true
	for h in gw.get_children():
		if (h is Node3D or h is CanvasLayer) and h.visible and not h is Light3D and h != pl:
			h.visible = false
			var x: float = await _m("sin " + String(h.name).left(20), false)
			h.visible = true
	await _m("todo otra vez", false)
