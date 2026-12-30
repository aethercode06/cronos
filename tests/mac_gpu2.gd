extends "res://tests/mac_perf.gd"
## La versión publicada y la nueva, en la misma máquina: lo que tarda la gráfica (sin enseñar los fotogramas), y qué sombreado pesa por punto.
func _t(veces := 12, tandas := 6) -> float:
	for i in 4: RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var m := 1e9
	for k in tandas:
		var t0 := Time.get_ticks_usec()
		for i in veces: RenderingServer.force_draw(false)
		m = minf(m, (Time.get_ticks_usec() - t0) / 1000.0 / veces)
	return m

func _d(n: String, veces := 12) -> float:
	var vp := get_viewport().get_viewport_rid()
	var m := _t(veces)
	var ll := []
	for tipo in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		ll.append("%d/%dk" % [RenderingServer.viewport_get_render_info(vp, tipo, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(vp, tipo, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000])
	printerr("MACG   %-34s %6.2f ms   procesador %5.2f   %s + sombras %s" % [n, m, RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(), ll[0], ll[1]])
	await get_tree().process_frame
	return m

func _clase(ma: Material) -> String:
	if ma is ShaderMaterial and (ma as ShaderMaterial).shader:
		return (ma as ShaderMaterial).shader.resource_path.get_file() if (ma as ShaderMaterial).shader.resource_path != "" else "código:" + (ma as ShaderMaterial).shader.code.md5_text().left(6)
	if ma is BaseMaterial3D:
		return "corriente%s%s" % ["" if (ma as BaseMaterial3D).transparency == 0 else " transparente", " sin luz" if (ma as BaseMaterial3D).shading_mode == 0 else ""]
	return "ninguno"

func _claro(ma: Material) -> bool:
	if ma is BaseMaterial3D: return (ma as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or (ma as BaseMaterial3D).blend_mode != 0
	if ma is ShaderMaterial and (ma as ShaderMaterial).shader:
		var c := (ma as ShaderMaterial).shader.code
		return "blend_add" in c or "blend_mul" in c or ("ALPHA" in c and not "ALPHA_SCISSOR" in c)
	return false

func _mide(s: String) -> void:
	var vp := get_viewport()
	var cal: GwCalidad = gw.cal
	for q in [gw.partida, gw.damian, gw.partida.lugares]:
		if q and q.get("_negro") is ColorRect: (q.get("_negro") as ColorRect).color.a = 0.0
	for i in 200:
		pl.global_position = SITIOS[s][1]
		mira(SITIOS[s][2])
		await get_tree().process_frame
	for q in [gw.partida, gw.damian, gw.partida.lugares]:
		if q and q.get("_negro") is ColorRect: (q.get("_negro") as ColorRect).visible = false
	Engine.time_scale = 0.0
	RenderingServer.render_loop_enabled = false
	var NAT := Vector2(vp.size)
	for N in [3, 1]:
		cal.pon(N)
		var U := vp.mesh_lod_threshold
		printerr("MACG %s · N%d · %s · detalle %.2f" % [s, N, OS.get_environment("MAC_QUE"), U])
		vp.msaa_3d = Viewport.MSAA_2X
		for e in ([0.36] if N == 3 else [0.36, 0.6, 1.0]):
			vp.scaling_3d_scale = e
			await _d("todo a %.2f (%.1f Mp)" % [e, NAT.x * NAT.y * e * e / 1e6])
		vp.scaling_3d_scale = 0.36
		var cl := gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x.visible)
		for x in cl: x.visible = false
		await _d("sin capas de pantalla (%d)" % cl.size())
		vp.disable_3d = true
		await _d("sin nada de nada")
		for x in cl: x.visible = true
		await _d("solo las capas de pantalla")
		vp.disable_3d = false
		var lz: Array = gw.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree() and x.shadow_enabled)
		for x in lz: x.shadow_enabled = false
		await _d("sin sombras (%d luces)" % lz.size())
		for x in lz: x.shadow_enabled = true
	if OS.get_environment("MAC_FOTOS") != "":
		vp.scaling_3d_scale = 0.75
		RenderingServer.force_draw(false)
		vp.get_texture().get_image().save_jpg(OS.get_environment("MAC_FOTOS") + "/" + OS.get_environment("MAC_QUE") + "_" + s + ".jpg", 0.85)
	if s in OS.get_environment("MAC_CLASES").split(","):
		vp.scaling_3d_scale = 1.6
		vp.msaa_3d = Viewport.MSAA_DISABLED
		for x in gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x.visible): x.visible = false
		var de := {}
		for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
			if not g.is_visible_in_tree() or g.layers == 0: continue
			var ms: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
			var ma: Material = g.material_override
			if ma == null and ms and ms.get_surface_count() > 0:
				ma = (g as MeshInstance3D).get_active_material(0) if g is MeshInstance3D else ms.surface_get_material(0)
			var c := _clase(ma) + (" (deja ver)" if _claro(ma) else "") if not (g is GPUParticles3D or g is CPUParticles3D) else "partículas (deja ver)"
			if not de.has(c): de[c] = []
			de[c].append(g)
		var li := StandardMaterial3D.new()
		li.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		li.albedo_color = Color(0.2, 0.2, 0.2)
		li.disable_fog = true
		var sale := []
		var b0 := _t(6, 4)
		printerr("MACG clases en %s · todo a 1.6 sin suavizar %.1f ms · %d clases" % [s, b0, de.size()])
		for c in de:
			var a := []
			for g: GeometryInstance3D in de[c]:
				a.append([g, g.material_override, g.visible])
				if "(deja ver)" in c: g.visible = false
				else: g.material_override = li
			await get_tree().process_frame
			var t := _t(6, 4)
			for x in a:
				x[0].material_override = x[1]
				x[0].visible = x[2]
			await get_tree().process_frame
			var b := _t(6, 4)
			sale.append([minf(b, b0) - t, c, de[c]])
			b0 = b
		sale.sort_custom(func(m, n): return m[0] > n[0])
		for x in sale:
			if x[0] > 0.25: printerr("MACG   %-44s %5.1f ms · %d cosas: %s" % [x[1], x[0], (x[2] as Array).size(), ", ".join((x[2] as Array).slice(0, 3).map(func(g): return String(g.get_parent().name) + "/" + String(g.name)))])
		for f in ["flash", "flash_halo", "flash_rebote", "luna"]:
			var l: Variant = gw.get(f)
			if l is Light3D and (l as Light3D).visible:
				var b := _t(6, 4)
				(l as Light3D).visible = false
				printerr("MACG   sin %-40s %5.1f ms" % [f, b - _t(6, 4)])
				(l as Light3D).visible = true
		var ls := gw.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree() and not x in [gw.flash, gw.get("flash_halo"), gw.get("flash_rebote"), gw.luna])
		var b2 := _t(6, 4)
		for x in ls: x.visible = false
		printerr("MACG   sin las otras %d luces                      %5.1f ms" % [ls.size(), b2 - _t(6, 4)])
		for x in ls: x.visible = true
		gw.env.fog_enabled = false
		printerr("MACG   sin niebla                                  %5.1f ms" % (b2 - _t(6, 4)))
		gw.env.fog_enabled = true
		for x in gw.find_children("*", "CanvasLayer", true, false): x.visible = true
	RenderingServer.render_loop_enabled = true
	Engine.time_scale = 1.0
