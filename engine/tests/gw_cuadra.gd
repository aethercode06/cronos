extends Node
## Toda malla con sombra propia tiene que llevar en ella las mismas superficies y el mismo número de versiones: si no, el motor lee fuera de sitio.
## ZAREK_MOVIL=1 godot --headless --path . --fixed-fps 60 res://tests/gw_cuadra.tscn → «CUADRA OK»
func _ready() -> void:
	var gw: Node3D = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null:
		await get_tree().process_frame
	var ya := {}
	var mal := 0
	var con := 0
	var t := [0, 0]
	for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
		var m: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
		if not m is ArrayMesh or ya.has(m) or (m as ArrayMesh).shadow_mesh == null:
			continue
		ya[m] = true
		con += 1
		var s := (m as ArrayMesh).shadow_mesh
		if m.resource_path == "":
			t[0] += GwLigero.triangulos(m)
			t[1] += GwLigero.triangulos(s)
		if s.get_surface_count() != m.get_surface_count():
			mal += 1
			print("CUADRA superficies ", g.get_path())
			continue
		for i in m.get_surface_count():
			var a: int = (RenderingServer.mesh_get_surface(m.get_rid(), i).get("lods", []) as Array).size()
			var b: int = (RenderingServer.mesh_get_surface(s.get_rid(), i).get("lods", []) as Array).size()
			if a != b:
				mal += 1
				if mal < 12:
					print("CUADRA %d versiones y %d en la sombra: %s" % [a, b, g.get_path()])
	print("CUADRA %s · %d mallas con sombra propia · las nuestras, de cerca: %dk y su sombra %dk" % ["OK" if mal == 0 else "MAL %d" % mal, con, t[0] / 1000, t[1] / 1000])
	get_tree().quit()
