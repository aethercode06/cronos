extends Node
## Perfil de un arma a lo largo de su eje (grosor y altura del centro), para saber dónde están culata, empuñadura y
## guardamanos. ARMA=escopeta
func _ready() -> void:
	var df := ZarekDefensa.new()
	var mod: Node3D = (load(OS.get_environment("MODELO")) as PackedScene).instantiate() if OS.get_environment("MODELO") != "" else df._modelo_arma(OS.get_environment("ARMA") if OS.get_environment("ARMA") != "" else "escopeta")
	var mg := ZarekMango.crear(mod, 0.3, false, 0.0, false)
	var pts := ZarekMango._vertices(mg.nodo)
	var mn := pts[0]
	var mx := pts[0]
	for p in pts:
		mn = mn.min(p)
		mx = mx.max(p)
	print("PERFIL largo ", mx.x - mn.x, " y ", mn.y, "..", mx.y, " z ", mn.z, "..", mx.z)
	for i in 21:
		var x := mn.x + (mx.x - mn.x) * i / 20.0
		var s := ZarekMango._seccion(pts, x, mx.x - mn.x)
		# alto y ancho reales de la sección
		var y0 := INF
		var y1 := -INF
		var z0 := INF
		var z1 := -INF
		for p in pts:
			if absf(p.x - x) < (mx.x - mn.x) * 0.025:
				y0 = minf(y0, p.y); y1 = maxf(y1, p.y); z0 = minf(z0, p.z); z1 = maxf(z1, p.z)
		print("PERFIL %.2f  centro %s  r %.3f  alto %.3f (%.3f..%.3f) ancho %.3f" % [i / 20.0, str(Vector2(s.x, s.y)), s.z, y1 - y0, y0, y1, z1 - z0])
	get_tree().quit()
