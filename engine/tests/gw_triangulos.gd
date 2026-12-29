extends "res://tests/gw_gpu.gd"
## Quién pone los triángulos y las llamadas en cada sitio (de verdad: con lo que tapan los muros y el detalle por distancia). TR_SITIOS=…  TR_N=nivel
func _ready() -> void:
	RenderingServer.render_loop_enabled = OS.get_environment("GW_SIN_IMPOSTORES") == ""
	super._ready()

func _n() -> Array:
	var vp := get_viewport().get_viewport_rid()
	for i in 1:
		await RenderingServer.frame_post_draw
	var r := []
	for tipo in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		for q in [RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME]:
			r.append(RenderingServer.viewport_get_render_info(vp, tipo, q))
	return r

func _parte1() -> void:
	await _prepara()
	RenderingServer.render_loop_enabled = false
	gw.cal.midiendo = true
	for s in OS.get_environment("TR_SITIOS").split(",", false):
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
		gw._t_rayo = 9999.0
		gw._rayo = 0.0
		gw.atmosfera.actualizar(0.0)
		for i in 60:
			await get_tree().physics_frame
		Engine.time_scale = 0.0
		printerr("TR ", s, " luna a la vista: ", gw.luna.visible, " · dentro ", gw._k_dentro)
		gw.cal.pon(int(OS.get_environment("TR_N")) if OS.get_environment("TR_N") != "" else 3)
		RenderingServer.render_loop_enabled = true
		await _n()
		var b: Array = await _n()
		printerr("TR %s N%d: vista %d llamadas %dk triángulos · sombras %d y %dk" % [s, gw.cal.nivel, b[0], b[1] / 1000, b[2], b[3] / 1000])
		if OS.get_environment("TR_SOLO") != "":
			for nn in [1, 3]:
				gw.cal.pon(nn)
				await _n()
				b = await _n()
				printerr("TR %s N%d: vista %d llamadas %dk triángulos · sombras %d y %dk" % [s, nn, b[0], b[1] / 1000, b[2], b[3] / 1000])
			# en opengl3 cada luz con sombra vuelve a dibujar todo lo que alumbra; en el teléfono (Vulkan) no: lo de verdad es sin ellas
			var lz: Array = gw.find_children("*", "Light3D", true, false).filter(func(x): return x.shadow_enabled)
			for x in lz: x.shadow_enabled = false
			for nn in [1, 3]:
				gw.cal.pon(nn)
				await _n()
				b = await _n()
				printerr("TR %s N%d: como en el teléfono: %d llamadas %dk triángulos" % [s, nn, b[0], b[1] / 1000])
			for x in lz: x.shadow_enabled = true
			RenderingServer.render_loop_enabled = false
			continue
		if OS.get_environment("TR_LUCES") == "0":      # como en el teléfono: sin que las luces con sombra repitan lo que alumbran
			for x in gw.find_children("*", "Light3D", true, false): x.shadow_enabled = false
			await _n()
			b = await _n()
			printerr("TR %s N%d: como en el teléfono: %d llamadas %dk triángulos" % [s, gw.cal.nivel, b[0], b[1] / 1000])
		var gr := {}
		for h: Node in gw.get_children():
			if h is Node3D and h.visible and not h is Light3D and h != pl and not h in [gw.interior]:
				gr[String(h.name)] = [h]
		gr["Evan y sus manos"] = pl.find_children("*", "GeometryInstance3D", true, false).filter(func(x): return x.visible)
		for lv in gw.interior.plantas:
			for h in (gw.interior.plantas[lv] as Node3D).get_children():
				if not h is Node3D or not h.visible or h is Light3D: continue
				var k := "Interior P%s " % lv
				if h is MeshInstance3D and (h as MeshInstance3D).mesh is ArrayMesh and (h as MeshInstance3D).mesh.resource_path == "": k += "juntado (lleno, molduras…)"
				elif h is MultiMeshInstance3D: k += "multimalla"
				else: k += "modelos"
				if not gr.has(k): gr[k] = []
				gr[k].append(h)
		for k in gr:
			for h in gr[k]: h.visible = false
			var x: Array = await _n()
			for h in gr[k]: h.visible = true
			b = await _n()
			if b[1] - x[1] > 1500 or b[0] - x[0] > 6 or b[3] - x[3] > 2000:
				printerr("TR   %7dk %4d llamadas · sombras %4dk · %s (%d nodos)" % [(b[1] - x[1]) / 1000, b[0] - x[0], (b[3] - x[3]) / 1000, k, gr[k].size()])
		RenderingServer.render_loop_enabled = false
