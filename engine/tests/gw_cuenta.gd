extends "res://tests/gw_relato.gd"
## Cuántas llamadas de dibujo pide la casa en cada sitio, sin dibujar: lo que cae en la vista, en su distancia y en su planta (sin contar lo que tapan
## los muros), por sistemas, y cuánto añade la sombra de la linterna.
func _parte1() -> void:
	await _prepara()
	var todos := [["vestíbulo", 2, Vector3(0.0, 0.85, 3.2), Vector3(0.0, 1.6, -4)], ["cocina", 14, Vector3(8.0, 0.85, -7.0), Vector3(4.5, 1.6, -4.0)], ["salón", 14, Vector3(-6.5, 0.85, 5.5), Vector3(-9.5, 1.5, 1.0)], ["segunda", 19, Vector3(0, 4.45, 2), Vector3(0, 5.8, -6)], ["sótano", 24, Vector3(1.0, -2.55, 2.0), Vector3(-6, -1.2, -2)], ["bosque", 10, Vector3(24, 0.1, -30), Vector3(40, 1.6, -44)], ["porche", 2, Vector3(0, 0.1, 22), Vector3(0, 4, 0)]]
	var solo := OS.get_environment("CU_SITIOS").split(",", false)      # CU_SITIOS=porche,bosque
	for q in todos.filter(func(x): return solo.is_empty() or x[0] in solo):
		carga(q[1], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		pl.global_position = q[2]
		mira(q[3])
		for i in 90:
			await get_tree().process_frame
		var cam: Camera3D = pl.camera
		var fr := cam.get_frustum()
		var vi := {}
		var so := {}
		var st := {}
		var nv := 0
		var ns := 0
		for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
			if not g.is_visible_in_tree():
				continue
			var n := 1
			var tri := 0
			if g is MeshInstance3D:
				if (g as MeshInstance3D).mesh == null: continue
				n = (g as MeshInstance3D).mesh.get_surface_count()
			elif g is MultiMeshInstance3D:
				if (g as MultiMeshInstance3D).multimesh == null or (g as MultiMeshInstance3D).multimesh.mesh == null: continue
				n = (g as MultiMeshInstance3D).multimesh.mesh.get_surface_count()
			var a: AABB = g.global_transform * g.get_aabb()
			var d := cam.global_position.distance_to(a.get_center())
			if g.visibility_range_end > 0.0 and d > g.visibility_range_end + g.visibility_range_end_margin or d < g.visibility_range_begin:
				continue
			var p: Node = g
			while p.get_parent() != gw and p.get_parent() != null:
				p = p.get_parent()
			var k := String(p.name).get_slice("@", 1) if String(p.name).begins_with("@") else String(p.name)
			var dentro := true
			for pn: Plane in fr:
				var lejos := true
				for i in 8:
					if pn.distance_to(a.get_endpoint(i)) < 0.0:
						lejos = false
						break
				if lejos:
					dentro = false
					break
			if dentro:
				vi[k] = vi.get(k, 0) + n
				nv += n
				if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and g.layers & gw.flash.shadow_caster_mask and d < gw.flash.spot_range:
					so[k] = so.get(k, 0) + n
					ns += n
					var me_: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else null
					if me_ is ArrayMesh:
						for si in me_.get_surface_count():
							tri += maxi((me_ as ArrayMesh).surface_get_array_index_len(si), 0) / 3
					st[k] = st.get(k, 0) + tri / 1000.0
					if tri > 5000:
						print("CS %s %s %dk %s" % [q[0], g.get_path().get_concatenated_names().right(70), tri / 1000, me_.resource_path.get_file().left(30)])
		if q[0] in ["bosque", "cocina", "porche"]:
			var nb := {"capas": gw.bosque.capas.size(), "visible": gw.bosque.is_visible_in_tree(), "vacias": 0}
			for c in gw.bosque.capas:
				for m in c.mmi:
					if m.multimesh.instance_count == 0:
						nb["vacias"] += m.multimesh.mesh.get_surface_count()
					else:
						var kk: String = "%d-%d" % [c.desde, c.hasta]
						nb[kk] = nb.get(kk, 0) + m.multimesh.mesh.get_surface_count()
			print("CU   ", nb, " sala ", gw.lbl_sala.text, " ", pl.global_position)
			var it := {}
			for n: Node3D in gw.interior.find_children("*", "GeometryInstance3D", true, false):
				if n.is_visible_in_tree() and n is MeshInstance3D and n.mesh:
					var pp := (n as MeshInstance3D)
					var me := pp.mesh
					var cam_ok: bool = n.visibility_range_end <= 0.0 or pl.camera.global_position.distance_to(n.global_position) < n.visibility_range_end
					if not cam_ok:
						continue
					var kn: String = "%s·%s·r%d" % [me.get_class(), me.resource_path.get_file().left(22) if me.resource_path != "" else (String(n.name).left(16) + "/" + String((me.surface_get_material(0) if n.material_override == null else n.material_override).resource_name if (me.surface_get_material(0) if n.material_override == null else n.material_override) != null else "nada") + ":" + str(n.get_meta("quien", "")) + "/" + str(n.layers) + "/" + str(me.surface_get_array_len(0) if me is ArrayMesh else 4)).left(60), int(n.visibility_range_end)]
					it[kn] = it.get(kn, 0) + me.get_surface_count()
			var lk := it.keys()
			lk.sort_custom(func(a, b): return it[a] > it[b])
			print("CU   interior: ", lk.size(), " ", lk.slice(0, 40).map(func(z): return "%s=%d" % [z, it[z]]))
		if q[0] in ["vestíbulo", "sótano"]:
			for quien in ["Relato", "Electricidad", "Inventos", "Trampas", "Lugares"]:
				var it2 := {}
				var raiz: Node = gw.find_child(quien, false, false)
				if raiz == null:
					for h in gw.get_children():
						if String(h.name).contains(quien): raiz = h
				if raiz == null: continue
				for n: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
					if n.mesh and n.is_visible_in_tree() and (n.visibility_range_end <= 0.0 or pl.camera.global_position.distance_to(n.global_position) < n.visibility_range_end):
						var a2: Node = n
						while a2.get_parent() != raiz: a2 = a2.get_parent()
						var kn2: String = "%s/%s·r%d·%dm" % [String(a2.name).left(16), n.mesh.resource_path.get_file().left(18) if n.mesh.resource_path != "" else n.mesh.get_class(), int(n.visibility_range_end), int(pl.camera.global_position.distance_to(n.global_position))]
						it2[kn2] = it2.get(kn2, 0) + n.mesh.get_surface_count()
				var l2 := it2.keys()
				l2.sort_custom(func(a, b): return it2[a] > it2[b])
				print("CU   ", quien, ": ", l2.size(), " ", l2.slice(0, 45).map(func(z): return "%s=%d" % [z, it2[z]]))
		var or_ := func(x: Dictionary) -> Array:
			var l := x.keys()
			l.sort_custom(func(a, b): return x[a] > x[b])
			return l.slice(0, 14).map(func(z): return "%s %d" % [z, x[z]])
		print("CU %s: a la vista %d %s" % [q[0], nv, or_.call(vi)])
		print("CU    sombra de linterna %d %s · miles de triángulos %s" % [ns, or_.call(so), or_.call(st)])
