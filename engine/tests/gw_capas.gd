extends "res://tests/gw_relato.gd"
## Cuántas capas de pantalla pintan algo. En el teléfono cada una es una pasada entera de la gráfica (leer y escribir la pantalla completa).
static func pinta(c: CanvasItem) -> bool:
	if c is Label: return (c as Label).text != ""
	if c is RichTextLabel: return (c as RichTextLabel).text != ""
	if c is ColorRect: return (c as ColorRect).color.a > 0.002 or c.material != null
	if c is TextureRect: return (c as TextureRect).texture != null
	if c is NinePatchRect: return (c as NinePatchRect).texture != null
	if c is Container and not c is PanelContainer: return false
	if c is Panel or c is PanelContainer or c is Button or c is Range: return true
	return c.get_script() != null or c is Sprite2D or c is Line2D or c is Polygon2D
static func alfa(c: CanvasItem) -> float:
	var a := c.self_modulate.a
	var n: Node = c
	while n is CanvasItem:
		a *= (n as CanvasItem).modulate.a
		if (n as CanvasItem).top_level: break
		n = n.get_parent()
	return a
func cuenta(txt: String) -> void:
	var l := []
	for cl: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if not cl.visible:
			continue
		var q := []
		for c: CanvasItem in cl.find_children("*", "CanvasItem", true, false):
			if c.is_visible_in_tree() and pinta(c) and alfa(c) > 0.007:
				q.append("%s%s" % [c.get_class(), ("·" + String(c.get_script().resource_path).get_file()) if c.get_script() else ""])
		if not q.is_empty():
			l.append([cl.layer, String(cl.get_parent().name).left(14) + "/" + String(cl.name).left(16), q.size(), q.slice(0, 4)])
	l.sort_custom(func(a, b): return a[0] < b[0])
	print("CAPAS %s: %d pintan" % [txt, l.size()])
	for x in l: print("   ", x)

func _parte1() -> void:
	cuenta("en el armario")
	await espera(func(): return false, 6.0)
	cuenta("en el armario, 6 s después")
	await _prepara()
	carga(2, {})
	re.recolocar()
	pl.global_position = Vector3(0.0, 0.85, 3.2)
	pa.jugando = true
	await espera(func(): return false, 3.0)
	cuenta("andando por el vestíbulo")
	await espera(func(): return false, 12.0)
	cuenta("andando por el vestíbulo, 12 s después")
