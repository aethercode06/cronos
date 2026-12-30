extends "res://tests/mac_gpu2.gd"
## ¿Por qué quitar unas pocas láminas transparentes ahorra el 80 % de la gráfica en la cocina? De una en una, y la base cada vez.
var _bb := 0.0
func _q(n: String, pon: Callable, quita: Callable) -> void:
	pon.call()
	await get_tree().process_frame
	var t := _t(6, 4)
	quita.call()
	await get_tree().process_frame
	var b := _t(6, 4)
	printerr("MACG   %-52s %6.1f ms   (todo: antes %.1f, después %.1f)" % [n, t, _bb, b])
	_bb = b

func _vis(l: Array, si: bool) -> void:
	for g in l: g.visible = si

func _mide(s: String) -> void:
	var vp := get_viewport()
	var cal: GwCalidad = gw.cal
	for q in [gw.partida, gw.damian, gw.partida.lugares]:
		if q and q.get("_negro") is ColorRect: (q.get("_negro") as ColorRect).color.a = 0.0
	for i in 200:
		pl.global_position = SITIOS[s][1]
		mira(SITIOS[s][2])
		await get_tree().process_frame
	Engine.time_scale = 0.0
	RenderingServer.render_loop_enabled = false
	cal.pon(1)
	vp.scaling_3d_scale = 1.6
	vp.msaa_3d = Viewport.MSAA_DISABLED
	for x in gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x.visible): x.visible = false
	var man := []
	var vid := []
	var otr := []
	var hal := []
	var som := []
	var opa := {}
	for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or g.layers == 0: continue
		var ms: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
		var ma: Material = g.material_override
		if ma == null and ms and ms.get_surface_count() > 0:
			ma = (g as MeshInstance3D).get_active_material(0) if g is MeshInstance3D else ms.surface_get_material(0)
		if g is GPUParticles3D or g is CPUParticles3D: som.append(g)
		elif ma is BaseMaterial3D and (ma as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			if ma.resource_name == "manchas" or (ma as BaseMaterial3D).render_priority == -1: man.append(g)
			elif "vidrio" in String(g.name): vid.append(g)
			elif (ma as BaseMaterial3D).shading_mode == 0: hal.append(g)
			else: otr.append(g)
		elif _claro(ma): som.append(g)
		else:
			var c := _clase(ma)
			if not opa.has(c): opa[c] = []
			opa[c].append(g)
	printerr("MACG %s · manchas %d · cristales %d · halos %d · otras corrientes %d · sombreados que dejan ver %d" % [s, man.size(), vid.size(), hal.size(), otr.size(), som.size()])
	var lz: Array = gw.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree())
	for x in lz: printerr("MACG   luz %s %s sombra %s alcance %.1f a %.1f m" % [x.get_class(), x.name, x.shadow_enabled, x.get("omni_range") if x is OmniLight3D else (x.get("spot_range") if x is SpotLight3D else 0.0), x.global_position.distance_to(pl.global_position)])
	_bb = _t(6, 4)
	printerr("MACG   todo %.1f · %.1f · %.1f" % [_bb, _t(6, 4), _t(6, 4)])
	await _q("sin manchas", func(): _vis(man, false), func(): _vis(man, true))
	await _q("sin cristales", func(): _vis(vid, false), func(): _vis(vid, true))
	await _q("sin otras corrientes", func(): _vis(otr, false), func(): _vis(otr, true))
	await _q("sin halos", func(): _vis(hal, false), func(): _vis(hal, true))
	await _q("sin sombreados que dejan ver", func(): _vis(som, false), func(): _vis(som, true))
	await _q("sin nada que deje ver", func(): _vis(man + vid + otr + hal + som, false), func(): _vis(man + vid + otr + hal + som, true))
	var mm: BaseMaterial3D = null
	for g in man:
		var m: Material = g.material_override if g.material_override else (g as MeshInstance3D).get_active_material(0)
		if m is BaseMaterial3D: mm = m
	if mm:
		await _q("manchas sin luz", func(): mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, func(): mm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL)
		await _q("manchas de una cara", func(): mm.cull_mode = BaseMaterial3D.CULL_BACK, func(): mm.cull_mode = BaseMaterial3D.CULL_DISABLED)
		await _q("manchas recortadas (tijera)", func(): mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, func(): mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA)
		await _q("manchas con prioridad 0", func(): mm.render_priority = 0, func(): mm.render_priority = -1)
	for g in man + vid + otr:
		_vis([g], false)
		await get_tree().process_frame
		var t := _t(6, 3)
		_vis([g], true)
		if _bb - t > 1.0:
			var a: AABB = g.global_transform * g.get_aabb()
			printerr("MACG      sin %-60s −%.1f ms · caja %s de %s" % [String(gw.get_path_to(g)).right(60), _bb - t, a.size.snappedf(0.1), a.position.snappedf(0.1)])
	await get_tree().process_frame
	_bb = _t(6, 4)
	var li := StandardMaterial3D.new()
	li.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	li.albedo_color = Color(0.2, 0.2, 0.2)
	li.disable_fog = true
	for vez in 2:
		if vez == 1:
			_vis(man + vid + otr, false)
			await get_tree().process_frame
			_bb = _t(6, 4)
			printerr("MACG   --- ahora sin manchas ni cristales: %.1f ms" % _bb)
		for c in opa:
			var an := []
			for g in opa[c]: an.append([g, g.material_override])
			await _q("%s lisa (%d: %s)" % [c, (opa[c] as Array).size(), String(opa[c][0].name)], func(): for x in an: x[0].material_override = li, func(): for x in an: x[0].material_override = x[1])
	_vis(man + vid + otr, true)
	var cam: Camera3D = vp.get_camera_3d()
	var fa := cam.far
	await _q("cámara hasta 60 m (era %.0f)" % fa, func(): cam.far = 60.0, func(): cam.far = fa)
	await _q("cámara hasta 25 m", func(): cam.far = 25.0, func(): cam.far = fa)
	var sa: Variant = gw.get("salas")
	if sa:
		sa.fija = true
		await _q("con todas las salas puestas", func(): sa.todo(), func(): sa.solo(cam.global_position))
	for x in lz:
		await _q("sin la luz %s" % x.name, func(): x.visible = false, func(): x.visible = true)
	await _q("sin ninguna luz", func(): _vis(lz, false), func(): _vis(lz, true))
	for x in gw.find_children("*", "CanvasLayer", true, false): x.visible = true
	RenderingServer.render_loop_enabled = true
	Engine.time_scale = 1.0
