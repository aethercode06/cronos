extends "res://tests/gw_relato.gd"
## Qué materiales dejan ver o leen la pantalla (lo que más caro sale por punto): cuáles son, dónde están y qué opciones llevan.
func _parte1() -> void:
	await _prepara()
	var de := {}
	for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
		var ms := []
		if g.material_override: ms.append(g.material_override)
		elif g is MeshInstance3D and (g as MeshInstance3D).mesh:
			for i in (g as MeshInstance3D).mesh.get_surface_count(): ms.append((g as MeshInstance3D).get_active_material(i))
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			for i in (g as MultiMeshInstance3D).multimesh.mesh.get_surface_count(): ms.append((g as MultiMeshInstance3D).multimesh.mesh.surface_get_material(i))
		if g.material_overlay: ms.append(g.material_overlay)
		for m in ms:
			var k := ""
			if m is BaseMaterial3D:
				var b := m as BaseMaterial3D
				if b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or b.blend_mode != 0 or b.refraction_enabled or b.proximity_fade_enabled:
					k = "BASE tr%d mezcla%d refr%s prox%s lej%d cull%d prof%d luz%d rug%.2f met%.2f alfa%.2f" % [b.transparency, b.blend_mode, b.refraction_enabled, b.proximity_fade_enabled, b.distance_fade_mode, b.cull_mode, b.depth_draw_mode, b.shading_mode, b.roughness, b.metallic, b.albedo_color.a]
			elif m is ShaderMaterial and (m as ShaderMaterial).shader:
				var c := (m as ShaderMaterial).shader.code
				var q := PackedStringArray()
				for p in ["hint_screen_texture", "hint_depth_texture", "hint_normal_roughness_texture", "SCREEN_TEXTURE", "DEPTH_TEXTURE", "blend_add", "blend_mul", "ALPHA_SCISSOR", "discard"]:
					if p in c: q.append(p)
				if "ALPHA" in c and not "ALPHA_SCISSOR" in c: q.append("ALPHA")
				if not q.is_empty() and not (q.size() == 1 and q[0] in ["ALPHA_SCISSOR", "discard"]): k = "SOMBREADO %s %s" % [(m as ShaderMaterial).shader.resource_path.get_file() if (m as ShaderMaterial).shader.resource_path != "" else c.md5_text().left(6), " ".join(q)]
			if k != "":
				if not de.has(k): de[k] = []
				de[k].append("%s (%s%s)" % [String(gw.get_path_to(g)).right(60), "" if g.is_visible_in_tree() else "oculto, ", (g.global_transform * g.get_aabb()).size.snappedf(0.01)])
	for k in de:
		print("CL %s · %d" % [k, (de[k] as Array).size()])
		for x in (de[k] as Array).slice(0, 8): print("CL      ", x)
	get_tree().quit()
