extends "res://tests/gw_quien.gd"
## Cuánto de lo que se dibuja se VE: pinta cada malla de un color, mira qué colores salen en la imagen y compara con lo que ha dibujado el motor (lo
## demás está detrás de una pared). VI_SITIOS=vestibulo,cocina  VI_LISTA=n. Con xvfb y --resolution 1560x720.
func _parte1() -> void:
	await _prepara()
	RenderingServer.render_loop_enabled = false
	gw.cal.midiendo = true
	var vp := get_viewport()
	get_window().size = Vector2i(1560, 720)      # (se carga en pequeño: --resolution 160x75)
	await get_tree().process_frame
	await get_tree().process_frame
	for s in OS.get_environment("VI_SITIOS").split(",", false):
		var q: Array = SITIOS[s]
		Engine.time_scale = 1.0
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		for i in 150:
			if i < 100:
				pl.global_position = q[1]
				pl.velocity = Vector3.ZERO
			mira(q[2])
			gw._t_rayo = 9999.0
			gw._rayo = 0.0
			await get_tree().physics_frame
		Engine.time_scale = 0.0
		gw.cal.pon(1)
		vp.scaling_3d_scale = 1.0
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.mesh_lod_threshold = 2.5 * vp.size.x / 3088.0
		for x: Light3D in gw.find_children("*", "Light3D", true, false): x.shadow_enabled = false
		RenderingServer.render_loop_enabled = true
		for i in 3: await _n()
		var base: Array = await _n()
		var cam: Camera3D = pl.camera
		var fr := cam.get_frustum()
		var ids := []
		var antes := []
		for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
			if not g.is_visible_in_tree() or g.layers == 0 or not (g.layers & cam.cull_mask) or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
			var me: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
			var k := ids.size() + 1
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.disable_fog = true
			var c := Color((k & 15) / 15.0, ((k >> 4) & 15) / 15.0, ((k >> 8) & 15) / 15.0)
			m.albedo_color = c
			antes.append([g, g.material_override, g.material_overlay])
			g.material_override = m
			ids.append([g, me])
		var e: Environment = gw.env
		var fondo := [e.background_mode, e.tonemap_mode, e.tonemap_exposure, e.glow_enabled, e.adjustment_enabled, e.fog_enabled, e.volumetric_fog_enabled]
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color.BLACK
		e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		e.tonemap_exposure = 1.0
		e.glow_enabled = false
		e.adjustment_enabled = false
		e.fog_enabled = false
		var ca: Array = gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x.visible)
		for x in ca: x.visible = false
		for i in 3: await _n()
		var im := vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		if OS.get_environment("VI_FOTO") != "": im.save_png(OS.get_environment("VI_FOTO") + "/" + s + ".png")
		var d := im.get_data()
		var cu := {}
		for i in range(0, d.size(), 3):
			var k := int(round(d[i] / 17.0)) | int(round(d[i + 1] / 17.0)) << 4 | int(round(d[i + 2] / 17.0)) << 8
			cu[k] = cu.get(k, 0) + 1
		var t := 0
		var sup := 0
		var n := 0
		for k in cu:
			if k < 1 or k > ids.size(): continue
			var g: GeometryInstance3D = ids[k - 1][0]
			var me: Mesh = ids[k - 1][1]
			if me == null: continue
			n += 1
			sup += me.get_surface_count()
			var a: AABB = g.global_transform * g.get_aabb()
			var dc := 0.0 if a.has_point(cam.global_position) else cam.global_position.distance_to(cam.global_position.clamp(a.position, a.end))
			var es := g.global_transform.basis.get_scale().abs()
			var em := maxf(es.x, maxf(es.y, es.z)) * g.lod_bias
			var tt := 0
			for i in me.get_surface_count():
				var inf := info(me, i)
				var x: int = inf[0]
				for l in inf[1]:
					if dc <= 0.0 or float(l[0]) * em / (dc * 2.0 * tan(deg_to_rad(cam.fov) * 0.5)) > 2.5 / 3088.0: break
					x = l[1]
				tt += x
			if g is MultiMeshInstance3D: tt *= maxi(1, (g as MultiMeshInstance3D).multimesh.visible_instance_count)
			t += tt
		printerr("VI %s · dibuja %d llamadas y %dk triángulos · se ven %d cosas, %d llamadas, %dk triángulos" % [s, base[0], base[1] / 1000, n, sup, t / 1000])
		for x in antes:
			if is_instance_valid(x[0]):
				x[0].material_override = x[1]
		e.background_mode = fondo[0]
		e.tonemap_mode = fondo[1]
		e.tonemap_exposure = fondo[2]
		e.glow_enabled = fondo[3]
		e.adjustment_enabled = fondo[4]
		e.fog_enabled = fondo[5]
		for x in ca: x.visible = true
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
