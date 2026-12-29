extends "res://tests/gw_gpu.gd"
## Llamadas de dibujo de verdad en cada sitio, con y sin lo que tapan los muros. LL_SITIOS=cocina,…
func _parte1() -> void:
	RenderingServer.render_loop_enabled = false
	await _prepara()
	RenderingServer.render_loop_enabled = false
	var vp := get_viewport()
	for s in OS.get_environment("LL_SITIOS").split(",", false):
		var q: Array = SITIOS[s]
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		pl.global_position = q[1]
		mira(q[2])
		for i in 90:
			await get_tree().physics_frame
		pl.global_position = q[1]
		mira(q[2])
		RenderingServer.render_loop_enabled = true
		for oc in [true, false]:
			vp.use_occlusion_culling = oc
			for i in 3:
				await RenderingServer.frame_post_draw
			var ll := []
			for tipo in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
				ll.append("%d (%dk)" % [RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), tipo, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), tipo, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000])
			printerr("LL %s muros %s: %s + sombras %s" % [s, "tapan" if oc else "no tapan", ll[0], ll[1]])
		RenderingServer.render_loop_enabled = false
