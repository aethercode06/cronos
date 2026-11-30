extends Node
## PROBADOR: juega como una persona (mueve a Sofía con el «joystick», con física de verdad: choca, sube
## escaleras, cae) recorriendo la casa sala por sala, y apunta cada fallo que ve:
##   ATASCO   Sofía quiere avanzar y no puede (qué la frena)
##   CAIDA    Sofía atraviesa el suelo o se cae fuera
##   DAMIAN_MURO    Damián dentro de una pared
##   DAMIAN_PUERTA  Damián cruza una puerta cerrada
##   DAMIAN_SALTO   Damián se mueve más de 2,5 m de golpe estando a la vista
##   SIN_RUTA       no hay camino a una sala
## Con pantalla (xvfb + opengl3) guarda fotos de lo que ve Sofía cada pocos segundos y en cada fallo
## (QA_FOTOS=/tmp/qa). Variables: QA_SALAS=n (cuántas salas), QA_SEMILLA (orden de las salas), ZAREK_SEMILLA (otra casa), QA_LIMITE (segundos de juego).
var g: ZarekJuego
var m: ZarekMansion
var fallos: Array = []
var fotos := ""
var _foto_t := 0.0
var _n_foto := 0
var _d_prev := Vector3.ZERO
var _t := 0.0
var _visitadas: Array = []
var _t_foto_d := 10.0

func _ready() -> void:
	fotos = OS.get_environment("QA_FOTOS")
	if fotos != "":
		DirAccess.make_dir_recursive_absolute(fotos)

	g = load("res://zarek/zarek.tscn").instantiate()
	g.set_meta("diag", true)
	g.set_meta("bot", true)  # se suelta sola de los cepos y forcejea como haría un jugador
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().process_frame
	while g.elena == null or g.player == null:
		await get_tree().process_frame
	if fotos != "" and DisplayServer.get_name() != "headless" and OS.get_environment("OJO_SIEMPRE") == "":
		RenderingServer.render_loop_enabled = false  # el ojo: solo se dibuja al hacer cada foto
	g._jugar(1)
	while g.state == "intro":
		g._saltar_intro = true
		await get_tree().physics_frame
	m = g.mansion
	if OS.get_environment("QA_SIN_DAMIAN") != "":
		g.elena.set_state(ZarekElena.S.DORMANT, 99999.0)
		g.elena.visible = false
		g.elena.global_position = Vector3(0, -50, 0)
		g.elena.set_physics_process(false)
		if g.huida:
			g.huida.set_process(false)
		if g.enc:
			g.enc._t_puerta = 1e9  # sin «tras la puerta»
		for x in [g.enc, g.get("tension"), g.get("tn")]:
			if x is Node:
				(x as Node).set_process(false)
				(x as Node).set_physics_process(false)
	# fuera de la celda (el clavo, el candado y la cerradura ya probados en la prueba): suelta y puerta abierta
	if g.huida:
		g.huida.completar("clavo")
		g.huida.completar("argolla")
		g.huida.completar("cerradura")
	if g.tut:
		g.tut.queue_free()
		g.tut = null
	for k in 30:
		await get_tree().physics_frame
	_d_prev = g.elena.global_position
	var salas: Array = []
	for r in m.rooms:
		if int(r.level) >= 0 and String(r.type) != "jardin" and String(r.name) != "":
			salas.append(r)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("QA_SEMILLA")) if OS.get_environment("QA_SEMILLA") != "" else 7
	for i in range(salas.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = salas[i]; salas[i] = salas[j]; salas[j] = tmp
	var n := int(OS.get_environment("QA_SALAS")) if OS.get_environment("QA_SALAS") != "" else 25
	var limite := float(OS.get_environment("QA_LIMITE")) if OS.get_environment("QA_LIMITE") != "" else 900.0
	for r in salas.slice(0, n):
		if _t > limite:
			break
		await _ir_a_sala(r)
	_informe()
	get_tree().quit()

func _informe() -> void:
	var por := {}
	for f in fallos:
		por[f[0]] = por.get(f[0], 0) + 1
	print("QA salas visitadas: ", _visitadas.size(), "  tiempo de juego: %.0f s" % _t)
	print("QA fallos: ", por)
	for f in fallos:
		print("QA ", f[0], " | ", f[1])

func _fallo(tipo: String, txt: String) -> void:
	# no repetir el mismo fallo en el mismo sitio
	for f in fallos:
		if f[0] == tipo and f[1] == txt:
			return
	fallos.append([tipo, txt])
	print("QA! ", tipo, " | ", txt)
	_foto(tipo)

## EL OJO: con QA_FOTOS y pantalla (xvfb), el juego se simula sin dibujar (rápido) y solo se dibuja al hacer la
## foto, con la cámara, la linterna y el HUD de verdad. Junto a cada foto, una línea en info.txt con lo que pasa.
var _ojo_ocupado := false
func _foto(nombre: String) -> void:
	if fotos == "" or DisplayServer.get_name() == "headless" or _ojo_ocupado:
		return
	_ojo_ocupado = true
	_n_foto += 1
	var n := _n_foto
	RenderingServer.render_loop_enabled = true
	var t0 := Time.get_ticks_msec()
	for f in 3:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var archivo := "%03d_%s.jpg" % [n, nombre]
	if img:
		img.save_jpg("%s/%s" % [fotos, archivo], 0.88)
	var e = g.elena
	var pp: Vector3 = g.player.global_position
	var cam := get_viewport().get_camera_3d()
	var info := {
		"foto": archivo, "t": snappedf(_t, 0.1), "sala": m.room_name(pp + Vector3(0, 0.5, 0)), "pos": [snappedf(pp.x, 0.1), snappedf(pp.y, 0.1), snappedf(pp.z, 0.1)],
		"estado": g.state, "linterna": g.flash.visible if g.flash else false, "agachada": g.player.crouching,
		"damian_m": snappedf(e.global_position.distance_to(pp), 0.1) if e else -1.0,
		"damian_en_pantalla": e != null and e.visible and cam != null and not cam.is_position_behind(e.global_position + Vector3(0, 1.2, 0)) and e.lo_veria(e.global_position),
		"damian_estado": e.state_name() if e else "-", "furia": snappedf(g.huida.furia, 1) if g.get("huida") and g.huida else 0,
		"render_ms": Time.get_ticks_msec() - t0,
	}
	var fa := FileAccess.open("%s/info.txt" % fotos, FileAccess.READ_WRITE if FileAccess.file_exists("%s/info.txt" % fotos) else FileAccess.WRITE)
	if fa:
		fa.seek_end()
		fa.store_line(JSON.stringify(info))
		fa.close()
	print("OJO ", archivo, " ", info.render_ms, " ms")
	# con el dibujo por software la memoria crece con cada sala vista: parar a tiempo (OJO_MAX fotos)
	if OS.get_environment("OJO_MAX") != "" and n >= int(OS.get_environment("OJO_MAX")):
		print("OJO fin: %d fotos" % n)
		get_tree().quit()
	if OS.get_environment("OJO_SIEMPRE") == "":
		RenderingServer.render_loop_enabled = false
	_ojo_ocupado = false

func _donde(p: Vector3) -> String:
	return "%s (%.1f, %.1f, %.1f)" % [m.room_name(p + Vector3(0, 0.5, 0)), p.x, p.y, p.z]

## Camina hasta el centro andable de una sala, como un jugador: mira hacia el siguiente punto y empuja el joystick.
func _ir_a_sala(r: Dictionary) -> void:
	var rc: Rect2 = r.rect
	var map := m.get_world_3d().navigation_map
	var dest := NavigationServer3D.map_get_closest_point(map, Vector3(rc.get_center().x, float(r.y), rc.get_center().y))
	# el centro puede caer sobre un mueble (mesa de billar, piano): buscar suelo de la sala
	if absf(dest.y - float(r.y)) > 0.6:
		for fx in [0.5, 0.3, 0.7]:
			for fz in [0.5, 0.3, 0.7]:
				var q := NavigationServer3D.map_get_closest_point(map, Vector3(rc.position.x + rc.size.x * fx, float(r.y), rc.position.y + rc.size.y * fz))
				if absf(q.y - float(r.y)) < 0.6 and rc.has_point(Vector2(q.x, q.z)) and absf(dest.y - float(r.y)) > 0.6:
					dest = q
	if not rc.grow(0.3).has_point(Vector2(dest.x, dest.z)):
		return
	var camino: Array = m.path(g.player.global_position, dest)
	if camino.is_empty() or (camino[camino.size() - 1] as Vector3).distance_to(dest) > 1.5:
		_fallo("SIN_RUTA", "a %s desde %s" % [r.name, _donde(g.player.global_position)])
		return
	var inicio := _t
	for wp in camino:
		var quieto := 0.0
		var ultima: Vector3 = g.player.global_position
		while true:
			if g.state != "juego":
				# atrapada o en una escena: esperar a que vuelva el control
				g.player.move_override = Vector2.ZERO
				await _paso()
				if _t - inicio > 120.0:
					return
				continue
			var p: Vector3 = g.player.global_position
			var to: Vector3 = (wp as Vector3) - p
			if Vector2(to.x, to.z).length() < 0.45 and absf(to.y) < 1.2:
				break
			# un paso especial (escalera de mano, pozo, pasadizo): USAR como haría la jugadora
			var pt: Dictionary = m.portal_near(p, 1.7)
			if not pt.is_empty() and (pt.to as Vector3).distance_to(wp) < 1.6:
				g.player.move_override = Vector2.ZERO
				g._use_portal(pt)
				for f in 90:
					await _paso()
				break
			# mirar hacia el punto y andar
			g.player.set_look(atan2(-to.x, -to.z), -0.08)
			g.player.move_override = Vector2(0, -1)
			_abrir_puerta_delante(p, to)
			await _paso()
			if g.player.global_position.distance_to(ultima) < 0.08:
				quieto += get_physics_process_delta_time()
				if quieto > 2.5 and _que_hay(p, to).contains("DAMIÁN"):
					quieto = 0.0
				elif quieto > 2.5 and g.sig and g.sig.atrapada:
					quieto = 0.0
				elif quieto > 1.0 and quieto < 1.6:
					# rozando una esquina: un paso de lado, como haría una persona
					g.player.move_override = Vector2(1.0 if int(_t * 2.0) % 2 == 0 else -1.0, -0.4)
				elif quieto > 2.5:
					_fallo("ATASCO", "%s camino de %s; le frena: %s  [frozen=%s pausa=%s vel=%s suelo=%s fija=%s]" % [_donde(p), r.name, _que_hay(p, to), g.player.frozen, get_tree().paused, str(g.player.velocity.snapped(Vector3(0.1,0.1,0.1))), g.player.is_on_floor(), g.player.altura_fija])
					g.player.move_override = Vector2.ZERO
					# saltar al siguiente punto para seguir probando
					g.player.global_position = (wp as Vector3) + Vector3(0, 0.1, 0)
					break
			else:
				quieto = 0.0
				ultima = g.player.global_position
			if _t - inicio > 120.0:
				_fallo("ATASCO", "no llega a %s en 2 min (va por %s)" % [r.name, _donde(p)])
				g.player.move_override = Vector2.ZERO
				return
	g.player.move_override = Vector2.ZERO
	_visitadas.append(r.name)
	# mirar alrededor y foto
	for k in 4:
		g.player.set_look(k * PI * 0.5, -0.1)
		for f in 8:
			await _paso()
	for f in 45:  # que la linterna (va con retraso) termine de girar antes de la foto
		await _paso()
	_foto("sala_" + String(r.name).replace(" ", "_").left(24))

func _abrir_puerta_delante(p: Vector3, to: Vector3) -> void:
	var dir := Vector3(to.x, 0, to.z).normalized()
	for d in m.doors:
		if d.open:
			continue
		var dp: Vector3 = d.pos
		var rel := dp - p
		if absf(rel.y) < 1.5 and Vector2(rel.x, rel.z).length() < 1.6 and Vector3(rel.x, 0, rel.z).normalized().dot(dir) > 0.4:
			if d.get("locked", false):
				continue
			m.set_door(d, true)

func _que_hay(p: Vector3, to: Vector3) -> String:
	var space := m.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.9, 1.2, 0.9)
	q.shape = bx
	q.transform = Transform3D(Basis.IDENTITY, p + Vector3(to.x, 0, to.z).normalized() * 0.5 + Vector3(0, 0.8, 0))
	q.collision_mask = 0xFFFF
	q.exclude = [g.player.get_rid()]
	var txt := []
	for hit in space.intersect_shape(q, 6):
		var o: Node = hit.collider
		var nombre := ""
		if o == g.elena or (g.elena and g.elena.is_ancestor_of(o)):
			txt.append("DAMIÁN")
			continue
		var q0: Node = o
		for k in 5:
			if q0 == null:
				break
			if q0.scene_file_path != "":
				nombre = q0.scene_file_path.get_file().get_basename()
				break
			q0 = q0.get_parent()
		if nombre == "zarek" or nombre == "":
			var cad := ""
			var q1: Node = o
			for k in 4:
				if q1 == null:
					break
				cad = String(q1.name) + ("(" + String(q1.get_script().resource_path.get_file()) + ")" if q1.get_script() else "") + "/" + cad
				q1 = q1.get_parent()
			nombre = "%s@%.1f,%.1f,%.1f" % [cad, (o as Node3D).global_position.x, (o as Node3D).global_position.y, (o as Node3D).global_position.z]
		if o is RigidBody3D:
			var hijos := []
			for ch in o.get_children():
				hijos.append(String(ch.name) + ("[" + ch.scene_file_path.get_file() + "]" if ch.scene_file_path != "" else ""))
			nombre += " {masa %.0f kg, congelado %s, hijos %s}" % [(o as RigidBody3D).mass, (o as RigidBody3D).freeze, ",".join(hijos.slice(0, 3))]
		txt.append(nombre)
	return ", ".join(txt) if not txt.is_empty() else "nada (¿escalón o borde?)"

func _paso() -> void:
	await get_tree().physics_frame
	var dt := get_physics_process_delta_time()
	_t += dt
	_vigilar(dt)
	_foto_t += dt
	if _foto_t > float(OS.get_environment("OJO_CADA") if OS.get_environment("OJO_CADA") != "" else "6"):
		_foto_t = 0.0
		_foto("ronda")

func _vigilar(dt: float) -> void:
	var p := g.player.global_position
	# Sofía por debajo de cualquier suelo
	if p.y < m.lvl_y(-1) - 2.0:
		_fallo("CAIDA", "Sofía cae fuera del mundo en %s" % _donde(p))
		g.player.global_position = g.respawn_pos
	var e: ZarekElena = g.elena
	if e == null or not e.visible or g.state != "juego" or g.black.color.a > 0.5:
		# con la pantalla en negro (atrapada, un paso especial) moverlo no se ve
		_d_prev = e.global_position if e else Vector3.ZERO
		return
	var dp := e.global_position
	# el ojo: foto cuando Damián está a la vista (cómo se ve de verdad, de cerca y de lejos)
	_t_foto_d += dt
	if fotos != "" and _t_foto_d > 4.0 and dp.distance_to(p) < 14.0 and e.lo_veria(dp):
		var cam3 := get_viewport().get_camera_3d()
		if cam3 and not cam3.is_position_behind(dp + Vector3(0, 1.2, 0)):
			_t_foto_d = 0.0
			_foto("damian_%dm" % int(dp.distance_to(p)))
	var space := m.get_world_3d().direct_space_state
	# dentro de un muro
	var qp := PhysicsPointQueryParameters3D.new()
	qp.position = dp + Vector3(0, 1.4, 0)
	qp.collision_mask = 1
	qp.collide_with_bodies = true
	for hit in space.intersect_point(qp, 2):
		var o: Node = hit.collider
		if not (o is RigidBody3D):
			_fallo("DAMIAN_MURO", "Damián dentro de algo sólido en %s" % _donde(dp))
			break
	# cruzar una puerta cerrada: el tramo recorrido corta la hoja de una puerta cerrada
	if _d_prev != Vector3.ZERO and _d_prev.distance_to(dp) < 2.0:
		var q := PhysicsRayQueryParameters3D.create(_d_prev + Vector3(0, 1.1, 0), dp + Vector3(0, 1.1, 0), 2)
		var h := space.intersect_ray(q)
		if h:
			for d in m.doors:
				if not d.open and d.shape and (d.shape as Node).get_parent() == h.collider:
					_fallo("DAMIAN_PUERTA", "Damián atraviesa una puerta cerrada en %s" % _donde(dp))
	# salto de golpe a la vista
	var salto := _d_prev.distance_to(dp)
	if salto > 2.5 and salto < 40.0 and dp.distance_to(p) < 18.0 and g.player.camera:
		var cam: Camera3D = g.player.camera
		if not cam.is_position_behind(dp + Vector3(0, 1.2, 0)) and e.lo_veria(dp):
			var vp := cam.unproject_position(dp + Vector3(0, 1.2, 0))
			if Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).has_point(vp):
				_fallo("DAMIAN_SALTO", "Damián salta %.1f m a la vista en %s [estado %s, saliendo %s, encuentros %s, fase %s]" % [salto, _donde(dp), e.state_name(), e.saliendo, str(g.enc.hechos) if g.enc else "-", str(g.tension.fase) if g.get("tension") and g.tension else "-"])
	_d_prev = dp
