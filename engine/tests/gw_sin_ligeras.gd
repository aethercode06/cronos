extends Node
## Qué modelos de los que se ponen en la casa vienen sin versiones ligeras: los apunta en greywood/sin_ligeras.json, y al cargar (ligero.gd) se les
## hacen. Volver a pasarla si se añaden modelos: GW_SIN=ligero ZAREK_MOVIL=1 godot --headless --path . --fixed-fps 60 res://tests/gw_sin_ligeras.tscn
func _ready() -> void:
	var gw: Node3D = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null:
		await get_tree().process_frame
	var ya := {}
	var sale := {}
	var con := 0
	for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
		var m: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
		if not m is ArrayMesh or ya.has(m) or m.resource_path == "" or g is MeshInstance3D and (g as MeshInstance3D).skin != null:
			continue
		ya[m] = true
		if GwLigero.triangulos(m) < GwLigero.MINIMO:
			continue
		if GwLigero.tiene_ligeras(m):
			con += 1
		else:
			sale[m.resource_path.get_slice("::", 0)] = sale.get(m.resource_path.get_slice("::", 0), 0) + GwLigero.triangulos(m)
	var l := sale.keys()
	l.sort()
	var f := FileAccess.open("res://greywood/sin_ligeras.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(l, "\t") + "\n")
	f.close()
	l.sort_custom(func(a, b): return sale[a] > sale[b])
	print("SL %d modelos sin versiones ligeras, %d mallas con ellas" % [l.size(), con])
	for r in l.slice(0, 40):
		print("SL   %6d %s" % [sale[r], r])
	get_tree().quit()
