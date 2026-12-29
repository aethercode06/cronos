extends "res://tests/gw_relato.gd"
## Qué se pinta a pantalla completa mientras se juega (cada una cuesta tantos puntos como tiene la pantalla, esté o no transparente) y quién se
## lleva el procesador. Sin pantalla.
func _llenas(n: Node, a: float, l: Array) -> void:
	if n is CanvasLayer and not n.visible or n is CanvasItem and not n.visible:
		return
	if n is CanvasItem:
		a *= n.modulate.a
		if a < 0.004:
			return
		if n is Control:
			var t: Vector2 = n.get_global_rect().size
			var v: Vector2 = n.get_viewport_rect().size
			var k := t.x * t.y / (v.x * v.y)
			if k > 0.3 and (n is ColorRect or n is TextureRect or n is Panel or n is PanelContainer or n.get_script() != null):
				l.append("%s · %d%% · alfa %.3f · %s · %s" % [gw.get_path_to(n), int(k * 100), a * n.self_modulate.a * (n.color.a if n is ColorRect else 1.0), n.get_class(), (n.material as ShaderMaterial).shader.resource_path if n.material is ShaderMaterial and n.material.shader else ("material" if n.material else "")])
	for h in n.get_children():
		if not h is SubViewport:
			_llenas(h, a, l)

func _parte1() -> void:
	await _prepara()
	pa.prueba = false
	gw.autotest = false
	for q in [["vestíbulo", 8, Vector3(0.0, 0.85, 3.2), Vector3(0.0, 1.6, -4)], ["cocina", 14, Vector3(8.0, 0.85, -7.0), Vector3(4.5, 1.6, -4.0)]]:
		carga(q[1], {})
		re.recolocar()
		pl.global_position = q[2]
		mira(q[3])
		for i in 400:
			await get_tree().process_frame
		var l := []
		_llenas(gw, 1.0, l)
		print("LA %s: %d láminas" % [q[0], l.size()])
		for x in l:
			print("LA   ", x)
	pa.prueba = true
