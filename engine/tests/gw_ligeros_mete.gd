extends Node
## Con lo que deja tools/greywood/ligeros (NNNN.lod y van.json en /tmp/lig) hace greywood/ligeros/*.res: la malla entera con sus versiones ligeras y su
## malla de sombra, sin materiales (se los pone GwLigero al cargar). godot --headless --path . res://tests/gw_ligeros_mete.tscn
const DE := "/tmp/lig/"
const A := "res://greywood/ligeros/"
var _b: PackedByteArray
var _p := 0
func _u() -> int:
	_p += 4
	return _b.decode_u32(_p - 4)
func _ix() -> PackedInt32Array:
	var n := _u()
	_p += n * 4
	return _b.slice(_p - n * 4, _p).to_int32_array()

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(A))
	for f in DirAccess.get_files_at(A):
		if f.ends_with(".res"): DirAccess.remove_absolute(ProjectSettings.globalize_path(A + f))
	var lista := {}
	var gl := {}
	var k := 0
	var tot := [0, 0, 0]
	for d: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(DE + "van.json")):
		var ruta: String = String(d["malla"]).get_slice("::", 0)
		if not gl.has(ruta):
			gl[ruta] = {}
			var n: Node = (load(ruta) as PackedScene).instantiate()
			for g in [n] + n.find_children("*", "MeshInstance3D", true, false):
				if g is MeshInstance3D and (g as MeshInstance3D).mesh: gl[ruta][(g as MeshInstance3D).mesh.resource_path] = (g as MeshInstance3D).mesh
			n.free()
		var m: ArrayMesh = gl[ruta].get(d["malla"])
		if m == null:
			print("METE no está ", d["malla"])
			continue
		_b = FileAccess.get_file_as_bytes(DE + String(d["f"]) + ".lod")
		_p = 0
		var r := ArrayMesh.new()
		r.resource_name = m.resource_name
		r.blend_shape_mode = m.blend_shape_mode
		for i in m.get_blend_shape_count(): r.add_blend_shape(m.get_blend_shape_name(i))
		var so := ArrayMesh.new()
		var con_sombra := false
		for i in _u():
			var base := _ix()
			var lods := []
			for q in _u():
				_p += 4
				lods.append([_b.decode_float(_p - 4), _ix()])
			var sb := _ix()
			var sl := []
			for q in _u(): sl.append(_ix())
			var a := m.surface_get_arrays(i)
			var piel: bool = a[Mesh.ARRAY_BONES] != null
			if base.is_empty():      # (no son triángulos)
				r.add_surface_from_arrays(m.surface_get_primitive_type(i), a, m.surface_get_blend_shape_arrays(i), {}, int(m.surface_get_format(i)) & GwLigero.MIOS)
				so.add_surface_from_arrays(m.surface_get_primitive_type(i), a)
				r.surface_set_name(i, m.surface_get_name(i))
				continue
			# los vértices, por orden de uso y empezando por la versión más ligera: así las lejanas leen un trozo corto y seguido
			var orden := PackedInt32Array()
			for q in range(lods.size() - 1, -1, -1): orden.append_array(lods[q][1])
			orden.append_array(base)
			var h := _solo(a, orden)
			var de: PackedInt32Array = h[1]
			var b: Array = h[0]
			b[Mesh.ARRAY_INDEX] = _pasa(base, de)
			var l := {}
			for x in lods: l[x[0]] = _pasa(x[1], de)
			var bl := []
			for x in m.surface_get_blend_shape_arrays(i): bl.append(_solo_con(x, h[2]))
			var fl := int(m.surface_get_format(i)) & GwLigero.MIOS
			if not piel and bl.is_empty() and b[Mesh.ARRAY_NORMAL] != null: fl |= Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
			r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, bl, l, fl)
			r.surface_set_name(i, m.surface_get_name(i))
			tot[0] += base.size() / 3
			var c := []
			c.resize(Mesh.ARRAY_MAX)
			if sb.is_empty():
				c[Mesh.ARRAY_VERTEX] = b[Mesh.ARRAY_VERTEX]
				c[Mesh.ARRAY_INDEX] = b[Mesh.ARRAY_INDEX]
				so.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, c, [], l, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
			else:
				con_sombra = true
				sb.append_array(PackedInt32Array([sb[0], sb[0], sb[0]]))      # (ver GwLigero._sombra: la primera tiene que tener más triángulos que las demás)
				c[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX]
				var orn := PackedInt32Array()
				for q in range(sl.size() - 1, -1, -1): orn.append_array(sl[q])
				orn.append_array(sb)
				var hs := _solo(c, orn)
				var cs: Array = hs[0]
				cs[Mesh.ARRAY_INDEX] = _pasa(sb, hs[1])
				var ls := {}
				for q in sl.size(): ls[lods[q][0]] = _pasa(sl[q], hs[1])
				so.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cs, [], ls, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
				tot[1] += sb.size() / 3
		if con_sombra and not d["piel"] and m.get_blend_shape_count() == 0: r.shadow_mesh = so
		var cl := GwLigero.clave(m)
		if lista.has(cl):
			print("METE repetida: ", cl)
			continue
		var fi := "%03d.res" % k
		var e := ResourceSaver.save(r, A + fi, ResourceSaver.FLAG_COMPRESS)
		if e != OK:
			print("METE no se guarda ", fi, " ", error_string(e))
			continue
		tot[2] += FileAccess.get_file_as_bytes(A + fi).size()
		lista[cl] = fi
		k += 1
	FileAccess.open(A + "lista.json", FileAccess.WRITE).store_string(JSON.stringify(lista, "\t"))
	print("METE %d mallas · %dk triángulos de cerca y %dk su sombra · %.1f MB" % [k, tot[0] / 1000, tot[1] / 1000, tot[2] / 1e6])
	get_tree().quit()

func _pasa(ix: PackedInt32Array, de: PackedInt32Array) -> PackedInt32Array:
	var r := PackedInt32Array()
	r.resize(ix.size())
	for k in ix.size(): r[k] = de[ix[k]]
	return r

## [arrays solo con los vértices de `uso`, viejo → nuevo, nuevo → viejo]
func _solo(a: Array, uso: PackedInt32Array) -> Array:
	var de := PackedInt32Array()
	de.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	de.fill(-1)
	var orden := PackedInt32Array()
	for v in uso:
		if de[v] < 0:
			de[v] = orden.size()
			orden.append(v)
	return [_solo_con(a, orden), de, orden]

func _solo_con(a: Array, orden: PackedInt32Array) -> Array:
	var nv := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var b := []
	b.resize(a.size())
	for i in a.size():
		if a[i] == null or i == Mesh.ARRAY_INDEX or a[i].size() == 0: continue
		var w: int = a[i].size() / nv
		var y: Variant = a[i].duplicate()
		y.resize(orden.size() * w)
		for k in orden.size():
			for q in w: y[k * w + q] = a[i][orden[k] * w + q]
		b[i] = y
	return b
