extends "res://tests/mac_mapa.gd"
## De qué está hecho lo que tardan los sitios más caros del mapa (mac_mapa): en cada uno, quitando una cosa cada vez, con la linterna moviéndose.
## MM_SITIOS="x,y,z,giro;…"
func _ndos(l: Array) -> Array:
	return l.map(func(n): return gw.get_node_or_null(n)).filter(func(x): return x is Node3D and x.visible)

func _q2(n: String, pon: Callable, quita: Callable) -> void:
	pon.call()
	for i in 3: _dib()
	await _asienta()
	var t := _t(6, 4)
	var l := _info()
	quita.call()
	for i in 3: _dib()
	await _asienta()
	var b := _t(6, 4)
	printerr("MAPB   %-34s %+6.1f ms   (%.1f; todo %.1f y %.1f) · %d/%dk + %d/%dk" % [n, t - (_bb + b) * 0.5, t, _bb, b, l[0], l[1], l[2], l[3]])
	_bb = b

func _parte1() -> void:
	await _prepara()
	var vp := get_viewport()
	gw.cal.midiendo = true
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	for i in 5: await get_tree().process_frame
	get_window().size = Vector2i(3088, 1440)
	for i in 20: await get_tree().process_frame
	carga(14, {"nora": true, "hoja": true, "abel": true})
	re.recolocar()
	gw.damian.set_meta("foto", true)
	gw.madre.set_meta("foto", true)
	for i in 60: await get_tree().process_frame
	for q in [gw.partida, gw.damian, gw.partida.lugares]:
		if q and q.get("_negro") is ColorRect:
			(q.get("_negro") as ColorRect).color.a = 0.0
			(q.get("_negro") as ColorRect).visible = false
	gw.cal.pon(1)
	mueve = true
	RenderingServer.render_loop_enabled = false
	var alto := float(vp.size.y)
	vp.scaling_3d_scale = 900.0 / alto
	var vis := func(l: Array, si: bool):
		for g in l: g.visible = si
	for s in OS.get_environment("MM_SITIOS").split(";", false):
		var v := s.split_floats(",")
		await _pon([Vector3(v[0], v[1], v[2]), deg_to_rad(v[3])], 20)
		await _asienta()
		_bb = _t(8, 5)
		var i0 := _info()
		var lz: Array = gw.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree())
		printerr("MAPB === %s (%s): %.1f ms · procesador %.1f · %d/%dk + sombras %d/%dk · luces %s" % [gw._donde(Vector3(v[0], v[1], v[2])), s, _bb, RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu(), i0[0], i0[1], i0[2], i0[3],
			", ".join(PackedStringArray(lz.map(func(x): return "%s%s r%.0f a %.1f m" % ["foco" if x is SpotLight3D else ("sol" if x is DirectionalLight3D else "bombilla"), "*" if x.shadow_enabled else "", x.spot_range if x is SpotLight3D else (x.omni_range if x is OmniLight3D else 0.0), x.global_position.distance_to(pl.global_position)])))])
		var con: Array = lz.filter(func(x): return x.shadow_enabled)
		var foc: Array = lz.filter(func(x): return x is SpotLight3D and x != gw.flash and x != gw.flash_halo)
		var capas: Array = gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x.visible)
		var claros: Array = gw.find_children("*", "GeometryInstance3D", true, false).filter(func(g): return g.is_visible_in_tree() and (g is GPUParticles3D or g is CPUParticles3D or _claro(g.material_override if g.material_override else ((g as MeshInstance3D).get_active_material(0) if g is MeshInstance3D and (g as MeshInstance3D).mesh and (g as MeshInstance3D).mesh.get_surface_count() > 0 else ((g as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh and (g as MultiMeshInstance3D).multimesh.mesh.get_surface_count() > 0 else null)))))
		await _q2("sin sombra de linterna", func(): gw.flash.shadow_enabled = false, func(): gw.flash.shadow_enabled = true)
		if con.size() > 1:
			await _q2("sin ninguna sombra", func(): for x in con: x.shadow_enabled = false, func(): for x in con: x.shadow_enabled = true)
		if foc.size() > 0:
			await _q2("sin focos de lámpara (%d)" % foc.size(), vis.bind(foc, false), vis.bind(foc, true))
		await _q2("sin ninguna luz", vis.bind(lz, false), vis.bind(lz, true))
		await _q2("sin nada que deje ver (%d)" % claros.size(), vis.bind(claros, false), vis.bind(claros, true))
		await _q2("sin capas de pantalla", vis.bind(capas, false), vis.bind(capas, true))
		await _q2("sin manos", vis.bind([pl], false), vis.bind([pl], true))
		for z in [["casa", ["casa", "Molduras", "Escaleras", "Balaustres"]], ["muebles", ["Interior", "muebles"]], ["lleno", ["Lleno"]], ["puertas", ["Puertas"]], ["telas y vida", ["Telas", "Vida", "Atmosfera", "Rastros", "Detalle", "Historia"]], ["bosque", ["BosqueReal"]], ["hiedra, terreno y matas", ["Hiedra", "terreno", "veg"]], ["niebla y lluvia", ["NieblaSuelo", "Clima"]], ["exterior", ["Exterior"]]]:
			var ns := _ndos(z[1])
			await _q2("sin " + z[0], vis.bind(ns, false), vis.bind(ns, true))
		await _q2("a 520 líneas", func(): vp.scaling_3d_scale = 520.0 / alto, func(): vp.scaling_3d_scale = 900.0 / alto)
		await _q2("sin nada 3D", func(): vp.disable_3d = true, func(): vp.disable_3d = false)
	printerr("MAC FIN")
	get_tree().quit()
