extends "res://tests/gw_relato.gd"
## Triángulos de cada malla a la vista (sin contar lo que tapan los muros), con el detalle que elegiría el motor, y cuáles no llevan versiones ligeras.
## Sin pantalla. MA_SITIOS=… MA_N=nivel MA_ANCHO=3088
const SITIOS := {"vestibulo": [2, Vector3(0.0, 0.85, 3.2), Vector3(0.0, 1.6, -4)], "pasillo": [2, Vector3(1.0, 0.85, -4.5), Vector3(-2.0, 1.6, 8)], "cocina": [14, Vector3(8.0, 0.85, -7.0), Vector3(4.5, 1.6, -4.0)],
	"comedor": [2, Vector3(4.0, 0.85, 4.0), Vector3(9.0, 1.4, 2.0)], "salon": [14, Vector3(-6.5, 0.85, 5.5), Vector3(-9.5, 1.5, 1.0)], "segunda": [19, Vector3(0, 4.45, 2), Vector3(0, 5.8, -6)],
	"sotano": [24, Vector3(1.0, -2.55, 2.0), Vector3(-6, -1.2, -2)], "bosque": [10, Vector3(24, 0.1, -30), Vector3(40, 1.6, -44)], "porche": [2, Vector3(0, 0.1, 22), Vector3(0, 4, 0)]}
var _inf := {}
func info(m: Mesh, i: int) -> Array:      # [triángulos, [[arista, triángulos]…], bytes por vértice, vértices]
	var k := [m, i]
	if _inf.has(k):
		return _inf[k]
	var r := [0, [], 0, 0]
	var d := RenderingServer.mesh_get_surface(m.get_rid(), i)
	if not d.is_empty():
		var nv := int(d.get("vertex_count", 0))
		var ni := int(d.get("index_count", 0))
		r[0] = (ni if ni > 0 else nv) / 3
		r[3] = nv
		var by := (d.get("vertex_data", PackedByteArray()) as PackedByteArray).size() + (d.get("attribute_data", PackedByteArray()) as PackedByteArray).size() + (d.get("skin_data", PackedByteArray()) as PackedByteArray).size()
		r[2] = by / maxi(1, nv)
		for l in d.get("lods", []):
			r[1].append([float(l["edge_length"]), (l["index_data"] as PackedByteArray).size() / (2 if nv <= 65536 else 4) / 3])
	_inf[k] = r
	return r

func _parte1() -> void:
	await _prepara()
	var ancho := float(OS.get_environment("MA_ANCHO")) if OS.get_environment("MA_ANCHO") != "" else 3088.0
	gw.cal.pon(int(OS.get_environment("MA_N")) if OS.get_environment("MA_N") != "" else 3)
	var umbral := get_viewport().mesh_lod_threshold / ancho
	for s in OS.get_environment("MA_SITIOS").split(",", false):
		var q: Array = SITIOS[s]
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		pl.global_position = q[1]
		mira(q[2])
		for i in 90:
			await get_tree().process_frame
		pl.global_position = q[1]
		mira(q[2])
		var cam: Camera3D = pl.camera
		var fr := cam.get_frustum()
		var mult := 2.0 * tan(deg_to_rad(cam.fov) * 0.5) if cam.keep_aspect == Camera3D.KEEP_WIDTH else 2.0 * tan(deg_to_rad(cam.fov) * 0.5) * ancho / 1440.0
		var fil := {}
		var gru := {}
		var tot := 0
		var sinlod := 0
		var ndib := 0
		for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
			if not g.is_visible_in_tree() or g.layers == 0 or not (g.layers & cam.cull_mask): continue
			var me: Mesh = null
			var veces := 1
			if g is MeshInstance3D: me = (g as MeshInstance3D).mesh
			elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
				me = (g as MultiMeshInstance3D).multimesh.mesh
				veces = (g as MultiMeshInstance3D).multimesh.visible_instance_count
				if veces < 0: veces = (g as MultiMeshInstance3D).multimesh.instance_count
			if me == null or veces == 0 or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
			var a: AABB = g.global_transform * g.get_aabb()
			var d := cam.global_position.distance_to(a.get_center())
			if g.visibility_range_end > 0.0 and d > g.visibility_range_end + g.visibility_range_end_margin or d < g.visibility_range_begin: continue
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
			if not dentro: continue
			var dc := 0.0 if a.has_point(cam.global_position) else cam.global_position.distance_to(cam.global_position.clamp(a.position, a.end))
			var esc := g.global_transform.basis.get_scale().abs()
			var em := maxf(esc.x, maxf(esc.y, esc.z)) * g.lod_bias
			var t := 0
			var hay := false
			var by := 0
			for i in me.get_surface_count():
				var inf := info(me, i)
				var x: int = inf[0]
				if not (inf[1] as Array).is_empty():
					hay = true
					for l in inf[1]:
						if dc <= 0.0 or float(l[0]) * em / (dc * mult) > umbral: break
						x = l[1]
				t += x
				by = maxi(by, inf[2])
				ndib += 1
			t *= veces
			tot += t
			if not hay and t > 300: sinlod += t
			var p: Node = g
			while p.get_parent() != gw and p.get_parent() != null: p = p.get_parent()
			var gk := String(p.name)
			if p == gw.interior: gk = "Interior " + ("juntado" if me.resource_path == "" else "modelos")
			gru[gk] = gru.get(gk, 0) + t
			var k := "%s %s%s" % [gk, me.resource_path.get_file().left(34) if me.resource_path != "" else String(g.name).left(30), "" if hay else " SIN"]
			if not fil.has(k): fil[k] = [0, 0, by]
			fil[k][0] += t
			fil[k][1] += 1
		var ks := fil.keys()
		ks.sort_custom(func(x, y): return fil[x][0] > fil[y][0])
		print("MA %s N%d: %dk triángulos en la vista, %d dibujos · %dk de mallas sin versión ligera" % [s, gw.cal.nivel, tot / 1000, ndib, sinlod / 1000])
		var gs := gru.keys()
		gs.sort_custom(func(x, y): return gru[x] > gru[y])
		print("MA   grupos: ", ", ".join(gs.slice(0, 16).map(func(x): return "%s %dk" % [x, gru[x] / 1000])))
		for k in ks.slice(0, int(OS.get_environment("MA_LISTA")) if OS.get_environment("MA_LISTA") != "" else 45):
			print("MA   %6.1fk ×%-3d %2d B %s" % [fil[k][0] / 1000.0, fil[k][1], fil[k][2], k])
