extends "res://tests/gw_triangulos.gd"
## Los triángulos de verdad: el detalle por distancia depende del ANCHO de la pantalla, así que hay que medir con el del teléfono (3088) aunque lo 3D
## se dibuje pequeño. LO_SITIOS=vestibulo,cocina LO_U=2.5,5,8 (umbrales). xvfb-run -s "-screen 0 3200x1500x24" … --rendering-driver opengl3
## --resolution 160x75 --fixed-fps 60 (se carga en pequeño y luego se agranda)
func _ready() -> void:
	RenderingServer.render_loop_enabled = OS.get_environment("GW_SIN_IMPOSTORES") == ""
	super._ready()

func _parte1() -> void:
	await _prepara()
	RenderingServer.render_loop_enabled = false
	gw.cal.midiendo = true
	var vp := get_viewport()
	get_window().size = Vector2i(3088, 1440)
	vp.scaling_3d_scale = 0.1
	await get_tree().process_frame
	await get_tree().process_frame
	for s in OS.get_environment("LO_SITIOS").split(",", false):
		var q: Array = SITIOS[s]
		Engine.time_scale = 1.0
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		for i in 150:
			if i < 100:
				pl.global_position = q[1]
				pl.velocity = Vector3.ZERO
			mira(q[2])
			gw._t_rayo = 9999.0
			gw._rayo = 0.0
			await get_tree().physics_frame
		Engine.time_scale = 0.0
		gw.cal.pon(1)
		vp.scaling_3d_scale = 0.1
		RenderingServer.render_loop_enabled = true
		var lz: Array = gw.find_children("*", "Light3D", true, false).filter(func(x): return x.shadow_enabled)
		var li := []
		for u in OS.get_environment("LO_U").split(",", false):
			vp.mesh_lod_threshold = float(u)
			for x in lz: x.shadow_enabled = false
			await _n()
			var a: Array = await _n()
			for x in lz: x.shadow_enabled = true
			await _n()
			var b: Array = await _n()
			li.append("%s px: %d llamadas %dk + sombras %dk" % [u, a[0], a[1] / 1000, b[3] / 1000])
		printerr("LO %s (ventana %d) · %s" % [s, vp.size.x, " · ".join(li)])
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
