extends "res://tests/gw_mallas.gd"
## Quién pesa en la sombra de cada luz, con el ancho de pantalla del teléfono y sin pantalla. MA_SITIOS=… MA_N=nivel MA_LISTA=n
func _parte1() -> void:
	await _prepara()
	var ancho := 3088.0
	gw.cal.midiendo = true
	gw.cal.pon(int(OS.get_environment("MA_N")) if OS.get_environment("MA_N") != "" else 1)
	var umbral := get_viewport().mesh_lod_threshold / ancho
	print("SL umbral ", get_viewport().mesh_lod_threshold)
	for s in OS.get_environment("MA_SITIOS").split(",", false):
		var q: Array = SITIOS[s]
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		for i in 200:
			if i < 100:
				pl.global_position = q[1]
				pl.velocity = Vector3.ZERO
			mira(q[2])
			await get_tree().process_frame
		var cam: Camera3D = pl.camera
		var mult := 2.0 * tan(deg_to_rad(cam.fov) * 0.5)
		var luces := [gw.flash]
		for f in gw.interior.focos:
			if f["sp"].visible: luces.append(f["sp"])
		for l: SpotLight3D in luces:
			var fil := {}
			var tot := 0
			var n := 0
			for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
				if not g.is_visible_in_tree() or not (g.layers & l.shadow_caster_mask) or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
				var me: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
				if me == null: continue
				var veces := 1 if g is MeshInstance3D else maxi(0, (g as MultiMeshInstance3D).multimesh.visible_instance_count)
				var a: AABB = g.global_transform * g.get_aabb()
				if l.global_position.distance_to(l.global_position.clamp(a.position, a.end)) > l.spot_range: continue
				# el cono (con la esfera de la pieza)
				var c := a.get_center() - l.global_position
				var ra := a.size.length() * 0.5
				var ang := c.angle_to(-l.global_transform.basis.z)
				if c.length() > ra and ang > deg_to_rad(l.spot_angle) + asin(clampf(ra / c.length(), 0.0, 1.0)): continue
				var dc := 0.0 if a.has_point(cam.global_position) else cam.global_position.distance_to(cam.global_position.clamp(a.position, a.end))
				var esc := g.global_transform.basis.get_scale().abs()
				var em := maxf(esc.x, maxf(esc.y, esc.z)) * g.lod_bias
				var t := 0
				var so: Mesh = (me as ArrayMesh).shadow_mesh if me is ArrayMesh and (me as ArrayMesh).shadow_mesh else me
				for i in me.get_surface_count():
					var inf := info(me, i)
					var k := 0
					for x in inf[1]:
						if float(x[0]) * em / maxf(0.0001, dc * mult) > umbral: break
						k += 1
					var ifs := info(so, i)
					t += int(ifs[0]) if k == 0 else int(ifs[1][mini(k, (ifs[1] as Array).size()) - 1][1]) if not (ifs[1] as Array).is_empty() else int(ifs[0])
					n += 1
				t *= veces
				tot += t
				var no := (me.resource_path.get_file().left(34) if me.resource_path != "" else String(g.name).left(34)) + (" x%d" % veces if veces > 1 else "")
				if not fil.has(no): fil[no] = [0, 0, dc]
				fil[no][0] += t
				fil[no][1] += 1
			var ks := fil.keys()
			ks.sort_custom(func(x, y): return fil[x][0] > fil[y][0])
			print("SL %s · %s (%.1f m, a %s): %dk triángulos en %d dibujos" % [s, "linterna" if l == gw.flash else "foco", l.spot_range, l.global_position, tot / 1000, n])
			for k in ks.slice(0, int(OS.get_environment("MA_LISTA")) if OS.get_environment("MA_LISTA") != "" else 16):
				print("SL    %6.1fk ×%-3d a %.1f m  %s" % [fil[k][0] / 1000.0, fil[k][1], fil[k][2], k])
	get_tree().quit()
