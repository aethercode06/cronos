extends Node
## Prueba automática de La Sombra de Zarek (Noche I). Imprime «ZAREK OK».
## Con `-- --capturas` guarda imágenes en la carpeta SHOTS_DIR.

var g: ZarekJuego
var fails := 0

func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FALLO ") + what)
	if not ok:
		fails += 1

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _ready() -> void:
	var shots := "--capturas" in OS.get_cmdline_user_args()
	g = load("res://zarek/zarek.tscn").instantiate()
	g.autotest = true
	add_child(g)
	await _wait(0.5)
	if shots:
		await _capturas()
		get_tree().quit()
		return
	var t0 := Time.get_ticks_msec()
	# la carga es por pasos: esperar a que termine entera (jugador y Elena creados) y a la navegación
	while (g.mansion == null or g.player == null or g.elena == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 180000:
		await get_tree().process_frame
	var m := g.mansion
	for k in 10:
		await get_tree().physics_frame
	# el mapa de navegación se sincroniza unos fotogramas después del horneado
	var t_nav := 0
	var r_pad := m._sala_por_nombre("Dormitorio de los padres")
	var c_pad := Vector3((r_pad.rect as Rect2).get_center().x, float(r_pad.y), (r_pad.rect as Rect2).get_center().y)
	# (el servidor de navegación monta las regiones en otro hilo: con --fixed-fps los fotogramas pasan sin
	# tiempo real, así que se espera tiempo de verdad)
	while m.path(g.respawn_pos, c_pad).is_empty() and t_nav < 600:
		OS.delay_msec(30)
		await get_tree().physics_frame
		t_nav += 1
	print("ZAREK: mapa de navegación sincronizado tras %d fotogramas" % t_nav)
	print("ZAREK: navegación lista en %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("ZAREK: habitaciones %d, sellos %d, armarios %d, lámparas %d, puertas %d, pasos %d" % [m.rooms.size(), m.seals.size(), m.wardrobes.size(), m.lamps.size(), m.doors.size(), m.portals.size()])
	_check(m.nav_ready, "navegación de Elena horneada")
	var n_gat := 0
	for kp in ["baja", "alta", "atico"]:
		n_gat += (m.plan[kp].get("gateras", []) as Array).size()
	_check(m.gateras.size() == n_gat and n_gat >= 6, "%d gateras (agachada pasas, Damián no)" % n_gat)
	var echados := m.doors.filter(func(d): return d.get("echado", false))
	var n_cerr := 0
	for kp in ["baja", "alta", "atico"]:
		for dd in m.plan[kp].get("puertas", []):
			if (dd as Array).size() > 3:
				n_cerr += 1
	_check(echados.size() == n_cerr and n_cerr >= 5, "%d atajos con cerrojo" % n_cerr)
	if echados.size() > 0:
		var dc: Dictionary = echados[0]
		var n: Vector3 = dc.cerrojo
		_check(m.lado_cerrojo(dc, dc.pos + n) and not m.lado_cerrojo(dc, dc.pos - n), "el cerrojo solo se descorre desde su lado")
	_check(m.portals.any(func(pt): return pt.get("conducto", false)), "conducto de la ropa (solo de bajada)")
	g.huida.congelar_furia = true
	_check(m.seals.size() == ZarekHuida.objetos(0).size(), "objetos de la noche (%d)" % m.seals.size())
	var con_sentido := true
	for so in m.seals:
		var salas: Array = ZarekMansion.SITIOS_POR_OBJETO.get(String(so.tipo), [])
		# (una sala metida en otra —el escondite de Damián niño, dentro del ático— cuenta como esa otra)
		var dentro_de_una := false
		for nm in salas:
			var sr := m._sala_por_nombre(String(nm))
			if not sr.is_empty() and (sr.rect as Rect2).has_point(Vector2((so.pos as Vector3).x, (so.pos as Vector3).z)) and m.level_of((so.pos as Vector3).y + 0.5) == int(sr.level):
				dentro_de_una = true
		if not dentro_de_una and not m.room_name(so.pos) in salas.map(func(x): return String(x).to_lower()):
			con_sentido = false
			print("  objeto fuera de sitio: %s en %s" % [so.tipo, m.room_name(so.pos)])
	_check(con_sentido, "cada objeto en un sitio con sentido")
	var rutas := {}
	for sd in range(1, 200):
		rutas[ZarekHuida.salida_bloqueada(sd)] = true
	_check(rutas.size() == 3, "cada noche se bloquea una salida distinta (%d)" % rutas.size())
	_check(g.huida.matadero_pos != Vector3.INF and m.room_name(g.huida.matadero_pos) == "galería de servicio", "el matadero existe")
	_check(m.wardrobes.size() >= 10, "armarios")
	_check(m.lamps.size() >= 6, "lámparas")
	var inside := g.respawn_pos
	for s in m.seals:
		var pth := m.path(inside, s.pos)
		var ok := pth.size() > 0 and pth[pth.size() - 1].distance_to(s.pos) < 3.0
		if not ok: print("  RUTA_DBG ", s.tipo, " pos=", s.pos, " camino=", pth.size(), " fin=", (pth[pth.size() - 1] if pth.size() > 0 else Vector3.INF), " desde=", inside)
		_check(ok or m.room_at(s.pos) < 0 or m.level_of(s.pos.y + 0.5) == 2, "Damián llega al objeto en " + m.room_name(s.pos))
	var pe := m.path(inside, m.circle_pos)
	_check(pe.size() > 0 and pe[pe.size() - 1].distance_to(m.circle_pos) < 3.0, "Elena llega al Epicentro (primer piso)")
	var cava := m.cell_to_world("sotano", 21.5, 10.0)
	var pc := m.path(inside, cava)
	_check(pc.size() > 0 and pc[pc.size() - 1].distance_to(cava) < 3.0, "Elena baja al sótano")
	# el jugador camina desde el bosque hasta la puerta
	g.player.global_position = m.start_pos
	_check(m.room_name(m.start_pos) == "el bosque", "empiezas en el bosque")
	g.player.global_position = inside
	await _wait(0.3)
	_check(g.entered and g.huida.porton_cerrado, "al entrar se cierra la puerta y el portón con cadena")
	# Elena se despierta y ronda
	g.elena.timer = 0.0
	await _wait(1.0)
	_check(g.elena.state != ZarekElena.S.DORMANT, "Elena despierta (" + g.elena.state_name() + ")")
	# lámparas: luz segura
	var l: Dictionary = m.lamps[0]
	var c_l := Vector3.ZERO
	for rr in m.rooms:
		if int(rr.level) >= 0 and not (rr.get("lamps", []) as Array).is_empty():
			l = rr.lamps[0]
			c_l = Vector3((rr.rect as Rect2).get_center().x, float(rr.y) + 0.5, (rr.rect as Rect2).get_center().y)
			break
	l.broken = false
	m.set_lamp(l, true)
	_check(m.is_lit(c_l), "lámpara ilumina su habitación")
	m.set_lamp(l, false)
	# la sal la ahuyenta
	g.player.global_position = inside
	g.player.set_look(0.0, 0.0)
	g.elena.global_position = inside + Vector3(0, 0, -3.0)
	g.elena.set_state(ZarekElena.S.CHASE)
	g.salt = 2
	g._throw_salt()
	_check(g.elena.state == ZarekElena.S.FLEE, "la sal la ahuyenta")
	await _wait(3.0)
	_check(g.elena.state == ZarekElena.S.DORMANT or g.elena.saliendo, "tras huir desaparece (o se va si le ves)")
	# te atrapa si estás cerca (a oscuras)
	for lp in m.lamps:
		m.set_lamp(lp, false)
	var lives0 := g.lives
	g.defensa.set_meta("sin_manos", true)   # sin arma y sin forcejeo a manos: esta prueba mira la captura
	g.player.global_position = inside
	g.elena.global_position = inside + Vector3(0, 0, -4.0)
	g.elena.set_state(ZarekElena.S.CHASE)
	var t := 0.0
	while g.lives == lives0 and t < 8.0:
		await _wait(0.2)
		t += 0.2
	_check(g.lives == lives0 - 1, "Elena te atrapa (vidas %d)" % g.lives)
	while g.state != "juego" and t < 14.0:
		await _wait(0.2)
		t += 0.2
	_check(g.state == "juego" and g.player.global_position.distance_to(g.huida.matadero_pos) < 2.0, "Damián te cuelga en el matadero")
	# esconderse: no te ve
	var wd: Dictionary = m.wardrobes.filter(func(w): return String(w.get("tipo", "")) in ["", "armario"])[0]
	g.player.global_position = wd.pos
	g._enter_wardrobe(wd)
	g.elena.global_position = wd.pos + Vector3(0, 0, 2.0)
	g.elena.global_position.y = wd.pos.y
	g.elena.set_state(ZarekElena.S.WANDER)
	await _wait(0.3)
	_check(g.state == "escondido" and not g.elena._can_see_player(), "escondido en el armario no te ve")
	await _wait(1.5)
	_check(absf(g.player.global_position.y - (wd.inside as Vector3).y) < 0.2, "escondida no se cae atravesando el suelo")
	g._exit_wardrobe(true)
	_check(g.state == "juego", "sales del armario")
	# el hueco bajo la escalera de la torre
	var esc := m.wardrobes.filter(func(w): return String(w.get("tipo", "")) == "escalera")
	_check(esc.size() >= 1, "escondites en el hueco de la escalera (%d)" % esc.size())
	if esc.size() >= 1:
		g.elena.global_position = (esc[0].pos as Vector3) + Vector3(0, -40.0, 0)
		g.player.global_position = esc[0].pos
		g._enter_wardrobe(esc[0])
		await _wait(0.3)
		var dentro_ok: bool = g.state == "escondido" and absf(g.player.global_position.y - (esc[0].inside as Vector3).y) < 0.2
		g._exit_wardrobe(true)
		await _wait(0.3)
		_check(dentro_ok and g.state == "juego" and g.player.global_position.distance_to(esc[0].pos) < 0.6, "esconderse en el hueco de la escalera y salir")
	# debajo de la cama: la vista baja a ras de suelo y vuelve al salir
	var camas := m.wardrobes.filter(func(w): return w.get("tipo", "") == "cama")
	_check(camas.size() >= 5, "escondites bajo las camas (%d)" % camas.size())
	if not camas.is_empty():
		g.player.global_position = camas[0].pos
		g._enter_wardrobe(camas[0])
		await _wait(0.2)
		var bajo: bool = g.player.head.position.y < 0.5 and g.slit_cama.visible
		g._exit_wardrobe(true)
		_check(bajo and g.player.head.position.y > 1.0, "esconderse debajo de la cama")
	# el fonógrafo lo atrae (sin hábitos guardados de otras partidas: si no, Damián ya conoce el truco)
	Aether.save.set_value("zarek_habitos", {"esc": {}, "fono": 0})
	g.elena.global_position = m.radio_pos + Vector3(6, -1.0, 0)
	g.elena.set_state(ZarekElena.S.WANDER)
	g._poner_fonografo()
	await _wait(0.3)
	_check(g.elena.state == ZarekElena.S.INVESTIGATE and g.elena.last_seen.distance_to(m.radio_pos) < 0.5, "el fonógrafo lo atrae")
	g._t_fono = 0.01
	await _wait(0.1)
	_check(m.pickups.any(func(k): return k.kind == "llaves") and m.car_pos != Vector3.ZERO, "las llaves de la camioneta están en la casa")
	_check(m.pickups.filter(func(k): return k.kind == "tablon").size() >= 1, "tablones para atrancar puertas")
	_check(g.sustos != null and ZarekSonido.hay("damian_rugido") and ZarekSonido.hay("persecucion"), "sonidos reales y sustos de la historia cargados")
	# electricidad: el interruptor apaga y enciende la sala; sin corriente no se enciende nada; el cuadro la devuelve
	var el: ZarekElectricidad = m.electricidad
	var sw: Dictionary = {}
	for it in el.interruptores:
		var hay_buena := false
		for lm in m.rooms[int(it.room)].get("lamps", []):
			if not lm.broken:
				hay_buena = true
		if hay_buena and it.on and int(m.rooms[int(it.room)].level) != -1:
			sw = it
			break
	var lamparas_sala: Array = m.rooms[int(sw.room)].lamps
	# (a los pocos minutos de partida hay un corte de luz al azar: si ya pasó, se devuelve antes de probar)
	el.devolver()
	if not sw.on:
		el.pulsar(sw)
	el.pulsar(sw)
	var apagada := lamparas_sala.all(func(lz): return not lz.on)
	el.pulsar(sw)
	var encendida := lamparas_sala.any(func(lz): return lz.on)
	el.cortar()
	var todo_negro := m.lamps.all(func(lz): return not lz.on)
	el.pulsar(sw)
	el.pulsar(sw)
	var sigue_negro := lamparas_sala.all(func(lz): return not lz.on)
	el.devolver()
	var vuelve := lamparas_sala.any(func(lz): return lz.on)
	if not (apagada and encendida and todo_negro and sigue_negro and vuelve):
		var encendidas := m.lamps.filter(func(lz): return lz.on)
		print("ELEC_DBG sala=", m.rooms[int(sw.room)].name, " apagada=", apagada, " encendida=", encendida, " todo_negro=", todo_negro, " sigue_negro=", sigue_negro, " vuelve=", vuelve, " encendidas_tras_corte=", encendidas.size())
	_check(el.interruptores.size() >= 20 and not el.cuadro.is_empty() and apagada and encendida and todo_negro and sigue_negro and vuelve, "electricidad: interruptores, corte de luz y cuadro eléctrico")
	# puertas con peso: primero una rendija (sigue cerrando el paso), luego del todo
	var pz: Dictionary = {}
	for d in m.doors:
		if not d.locked and not d.has("pivot2"):
			pz = d
			break
	m.set_door(pz, false)
	pz.ang = 0.0
	pz["vel"] = 0.0
	m.entreabrir(pz)
	await _wait(2.5)
	var rendija: bool = absf(absf(float(pz.ang)) - ZarekMansion.PUERTA_RENDIJA) < 0.08 and not pz.open and not pz.shape.disabled
	m.set_door(pz, true)
	await _wait(2.5)
	# del todo = hasta donde cabe la hoja (mínimo 80°, el hueco libre)
	var del_todo := float(pz.get("abre", ZarekMansion.PUERTA_ABIERTA))
	_check(rendija and del_todo >= 1.39 and absf(absf(float(pz.ang)) - del_todo) < 0.08, "puerta: rendija y luego abierta del todo (%.2f de %.2f)" % [float(pz.ang), del_todo])
	# registrar un mueble
	_check(g.muebles_reg.size() >= 20, "muebles para registrar (%d)" % g.muebles_reg.size())
	var mx: Dictionary = g.muebles_reg.filter(func(x): return String(x.tipo) != "")[0]
	ZarekRegistro.abrir(m, mx)
	_check(mx.hecho, "registrar un mueble abre el cajón")
	# la noche: salas cerradas con su llave en algún cajón, secretos repartidos
	var con_llave := g.muebles_reg.filter(func(x): return String(x.botin).begins_with("llave:"))
	var con_secreto := g.muebles_reg.filter(func(x): return String(x.botin).begins_with("secreto:"))
	_check(g.salas_cerradas.size() >= 1 and con_llave.size() == g.salas_cerradas.size(), "salas cerradas con llave (%d) y sus llaves en cajones" % g.salas_cerradas.size())
	_check(con_secreto.size() >= 3, "secretos de la familia escondidos (%d)" % con_secreto.size())
	if not g.salas_cerradas.is_empty():
		var sc: Dictionary = g.salas_cerradas[0]
		var dl: Dictionary = sc.puerta
		g.player.global_position = (dl.pos as Vector3) + Vector3(0, 0.05, 0)
		# (los objetos que caigan junto a esa puerta se apartan un momento: el que esté más cerca se elige antes)
		var apartados: Array = []
		for so in m.seals:
			if not so.taken and (so.pos as Vector3).distance_to(dl.pos) < 3.0:
				apartados.append([so, so.pos])
				so.pos = (so.pos as Vector3) + Vector3(500, 0, 0)
		var sin_llave: String = g._target().get("kind", "")
		g.llaves_salas.append(String(sc.nombre))
		var con: String = g._target().get("kind", "")
		g._use()
		await _wait(1.5)
		for ap in apartados:
			ap[0].pos = ap[1]
		_check(sin_llave == "cerrada" and con == "abrir_llave" and not dl.locked and dl.open, "abrir una sala con su llave (%s, %s, cerrada %s, abierta %s)" % [sin_llave, con, dl.locked, dl.open])
	var antes_sec: Array = Aether.save.get_value(ZarekSecretos.CLAVE, []).duplicate()
	Aether.save.set_value(ZarekSecretos.CLAVE, [])
	g._secreto("k2")
	var guardado := ZarekSecretos.cuantos() == 1 and "k2" in g.secretos_noche
	g._abrir_archivo()
	_check(guardado and g.archivo_box != null, "secreto guardado en el archivo")
	g.archivo_box.queue_free()
	g.archivo_box = null
	g.panel_nota.visible = false
	Aether.save.set_value(ZarekSecretos.CLAVE, antes_sec)
	var antes_hab = Aether.save.get_value("zarek_habitos", null)
	var wd0: Dictionary = m.wardrobes[0]
	for k in 4:
		g._anotar_escondite(wd0)
	_check(g._conoce_escondite(wd0) > 0.2, "Damián recuerda tus escondites")
	Aether.save.set_value("zarek_habitos", antes_hab if antes_hab != null else {"esc": {}, "fono": 0})
	g.suceso = "tormenta"
	g._empezar_suceso()
	g._trueno()
	await _wait(1.6)
	_check(g._trueno_tapa > 0.0 and g.snd_lluvia != null, "tormenta: el trueno tapa los pasos")
	# director de tensión: calma -> acecho -> aparece cerca; tras una persecución, respiro
	var tn: ZarekTension = g.tension
	tn.activo = true
	g.elena.vanish(5.0)
	tn._poner_fase("calma")
	tn.sin_contacto = 200.0
	tn.tick(0.016)
	var fue_acecho := tn.fase == "acecho"
	tn.t_fase = 31.0
	tn.tick(0.016)
	var ed_t: float = g.elena.global_position.distance_to(g.player.global_position)
	_check(fue_acecho and tn.fase == "calma" and g.elena.state == ZarekElena.S.INVESTIGATE and ed_t < 22.0, "tensión: acecho y aparece cerca (%.0f m)" % ed_t)
	tn._antes_caza = true
	g.elena.set_state(ZarekElena.S.WANDER)
	tn.tick(0.016)
	_check(tn.fase == "respiro" and g.elena.rondar == 0.0 or tn.fase == "respiro", "tensión: respiro tras escapar")
	tn.activo = false
	tn._poner_fase("calma")
	g.elena.rondar = 1.0
	g.elena.vanish(60.0)
	# defensa: armas a la vista, forcejeo, trampa de caza y escopeta
	var df: ZarekDefensa = g.defensa
	var en_cajon := g.muebles_reg.filter(func(x): return String(x.botin) in ["cepo", "escopeta", "cartucho"] or String(x.botin).begins_with("arma:"))
	_check(df.suelo.size() >= 1 and en_cajon.size() >= 3, "defensas repartidas (%d a la vista, %d en cajones)" % [df.suelo.size(), en_cajon.size()])
	var vidas0: int = g.lives
	df.remove_meta("sin_manos")
	df.arma = "cuchillo"
	g.elena.set_state(ZarekElena.S.CHASE)
	g.elena.visible = true
	g.elena.global_position = g.player.global_position + Vector3(0.8, 0, 0)
	g._on_caught()
	var en_forcejeo: bool = g.state == "forcejeo"
	await _wait(3.2)
	_check(en_forcejeo and g.state == "juego" and df.arma == "" and g.lives == vidas0 and g.elena.heridas == 1, "forcejeo: se la clava y huye")
	# que no la vuelva a atrapar mientras se espera (con otra casa volvía a por ella y empezaba otro forcejeo)
	g.elena.can_catch = false
	# golpear con el arma en la mano: lo aturde y el arma se gasta
	await _wait(3.5)
	df.arma = "martillo"
	df.usos = 3
	df._t_golpe = 0.0
	g.elena.can_catch = false
	g.elena.visible = true
	g.elena.set_state(ZarekElena.S.CHASE)
	g.elena.aturdido = 0.0
	var fte: Vector3 = g.player.look_dir()
	fte.y = 0
	g.elena.global_position = g.player.global_position + fte.normalized() * 1.2
	df.golpear()
	await _wait(0.5)
	_check(g.elena.aturdido > 0.0 and df.usos == 2, "golpear con el martillo lo aturde (usos %d)" % df.usos)
	g.elena.can_catch = true
	df.arma = ""
	g.elena.vanish(60.0)
	await _wait(3.2)
	g.elena.can_catch = true
	# trampa de caza
	var pp_t: Vector3 = g.player.global_position
	df.cepos = 1
	df.poner_trampa(pp_t + Vector3(0, 0, 1.5), 0.0)
	g.elena.set_state(ZarekElena.S.WANDER)
	g.elena.global_position = pp_t + Vector3(0, 0, 1.5)
	g.set_meta("no_catch", true)
	await _wait(0.3)
	_check(g.elena.aturdido > 3.0 and df.trampas.is_empty(), "trampa de caza: lo atrapa")
	g.elena.aturdido = 0.0
	# escopeta: buscar una dirección despejada y ponerle ahí
	var dir_libre := Vector3.ZERO
	for k in 12:
		var dv := Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0))
		var qq := PhysicsRayQueryParameters3D.create(pp_t + Vector3(0, 1.5, 0), pp_t + Vector3(0, 1.5, 0) + dv * 7.0)
		qq.collision_mask = 1
		if g.get_world_3d().direct_space_state.intersect_ray(qq).is_empty():
			dir_libre = dv
			break
	df.escopeta = true
	df.cartuchos = 1
	var her0: int = g.elena.heridas
	g.elena.visible = true
	g.elena.saliendo = false
	g.elena.set_state(ZarekElena.S.WANDER)
	g.elena.global_position = pp_t + dir_libre * 5.0
	g.player.set_look(atan2(-dir_libre.x, -dir_libre.z), 0.0)
	await _wait(0.1)
	df.disparar()
	await _wait(0.3)
	_check(dir_libre == Vector3.ZERO or g.elena.heridas == her0 + 1, "escopeta: lo derriba")
	await _wait(3.2)
	g.elena.vanish(60.0)
	g.elena.aturdido = 0.0
	g.set_meta("no_catch", false)
	# diario: objetivos con pistas y mapa
	g.diario.abrir("objetivos")
	var txt_obj: String = g.diario.texto_objetivos()
	await _wait(0.2)
	var pausado := get_tree().paused
	g.diario._pestana = "mapa"
	g.diario.refrescar()
	await _wait(0.2)
	g.diario.cerrar_diario()
	_check(pausado and not get_tree().paused and "SALIR VIVA DE LA FINCA" in txt_obj and "LA MADRE" in txt_obj and "FINALES" in txt_obj and "empieza con [b]USAR[/b]" in txt_obj, "diario: objetivos, pistas y mapa")
	var s0: Dictionary = m.seals[0]
	var pista_vaga: String = g.diario.pista(s0)
	s0["visto"] = true
	var pista_exacta: String = g.diario.pista(s0)
	s0.erase("visto")
	_check(pista_vaga != pista_exacta and m.room_name(s0.pos) in pista_exacta, "pistas: vaga y luego exacta")
	g.suceso = "normal"
	var sucesos := {}
	for sd in range(1, 400):
		sucesos[ZarekNoches.elegir_suceso(sd)] = true
	_check(sucesos.size() == ZarekNoches.SUCESOS.size(), "todas las noches posibles salen (%d)" % sucesos.size())
	# puerta atrancada: la aporrea y la rompe
	var pd: Dictionary = {}
	for d in m.doors:
		if not d.locked:
			pd = d
			break
	m.set_door(pd, false)
	m.atrancar(pd, 0.6)
	m.set_door(pd, true)
	var sigue_cerrada: bool = not pd.open
	g.elena.global_position = pd.pos + Vector3(0.3, 0, 0.3)
	g.elena.set_state(ZarekElena.S.INVESTIGATE, 10.0)
	await _wait(1.5)
	_check(sigue_cerrada and pd.open and float(pd.get("barricada", 0.0)) <= 0.0, "puerta atrancada: aguanta y la rompe a golpes [%s %s barr=%s ab=%s atur=%s quieto=%s dist=%.1f]" % [sigue_cerrada, g.elena.state_name(), pd.get("barricada", -1), pd.open, g.elena.aturdido, g.elena.quieto, g.elena.global_position.distance_to(pd.pos)])
	g.elena.vanish(60.0)
	await _wait(0.2)
	g.elena.vanish(60.0)
	# la celda del principio: encadenada, clavo, argolla, cerradura
	var hu: ZarekHuida = g.huida
	hu.empezar_celda()
	g.player.global_position = hu.ancla + Vector3(0, 0.1, 0.3)
	await _wait(0.2)
	g.player.global_position = hu.ancla + Vector3(4.0, 0.1, 0.0)
	hu.tick(0.016)
	var sujeta: bool = Vector2(g.player.global_position.x - hu.ancla.x, g.player.global_position.z - hu.ancla.z).length() <= ZarekHuida.CADENA + 0.05
	g.player.global_position = hu.clavo_pos + Vector3(0.3, 0.1, 0.0)
	var k_clavo: String = str(g._target().get("que", ""))
	g._use()
	var k_arg: String = str(g._target().get("que", ""))
	hu.completar("argolla")
	var puertas_cerradas: bool = hu.celda_puertas.size() > 0 and hu.celda_puertas.all(func(d): return d.locked)
	hu.completar("cerradura")
	_check(sujeta and k_clavo == "clavo" and hu.tiene_clavo and k_arg == "argolla" and not hu.encadenada and puertas_cerradas and not hu.en_celda and hu.celda_puertas.all(func(d): return not d.locked), "celda: encadenada, clavo, argolla y cerradura")
	# bolsillos: 4 huecos; se puede dejar algo en el suelo
	var sp: ZarekSupervivencia = g.sup
	var lleno: bool = sp.cabe(4) and not sp.cabe(5)
	sp.huecos = 12
	_check(lleno, "bolsillos: caben 4 cosas")
	# recoger los objetos de la noche
	var rs: ZarekHuida = g.huida
	for so in m.seals:
		g.player.global_position = so.pos + Vector3(0.8, 0.05, 0)
		g.player.velocity = Vector3.ZERO
		g._use()
		await _wait(0.1)
	_check(g.seals == m.seals.size() and rs.tiene.get("llave", false) and rs.tiene.get("cuerda", false) and rs.tiene.get("garfio", false), "objetos recogidos (%d)" % g.seals)
	# el cuarto de Damián se abre con su llave
	var dc: Dictionary = {}
	var id_dam := int(m._sala_por_nombre("Cuarto de Damián").get("id", -1))
	for d in m.doors:
		if d.locked and String(d.get("llave", "")) == "" and id_dam in (d.get("ids", []) as Array):
			var otra := false
			for idx in (d.get("ids", []) as Array):
				if String(m.rooms[int(idx)].type) == "pasillo":
					otra = true
			if otra:
				dc = d
	if not dc.is_empty():
		g.player.global_position = (dc.pos as Vector3) + Vector3(0, 0.05, 0)
		var k_abrir: String = g._target().get("kind", "")
		g._use()
		await _wait(0.5)
		if k_abrir != "abrir_cuarto" or dc.locked: print("CUARTO_DBG ", k_abrir, " locked=", dc.locked, " pos=", dc.pos, " t=", str(g._target()).left(200))
		_check(k_abrir == "abrir_cuarto" and not dc.locked, "la llave abre el cuarto de Damián")
	# poltergeist: la madre encadenada cierra una puerta y cambia un objeto de sitio
	g.player.global_position = g.respawn_pos
	var hizo_puerta: bool = rs._p_puerta(g.player.global_position, 0.5)
	_check(hizo_puerta, "poltergeist: una puerta se mueve sola")
	# el ruido en el sótano la enfurece: grita y Damián acude
	g.elena.vanish(60.0)
	rs._t_grito = 0.0
	var en_sotano: Vector3 = rs.matadero_pos
	rs.congelar_furia = false
	rs._silencio_ruido = 0.0
	rs.furia = 0.0
	var f0: float = rs.furia
	rs.ruido(en_sotano, 12.0)
	if not (rs.furia > f0 and g.elena.state == ZarekElena.S.INVESTIGATE):
		print("RUIDO_DBG en_sotano=", en_sotano, " sala=", m.room_name(en_sotano + Vector3(0, 0.5, 0)), " furia=", rs.furia, " estado=", g.elena.state, " last_seen=", g.elena.last_seen, " juego.state=", g.state, " suelta=", rs.madre_suelta, " muerta=", rs.madre_muerta, " silencio=", rs._silencio_ruido, " furia_por=", rs.furia_por)
	_check(rs.furia > f0 and g.elena.state == ZarekElena.S.INVESTIGATE and g.elena.last_seen.distance_to(en_sotano) < 0.5, "ruido abajo: la madre grita y Damián acude (furia %d)" % int(rs.furia))
	g.elena.vanish(60.0)
	# al 100 % rompe las cadenas
	rs.subir_furia(100.0, "")
	rs.tick(0.016)
	await _wait(3.5)
	_check(rs.madre_suelta and is_instance_valid(rs.madre) and not rs.madre.es_damian, "con la furia al máximo, la madre se suelta")
	# la linterna la frena
	g.flash_on = true
	g.battery = 80.0
	g.player.global_position = g.respawn_pos
	g.player.set_look(0.0, 0.0)
	await _wait(0.2)
	rs.madre.global_position = g.respawn_pos + g.player.look_dir() * 2.6
	rs.madre.global_position.y = g.respawn_pos.y
	rs.madre.set_state(ZarekElena.S.WANDER)
	rs.madre.visible = true
	rs._t_luz_madre = 0.0
	await _wait(0.3)
	_check(rs.madre.state == ZarekElena.S.FLEE or rs.madre.state == ZarekElena.S.DORMANT, "la linterna hace retroceder a la madre (" + rs.madre.state_name() + ")")
	# si te toca, te muerde: sin forcejeo, te quedas donde estás y llevas su mordisco
	var vidas_m: int = g.lives
	if g.defensa:
		g.defensa.arma = "cuchillo"
	var donde: Vector3 = g.player.global_position
	rs.madre.global_position = donde + Vector3(0.6, 0, 0)
	rs.madre.can_catch = true
	g._on_caught_madre()
	await _wait(0.3)
	var sin_forcejeo: bool = g.state == "atrapado"
	var t2 := 0.0
	while g.state != "juego" and t2 < 14.0:
		await _wait(0.2)
		t2 += 0.2
	_check(sin_forcejeo and g.lives == vidas_m - 1 and g.elena.es_damian and rs.mordida and g.player.global_position.distance_to(donde) < 2.0, "la madre te muerde sin forcejeo [%s vidas %d/%d damian=%s mordida=%s d=%.1f estado=%s]" % [sin_forcejeo, g.lives, vidas_m, g.elena.es_damian, rs.mordida, g.player.global_position.distance_to(donde), g.state])
	# quemarla en la capilla: rociar gasolina, que esté dentro, bengala
	g.set_meta("no_catch", true)
	g.player.global_position = rs.capilla_pos + Vector3(0, 0.05, 0)
	var k_rociar: String = str(g._target().get("que", ""))
	rs.completar("rociar")
	rs.madre.global_position = rs.capilla_pos + Vector3(2.0, 0.0, 0.0)
	rs.madre.set_state(ZarekElena.S.WANDER)
	g.salt = 2
	g._throw_salt()
	await _wait(2.5)
	_check(k_rociar == "rociar" and rs.madre_muerta, "la madre arde en la capilla")
	# la casa: caja fuerte, reloj, fusibles, latas, palanca y cóctel
	var it: ZarekInteraccion = g.inter
	var falla: bool = not it.probar((it.fecha_dia + 1) % 28 + 1, it.fecha_mes)
	var abre: bool = it.probar(it.fecha_dia, it.fecha_mes)
	_check(falla and abre and g.defensa.escopeta and it.caja_abierta, "caja fuerte: solo con la fecha del diario de la madre (%d/%d)" % [it.fecha_dia, it.fecha_mes])
	for k in 13:
		if it.reloj_abierto:
			break
		it.usar({"que": "reloj"})
	_check(it.reloj_abierto and it.llavero, "reloj puesto a las tres: el llavero del padre")
	var lamp_sot: Array = m.lamps.filter(func(l): return m.level_of((l.pos as Vector3).y - 1.0) == -1 and not l.broken)
	var sotano_oscuro: bool = lamp_sot.all(func(l): return not l.on)
	it.fusibles = true
	it.completar("fusibles")
	_check(sotano_oscuro and lamp_sot.any(func(l): return l.on), "fusibles: el sótano a oscuras hasta ponerlos (%d lámparas)" % lamp_sot.size())
	var pl: Dictionary = {}
	for d in m.doors:
		if not d.locked and not d.has("pivot2") and not d.has("celda"):
			pl = d
			break
	it.latas = 1
	it.completar("latas", pl)
	g.elena.visible = true
	g.elena.set_state(ZarekElena.S.WANDER)
	g.elena.global_position = (pl.pos as Vector3) + Vector3(0.3, 0, 0)
	it.tick(0.016)
	_check(it._latas_puertas.is_empty(), "latas: suenan cuando él cruza la puerta")
	g.elena.vanish(60.0)
	var ven: Array = m.ventanas_info.filter(func(w): return w.get("tapiada", false) and m.level_of((w.c as Vector3).y + 0.3) == 0)
	if not ven.is_empty():
		var np := m.portals.size()
		it.completar("ventana", ven[0])
		_check(m.portals.size() == np + 2, "palanca: la ventana tapiada se abre al jardín")
	_check(it.items.size() >= 5, "objetos para fabricar repartidos (%d)" % it.items.size())
	# supervivencia: dejar algo, vela, vendar, empujar un mueble, Damián nota una puerta abierta
	var antes_b := sp.bolsillos().size()
	var primero: Dictionary = sp.bolsillos()[0]
	sp.dejar(primero)
	_check(sp.bolsillos().size() == antes_b - 1, "dejar algo en el suelo desde los bolsillos")
	sp.velas = 1
	sp.cerillas = 2
	_check(sp.encender_vela() and sp.vela_encendida > 0.0 and g.player.get_meta("vela", false), "vela encendida con una cerilla")
	sp.encender_vela()
	g.inter.trapos = 1
	sp.herida = true
	sp.completar("vendar")
	_check(not sp.herida, "vendarse el tobillo")
	var dm: Dictionary = {}
	for d in m.doors:
		if not d.locked and not d.has("pivot2") and not d.has("celda") and float(d.get("barricada", 0.0)) <= 0.0:
			dm = d
			break
	m.set_door(dm, false, true)
	var rb_m: RigidBody3D = null
	for n in g.huida.fisicos:
		if is_instance_valid(n) and (n as RigidBody3D).mass >= 5.5:
			rb_m = n
			break
	if rb_m:
		g.player.global_position = (dm.pos as Vector3) + Vector3(0.8, 0.05, 0.8)
		sp.completar("empujar", [dm, rb_m])
		await _wait(0.7)
		_check(float(dm.get("barricada", 0.0)) > 0.0 and rb_m.freeze, "empujar un mueble contra la puerta")
		m.desatrancar(dm)
	sp.foto_inicial()
	m.set_door(dm, true, true)
	g.elena.visible = true
	g.elena.set_state(ZarekElena.S.WANDER)
	g.elena.global_position = (dm.pos as Vector3) + Vector3(4.0, 0.0, 0.0)
	sp._notados.clear()
	sp._cambios()
	_check(g.elena.state == ZarekElena.S.INVESTIGATE and g.elena.last_seen.distance_to(dm.pos) < 0.5, "Damián nota la puerta que has dejado abierta")
	g.elena.vanish(60.0)
	# tanda 3: Polaroid, teléfonos, encerrarle, escondites nuevos, muñecas, retratos, mapa
	var ast: ZarekAstucia = g.ast
	var tipos := {}
	for w in m.wardrobes:
		tipos[String(w.get("tipo", "armario"))] = true
	_check(tipos.has("cortina") and tipos.has("bañera"), "escondites nuevos: cortinas y bañera (%s)" % str(tipos.keys()))
	_check(ast.munecas.size() > 0 and ast.telefonos.size() == 2 and ast.retratos.size() > 0, "muñecas (%d), 2 teléfonos y retratos (%d)" % [ast.munecas.size(), ast.retratos.size()])
	var bn: Dictionary = {}
	for w in m.wardrobes:
		if String(w.get("tipo", "")) == "bañera":
			bn = w
	if not bn.is_empty():
		g._enter_wardrobe(bn)
		await _wait(0.3)
		var dentro_ok: bool = g.state == "escondido" and g.player.global_position.distance_to(bn.inside) < 0.5
		g._exit_wardrobe(true)
		_check(dentro_ok and g.state == "juego", "esconderse en la bañera y salir")
	g.elena.visible = true
	g.elena.set_state(ZarekElena.S.WANDER)
	g.elena.aturdido = 0.0
	g.player.global_position = Vector3(g.player.global_position.x, g.player.global_position.y, g.player.global_position.z)
	g.elena.global_position = g.player.global_position + g.player.look_dir() * Vector3(2.5, 0, 2.5)
	ast.polaroid = true
	ast.fotos = 3
	_check(ast.disparar_foto() and g.elena.aturdido > 2.0 and ast.fotos == 2, "el flash de la Polaroid le ciega")
	g.elena.aturdido = 0.0
	g.elena.set_state(ZarekElena.S.WANDER)
	ast.usar({"que": "llamar", "obj": ast.telefonos[0]})
	_check(float(ast.telefonos[1].sonando) > 0.0 and g.elena.state == ZarekElena.S.INVESTIGATE and g.elena.last_seen.distance_to(ast.telefonos[1].pos) < 0.5, "llamar al otro teléfono le atrae allí")
	ast.usar({"que": "descolgar", "obj": ast.telefonos[1]})
	_check(float(ast.telefonos[1].sonando) <= 0.0, "descolgar el teléfono")
	var de: Dictionary = {}
	for d in m.doors:
		if not d.open and not d.locked and (d.get("ids", []) as Array).size() == 2 and float(d.get("barricada", 0.0)) <= 0.0 and m.level_of((d.pos as Vector3).y + 0.5) >= 0:
			de = d
			break
	if not de.is_empty():
		var ra: Dictionary = m.rooms[int(de.ids[0])]
		var rb2: Dictionary = m.rooms[int(de.ids[1])]
		g.player.global_position = Vector3((ra.rect as Rect2).get_center().x, float(ra.y) + 0.05, (ra.rect as Rect2).get_center().y)
		g.elena.global_position = Vector3((rb2.rect as Rect2).get_center().x, float(rb2.y), (rb2.rect as Rect2).get_center().y)
		_check(ast._damian_al_otro_lado(de, g.player.global_position), "sabe que Damián está al otro lado de la puerta")
		ast.usar({"que": "encerrar", "obj": de})
		_check(float(de.get("barricada", 0.0)) > 0.0 and de.get("encerrado", false), "echarle la llave con él dentro")
		ast.tick(46.0)
		_check(de.open and not de.has("encerrado"), "al final revienta la cerradura")
	g.elena.vanish(60.0)
	var hay_fecha := false
	for rt in ast.retratos:
		if String(rt.nota) == "fecha":
			hay_fecha = true
	_check(hay_fecha, "detrás de un retrato está la fecha de la caja fuerte")
	for it3 in ast.items:
		if it3.kind == "mapa" and not it3.taken:
			ast.usar({"que": "coger", "obj": it3})
	var revelados := 0
	for sl in m.seals:
		if sl.get("revelado", false) or sl.taken:
			revelados += 1
	_check(not ast.mapa or revelados == m.seals.size(), "el mapa de Damián apunta dónde está todo")
	# tanda 4: trampas de Damián (campanillas y cepos) y romper una ventana
	var sg: ZarekSigilo = g.sig
	_check(sg.campanas.size() > 0 and sg.cepos.size() > 0, "trampas de Damián: %d cables con campanillas y %d cepos" % [sg.campanas.size(), sg.cepos.size()])
	if sg.campanas.size() > 0:
		g.elena.visible = true
		g.elena.saliendo = false   # (el vanish de antes podía dejarle «saliendo»: así no oye nada)
		g.elena.player_hidden = false
		g.elena.set_state(ZarekElena.S.WANDER)
		var cb: Dictionary = sg.campanas[0]
		var medio: Vector3 = ((cb.a as Vector3) + (cb.b as Vector3)) * 0.5
		g.player.crouching = true
		g.player.global_position = Vector3(medio.x, medio.y - 0.16, medio.z)
		sg.tick(0.05)
		var agachada_ok: bool = not cb.sonada
		g.player.crouching = false
		sg.tick(0.05)
		if not (agachada_ok and cb.sonada and g.elena.state == ZarekElena.S.INVESTIGATE):
			print("  CAMPANA_DBG agachada_ok=", agachada_ok, " sonada=", cb.sonada, " estado=", g.elena.state, " pos=", medio, " jug=", g.player.global_position)
		_check(agachada_ok and cb.sonada and g.elena.state == ZarekElena.S.INVESTIGATE, "agachada pasa el cable; de pie suenan las campanillas y él viene")
	if sg.cepos.size() > 0:
		var cp0: Dictionary = sg.cepos[0]
		g.player.global_position = cp0.pos
		sg.tick(0.05)
		var pillada: bool = sg.atrapada and g.player.pies_quietos and not g.player.frozen   # atrapada, pero puede mirar
		sg.completar("abrir_cepo")
		_check(pillada and not sg.atrapada and not g.player.pies_quietos, "un cepo escondido te atrapa el pie y se abre con USAR")
	g.elena.vanish(60.0)
	var wr: Dictionary = {}
	for w in m.ventanas_info:
		if not w.get("tapiada", false) and not w.get("abierta", false) and m.level_of((w.c as Vector3).y + 0.3) == 0 and (w.inward as Vector3) != Vector3.ZERO:
			wr = w
			break
	if not wr.is_empty():
		var n_port := m.portals.size()
		sg.completar("romper", wr)
		_check(wr.get("rota", false) and m.portals.size() == n_port + 2, "romper una ventana abre un paso al jardín")
	# tutorial de los primeros minutos: los pasos ya hechos se saltan solos y el aro señala botones reales
	var tt: ZarekTutorial = g.tut
	tt.empezar()
	await _wait(3.5)
	var paso_tt := tt.paso
	var sitio_ok: bool = tt._sitio("usar") != Vector2.INF and tt._sitio("@mirar") != Vector2.INF
	tt.paso = -1
	tt.visible = false
	tt._quitar_marca()
	Aether.save.set_value("zarek_tutorial_hecho", false)
	_check(paso_tt >= 4 and sitio_ok, "tutorial: se salta lo ya hecho (paso %d) y señala los botones" % paso_tt)
	# escapar trepando el muro (la gasolina se gastó en el fuego: la camioneta ya no sirve)
	g.elena.vanish(60.0)
	_check(not rs.faltan("camioneta").is_empty(), "sin gasolina la camioneta no sirve")
	g.player.global_position = rs.muro_pos + Vector3(0.5, 0.05, 0.0)
	var k_muro: String = str(g._target().get("que", ""))
	rs.completar("trepar")
	t = 0.0
	while g.state != "final" and t < 8.0:
		await _wait(0.25)
		t += 0.25
	await _wait(8.0)
	_check(k_muro == "trepar" and g.state == "final" and g.end_box.visible and "VERDADERO" in g.lbl_end_t.text, "final: " + g.lbl_end_t.text)
	print("ZAREK: tiempo de juego simulado %.1f s" % g.play_time)
	if fails == 0:
		print("ZAREK OK")
	else:
		print("ZAREK: %d fallos" % fails)
	get_tree().quit()

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var dir := OS.get_environment("SHOTS_DIR")
	if dir == "":
		dir = "user://"
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name + ".png"))
	print("ZAREK: captura " + name)

func _cam(pos: Vector3, yaw: float, pitch := 0.0) -> void:
	g.player.global_position = pos
	g.player.velocity = Vector3.ZERO
	g.player.set_look(yaw, pitch)
	await _wait(0.5)

func _capturas() -> void:
	# la carga del juego es asíncrona: esperar a que exista todo
	for k in 600:
		if g.black != null and g.elena != null and g.mansion != null:
			break
		await _wait(0.1)
	var m := g.mansion
	g._black_target = 0.0
	g.black.color.a = 0.0
	g.elena.vanish(999.0)
	g.flash_on = true
	await _cam(m.start_pos, 0.0, 0.0)
	await _shot("1_bosque_inicio")
	await _cam(m.cell_to_world("exterior", 44.0, 62.0), 0.0, 0.14)
	await _shot("2_mansion_fachada")
	await _cam(m.cell_to_world("exterior", 28.0, 58.0), -0.55, 0.16)
	await _shot("3_mansion_lateral")
	await _cam(m.cell_to_world("baja", 7.5, 10.4), 0.0, 0.08)
	await _shot("4_vestibulo_escalera")
	await _cam(m.cell_to_world("baja", 8.5, 2.6), 0.9, 0.05)
	await _shot("5_salon_de_baile")
	await _cam(m.cell_to_world("baja", 2.6, 2.6), 0.8, 0.0)
	await _shot("6_biblioteca")
	await _cam(m.cell_to_world("alta", 6.5, 4.2), 0.0, -0.25)
	await _shot("7_epicentro")
	await _cam(m.cell_to_world("sotano", 8.5, 7.0), PI * 0.5, 0.0)
	await _shot("8_tunel")
	var pos := m.cell_to_world("baja", 0.6, 3.5)
	await _cam(pos, -PI * 0.5, 0.0)
	g.elena.set_state(ZarekElena.S.GHOST)
	g.elena.visible = true
	g.elena.global_position = pos + Vector3(7.0, 0, 0)
	g.elena.look_at(Vector3(pos.x, pos.y, pos.z), Vector3.UP)
	await _wait(0.5)
	await _shot("9_elena_pasillo")
	g.elena.visible = false
	g._show_title()
	await _cam(m.cell_to_world("exterior", 44.0, 62.0), 0.0, 0.14)
	await _shot("10_titulo")
