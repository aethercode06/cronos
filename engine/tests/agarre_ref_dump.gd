extends Node3D
## Saca los agarres hechos por un animador (modelos de bumstrum con los mismos brazos que los nuestros):
## para cada mano, el giro de cada falange respecto a la muñeca y el objeto que sostiene (centro y eje de la
## parte que agarra) en el espacio de la muñeca, medido en «manos» (muñeca → nudillo del medio).
## MODELO=res://… T=0 MALLAS="knife" LADOS="R" NOMBRE=una_mano → añade a /tmp/agarres_ref.json
func _ready() -> void:
	var m: Node3D = (load(OS.get_environment("MODELO")) as PackedScene).instantiate()
	add_child(m)
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		var ap: AnimationPlayer = aps[0]
		var an: String = ap.get_animation_list()[0]
		ap.play(an)
		ap.pause()
		ap.seek(float(OS.get_environment("T")), true)
	for f in 4:
		await get_tree().process_frame
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var buscar := func(base: String) -> int:
		for i in sk.get_bone_count():
			var n := sk.get_bone_name(i)
			if n.begins_with(base + "_") or n == base:
				return i
		return -1
	var G := func(i: int) -> Transform3D: return sk.global_transform * sk.get_bone_global_pose(i)
	var out := {}
	var mallas := OS.get_environment("MALLAS").split(",", false)
	for L in OS.get_environment("LADOS").split(",", false):
		var iw: int = buscar.call(L + "_wrist")
		var im: int = buscar.call(L + "_middle1")
		var pos := func(nm: String) -> Vector3: return (G.call(buscar.call(L + "_" + nm)) as Transform3D).origin
		# marco canónico de la mano (igual que ZarekRetarget._hand_frame): f hacia los nudillos, k del meñique al
		# índice, n = f × k; así no depende de cómo estén orientados los huesos en cada modelo
		var w: Vector3 = (G.call(iw) as Transform3D).origin
		var nud: Vector3 = (pos.call("point1") + pos.call("middle1") + pos.call("ring1") + pos.call("pink1")) * 0.25
		var f := (nud - w).normalized()
		var k: Vector3 = (pos.call("point1") - pos.call("pink1")).normalized()
		k = (k - f * k.dot(f)).normalized()
		var n := f.cross(k).normalized()
		var Bm := Basis(f, k, n)
		var W := Transform3D(Bm, w)
		var mano: float = (pos.call("middle1") - w).length()
		var Wi := W.affine_inverse()
		var huesos := {}
		for d in ["thumb", "point", "middle", "ring", "pink"]:
			for kk in [1, 2, 3]:
				var a0: int = buscar.call("%s_%s%d" % [L, d, kk])
				var a1: int = buscar.call("%s_%s%d" % [L, d, kk + 1])
				if a0 < 0 or a1 < 0:
					continue
				var dv: Vector3 = Bm.inverse() * ((G.call(a1) as Transform3D).origin - (G.call(a0) as Transform3D).origin).normalized()
				huesos["%s%d" % [d, kk]] = [dv.x, dv.y, dv.z]
		# lo que sostiene: vértices de las mallas pedidas, en la muñeca; los que quedan dentro del puño (cerca de
		# la palma) dan el centro del agarre; el eje, la dirección principal de todo el objeto
		var pts: Array[Vector3] = []
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var ok := false
			for nm in mallas:
				if String(mi.name).contains(nm):
					ok = true
			if not ok:
				continue
			var mm := mi as MeshInstance3D
			var am := mm.mesh
			var skn := mm.skin
			for s in am.get_surface_count():
				var arr := am.surface_get_arrays(s)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var paso := maxi(1, vs.size() / 4000)
				for vi in range(0, vs.size(), paso):
					pts.append(Wi * (mm.global_transform * vs[vi]))
		var palma: Vector3 = (Wi * nud) * 0.74
		var c := Vector3.ZERO
		for p in pts:
			c += p
		c /= maxf(1.0, pts.size())
		# eje: el más largo de la caja orientada por PCA (2 iteraciones de potencia)
		var cov := [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
		for p in pts:
			var v := p - c
			for a in 3:
				for b in 3:
					cov[a][b] += v[a] * v[b]
		var e := Vector3(1, 0.3, 0.2).normalized()
		for it in 30:
			e = Vector3(cov[0][0] * e.x + cov[0][1] * e.y + cov[0][2] * e.z, cov[1][0] * e.x + cov[1][1] * e.y + cov[1][2] * e.z, cov[2][0] * e.x + cov[2][1] * e.y + cov[2][2] * e.z).normalized()
		# centro del agarre: el punto del eje más cercano a la palma, y el grosor ahí
		var t := e.dot(palma - c)
		var cg := c + e * t
		var cerca: Array[Vector3] = []
		for p in pts:
			if absf(e.dot(p - cg)) < mano * 0.25:
				cerca.append(p)
		var cc := Vector3.ZERO
		for p in cerca:
			cc += p
		if cerca.size() > 0:
			cc /= cerca.size()
			cc = cc - e * e.dot(cc - cg)
		else:
			cc = cg
		# el eje apunta hacia el lado largo del objeto (la hoja, el cañón)
		var lado := 0.0
		for p in pts:
			lado += e.dot(p - cc)
		if lado < 0.0:
			e = -e
		var rad := 0.0
		for p in cerca:
			var v := p - cc
			rad += (v - e * e.dot(v)).length()
		rad /= maxf(1.0, cerca.size())
		out[L] = {"huesos": huesos, "mano": mano, "centro": [cc.x / mano, cc.y / mano, cc.z / mano], "eje": [e.x, e.y, e.z], "radio": rad / mano, "n_pts": pts.size()}
		print("REFAG ", L, " mano ", mano, " centro ", cc / mano, " eje ", e, " radio ", rad / mano, " pts ", pts.size(), " huesos ", huesos.size())
	var ruta := "/tmp/agarres_ref.json"
	var todo := {}
	if FileAccess.file_exists(ruta):
		todo = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	todo[OS.get_environment("NOMBRE")] = out
	var fa := FileAccess.open(ruta, FileAccess.WRITE)
	fa.store_string(JSON.stringify(todo, " "))
	fa.close()
	get_tree().quit()
