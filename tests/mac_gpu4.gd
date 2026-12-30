extends "res://tests/mac_gpu2.gd"
## Con toda la casa dibujándose de verdad: publicada y nueva, y de dónde sale lo que tarda cada punto.
const STUB := """
vec4 gi_luz(vec3 p, vec3 n, out vec3 h, out float f) { h = vec3(0.0, 1.0, 0.0); f = 0.0; return vec4(0.05, 0.05, 0.05, 1.0); }
vec3 gi_brillo(vec3 e, vec3 h, float d, vec3 n, vec3 v, float r) { return vec3(0.0); }
"""
var _bb := 0.0

func _asienta() -> void:
	var a := -1
	var q := 0
	for i in 400:
		RenderingServer.force_draw(false)
		await get_tree().process_frame
		var k := int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH))
		q = q + 1 if k == a else 0
		a = k
		if q > 25: return

func _q(n: String, pon: Callable, quita: Callable) -> void:
	pon.call()
	await _asienta()
	var t := _t(6, 4)
	quita.call()
	await _asienta()
	var b := _t(6, 4)
	printerr("MACG   %-52s %6.1f ms   (todo: antes %.1f, después %.1f)" % [n, t, _bb, b])
	_bb = b

func _foto(n: String) -> void:
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg(OS.get_environment("MAC_FOTOS") + "/" + OS.get_environment("MAC_QUE") + "_" + n + ".jpg", 0.85)

func _mide(s: String) -> void:
	var vp := get_viewport()
	var cal: GwCalidad = gw.cal
	for i in 150:
		pl.global_position = SITIOS[s][1]
		mira(SITIOS[s][2])
		await get_tree().process_frame
	for q in [gw.partida, gw.damian, gw.partida.lugares]:
		if q and q.get("_negro") is ColorRect:
			(q.get("_negro") as ColorRect).color.a = 0.0
			(q.get("_negro") as ColorRect).visible = false
	Engine.time_scale = 0.0
	RenderingServer.render_loop_enabled = false
	var NAT := Vector2(vp.size)
	cal.pon(1)
	vp.scaling_3d_scale = 0.6
	await _asienta()
	_foto(s)
	for N in [3, 1]:
		cal.pon(N)
		vp.msaa_3d = Viewport.MSAA_2X
		await _asienta()
		printerr("MACG %s · N%d · %s" % [s, N, OS.get_environment("MAC_QUE")])
		for e in ([0.36] if N == 3 else [0.36, 0.6, 1.0]):
			vp.scaling_3d_scale = e
			await _d("todo a %.2f (%.1f Mp)" % [e, NAT.x * NAT.y * e * e / 1e6])
		vp.scaling_3d_scale = 0.36
		var cl := gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x.visible)
		for x in cl: x.visible = false
		await _d("sin capas de pantalla (%d)" % cl.size())
		vp.disable_3d = true
		for x in cl: x.visible = true
		await _d("solo las capas de pantalla")
		vp.disable_3d = false
		var lz: Array = gw.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree() and x.shadow_enabled)
		for x in lz: x.shadow_enabled = false
		await _d("sin sombras (%d luces)" % lz.size())
		for x in lz: x.shadow_enabled = true
	if s in OS.get_environment("MAC_CLASES").split(","):
		await _clases(s)
	RenderingServer.render_loop_enabled = true
	Engine.time_scale = 1.0

func _clases(s: String) -> void:
	var vp := get_viewport()
	vp.scaling_3d_scale = 1.6
	vp.msaa_3d = Viewport.MSAA_DISABLED
	var capas: Array = gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x.visible)
	for x in capas: x.visible = false
	var man := []
	var claros := []
	var opa := {}
	var todas := []
	var sh := {}
	for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or g.layers == 0: continue
		var ms: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
		var ma: Material = g.material_override
		if ma == null and ms and ms.get_surface_count() > 0:
			ma = (g as MeshInstance3D).get_active_material(0) if g is MeshInstance3D else ms.surface_get_material(0)
		var l := [g.material_override]
		if ms:
			for i in ms.get_surface_count(): l.append((g as MeshInstance3D).get_active_material(i) if g is MeshInstance3D else ms.surface_get_material(i))
		for m in l:
			if m is ShaderMaterial and (m as ShaderMaterial).shader: sh[(m as ShaderMaterial).shader] = (m as ShaderMaterial).shader.code
		if g is GPUParticles3D or g is CPUParticles3D or _claro(ma):
			claros.append(g)
			if ma and ("mancha" in ma.resource_name or ma is ShaderMaterial and (ma as ShaderMaterial).shader and "mancha" in (ma as ShaderMaterial).shader.resource_path): man.append(g)
		else:
			todas.append(g)
			var c := _clase(ma)
			if not opa.has(c): opa[c] = []
			opa[c].append(g)
	await _asienta()
	_bb = _t(6, 4)
	printerr("MACG --- %s a 1.6 sin suavizar: %.1f · %.1f · manchas %d · otras que dejan ver %d · opacas %d · sombreados %d" % [s, _bb, _t(6, 4), man.size(), claros.size() - man.size(), todas.size(), sh.size()])
	var vis := func(l: Array, si: bool):
		for g in l: g.visible = si
	await _q("sin manchas", func(): vis.call(man, false), func(): vis.call(man, true))
	await _q("sin nada que deje ver", func(): vis.call(claros, false), func(): vis.call(claros, true))
	var sa: Variant = gw.get("salas")
	if sa:
		sa.fija = true
		var ojo: Vector3 = vp.get_camera_3d().global_position
		await _q("con todas las salas puestas", func(): sa.todo(), func(): sa.solo(ojo))
	# con «discard» la gráfica del Mac no quita lo tapado antes de pintarlo (como haría una sin esa ayuda)
	var tapa := func(si: bool):
		for x in sh:
			var c: String = sh[x]
			if "discard" in c or "ALPHA" in c or not "ALBEDO" in c: continue
			var i := c.rfind("ALBEDO = ")
			(x as Shader).code = c.substr(0, i) + "if (UV.x < -9999.0) discard;\n\t" + c.substr(i) if si else c
	await _q("sin quitar lo tapado (discard)", func(): tapa.call(true), func(): tapa.call(false))
	if sa:
		var ojo: Vector3 = vp.get_camera_3d().global_position
		await _q("  y con todas las salas", func():
			tapa.call(true)
			sa.todo(), func():
			tapa.call(false)
			sa.solo(ojo))
	var gi := func(si: bool):
		for x in sh:
			(x as Shader).code = (sh[x] as String).replace("#include \"res://greywood/luz/gi.gdshaderinc\"", STUB) if si else sh[x]
	await _q("sin leer la luz calculada", func(): gi.call(true), func(): gi.call(false))
	var li := StandardMaterial3D.new()
	li.albedo_color = Color(0.3, 0.3, 0.3)
	var su := StandardMaterial3D.new()
	su.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	su.albedo_color = Color(0.2, 0.2, 0.2)
	su.disable_fog = true
	var an := todas.map(func(g): return [g, g.material_override])
	await _q("todo lo opaco, gris con luces", func(): for x in an: x[0].material_override = li, func(): for x in an: x[0].material_override = x[1])
	await _q("todo lo opaco, gris sin luces", func(): for x in an: x[0].material_override = su, func(): for x in an: x[0].material_override = x[1])
	for c in opa:
		var a2: Array = (opa[c] as Array).map(func(g): return [g, g.material_override])
		for x in a2: x[0].material_override = su
		await get_tree().process_frame
		var t := _t(6, 3)
		for x in a2: x[0].material_override = x[1]
		await get_tree().process_frame
		if _bb - t > 0.4: printerr("MACG   lisa %-40s −%.1f ms · %d: %s" % [c, _bb - t, a2.size(), String(opa[c][0].name)])
	var lz: Array = gw.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree())
	for x in lz:
		await _q("sin la luz %s %s sombra %s" % [x.get_class(), x.name, x.shadow_enabled], func(): x.visible = false, func(): x.visible = true)
	await _q("sin ninguna luz", func(): vis.call(lz, false), func(): vis.call(lz, true))
	await _q("sin niebla", func(): gw.env.fog_enabled = false, func(): gw.env.fog_enabled = true)
	for x in capas: x.visible = true
	if sa: sa.fija = false
