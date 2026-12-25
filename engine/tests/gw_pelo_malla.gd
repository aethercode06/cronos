extends Node
## Pasa lo que saca tools/pelo/pelo.py a una malla de Godot: PM="madre=/tmp/pl/madre.bin,damian=/tmp/pl/damian.bin" godot --headless … → greywood/pelo/<quién>.res
func _ready() -> void:
	for q in OS.get_environment("PM").split(",", false):
		var n := q.get_slice("=", 0)
		var f := FileAccess.open(q.get_slice("=", 1), FileAccess.READ)
		var cab: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8().strip_edges())
		var nv: int = cab.nv
		var esc: Node3D = (load("res://greywood/%s/%s.glb" % [n, n]) as PackedScene).instantiate()
		var viejo: MeshInstance3D = esc.find_children("pelo*", "MeshInstance3D", true, false)[0]
		var sk := viejo.skin
		var pasa := {}       # hueso del archivo → sitio en la piel de la malla vieja
		var es: Skeleton3D = viejo.get_node(viejo.skeleton)
		for i in sk.get_bind_count():
			var b := String(sk.get_bind_name(i))
			if b == "":
				b = es.get_bone_name(sk.get_bind_bone(i))
			pasa[b.replace(":", "_")] = i
		var lee3 := func(k: int) -> PackedVector3Array:
			var a := f.get_buffer(k * 12).to_float32_array()
			var r := PackedVector3Array()
			r.resize(k)
			for i in k:
				r[i] = Vector3(a[i * 3], a[i * 3 + 1], a[i * 3 + 2])
			return r
		var ar := []
		ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX] = lee3.call(nv)
		ar[Mesh.ARRAY_NORMAL] = lee3.call(nv)
		ar[Mesh.ARRAY_TANGENT] = f.get_buffer(nv * 16).to_float32_array()
		var uv := f.get_buffer(nv * 8).to_float32_array()
		var u2 := PackedVector2Array()
		u2.resize(nv)
		for i in nv:
			u2[i] = Vector2(uv[i * 2], uv[i * 2 + 1])
		ar[Mesh.ARRAY_TEX_UV] = u2
		var co := f.get_buffer(nv * 16).to_float32_array()
		var c2 := PackedColorArray()
		c2.resize(nv)
		for i in nv:
			c2[i] = Color(co[i * 4], co[i * 4 + 1], co[i * 4 + 2], co[i * 4 + 3])
		ar[Mesh.ARRAY_COLOR] = c2
		ar[Mesh.ARRAY_WEIGHTS] = f.get_buffer(nv * 16).to_float32_array()
		var hu := f.get_buffer(nv * 16).to_int32_array()
		for i in hu.size():
			hu[i] = pasa[String(cab.huesos[hu[i]]).replace(":", "_")]
		ar[Mesh.ARRAY_BONES] = hu
		var nis: Array = cab.ni
		ar[Mesh.ARRAY_INDEX] = f.get_buffer(int(nis[0]) * 4).to_int32_array()
		var lod := {}
		lod[0.0045] = f.get_buffer(int(nis[1]) * 4).to_int32_array()
		lod[0.012] = f.get_buffer(int(nis[2]) * 4).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar, [], lod)
		m.surface_set_name(0, "pelo")
		var caja := viejo.mesh.get_aabb().merge(m.get_aabb())
		m.custom_aabb = caja.grow(0.15)
		print("GUARDA ", n, " ", nv, " ", nis, " ", ResourceSaver.save(m, "res://greywood/pelo/%s.res" % n, ResourceSaver.FLAG_COMPRESS))
		esc.free()
	get_tree().quit()
