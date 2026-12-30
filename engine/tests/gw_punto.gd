extends "res://tests/gw_triangulos.gd"
## Qué sombreado pesa por punto en cada sitio: cambia uno a uno los de la casa por un color liso sin luz y mide lo que baja. PU_SITIOS=cocina,…
## PU_K=fotogramas por medida. Con xvfb + opengl3 (dibujo por programa: cuesta lo que cuesta cada punto) y --resolution 1170x540.
func _t(k := 4) -> float:
	for i in 2: RenderingServer.force_draw(false)
	var m := 1e9
	for i in k:
		var t0 := Time.get_ticks_usec()
		RenderingServer.force_draw(false)
		RenderingServer.force_sync()
		m = minf(m, (Time.get_ticks_usec() - t0) / 1000.0)
	return m

func _clase(ma: Material) -> String:
	if ma is ShaderMaterial and (ma as ShaderMaterial).shader:
		return (ma as ShaderMaterial).shader.resource_path.get_file() if (ma as ShaderMaterial).shader.resource_path != "" else "código:" + (ma as ShaderMaterial).shader.code.md5_text().left(6)
	if ma is BaseMaterial3D:
		return "corriente%s%s" % ["" if (ma as BaseMaterial3D).transparency == 0 else " transparente", " sin luz" if (ma as BaseMaterial3D).shading_mode == 0 else ""]
	return "ninguno"

func _parte1() -> void:
	RenderingServer.render_loop_enabled = false
	await _prepara()
	gw.cal.midiendo = true
	var vp := get_viewport()
	for s in OS.get_environment("PU_SITIOS").split(",", false):
		var q: Array = SITIOS[s]
		Engine.time_scale = 1.0
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		for i in 130:
			if i < 100: pl.global_position = q[1]
			mira(q[2])
			gw._t_rayo = 9999.0
			gw._rayo = 0.0
			await get_tree().physics_frame
		Engine.time_scale = 0.0
		gw.cal.pon(1)
		vp.scaling_3d_scale = 1.0
		vp.msaa_3d = Viewport.MSAA_DISABLED
		for x in gw.find_children("*", "CanvasLayer", true, false): x.visible = false
		await get_tree().process_frame
		var k := int(OS.get_environment("PU_K")) if OS.get_environment("PU_K") != "" else 4
		var base := await _t2(k)
		print("PU %s · todo %.0f ms" % [s, base])
		var de := {}
		for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
			if not g.is_visible_in_tree() or g.layers == 0: continue
			var ms: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
			var ma: Material = g.material_override
			if ma == null and ms and ms.get_surface_count() > 0:
				ma = (g as MeshInstance3D).get_active_material(0) if g is MeshInstance3D else ms.surface_get_material(0)
			var c := _clase(ma) if not (g is GPUParticles3D or g is CPUParticles3D) else "partículas"
			if not de.has(c): de[c] = []
			de[c].append(g)
		var li := StandardMaterial3D.new()
		li.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		li.albedo_color = Color(0.2, 0.2, 0.2)
		var sale := []
		for c in de:
			var a := []
			for g: GeometryInstance3D in de[c]:
				a.append([g, g.material_override, g.visible])
				if "transparente" in c or c == "partículas" or _mezcla(g): g.visible = false
				else: g.material_override = li
			await get_tree().process_frame
			var t := await _t2(k)
			for x in a:
				x[0].material_override = x[1]
				x[0].visible = x[2]
			sale.append([base - t, c, (de[c] as Array).size()])
		sale.sort_custom(func(m, n): return m[0] > n[0])
		for x in sale:
			if x[0] > base * 0.01: print("PU   %-34s %4.0f ms (%2.0f %%) · %d cosas" % [x[1], x[0], 100.0 * x[0] / base, x[2]])
		var fl := [gw.flash, gw.get("flash_halo"), gw.get("flash_rebote")]
		for f in fl:
			if f and f.visible:
				f.visible = false
				print("PU   sin %-30s %4.0f ms" % [f.name, base - await _t2(k)])
				f.visible = true
		gw.flash.shadow_enabled = false
		print("PU   linterna sin sombra                %4.0f ms" % (base - await _t2(k)))
		gw.flash.shadow_enabled = true
		var ls := gw.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree() and not x in fl and x != gw.luna)
		for x in ls: x.visible = false
		print("PU   sin las otras %d luces             %4.0f ms" % [ls.size(), base - await _t2(k)])
		for x in ls: x.visible = true
		var lu: bool = gw.luna.visible
		gw.luna.visible = false
		print("PU   sin luna (%s)                    %4.0f ms" % [lu, base - await _t2(k)])
		gw.luna.visible = lu
		print("PU   todo otra vez %.0f ms" % await _t2(k))
	get_tree().quit()

func _t2(k: int) -> float:
	await get_tree().process_frame
	return _t(k)

func _mezcla(g: GeometryInstance3D) -> bool:
	var ma: Material = g.material_override
	if ma == null and g is MeshInstance3D and (g as MeshInstance3D).mesh and (g as MeshInstance3D).mesh.get_surface_count() > 0: ma = (g as MeshInstance3D).get_active_material(0)
	return ma is ShaderMaterial and (ma as ShaderMaterial).shader and ("blend_" in (ma as ShaderMaterial).shader.code or "ALPHA" in (ma as ShaderMaterial).shader.code and not "ALPHA_SCISSOR" in (ma as ShaderMaterial).shader.code)
