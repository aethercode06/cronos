extends "res://tests/gw_relato.gd"
## Las texturas que de verdad se usan: tamaño, formato, si llevan versiones pequeñas (mipmaps) y cuánto ocupan.
func _parte1() -> void:
	await _prepara()
	var ts := {}
	var mats := {}
	for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
		var l: Array = [g.material_override, g.material_overlay]
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			for i in (g as MeshInstance3D).mesh.get_surface_count():
				l.append((g as MeshInstance3D).get_active_material(i))
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			for i in (g as MultiMeshInstance3D).multimesh.mesh.get_surface_count():
				l.append((g as MultiMeshInstance3D).multimesh.mesh.surface_get_material(i))
		for m in l:
			if m and not mats.has(m):
				mats[m] = true
				for p in RenderingServer.get_shader_parameter_list(m.shader.get_rid()) if m is ShaderMaterial and m.shader else m.get_property_list():
					var v: Variant = m.get_shader_parameter(p["name"]) if m is ShaderMaterial else m.get(p["name"])
					if v is Texture or v is TextureLayered:
						if not ts.has(v):
							ts[v] = {"n": 0, "p": p["name"]}
						ts[v]["n"] += 1
	var filas := []
	var total := 0.0
	var sin := 0
	for t in ts:
		var w := 0
		var h := 0
		var mip := false
		var f := -1
		var cap := 1
		if t is TextureLayered:
			w = t.get_width(); h = t.get_height(); mip = t.has_mipmaps(); f = t.get_format(); cap = t.get_layers()
		elif t is Texture2D:
			w = t.get_width(); h = t.get_height()
			var im: Image = t.get_image() if not t is ViewportTexture else null
			if im:
				mip = im.has_mipmaps(); f = im.get_format()
				total += im.get_data_size() / 1048576.0
		if not mip: sin += 1
		filas.append([w * h * cap, "%dx%d%s f%d %s ×%d %s %s" % [w, h, "×%d" % cap if cap > 1 else "", f, "mip" if mip else "SIN MIPMAPS", ts[t]["n"], ts[t]["p"], String(t.resource_path).right(60)], mip, f])
	filas.sort_custom(func(a, b): return a[0] > b[0])
	print("TX %d texturas · %d materiales · %.0f MB · sin mipmaps %d" % [ts.size(), mats.size(), total, sin])
	for x in filas:
		if not x[2] or x[3] in [Image.FORMAT_RGBA8, Image.FORMAT_RGB8, Image.FORMAT_L8, Image.FORMAT_R8, Image.FORMAT_RGBAF, Image.FORMAT_RGBAH]:
			print("TX   ", x[1])
