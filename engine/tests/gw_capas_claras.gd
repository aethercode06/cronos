extends "res://tests/gw_quien.gd"
## Cuántas láminas transparentes se pintan en cada punto: lo opaco en negro y cada lámina suma un poco de luz. CC_SITIOS=cocina,… CC_FOTOS=carpeta
func _parte1() -> void:
	await _prepara()
	RenderingServer.render_loop_enabled = false
	gw.cal.midiendo = true
	var vp := get_viewport()
	get_window().size = Vector2i(1560, 720)
	await get_tree().process_frame
	await get_tree().process_frame
	var ne := StandardMaterial3D.new()
	ne.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ne.albedo_color = Color.BLACK
	ne.disable_fog = true
	for s in OS.get_environment("CC_SITIOS").split(",", false):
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
		RenderingServer.render_loop_enabled = true
		var ca: Array = gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x.visible)
		for x in ca: x.visible = false
		for i in 3: await _n()
		vp.get_texture().get_image().save_jpg(OS.get_environment("CC_FOTOS") + "/" + s + "_real.jpg", 0.9)
		var antes := []
		var cl := {}
		for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
			if not g.is_visible_in_tree() or g.layers == 0: continue
			var ma: Material = g.material_override
			var ms: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
			if ma == null and ms and ms.get_surface_count() > 0: ma = (g as MeshInstance3D).get_active_material(0) if g is MeshInstance3D else ms.surface_get_material(0)
			antes.append([g, g.material_override])
			var claro := false
			if ma is BaseMaterial3D: claro = (ma as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or (ma as BaseMaterial3D).blend_mode != 0
			elif ma is ShaderMaterial and (ma as ShaderMaterial).shader:
				var co := (ma as ShaderMaterial).shader.code
				claro = "blend_add" in co or "blend_mul" in co or ("ALPHA" in co and not "ALPHA_SCISSOR" in co)
			elif g is GPUParticles3D or g is CPUParticles3D: claro = true
			if claro:
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color = Color(16 / 255.0, 16 / 255.0, 16 / 255.0)
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.disable_fog = true
				g.material_override = m
				cl[g] = ma
			else: g.material_override = ne
		var e: Environment = gw.env
		var fo := [e.background_mode, e.tonemap_mode, e.tonemap_exposure, e.glow_enabled, e.adjustment_enabled, e.fog_enabled]
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color.BLACK
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		e.tonemap_exposure = 1.0
		e.glow_enabled = false
		e.adjustment_enabled = false
		e.fog_enabled = false
		for i in 3: await _n()
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.save_png(OS.get_environment("CC_FOTOS") + "/" + s + "_capas.png")
		var d := im.get_data()
		var h := {}
		for i in range(0, d.size(), 3 * 7):
			var k := int(round(d[i] / 16.0))
			h[k] = h.get(k, 0) + 1
		var tot := 0
		var su := 0
		for k in h:
			tot += h[k]
			su += k * h[k]
		var l := h.keys()
		l.sort()
		printerr("CC %s · láminas por punto, de media %.2f · %s" % [s, float(su) / tot, " ".join(l.map(func(k): return "%d:%d%%" % [k, 100 * h[k] / tot]))])
		# quién las pone: de una en una
		var li := []
		for g in cl:
			g.visible = false
		await _n()
		for g in cl:
			g.visible = true
			await _n()
			var i2 := vp.get_texture().get_image()
			i2.convert(Image.FORMAT_RGB8)
			var d2 := i2.get_data()
			var c2 := 0
			for i in range(0, d2.size(), 3 * 53):
				c2 += int(round(d2[i] / 16.0))
			g.visible = false
			if c2 > 0: li.append([100.0 * c2 / (d2.size() / 159.0), String(gw.get_path_to(g)).right(60), cl[g]])
		li.sort_custom(func(m, n): return m[0] > n[0])
		for x in li.slice(0, 16):
			var ma: Material = x[2]
			var te := ""
			if ma is BaseMaterial3D and (ma as BaseMaterial3D).albedo_texture: te = (ma as BaseMaterial3D).albedo_texture.resource_path.get_file()
			printerr("CC    %5.1f %% de la pantalla · %s · %s %s" % [x[0], x[1], ma.get_class() if ma else "?", te])
		for g in cl: g.visible = true
		for x in antes:
			if is_instance_valid(x[0]): x[0].material_override = x[1]
		e.background_mode = fo[0]; e.tonemap_mode = fo[1]; e.tonemap_exposure = fo[2]; e.glow_enabled = fo[3]; e.adjustment_enabled = fo[4]; e.fog_enabled = fo[5]
		for x in ca: x.visible = true
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
