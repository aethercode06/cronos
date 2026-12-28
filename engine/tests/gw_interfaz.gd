extends Node
## La primera pantalla y los menús, como en el teléfono: toques de pantalla de verdad, sin modo de prueba. «INTERFAZ OK».
## RE_FOTOS=carpeta: fotos. IF_POSE=,damian,ella0,ella1,ella2,ella3,medio: solo las fotos de la mesa. IF_2D=1: sin la casa detrás.
var gw: Node3D
var pa: GwPartida
var mal := 0
var dir := OS.get_environment("RE_FOTOS")
var _n := 0

func _ready() -> void:
	_va.call_deferred()

func dice(si: bool, q: String) -> void:
	mal += 0 if si else 1
	print("IF %s %s" % ["bien " if si else "FALLO", q])

func espera(s: float) -> void:
	await get_tree().create_timer(s, true).timeout

func foto(n: String) -> void:
	if dir == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [dir, _n, n], 0.92)
	_n += 1
	RenderingServer.render_loop_enabled = false

func toca(p: Vector2, hasta := Vector2.INF) -> void:
	var t := get_viewport().get_final_transform()
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = true
	e.position = t * p
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame
	if hasta != Vector2.INF:
		for i in 12:
			var d := InputEventScreenDrag.new()
			d.index = 0
			d.position = t * p.lerp(hasta, (i + 1) / 12.0)
			d.relative = t.basis_xform((hasta - p) / 12.0)
			Input.parse_input_event(d)
			await get_tree().process_frame
		p = hasta
	var f := InputEventScreenTouch.new()
	f.index = 0
	f.pressed = false
	f.position = t * p
	Input.parse_input_event(f)
	await espera(0.3)

func boton(raiz: Node, txt: String) -> Button:
	for b: Button in raiz.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.is_queued_for_deletion() and b.text.strip_edges().begins_with(txt):
			return b
	return null

func pulsa(raiz: Node, txt: String) -> bool:
	var b := boton(raiz, txt)
	if b == null:
		dice(false, "no está el botón «%s»" % txt)
		return false
	var r := b.get_global_rect()
	var vp := get_viewport().get_visible_rect()
	if not vp.encloses(r.grow(-6.0)):
		dice(false, "«%s» se sale de la pantalla %s" % [txt, r])
	await toca(r.position + Vector2(minf(r.size.x * 0.5, 90.0), r.size.y * 0.5))
	return true

func mando(k: String) -> Control:
	for c in pa.menu.find_children("*", "Control", true, false):
		if c.has_meta("clave") and c.get_meta("clave") == k and not c.is_queued_for_deletion():
			return c
	return null

func _va() -> void:
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	Aether.save.set_value("gw_aviso", true)
	Aether.save.set_value(GwPartida.CLAVE, {})
	if OS.get_environment("IF_2D") != "":
		get_viewport().disable_3d = true
	gw = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null or gw.partida.viva == null or not gw.partida.viva._listo:
		await get_tree().process_frame
	pa = gw.partida
	if dir != "":
		RenderingServer.render_loop_enabled = false
	var v: GwPortada = pa.viva
	if OS.get_environment("IF_POSE") != "":
		await espera(7.0)
		for q in OS.get_environment("IF_POSE").split(","):
			v.foto = q if q != "mesa" else " "
			if v.damian:
				v.damian.visible = false
			if v.madre:
				v.madre.visible = false
			gw._rayo_fijo = false
			v._posa()
			await espera(1.5)
			await foto("mesa_" + q)
		get_tree().quit()
		return
	dice(v.velas.size() == 5 and v.velas.all(func(x): return x["on"]), "cinco velas encendidas en una partida nueva")
	dice(v.velas.all(func(x): return x["cera"] != null), "cada vela con su cera")
	dice(get_viewport().get_camera_3d() == v.cam, "la cámara es la de la mesa")
	await espera(4.6)
	await foto("titulo")
	dice(pa._negro.color.a < 0.05, "la mesa ha salido de lo negro")
	if OS.get_environment("IF_MESA") != "":      # a qué altura está todo lo que hay sobre la mesa (el mantel, a 1,573)
		for mi: MeshInstance3D in gw.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var b := mi.global_transform * mi.get_aabb()
			var ce := b.get_center()
			if ce.x > 4.9 and ce.x < 11.1 and ce.z > 4.6 and ce.z < 6.4 and b.position.y > 1.3 and b.position.y < 1.9:
				print("MESA %.3f %.2f %.2f %s %s" % [b.position.y, ce.x, ce.z, b.size.snapped(Vector3.ONE * 0.01), mi.get_parent().get_parent().scene_file_path.get_file() + "/" + mi.name + "/" + String(mi.owner.scene_file_path if mi.owner else "")])
		get_tree().quit()
		return
	# ---- ajustes con el dedo
	await pulsa(pa.menu, "Ajustes")
	dice(pa.ajustes._hay(), "se abren los ajustes")
	await espera(0.8)
	await foto("controles")
	var a: Dictionary = pa.ajustes.v
	await pulsa(pa.menu, "Imagen")
	await espera(0.8)
	var d := mando("brillo") as GwDeslizador
	var r := d.get_global_rect()
	var y := r.get_center().y
	await toca(Vector2(r.position.x + 20, y), Vector2(r.position.x + (r.size.x - GwDeslizador.LADO) * 0.8, y))
	dice(absf(float(a["brillo"]) - 1.4) < 0.08, "el brillo se arrastra con el dedo: %.2f" % a["brillo"])
	await foto("imagen")
	await pulsa(mando("calidad"), "baja")
	dice(int(a["calidad"]) == 1, "calidad baja")
	await pulsa(mando("calidad"), "automática")
	await pulsa(pa.menu, "Sonido")
	await espera(0.5)
	d = mando("musica") as GwDeslizador
	r = d.get_global_rect()
	await toca(Vector2(r.position.x + (r.size.x - GwDeslizador.LADO) * 0.5, r.get_center().y))
	dice(absf(float(a["musica"]) - 0.5) < 0.06, "la música, de un toque: %.2f" % a["musica"])
	await foto("sonido")
	await pulsa(pa.menu, "Logros")
	await foto("logros")
	await pulsa(pa.menu, "Atrás")
	dice(boton(pa.menu, "Nueva partida") != null, "atrás vuelve a la portada")
	a["brillo"] = 1.0
	a["musica"] = 1.0
	pa.ajustes.aplicar()
	# ---- Damian cruza y, si nadie toca nada, ella
	var paso := false
	var paro := false
	for i in 60 * 34:
		await get_tree().process_frame
		if v.damian and v.damian.visible:
			paso = true
			if float(v._da.get("para", -1.0)) > 0.5 and not paro:
				paro = true
				await foto("damian_mira")
	dice(paso, "Damian cruza por el fondo")
	var vista := 0
	var menos := 5
	var t := 0.0
	var cerca := false
	v._quieto = 40.0
	while t < 40.0 and (v._guion or t < 12.0):
		await get_tree().process_frame
		t += get_process_delta_time()
		vista += 1 if v.madre and v.madre.visible else 0
		menos = mini(menos, v.velas.filter(func(x): return x["on"]).size())
		if v._pal.light_energy > 1.4 and not cerca:
			cerca = true
			await espera(3.2)
			await foto("ella_cerca")
	dice(vista > 60 and cerca, "ella se deja ver y llega a la última vela")
	dice(menos == 0, "se apagan todas")
	var nc: int = gw.interior.find_children("Grupo_cirio*", "MultiMeshInstance3D", true, false).filter(func(g): return v._es_cera(g.material_override if g.material_override else g.multimesh.mesh.surface_get_material(0))).size()
	dice(nc > 0, "y la cera del centro, apagada (%d grupos)" % nc)
	await espera(1.0)
	dice(not v._guion and v.velas.all(func(x): return x["on"]) and not v.madre.visible, "y vuelven a prender, y ya no está (%.0f s)" % t)
	# ---- empezar
	var ll: Array = []
	for g in gw.interior._llamas_mm:
		ll.append((g["orig"] as Array).duplicate())
	await pulsa(pa.menu, "Nueva partida")
	await espera(0.5)
	await foto("dificultad")
	await pulsa(pa.menu, "Normal")
	await espera(2.6)
	dice(pa.jugando and pa.viva == null, "empieza la partida")
	dice(get_viewport().get_camera_3d() == gw.player.camera, "la cámara vuelve a ser la de Evan")
	var bien := true
	for g in gw.interior._llamas_mm:
		for k in (g["base"] as Array).size():
			bien = bien and absf((g["base"][k] as Transform3D).origin.y - (g["orig"][k] as Transform3D).origin.y) < 0.6
	dice(bien and gw.interior.atenua.is_valid() and gw.interior.atenua.get_object() == gw.entidad, "las velas de la mesa y las luces, como estaban")
	for i in 60 * 40:      # el prólogo
		if gw.touch.visible and gw.historia.escondido.is_empty() == false and not pa.foto.escena:
			break
		await get_tree().process_frame
	pa.jugando = true
	# ---- pausa y diario con el dedo
	pa.inventos.llevo["aceite"] = 1
	pa.inventos.llevo["cuerda"] = 1
	await espera(6.0)
	await foto("juego")
	await toca(pa._btn_pausa.get_global_rect().get_center())
	dice(get_tree().paused and pa.menu != null, "la pausa se abre")
	await espera(0.7)
	await foto("pausa")
	if pa.menu:
		await pulsa(pa.menu, "Diario")
	dice(pa.diario.abierto, "de la pausa al diario")
	if pa.diario.abierto:
		await pulsa(pa.diario._raiz, "COSAS")
		await espera(0.4)
		var c := pa.diario._cuerpo.find_children("*", "Button", true, false).filter(func(b): return b.focus_mode == Control.FOCUS_ALL and b.custom_minimum_size.y > 150)
		dice(c.size() >= 2, "las cosas, dibujadas: %d" % c.size())
		if c.size() > 1:
			await toca((c[1] as Control).get_global_rect().get_center())
			dice(pa.diario.cosa == "cuerda", "se toca una y sale para qué sirve: %s" % pa.diario.cosa)
		await foto("cosas")
		await pulsa(pa.diario._raiz, "CERRAR")
	dice(not get_tree().paused and gw.touch.visible, "y se sigue jugando")
	print("INTERFAZ %s" % ("OK" if mal == 0 else "MAL %d" % mal))
	get_tree().quit()
