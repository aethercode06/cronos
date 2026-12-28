extends Node
## Saca la casa entera para calcular la luz (tools/greywood/luz/hornea.c): triángulos con su material, lámparas, puertas y ventanas. GI_SALE=carpeta
var gw: Node3D
var f: FileAccess
var mats: Array = []
var idx := {}
var n := 0
func _ready() -> void:
	seed(5)
	gw = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null or gw.partida.menu == null and not gw.partida.jugando:
		await get_tree().process_frame
	for i in 10:
		await get_tree().process_frame
	var dir := OS.get_environment("GI_SALE")
	DirAccess.make_dir_recursive_absolute(dir)
	f = FileAccess.open(dir + "/tri.bin", FileAccess.WRITE)
	var fuera: Array = [gw.puertas, gw.damian, gw.madre, gw.player, gw.bosque, gw.get("niebla"), gw.get("clima"), gw.get("evan"), gw.get("bichos"), gw.get("coches")]
	_baja(gw, fuera)
	f.close()
	var luces: Array = []
	for e in gw.interior.luces:
		var o: OmniLight3D = e["luz"]
		var p := o.global_position
		luces.append({"p": [p.x, p.y, p.z], "c": [o.light_color.r, o.light_color.g, o.light_color.b], "e": e["base"], "r": o.omni_range, "tipo": e["tipo"], "elec": e["elec"], "lv": e["lv"], "sala": e["sala"], "circ": e.get("circ", "")})
	var j := FileAccess.open(dir + "/casa.json", FileAccess.WRITE)
	j.store_string(JSON.stringify({"mats": mats, "luces": luces, "n": n}))
	j.close()
	print("GI ", n, " triángulos · ", mats.size(), " materiales · ", luces.size(), " luces")
	get_tree().quit()

func _baja(q: Node, fuera: Array) -> void:
	if q in fuera or q is Node3D and not (q as Node3D).visible and not String(q.name).begins_with("Planta_"):
		return
	if q is MeshInstance3D and (q as MeshInstance3D).mesh:
		_malla(q, (q as MeshInstance3D).mesh, [(q as MeshInstance3D).global_transform])
	elif q is MultiMeshInstance3D and (q as MultiMeshInstance3D).multimesh and (q as MultiMeshInstance3D).multimesh.mesh:
		var mm: MultiMesh = q.multimesh
		if mm.instance_count < 3000:
			var l: Array = []
			for i in mm.instance_count:
				l.append(q.global_transform * mm.get_instance_transform(i))
			_malla(q, mm.mesh, l)
	for c in q.get_children():
		_baja(c, fuera)

func _malla(g: GeometryInstance3D, m: Mesh, ts: Array) -> void:
	if g.layers & (GwInterior.CAPA_LAMPARAS | GwInterior.CAPA_CRISTAL) or g.layers & (1 << 19):
		return
	for s in m.get_surface_count():
		if m is PrimitiveMesh and not (m is BoxMesh or m is PlaneMesh or m is CylinderMesh):
			continue
		var ma: Material = g.material_override if g.material_override else (g.get_active_material(s) if g is MeshInstance3D else m.surface_get_material(s))
		var k := _mat(ma, g)
		if k < 0:
			continue
		var ar := m.surface_get_arrays(s)
		var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		# cabecera (material, vértices, índices) y los datos tal cual; hornea.py los junta
		for t: Transform3D in ts:
			var w := t * v
			if w.size() == 0:
				continue
			var ab := t * m.get_aabb()
			if ab.end.x < -20.0 or ab.position.x > 20.0 or ab.end.z < -34.0 or ab.position.z > 18.0 or ab.end.y < -9.0 or ab.position.y > 14.0:
				continue
			f.store_32(k)
			f.store_32(w.size())
			f.store_32(ix.size())
			f.store_buffer(w.to_byte_array())
			f.store_buffer(ix.to_byte_array())
			n += ix.size() / 3

func _mat(m: Material, g: Node) -> int:
	if m == null:
		return -1
	if idx.has(m):
		return idx[m]
	var d := {"n": m.resource_name, "g": String(g.name), "c": [0.5, 0.5, 0.5], "t": ""}
	var vale := true
	if m is BaseMaterial3D:
		vale = m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		d["c"] = [m.albedo_color.r, m.albedo_color.g, m.albedo_color.b]
		d["t"] = m.albedo_texture.resource_path if m.albedo_texture else ""
		if m.emission_enabled and m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			vale = false
	elif m is ShaderMaterial:
		var sh: String = m.shader.resource_path.get_file()
		d["sh"] = sh
		for p in ["t_color", "tex_color"]:
			var x = m.get_shader_parameter(p)
			if x is Texture2D:
				d["t"] = x.resource_path
		for p in ["color", "tinte"]:
			var x = m.get_shader_parameter(p)
			if x is Color:
				d["c"] = [x.r, x.g, x.b]
		if sh in ["cielo.gdshader", "suelo_mezcla.gdshader", "impostor.gdshader", "vegetacion.gdshader", "niebla.gdshader"] and sh != "suelo_mezcla.gdshader":
			vale = false
	idx[m] = mats.size() if vale else -1
	if vale:
		mats.append(d)
	return idx[m]
