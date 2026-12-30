extends Node
## Saca a /tmp/lig las mallas importadas que usa GREYWOOD (tal como las deja el importador) para rehacerles las versiones ligeras con
## tools/greywood/ligeros/ligeros.cpp. GW_SIN=ligero ZAREK_MOVIL=1 godot --headless --path . --fixed-fps 60 res://tests/gw_ligeros_saca.tscn
const SALE := "/tmp/lig/"
const MINIMO := 400
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SALE)
	var gw: Node3D = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null:
		await get_tree().process_frame
	for i in 30:
		await get_tree().process_frame
	var ya := {}
	var lista := []
	for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
		var m: Mesh = null
		var veces := 1
		var piel := false
		if g is MeshInstance3D:
			m = (g as MeshInstance3D).mesh
			piel = (g as MeshInstance3D).skin != null
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			m = (g as MultiMeshInstance3D).multimesh.mesh
			veces = (g as MultiMeshInstance3D).multimesh.instance_count
		if not m is ArrayMesh or m.resource_path == "" or not "::" in m.resource_path:
			continue
		var es := g.global_transform.basis.get_scale().abs()
		var e := maxf(es.x, maxf(es.y, es.z))
		if ya.has(m):
			ya[m]["veces"] += veces
			ya[m]["escala"] = maxf(ya[m]["escala"], e)
			ya[m]["donde"][String(gw.get_path_to(g)).get_slice("/", 0)] = true
			continue
		if GwLigero.triangulos(m) < MINIMO:
			continue
		ya[m] = {"malla": m.resource_path, "veces": veces, "escala": e, "piel": piel, "blend": (m as ArrayMesh).get_blend_shape_count(), "donde": {String(gw.get_path_to(g)).get_slice("/", 0): true}, "sup": [], "bias": g.lod_bias}
	var k := 0
	for m: ArrayMesh in ya:
		var d: Dictionary = ya[m]
		var f := FileAccess.open(SALE + "%04d.bin" % k, FileAccess.WRITE)
		d["f"] = "%04d" % k
		f.store_32(m.get_surface_count())
		for i in m.get_surface_count():
			var a := m.surface_get_arrays(i)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			var co: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var bo: PackedInt32Array = PackedInt32Array()
			var we: PackedFloat32Array = PackedFloat32Array()
			if a[Mesh.ARRAY_BONES] != null:
				bo = a[Mesh.ARRAY_BONES]
				we = PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS])
			for x in [m.surface_get_primitive_type(i), vs.size(), ix.size(), n.size(), uv.size(), co.size(), bo.size()]:
				f.store_32(x)
			f.store_buffer(vs.to_byte_array())
			f.store_buffer(ix.to_byte_array())
			f.store_buffer(n.to_byte_array())
			f.store_buffer(uv.to_byte_array())
			var c4 := PackedFloat32Array()
			for c in co: c4.append_array(PackedFloat32Array([c.r, c.g, c.b, c.a]))
			f.store_buffer(c4.to_byte_array())
			f.store_buffer(bo.to_byte_array())
			f.store_buffer(we.to_byte_array())
			var su := RenderingServer.mesh_get_surface(m.get_rid(), i)
			var l := []
			var w := 4 if vs.size() > 65535 else 2
			for x in su.get("lods", []):
				l.append([x["edge_length"], (x["index_data"] as PackedByteArray).size() / w / 3])
			var ma := m.surface_get_material(i)
			d["sup"].append({"t": (ix.size() if ix.size() > 0 else vs.size()) / 3, "v": vs.size(), "lods": l, "formato": int(m.surface_get_format(i)), "transparente": ma is BaseMaterial3D and (ma as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED, "doble": ma is BaseMaterial3D and (ma as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED})
		f.close()
		d["caja"] = [m.get_aabb().size.x, m.get_aabb().size.y, m.get_aabb().size.z]
		d["donde"] = d["donde"].keys()
		lista.append(d)
		k += 1
	FileAccess.open(SALE + "lista.json", FileAccess.WRITE).store_string(JSON.stringify(lista, " "))
	print("LIG ", lista.size(), " mallas")
	get_tree().quit()
