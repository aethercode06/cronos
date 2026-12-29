extends "res://tests/gw_relato.gd"
## Qué cuesta dibujar: con el mismo dibujo del teléfono (Vulkan móvil, por software) y quitando una cosa cada vez. Los milisegundos no son los del
## teléfono; lo que vale es la proporción. GG_SITIOS=cocina,vestibulo,bosque… GG_N=fotogramas por medida
const SITIOS := {"vestibulo": [2, Vector3(0.0, 0.85, 3.2), Vector3(0.0, 1.6, -4)], "cocina": [14, Vector3(8.0, 0.85, -7.0), Vector3(4.5, 1.6, -4.0)],
	"salon": [14, Vector3(-6.5, 0.85, 5.5), Vector3(-9.5, 1.5, 1.0)], "segunda": [19, Vector3(0, 4.45, 2), Vector3(0, 5.8, -6)],
	"comedor": [2, Vector3(4.0, 0.85, 4.0), Vector3(9.0, 1.4, 2.0)], "pasillo": [2, Vector3(1.0, 0.85, -4.5), Vector3(-2.0, 1.6, 8)], "sotano": [24, Vector3(1.0, -2.55, 2.0), Vector3(-6, -1.2, -2)], "bosque": [10, Vector3(24, 0.1, -30), Vector3(40, 1.6, -44)], "porche": [2, Vector3(0, 0.1, 22), Vector3(0, 4, 0)]}
func _m(n: String, base: Array = []) -> Array:
	var vp := get_viewport().get_viewport_rid()
	var k := int(OS.get_environment("GG_N")) if OS.get_environment("GG_N") != "" else 5
	for i in 3:
		await RenderingServer.frame_post_draw
	var g := 0.0
	var c := 0.0
	var t0 := Time.get_ticks_usec()
	for i in k:
		await RenderingServer.frame_post_draw
		g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		c += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	var w := (Time.get_ticks_usec() - t0) / 1000.0 / k
	var ll := []
	for tipo in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		ll.append("%d/%dk" % [RenderingServer.viewport_get_render_info(vp, tipo, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp, tipo, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000])
	print("GG   %-22s gráfica %6.0f  procesador %5.1f  entero %6.0f  llamadas/triángulos %s + sombras %s%s" % [n, g / k, c / k, w, ll[0], ll[1], "" if base.is_empty() else "   → ahorra %d%% gráfica, %d%% entero" % [100 * (1 - g / k / maxf(0.01, base[0])), 100 * (1 - w / maxf(0.01, base[1]))]])
	return [g / k, w]

func _parte1() -> void:
	await _prepara()
	var vp := get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	Engine.time_scale = 0.0
	print("GG hijos: ", ", ".join(gw.get_children().filter(func(x): return x is Node3D or x is CanvasLayer).map(func(x): return String(x.name))))
	var cuales := OS.get_environment("GG_SITIOS").split(",", false) if OS.get_environment("GG_SITIOS") != "" else PackedStringArray(SITIOS.keys())
	for s in cuales:
		var q: Array = SITIOS[s]
		Engine.time_scale = 1.0
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		pl.global_position = q[1]
		mira(q[2])
		for i in 12:
			await get_tree().process_frame
		pl.global_position = q[1]
		mira(q[2])
		Engine.time_scale = 0.0
		print("GG ", s, " · resolución 3D ", vp.scaling_3d_scale, " · ventana ", vp.size)
		var b: Array = await _m("todo")
		var fl := [gw.flash, gw.get("flash_halo"), gw.get("flash_rebote")]
		var ve := []
		for f in fl:
			ve.append(f != null and f.visible)
			if f: f.light_energy *= 0.0
		var g0 := []
		for f in fl:
			if f: f.visible = false
		await _m("sin linterna", b)
		for i in 3:
			if fl[i]: fl[i].visible = ve[i]
		if gw.flash:
			gw.flash.shadow_enabled = false
			await _m("linterna sin sombra", b)
			gw.flash.shadow_enabled = true
		gw.luna.shadow_enabled = false
		await _m("luna sin sombra", b)
		gw.luna.visible = false
		await _m("sin luna", b)
		gw.luna.visible = true
		gw.luna.shadow_enabled = true
		var ls := gw.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree() and not x in fl and x != gw.luna)
		print("GG   luces dadas: ", ls.map(func(x): return "%s%s" % [x.name, "*" if x.shadow_enabled else ""]))
		for x in ls: x.visible = false
		await _m("sin las demás luces", b)
		for x in ls: x.visible = true
		var cl := gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x.visible)
		for x in cl: x.visible = false
		await _m("sin capas de pantalla", b)
		for x in cl: x.visible = true
		vp.msaa_3d = Viewport.MSAA_DISABLED
		await _m("sin msaa", b)
		vp.msaa_3d = Viewport.MSAA_2X
		vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
		await _m("sin iluminar", b)
		vp.debug_draw = Viewport.DEBUG_DRAW_DISABLED
		var e: Environment = gw.env
		e.fog_enabled = false
		await _m("sin niebla", b)
		e.fog_enabled = true
		for h in gw.get_children():
			if h is Node3D and h.visible and not h is Light3D and h != pl:
				h.visible = false
				await _m("sin " + String(h.name), b)
				h.visible = true
		vp.scaling_3d_scale *= 0.5
		await _m("media resolución", b)
		vp.scaling_3d_scale *= 2.0
