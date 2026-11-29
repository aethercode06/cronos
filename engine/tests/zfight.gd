extends Node
## Busca caras de cajas que coinciden en el mismo plano (o a <3 mm) y se solapan: parpadean (z-fighting).
func _ready() -> void:
	var g: ZarekJuego = load("res://zarek/zarek.tscn").instantiate()
	g.autotest = true
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	var m := g.mansion
	var caras: Dictionary = {}  # clave eje:signo:coord_mm -> [[rect2, mat, id]]
	var n := 0
	for c in m.zf_cajas:
		var t: Transform3D = c[0]
		var sz: Vector3 = c[1]
		var b := t.basis.orthonormalized()
		# solo cajas alineadas con los ejes (giros de 90°)
		var ok := true
		for ax in [b.x, b.y, b.z]:
			var mx := maxf(absf(ax.x), maxf(absf(ax.y), absf(ax.z)))
			if mx < 0.999:
				ok = false
		if not ok:
			continue
		var ab := t * AABB(-sz * 0.5, sz)
		n += 1
		for eje in 3:
			for sg in [-1, 1]:
				var coord: float = ab.position[eje] if sg < 0 else ab.end[eje]
				var u := (eje + 1) % 3
				var v := (eje + 2) % 3
				var r := Rect2(ab.position[u], ab.position[v], ab.size[u], ab.size[v])
				var k := "%d:%d:%d" % [eje, sg, int(round(coord * 1000.0 / 3.0))]
				if not caras.has(k):
					caras[k] = []
				caras[k].append([r, c[2], n, coord])
	var malas := {}
	var ejemplos := {}
	var total := 0
	for k in caras:
		var lst: Array = caras[k]
		if lst.size() < 2 or lst.size() > 400:
			continue
		for i in lst.size():
			for j in range(i + 1, lst.size()):
				var a: Array = lst[i]
				var bb: Array = lst[j]
				if a[1] == bb[1]:
					continue
				var inter: Rect2 = (a[0] as Rect2).intersection(bb[0])
				if inter.get_area() < float(OS.get_environment("ZF_AREA") if OS.get_environment("ZF_AREA") != "" else "0.004"):
					continue
				total += 1
				var ma: String = (a[1] as Material).resource_name if a[1] else "?"
				var mb: String = (bb[1] as Material).resource_name if bb[1] else "?"
				var nombre_a := _nombre(m, a[1])
				var nombre_b := _nombre(m, bb[1])
				var par := nombre_a + " | " + nombre_b if nombre_a < nombre_b else nombre_b + " | " + nombre_a
				malas[par] = malas.get(par, 0) + 1
				if not ejemplos.has(par):
					var kk: PackedStringArray = String(k).split(":")
					ejemplos[par] = "eje %s coord %.3f zona %s" % [kk[0], a[3], str(inter)]
	print("ZF cajas alineadas: ", n, "  pares que parpadean: ", total)
	var lista := malas.keys()
	lista.sort_custom(func(x, y): return malas[x] > malas[y])
	for par in lista.slice(0, 40):
		print("ZF %5d  %s   (%s)" % [malas[par], par, ejemplos[par]])
	get_tree().quit()

func _nombre(m: ZarekMansion, mat: Material) -> String:
	for k in m._mat:
		if m._mat[k] == mat:
			return String(k)
	if mat and mat.resource_name != "":
		return mat.resource_name
	return "mat@" + str(mat.get_instance_id() if mat else 0)
