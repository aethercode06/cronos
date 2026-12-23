extends Node
## Los peldaños de las escaleras por las que anda Damian: dónde está cada canto y cuánto se aparta su recorrido de la línea media.
func _ready() -> void:
	var g: Node = load("res://greywood/greywood.tscn").instantiate()
	add_child(g)
	while g.get("_carga") != null and is_instance_valid(g.get("_carga")):
		await get_tree().process_frame
	for i in 20:
		await get_tree().process_frame
	var dm = g.damian
	for q in g.escaleras.peldanos:
		print("PELD ", q.p.snapped(Vector3.ONE * 0.001), " d ", q.d, " prof %.3f r %.3f" % [q.prof, q.r])
	for k in dm.ESCALERAS.size():
		var t: Dictionary = dm.tramo(k)
		var l := []
		for i in t.p.size():
			l.append("%.2f:(%.2f,%.3f,%.2f)" % [t.s[i], t.p[i].x, t.p[i].y, t.p[i].z])
		print("TRAMO ", k, " ", " ".join(l))
	get_tree().quit()
