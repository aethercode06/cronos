extends "res://tests/gw_relato.gd"
## Sigue a los dos durante un día entero de Damian (Evan escondido): qué hace cada uno y cuándo, y lo que tiene que pasar.
## RU_PARTE: libre = con ella suelta. RU_FOTOS (con RE_FOTOS): una foto en cada paso.
func _parte1() -> void:
	await _prepara()
	pa.explorar = false
	pa.dif = 1
	var dm: GwDamian = gw.damian
	var ma: GwMadre = gw.madre
	var libre := OS.get_environment("RU_PARTE") == "libre"
	carga(GwRelato.F.CORTAR if not libre else GwRelato.F.DESPENSA, {"tomas": true, "nora": true, "hoja": true, "abel": true, "golpe": true, "ines_huye": true} if libre else {"tomas": true})
	var ru: GwRutina = re.rutina
	if libre:
		pa.recuerda = true
		ma.mansa = false
	ru.en_prueba = true
	ru.ciclos = 1          # la vez que cena con ella
	ma.libre_en_prueba = true
	dm.set_meta("no_ve", true)
	dm.tregua = 0.0
	dm.vivir(0)
	var visto := {}
	var orden: Array = []
	var fase := ""
	var t := 0.0
	var tope := float(OS.get_environment("RU_T")) if OS.get_environment("RU_T") != "" else 620.0
	var antes := dm.global_position
	var salto := 0.0
	while t < tope:
		pl.global_position = Vector3(-9.0, 0.85, 0.0)
		pl.velocity = Vector3.ZERO
		pa.salud = 100.0
		ma._t_cita = maxf(ma._t_cita, 60.0)
		ma.t_proxima = maxf(ma.t_proxima, 30.0)
		dm.tregua = 0.0
		re.miedo._t_sig = 60.0
		await get_tree().process_frame
		t += 1.0 / 60.0
		if dm.global_position.distance_to(antes) > 0.35:
			print("RU %5.0f SALTO de %s a %s · estado %s · %s · tarea %s" % [t, antes.snapped(Vector3.ONE * 0.1), dm.global_position.snapped(Vector3.ONE * 0.1), dm.estado, dm._cur, dm.tarea.get("que", "")])
		salto = maxf(salto, dm.global_position.distance_to(antes))
		antes = dm.global_position
		var q := String(dm.tarea.get("que", ""))
		if dm._cur == "dormido":
			q = "duerme"
		if q != "" and (orden.is_empty() or orden[-1] != q):
			orden.append(q)
			visto[q] = true
			print("RU %5.0f él: %s · lleva %s · en %s" % [t, q, dm.carga.get_file(), dm.global_position.snapped(Vector3.ONE * 0.1)])
			if dir != "" and q in ["mama", "cena", "duerme", "recoge", "friega", "olla", "cortar"]:
				await _foto_de(dm.global_position + Vector3(0, 0.7 if q in ["cena", "duerme"] else 1.1, 0), q, 2.6)
		if dm.carga != "" and dm.tarea.is_empty() and not visto.has("lleva " + dm.carga.get_file()):
			visto["lleva " + dm.carga.get_file()] = true
			print("RU %5.0f él: anda con %s (%s)" % [t, dm.carga.get_file(), dm._cur])
			if dir != "":
				await espera(func(): return dm._cur == "anda_lleva" or dm._cur == "sube_lleva", 6.0)
				await _foto_de(dm.global_position + Vector3(0, 1.1, 0), "lleva", 2.6)
		if ru.fase_m != fase:
			fase = ru.fase_m
			visto["m_" + fase] = true
			print("RU %5.0f ella: %s · en %s" % [t, fase, ma.global_position.snapped(Vector3.ONE * 0.1)])
			if dir != "" and fase in ["come", "come_libre"]:
				await espera(func(): return ru._h == 2 and ma.anim.current_animation == "come" and ma.anim.current_animation_position > 1.3, 8.0)
				await _foto_de(ma.global_position + Vector3(0, 0.45, 0), fase, 1.9)
				await _foto_de(ma.global_position + Vector3(0, 0.45, 0), fase + "_2", 1.5, 1.2)
				if not libre:
					await _cerradura()
		antes = dm.global_position      # (mientras se hace una foto él sigue andando)
	print("RU orden: %s" % [orden])
	print("RU salto máximo %.2f m en un fotograma" % salto)
	for k in (["cortar", "olla", "mama", "cena", "duerme", "recoge", "friega", "m_abre", "m_come", "m_saca"] if not libre else ["olla", "mama", "m_come_libre"]):
		dice(visto.has(k), "pasa: %s" % k)
	dice(salto < 0.35, "nadie da saltos (%.2f)" % salto)

func _cerradura() -> void:
	var d: Dictionary = gw.puertas.por_id(GwRutina.PUERTA)
	pl.global_position = Vector3(-3.1, 4.45, 5.5)
	pl.crouching = true
	mira(gw.puertas.centro(d))
	pa.bloqueos._mirar(d)
	await espera(func(): return re.rutina._alzo, 6.0)
	dice(re.rutina._alzo, "por la cerradura, levanta la cara")
	await espera(func(): return false, 0.6)
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/cerradura.jpg" % dir, 0.9)
	RenderingServer.render_loop_enabled = false
	pa.bloqueos.dejar_de_mirar()

## Desde fuera, con luz propia: para ver el cuerpo entero.
func _foto_de(p: Vector3, nom: String, d: float, giro := 0.0) -> void:
	var c := Camera3D.new()
	add_child(c)
	var mejor := Vector3(0, 0, 1)
	var md := -1.0
	for i in 12:
		var v := Vector3(sin(i * TAU / 12.0 + giro), 0.25, cos(i * TAU / 12.0 + giro))
		var r := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + v * d, 1))
		var l: float = d if r.is_empty() else p.distance_to(r["position"])
		if l > md + 0.05:
			md = l
			mejor = v
	c.global_position = p + mejor * maxf(0.6, md - 0.2)
	c.look_at(p)
	c.fov = 60
	c.environment = pl.camera.environment
	var l := OmniLight3D.new()
	c.add_child(l)
	l.light_energy = 2.2
	l.omni_range = 7.0
	c.current = true
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, nom], 0.9)
	RenderingServer.render_loop_enabled = false
	pl.camera.current = true
	c.queue_free()
