extends "res://tests/gw_gpu.gd"
## De quién es la sombra que cuesta: cada luz sola (llamadas, triángulos y ms de la gráfica por software). SQ_SITIOS=vestibulo,cocina SQ_N=3
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	super._ready()

func _g(n: String) -> void:
	var vp := get_viewport().get_viewport_rid()
	for i in 3:
		await RenderingServer.frame_post_draw
	var g := 0.0
	for i in 2:
		await RenderingServer.frame_post_draw
		g += RenderingServer.viewport_get_measured_render_time_gpu(vp) * 0.5
	var ll := []
	for tipo in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		ll.append("%d (%dk)" % [RenderingServer.viewport_get_render_info(vp, tipo, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp, tipo, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000])
	print("SQ   %-34s gráfica %7.0f ms · vista %s · sombras %s" % [n, g, ll[0], ll[1]])

func _parte1() -> void:
	await _prepara()
	RenderingServer.render_loop_enabled = false
	var vp := get_viewport()
	gw.cal.midiendo = true
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	for s in OS.get_environment("SQ_SITIOS").split(",", false):
		var q: Array = SITIOS[s]
		Engine.time_scale = 1.0
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		pl.global_position = q[1]
		mira(q[2])
		for i in 90:
			await get_tree().physics_frame
		pl.global_position = q[1]
		mira(q[2])
		Engine.time_scale = 0.0
		gw.cal.pon(int(OS.get_environment("SQ_N")) if OS.get_environment("SQ_N") != "" else 3)
		RenderingServer.render_loop_enabled = true
		var ls := gw.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree())
		print("SQ ", s, " · N", gw.cal.nivel, " · ", ls.size(), " luces a la vista · atlas ", vp.positional_shadow_atlas_size)
		await _g("todo")
		await _g("todo (otra vez)")
		var cs := ls.filter(func(x): return x.shadow_enabled)
		for l in cs: l.shadow_enabled = false
		await _g("sin ninguna sombra")
		for l: Light3D in cs:
			l.shadow_enabled = true
			await _g("solo %s %s r%.0f cae %s" % [l.get_class().left(4), String(l.name).left(14), l.spot_range if l is SpotLight3D else (l.omni_range if l is OmniLight3D else 0.0), String(l.get_parent().name).left(12)])
			l.shadow_enabled = false
		for l in cs: l.shadow_enabled = true
		RenderingServer.render_loop_enabled = false
