extends "res://tests/gw_quien.gd"
## A qué da cada luz encendida, de lo que se dibuja en un sitio (cada punto de la pantalla paga todas las luces cuya caja toca la de su malla).
## LD_SITIOS=cocina,vestibulo  LD_N=cuántas por luz
func _parte1() -> void:
	await _prepara()
	RenderingServer.render_loop_enabled = false
	gw.cal.midiendo = true
	var n := int(OS.get_environment("LD_N")) if OS.get_environment("LD_N") != "" else 6
	for s in OS.get_environment("LD_SITIOS").split(",", false):
		var q: Array = SITIOS[s]
		Engine.time_scale = 1.0
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		for i in 130:
			if i < 100: pl.global_position = q[1]
			mira(q[2])
			await get_tree().physics_frame
		var sa: GwSalas = gw.salas
		var cam := get_viewport().get_camera_3d()
		sa.fija = true
		sa.solo(cam.global_position)
		if OS.get_environment("LD_FAROL") != "":      # el farol de Damian, a la fuerza en un sitio: LD_FAROL=x,y,z
			var fp := OS.get_environment("LD_FAROL").split_floats(",")
			gw.damian.farol.top_level = true
			gw.damian.farol.global_position = Vector3(fp[0], fp[1], fp[2])
			printerr("LD farol en %s: da a algo que se ve: %s" % [gw.damian.farol.global_position, sa.ilumina(gw.damian.farol.global_position, 6.5)])
		var fr := cam.get_frustum()
		var li := []
		for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
			if not g.is_visible_in_tree() or g.layers == 0 or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
			var k := sa._nodo.find(g)
			if k >= 0 and sa._oculta[k]: continue
			var a: AABB = g.global_transform * g.get_aabb()
			var en := true
			for pn: Plane in fr:
				var v := a.position + Vector3(0.0 if pn.normal.x > 0 else a.size.x, 0.0 if pn.normal.y > 0 else a.size.y, 0.0 if pn.normal.z > 0 else a.size.z)
				if pn.distance_to(v) > 0.0: en = false
			if en: li.append([g, a])
		printerr("LD %s · %d a la vista" % [s, li.size()])
		for l: Light3D in gw.find_children("*", "Light3D", true, false):
			if not l.is_visible_in_tree() or l is DirectionalLight3D: continue
			var r: float = l.get("omni_range") if l is OmniLight3D else l.get("spot_range")
			var c := AABB(l.global_position - Vector3.ONE * r, Vector3.ONE * r * 2.0)
			if l is SpotLight3D and l.spot_angle < 80.0:      # la caja del cono
				c = AABB(l.global_position, Vector3.ZERO)
				var ra := r * tan(deg_to_rad(l.spot_angle))
				for e in [Vector3(-ra, -ra, -r), Vector3(ra, -ra, -r), Vector3(-ra, ra, -r), Vector3(ra, ra, -r)]: c = c.expand(l.global_transform * e)
			var da := []
			for x in li:
				if (x[0] as GeometryInstance3D).layers & l.light_cull_mask and c.intersects(x[1]): da.append(x)
			da.sort_custom(func(m, k): return (m[1] as AABB).size.length() > (k[1] as AABB).size.length())
			printerr("LD   %s %s (%s) alcance %.1f, a %.1f m, energía %.2f · da a %d" % [l.get_class(), l.name, String(gw.get_path_to(l)).left(60), r, l.global_position.distance_to(cam.global_position), l.light_energy, da.size()])
			for x in da.slice(0, n): printerr("LD        %s %s" % [String(gw.get_path_to(x[0])).right(70), (x[1] as AABB).size.snappedf(0.1)])
			da.sort_custom(func(m, k): return (m[1] as AABB).get_center().distance_to(cam.global_position) < (k[1] as AABB).get_center().distance_to(cam.global_position))
			for x in da.slice(0, 3): printerr("LD        cerca: %s %s de %s" % [String(gw.get_path_to(x[0])).right(70), (x[1] as AABB).size.snappedf(0.1), (x[1] as AABB).position.snappedf(0.1)])
			if OS.get_environment("LD_TODAS") != "" and OS.get_environment("LD_TODAS") in String(gw.get_path_to(l)):
				for x in da: printerr("LDT       %s %s de %s" % [String(gw.get_path_to(x[0])).right(90), (x[1] as AABB).size.snappedf(0.1), (x[1] as AABB).position.snappedf(0.1)])
			printerr("LD        luz en %s · cámara en %s" % [l.global_position.snappedf(0.1), cam.global_position.snappedf(0.1)])
		sa.fija = false
	get_tree().quit()
