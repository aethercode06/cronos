extends "res://tests/gw_triangulos.gd"
## Las sombras con el juego EN MARCHA: el motor guarda la de una lámpara mientras no se mueva nada a su alrededor; aquí se ve cuáles rehace en cada
## fotograma y por quién. SV_SITIOS=vestibulo,cocina SV_F=fotogramas
func _ready() -> void:
	RenderingServer.render_loop_enabled = OS.get_environment("GW_SIN_IMPOSTORES") == ""
	super._ready()

func _parte1() -> void:
	await _prepara()
	RenderingServer.render_loop_enabled = false
	gw.cal.midiendo = true
	var vp := get_viewport()
	for s in OS.get_environment("SV_SITIOS").split(",", false):
		var q: Array = SITIOS[s]
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		for i in 240:
			if i < 100:
				pl.global_position = q[1]
				pl.velocity = Vector3.ZERO
			mira(q[2])
			gw._t_rayo = 9999.0
			await get_tree().physics_frame
		gw.cal.pon(1)
		vp.mesh_lod_threshold = 2.5 / 3088.0 * vp.size.x * float(OS.get_environment("SV_U") if OS.get_environment("SV_U") != "" else "2.0")
		RenderingServer.render_loop_enabled = true
		for modo in ["todo", "sin linterna", "focos quietos"]:
			gw.flash.shadow_enabled = modo == "todo"
			var movido := {}
			var antes := {}
			var l := []
			for i in int(OS.get_environment("SV_F") if OS.get_environment("SV_F") != "" else "8"):
				for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
					if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not g.is_visible_in_tree(): continue
					var t := g.global_transform
					if antes.has(g) and antes[g] != t:
						for f in gw.interior.focos:
							if f["sp"].visible and f["sp"].global_position.distance_to(t.origin) < f["sp"].spot_range:
								var a: Node = g
								while a.get_parent() != gw and a.get_parent().get_parent() != gw: a = a.get_parent()
								movido["%s/%s" % [a.name, g.name]] = movido.get("%s/%s" % [a.name, g.name], 0) + 1
					antes[g] = t
				var b: Array = await _n()
				l.append(b[3] / 1000)
			var fo: Array = gw.interior.focos.filter(func(f): return f["sp"].visible).map(func(f): return "%s r%.1f %s" % [f["e"].get("sala", ""), f["sp"].spot_range, f["sp"].global_position])
			printerr("SV %s · %s: miles de triángulos de sombra por fotograma %s · focos %s" % [s, modo, l, fo])
			var k := movido.keys()
			k.sort_custom(func(x, y): return movido[x] > movido[y])
			if modo == "sin linterna": printerr("SV    se mueven: ", k.slice(0, 25))
		gw.flash.shadow_enabled = true
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
