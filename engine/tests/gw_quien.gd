extends "res://tests/gw_triangulos.gd"
## Qué se dibuja DE VERDAD en la vista (lo que tapan los muros no cuenta), con el ancho de pantalla del teléfono: quita las mallas una a una y mira
## cuánto baja la cuenta. QU_SITIOS=vestibulo,cocina QU_MIN=600 (triángulos) QU_LISTA=50. Con xvfb, como gw_lod.
func _ready() -> void:
	RenderingServer.render_loop_enabled = OS.get_environment("GW_SIN_IMPOSTORES") == ""
	super._ready()

var _inf := {}
func info(m: Mesh, i: int) -> Array:      # [triángulos, [[error, triángulos]…]]
	var k := [m, i]
	if not _inf.has(k):
		var r := [0, []]
		var d := RenderingServer.mesh_get_surface(m.get_rid(), i)
		if not d.is_empty():
			var nv := int(d.get("vertex_count", 0))
			r[0] = (int(d.get("index_count", 0)) if int(d.get("index_count", 0)) > 0 else nv) / 3
			for l in d.get("lods", []):
				r[1].append([float(l["edge_length"]), (l["index_data"] as PackedByteArray).size() / (2 if nv <= 65536 else 4) / 3])
		_inf[k] = r
	return _inf[k]

func _parte1() -> void:
	await _prepara()
	RenderingServer.render_loop_enabled = false
	gw.cal.midiendo = true
	var vp := get_viewport()
	get_window().size = Vector2i(3088, 1440)
	vp.scaling_3d_scale = 0.05
	await get_tree().process_frame
	await get_tree().process_frame
	var minimo := int(OS.get_environment("QU_MIN")) if OS.get_environment("QU_MIN") != "" else 600
	for s in OS.get_environment("QU_SITIOS").split(",", false):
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
		vp.scaling_3d_scale = 0.05
		if OS.get_environment("QU_U") != "": vp.mesh_lod_threshold = float(OS.get_environment("QU_U"))
		RenderingServer.render_loop_enabled = true
		for x: Light3D in gw.find_children("*", "Light3D", true, false):
			if x.shadow_enabled: x.shadow_enabled = false
		for i in 3: await _n()
		var base: Array = await _n()
		var cam: Camera3D = pl.camera
		var fr := cam.get_frustum()
		var can := []
		for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
			if not g.is_visible_in_tree() or g.layers == 0 or not (g.layers & cam.cull_mask) or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
			var me: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
			if me == null: continue
			var a: AABB = g.global_transform * g.get_aabb()
			var d := cam.global_position.distance_to(a.get_center())
			if g.visibility_range_end > 0.0 and d > g.visibility_range_end + g.visibility_range_end_margin or d < g.visibility_range_begin: continue
			var den := true
			for pn: Plane in fr:
				var lejos := true
				for i in 8:
					if pn.distance_to(a.get_endpoint(i)) < 0.0:
						lejos = false
						break
				if lejos:
					den = false
					break
			if not den: continue
			var dc := 0.0 if a.has_point(cam.global_position) else cam.global_position.distance_to(cam.global_position.clamp(a.position, a.end))
			var es := g.global_transform.basis.get_scale().abs()
			var em := maxf(es.x, maxf(es.y, es.z)) * g.lod_bias
			var t := 0
			for i in me.get_surface_count():
				var inf := info(me, i)
				var x: int = inf[0]
				for l in inf[1]:
					if dc <= 0.0 or float(l[0]) * em / (dc * 2.0 * tan(deg_to_rad(cam.fov) * 0.5)) > vp.mesh_lod_threshold / 3088.0: break
					x = l[1]
				t += x
			if g is MultiMeshInstance3D: t *= maxi(1, (g as MultiMeshInstance3D).multimesh.visible_instance_count)
			if t >= minimo: can.append([g, t, dc, me])
		can.sort_custom(func(m, n): return m[1] > n[1])
		can = can.slice(0, int(OS.get_environment("QU_TOPE")) if OS.get_environment("QU_TOPE") != "" else 130)
		var sale := []
		var suma := 0
		for x in can:
			var g: GeometryInstance3D = x[0]
			var la := g.layers
			g.layers = 0
			var b: Array = await _n()
			g.layers = la
			var c: Array = await _n()      # (la cuenta se mueve sola: se compara con la de justo después)
			var de: int = c[1] - b[1]
			suma += de
			if de > 0: sale.append([de, x[1], x[2], g, x[3], c[0] - b[0]])
		sale.sort_custom(func(m, n): return m[0] > n[0])
		printerr("QU %s · en la vista %dk triángulos en %d llamadas; los %d que pasan de %d suman %dk" % [s, base[1] / 1000, base[0], can.size(), minimo, suma / 1000])
		for x in sale.slice(0, int(OS.get_environment("QU_LISTA")) if OS.get_environment("QU_LISTA") != "" else 60):
			var g: Node = x[3]
			printerr("QU   %6d de %6d · a %.1f m · %d llam · %s | %s" % [x[0], x[1], x[2], x[5], String(gw.get_path_to(g)).right(80), (x[4] as Mesh).resource_path.get_file().left(50)])
		for x: Light3D in gw.find_children("*", "Light3D", true, false): x.shadow_enabled = x.shadow_enabled
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
