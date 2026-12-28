extends "res://tests/gw_relato.gd"
func _parte1() -> void:
	await _prepara()
	for d in gw.puertas.puertas.slice(0, 4):
		for mi in (d["nodos"][0]["piv"] as Node3D).find_children("*", "MeshInstance3D", true, false):
			var m: Material = mi.get_active_material(0)
			print("LO puerta ", d["id"], " ", m.resource_name, " ", m.get_class(), " metal ", m.get_shader_parameter("metal") if m is ShaderMaterial else m.metallic, " ", m.get_shader_parameter("t_color") if m is ShaderMaterial else "", " ", m.get_shader_parameter("color") if m is ShaderMaterial else "")
	for i in [83, 85, 88, 89, 90, 92]:
		var e: Dictionary = gw.interior.luces[i]
		print("LO luz ", i, " ", e["circ"], " on ", e["on"], " gi ", e.get("gi"), " circ_on ", gw.interior.circ_on.get(e["circ"]))
	for f in [GwRelato.F.SALIR, GwRelato.F.LLAVE, GwRelato.F.CASA, GwRelato.F.CUNA]:
		carga(f, {"nora": true, "hoja": true})
		re.recolocar()
		await espera(func(): return false, 3.0)
		var on := {}
		for e in gw.interior.luces:
			if float(e.get("gi", 0.0)) > 0.2:
				on["%s|%s%s" % [e["lv"], e["sala"], "" if e["elec"] else " (llama)"]] = true
		print("LO ", GwRelato.F.keys()[f], " corriente ", gw.interior.corriente, " · ", on.size(), " · ", ", ".join(on.keys()))
