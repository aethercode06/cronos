extends Node
## Escenas cortas dentro del juego de verdad, para medir y ver las manos de Evan y a Damian.
## ES_SOLO=puerta,llave,… · ES_FOTOS=carpeta (xvfb + opengl3): una foto en cada segundo apuntado · ES_CADA=0.1 en vez de esos, una cada tanto.
var gw: Node3D
var pa: GwPartida
var pl: AetherPlayerFP
var dir := ""
var _t := 0.0
var _nombre := ""

func _ready() -> void:
	seed(5)
	dir = OS.get_environment("ES_FOTOS")
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	gw = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null or gw.partida.menu == null and not gw.partida.jugando:
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
	pa = gw.partida
	pl = gw.player
	pa.explorar = true
	pa._cerrar_menu()
	pa.jugando = true
	pa._negro.color.a = 0.0
	if pa._luz_menu:
		pa._luz_menu.queue_free()
		pa._luz_menu = null
	pl.frozen = false
	gw._t_bienvenida = 0.0
	gw._t_rayo = 9999.0
	for x in [gw.paranormal, gw.terror, gw.entidad, gw.bichos, gw.vida, pa.silla]:
		if x:
			x.set_process(false)
			x.set_physics_process(false)
	gw.elec.corriente = true
	gw.interior.corriente = true
	gw.interior.aplicar_estado()
	if dir != "":
		RenderingServer.render_loop_enabled = false
	for e in ["puerta", "cerrar", "llave", "coger", "coger_suelo", "interruptor", "cajon", "cerilla", "camara", "campanilla", "aceite", "cepo", "latas", "clavos", "vela", "silla",
			"d_puerta", "d_patada", "d_sube", "d_baja", "d_descubre", "d_agarra", "d_sierra", "d_revisa", "d_tarea", "d_rodillas", "coste"]:
		if OS.get_environment("ES_SOLO") != "" and not e in OS.get_environment("ES_SOLO").split(","):
			continue
		_nombre = e
		await call("_" + e)
	print("ESCENAS OK")
	get_tree().quit()

func _pon(p: Vector3, hacia: Vector3, luz := true) -> void:
	var y := 0.8 if p.y < 4.0 and p.y > 0.0 else p.y
	pl.global_position = p
	pl.velocity = Vector3.ZERO
	pl.crouching = false
	var d := hacia - (p + Vector3(0, pl.eye_height, 0))
	pl.set_look(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	gw.flash.visible = luz
	for i in 45:
		await get_tree().process_frame

## Corre `dura` segundos; en los segundos de `fotos`, foto y medida.
func _corre(dura: float, fotos: Array, medir := Callable()) -> void:
	_t = 0.0
	var cada := OS.get_environment("ES_CADA").to_float()
	if cada > 0.0:
		fotos = []
		var q := 0.0
		while q < dura:
			fotos.append(q)
			q += cada
	while _t < dura:
		await get_tree().process_frame
		_t += 1.0 / 60.0
		for f in fotos:
			if absf(_t - float(f)) < 0.0084:
				if medir.is_valid():
					print("ES %s %.2f · %s" % [_nombre, _t, medir.call()])
				await _foto("%s_%04d" % [_nombre, int(float(f) * 100)])

func _foto(n: String) -> void:
	if dir == "":
		return
	get_tree().paused = true
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, n], 0.92)
	RenderingServer.render_loop_enabled = false
	get_tree().paused = false

func _ev() -> GwEvanBrazos:
	return gw.evan.mano.ev

func _mano(meta: Vector3 = Vector3.INF) -> String:
	var h: Vector3 = _ev()._hueco["Right"].global_position
	var s := "gestos %s lleva %s · mano %s" % [_ev().gesto, _ev()._que, pl.camera.to_local(h).snapped(Vector3.ONE * 0.01)]
	if meta != Vector3.INF:
		s += " · le faltan %.0f cm" % (h.distance_to(meta) * 100.0)
	return s

func _d(id: String) -> Dictionary:
	return gw.puertas.por_id(id)

# ---------------------------------------------------------------------------------------------- las manos
func _puerta() -> void:
	var d := _d("0:3:0.5")
	gw.puertas._poner(d, 0.0)
	d["abierta"] = false
	var c: Vector3 = gw.puertas.centro(d)
	await _pon(Vector3(c.x - 1.5, 0.82, c.z + 0.1), c)
	gw.puertas.usar({"d": d}, pl.global_position)
	await _corre(1.6, [0.25, 0.42, 0.7], func(): return _mano((d["pomos"][0 if gw.evan.mano._lado(d) > 0 else 1][0] as Node3D).global_position))

func _cerrar() -> void:
	var d := _d("0:3:0.5")
	var c: Vector3 = gw.puertas.centro(d)
	await _pon(Vector3(c.x - 1.2, 0.82, c.z), c)
	gw.puertas.usar({"d": d}, pl.global_position)
	await _corre(1.2, [0.2, 0.5], func(): return _mano())

func _llave() -> void:
	var d := _d("0:-10:2")
	var c: Vector3 = gw.puertas.centro(d)
	gw.historia._dar("llave del padre")
	await _pon(c + Vector3(0.1, -1.08, 1.5), c)
	gw.puertas.usar({"d": d}, pl.global_position)
	await _corre(3.2, [0.45, 0.75, 1.75, 2.3], func(): return _mano((d["pomos"][0 if gw.evan.mano._lado(d) > 0 else 1][1] as Node3D).global_position) + " · abierta %s ang %.2f" % [d["abierta"], (d["nodos"][0]["piv"] as Node3D).rotation.y])

func _coger() -> void:
	var c: Dictionary = {}
	for x in pa.inventos.cosas:
		if absf(float(x["p"].y) - pl.global_position.y) < 9.0 and float(x["p"].y) - 0.8 > 0.6 and float(x["p"].y) < 2.4:
			c = x
			break
	if c.is_empty():
		print("ES coger: nada")
		return
	var p: Vector3 = c["p"]
	var o := _libre(p, 1.1)
	print("ES coger ", c["k"], " ", p, " desde ", o)
	await _pon(o, p)
	pa.inventos._coger(c)
	await _corre(1.7, [0.15, 0.38, 0.6, 0.9, 1.2], func(): return _mano(p))

func _coger_suelo() -> void:
	for x in pa.trampas.cosas:
		if x["k"] == "cepo":
			var p: Vector3 = x["p"]
			var o := _libre(p, 1.2)
			await _pon(o, p)
			pa.trampas.usar({"k": "trampa_coger", "c": x, "p": p})
			await _corre(1.7, [0.2, 0.42, 0.7, 1.0], func(): return _mano(p) + " · ojos a %.2f" % pl.head.position.y)
			return

## Un sitio de pie desde el que se ve p.
func _libre(p: Vector3, r: float) -> Vector3:
	var sp := pl.get_world_3d().direct_space_state
	for k in 24:
		var a := k * TAU / 24.0
		var q := p + Vector3(cos(a), 0, sin(a)) * r
		var s := sp.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.6, 0), q - Vector3(0, 2.4, 0), 1))
		if s.is_empty():
			continue
		var y: float = s["position"].y
		var caja := CapsuleShape3D.new()
		caja.radius = 0.33
		caja.height = 1.7
		var qs := PhysicsShapeQueryParameters3D.new()
		qs.shape = caja
		qs.collision_mask = 1
		qs.transform = Transform3D(Basis(), Vector3(q.x, y + 0.95, q.z))
		if not sp.intersect_shape(qs, 1).is_empty():
			continue
		if sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, y + 1.62, q.z), p + Vector3(0, 0.05, 0), 1)).is_empty():
			return Vector3(q.x, y + 0.02, q.z)
	return p + Vector3(r, 0, 0)

func _interruptor() -> void:
	var it: Dictionary = gw.elec.interruptores[2]
	var p: Vector3 = it["pos"]
	var o: Vector3 = p + (it["normal"] as Vector3) * 1.15
	o.y = p.y - 1.23
	await _pon(o, p)
	var antes: bool = gw.elec.sala_encendida(it["c"])
	gw.evan.mano.despues(gw.evan.mano.toca(p, 2.3), func(): gw.elec.usar({"k": "interruptor", "it": it}))
	await _corre(1.0, [0.12, 0.23, 0.4], func(): return _mano(p) + " · luz %s (antes %s)" % [gw.elec.sala_encendida(it["c"]), antes])

func _cajon() -> void:
	for x in gw.registro.muebles:
		var c: Vector3 = x["centro"]
		if c.y > 0.8 and c.y < 2.0:
			var o := _libre(Vector3(c.x, c.y + float(x["alto"]) * 0.5 + 0.1, c.z), 1.2)
			await _pon(o, c)
			gw.registro.usar({"x": x})
			await _corre(1.6, [0.2, 0.34, 0.6, 1.0], func(): return _mano())
			break
	if gw.historia.panel.visible:
		gw.historia.cerrar_nota()

func _cerilla() -> void:
	gw.elec.corriente = false
	gw.interior.corriente = false
	gw.interior.aplicar_estado()
	pa.inventos.llevo["cerillas"] = 3
	await _pon(Vector3(4.2, 0.85, 8.3), Vector3(8.0, 1.75, 5.2), false)
	pa.explorar = false
	pa.encender_cerilla()
	await _corre(9.9, [0.35, 0.7, 1.6, 4.0, 9.3], func(): return _mano() + " · luz %.2f quedan %.1f" % [gw.evan.mano._luz.light_energy, pa._t_cerilla])
	pa._t_cerilla = 0.0
	pa.explorar = true
	gw.elec.corriente = true
	gw.interior.corriente = true
	gw.interior.aplicar_estado()

func _camara() -> void:
	gw.historia._dar("cámara de Abel")
	pa.bombillas = 3
	await _pon(Vector3(-5.2, 0.85, 8.2), Vector3(-9.0, 1.8, 5.6))
	pa.flash()
	await _corre(4.0, [0.2, 0.4, 0.48, 0.9, 3.0], func(): return _mano() + " · t_flash %.1f linterna %.1f" % [pa._t_flash, gw.evan.mano.linterna])

func _campanilla() -> void:
	pa.campanilla.coger()
	await _corre(1.2, [])
	pa.campanilla.tocar()
	await _corre(1.7, [0.3, 0.6], func(): return _mano())

func _aceite() -> void:
	var dm: GwDamian = gw.damian
	pa.inventos.llevo["aceite"] = 1
	var a := dm.punto(0, 9.6)
	var b := dm.punto(0, 8.6)
	await _pon(a + Vector3(0, 0.05, 0), b)
	pa.inventos._ops = []
	for q in pa.inventos._mide_opciones():
		if q["id"] == "aceite":
			pa.inventos.hacer(q)
	await _corre(3.4, [0.6, 1.3, 2.0, 2.7], func(): return _mano() + " · puestas %d" % pa.inventos.puestas.size())

func _cepo() -> void:
	pa.trampas.llevo["cepo"] = 1
	await _pon(Vector3(-0.4, 0.85, 5.6), Vector3(-0.5, 0.8, 4.4))
	pa.trampas.poner()
	await _corre(2.4, [0.4, 0.85, 1.05, 1.5], func(): return _mano() + " · ojos %.2f · puestas %d" % [pl.head.position.y, pa.trampas.puestas.size()])
	for t in pa.trampas.puestas.duplicate():
		pa.trampas._quitar(t)

func _latas() -> void:
	pa.trampas.llevo["latas"] = 1
	var d := _d("0:3:0.5")
	if not d["abierta"]:
		gw.puertas.abrir(d, true, Vector3(1, 0.8, 0.5))
	var c: Vector3 = gw.puertas.centro(d)
	await _pon(Vector3(c.x - 1.3, 0.82, c.z), c - Vector3(0, 0.7, 0))
	pa.trampas.poner()
	await _corre(2.4, [0.5, 1.1, 1.5], func(): return _mano() + " · puestas %d" % pa.trampas.puestas.size())

func _clavos() -> void:
	for t in pa.trampas.puestas.duplicate():
		pa.trampas._quitar(t)
	pa.inventos.llevo["clavos"] = 1
	var d := _d("0:3:0.5")
	var c: Vector3 = gw.puertas.centro(d)
	await _pon(Vector3(c.x - 1.3, 0.82, c.z), c - Vector3(0, 0.9, 0))
	pa.inventos.hacer({"id": "clavos", "p": Vector3(c.x, 0.8, c.z), "u": Vector3(0, 0, 1), "w": float(d["w"]), "t": 2.0, "txt": "", "ing": "", "snd": "tablon", "ruido": 0.0})
	await _corre(2.6, [0.5, 1.0, 1.5], func(): return _mano() + " · ojos %.2f · puestas %d" % [pl.head.position.y, pa.inventos.puestas.size()])

func _vela() -> void:
	await _pon(Vector3(-0.4, 0.85, 5.6), Vector3(-0.5, 0.8, 4.6))
	pa.inventos.llevo["vela"] = 1
	pa.inventos.llevo["cerillas"] = 2
	pa.inventos.hacer({"id": "luz_vela", "p": Vector3(-0.5, 0.81, 4.7), "t": 1.3, "txt": "", "ing": "", "snd": "cerilla", "ruido": 0.0})
	await _corre(2.4, [0.3, 0.7, 1.0, 1.4], func(): return _mano())

func _silla() -> void:
	pa.capturas = 1
	pa.preso = true
	pa._despertar_taller()
	pa._negro.color.a = 0.0
	pa.t_vuelve = 999.0
	await _corre(1.0, [0.5], func(): return "ancla %s ojos %.2f" % [_ev().ancla != null, pl.camera.global_position.y - pl.global_position.y])
	pl.set_look(0.5, -0.62)
	for i in 3:
		pa.tirar()
		await _corre(0.5, [0.2] if i == 0 else [])
	pa.cuerda = 0.99
	pa.tirar()
	await _corre(3.2, [0.6, 1.3, 1.8, 2.8], func(): return _mano() + " · preso %s quieto %s ancla %s" % [pa.preso, pl.pies_quietos, _ev().ancla != null])

# ---------------------------------------------------------------------------------------------- Damian
func _damian(p: Vector3, planta: String, arma := "hacha") -> GwDamian:
	var dm: GwDamian = gw.damian
	dm._t_descanso = 0.0
	dm.aparecer(planta)
	dm.model.toma(arma)
	dm.global_position = p
	dm._cam_p = Vector3.INF
	dm.set_meta("no_ve", true)
	return dm

func _que(dm: GwDamian) -> String:
	return "%s %s · %s pos %s · v %.2f · y del cuerpo %.2f" % [GwDamian.S.keys()[dm.estado], dm._cur, dm.model.anim.current_animation, dm.global_position.snapped(Vector3.ONE * 0.01), dm.velocity.length(), dm.model.position.y]

func _d_puerta() -> void:
	var d := _d("0:3:0.5")
	for t in pa.inventos.puestas.duplicate():
		pa.inventos._quitar(t)
	gw.puertas._poner(d, 0.0)
	d["abierta"] = false
	await _pon(Vector3(-1.6, 0.85, 3.0), Vector3(2.6, 1.7, 0.8))
	gw.damian.set_meta("x", 1)
	var dm := _damian(Vector3(1.0, 0.85, 0.5), "0", "machete")
	pa.explorar = true      # no le ve (tick apagado), pero anda
	dm.objetivo = Vector3(4.6, 0.8, -0.6)
	dm._poner(GwDamian.S.INVESTIGA)
	await _corre(4.0, [0.5, 0.8, 1.1, 1.5, 2.0, 2.6, 3.2, 3.9], func(): return _que(dm))
	dm.descansar(9999.0)

func _d_patada() -> void:
	var d := _d("0:3:0.5")
	gw.puertas._poner(d, 0.0)
	d["abierta"] = false
	await _pon(Vector3(-1.4, 0.85, 3.2), Vector3(2.6, 1.7, 0.8))
	var dm := _damian(Vector3(-0.2, 0.85, 0.5), "0", "hacha")
	dm._empieza_puerta(d, "patada")
	await _corre(1.4, [0.15, 0.33, 0.5, 0.8], func(): return _que(dm) + " ang %.2f" % (d["nodos"][0]["piv"] as Node3D).rotation.y)
	dm.descansar(9999.0)

func _d_sube() -> void:
	await _pon(Vector3(-0.2, 0.85, 0.4), Vector3(-3.0, 1.9, -0.3))
	var dm := _damian(Vector3(-3.0, 0.8, 2.4), "0", "machete")
	dm.objetivo = Vector3(1.0, 4.4, 1.0)
	dm._poner(GwDamian.S.INVESTIGA)
	dm._t_invest = 60.0
	await _corre(6.0, [2.0, 2.3, 2.6, 2.9, 3.2, 3.5], func(): return _que(dm))
	dm.descansar(9999.0)

func _d_baja() -> void:
	await _pon(Vector3(-0.2, 0.85, 0.4), Vector3(-3.0, 1.9, -0.3))
	var dm := _damian(Vector3(-3.0, 2.6, -3.2), "1", "hacha")
	dm._esc = {"k": 0, "s": 5.6, "dir": -1.0, "tras": GwDamian.S.INVESTIGA}
	dm.objetivo = Vector3(0, 0.8, 4.0)
	dm.estado = GwDamian.S.ESCALERA
	await _corre(5.0, [1.6, 1.9, 2.2, 2.5, 2.8], func(): return _que(dm))
	dm.descansar(9999.0)

func _d_descubre() -> void:
	await _pon(Vector3(-0.5, 0.85, 7.6), Vector3(-0.5, 1.9, 0.0))
	var dm := _damian(Vector3(-0.5, 0.85, 1.2), "0", "machete")
	dm._ult_desc = -99.0
	dm.rotation.y = PI
	dm.remove_meta("no_ve")
	pa.explorar = false
	pa.prueba = true
	pa.salud = 100.0
	await _corre(4.6, [0.4, 0.9, 1.3, 2.0, 2.4, 2.8, 3.1, 3.4], func(): return _que(dm) + " · a %.1f m · salud %.0f" % [dm.global_position.distance_to(pl.global_position), pa.salud])
	pa.explorar = true
	pa.prueba = false
	dm.descansar(9999.0)

func _d_agarra() -> void:
	await _pon(Vector3(-0.5, 0.85, 6.0), Vector3(-0.5, 2.2, 3.0))
	var dm := _damian(Vector3(-0.3, 0.85, 4.4), "0", "hacha")
	dm.rotation.y = PI + PI
	pa.explorar = false
	pa.capturar()
	await _corre(6.0, [0.15, 0.4, 0.8, 1.2, 1.8, 2.3, 2.6, 2.75, 5.8], func(): return _que(dm) + " · preso %s matando %s negro %.2f" % [pa.preso, pa.matando, pa._negro.color.a])
	pa.explorar = true
	pa.cuerda = 0.99
	pa.tirar()
	await _corre(2.4, [])
	dm.descansar(9999.0)

func _d_sierra() -> void:
	await _pon(Vector3(-0.5, 0.85, 7.0), Vector3(-0.5, 1.9, 0.0))
	var dm := _damian(Vector3(-0.5, 0.85, 1.0), "0", "motosierra")
	dm._ult_desc = dm.t_reloj
	dm.rotation.y = PI
	dm.remove_meta("no_ve")
	pa.explorar = false
	pa.prueba = true
	pa.salud = 100.0
	await _corre(3.6, [0.5, 1.0, 1.4, 1.7, 2.0, 2.3], func(): return _que(dm) + " · a %.1f m · salud %.0f" % [dm.global_position.distance_to(pl.global_position), pa.salud])
	pa.explorar = true
	pa.prueba = false
	dm.descansar(9999.0)

func _d_revisa() -> void:
	for e in gw.historia.escondites:
		if String(e["t"]) == "Guardarropa":
			var o := _libre((e["pos"] as Vector3) + Vector3(0, 1.0, 0), 1.3)
			pl.global_position = o
			await _corre(0.2, [])
			gw.historia.esconderse(e)
			var dm := _damian(o + (o - (e["pos"] as Vector3)).normalized() * 0.6, "0", "hacha")
			dm.planta = dm._planta_de(o.y)
			pa.explorar = false
			pa.prueba = true
			pa.salud = 100.0
			dm._poner(GwDamian.S.REVISA)
			await _corre(6.0, [0.8, 1.6, 2.2, 2.6, 2.9, 3.2, 3.5], func(): return _que(dm) + " · escondido %s salud %.0f a %.2f" % [not gw.historia.escondido.is_empty(), pa.salud, dm.global_position.distance_to(pl.global_position)])
			pa.explorar = true
			pa.prueba = false
			gw.historia.salir()
			dm.descansar(9999.0)
			return

func _d_tarea() -> void:
	await _pon(Vector3(7.4, 0.85, -4.6), Vector3(9.4, 1.9, -6.6))
	var dm := _damian(Vector3(9.5, 0.85, -7.0), "0", "machete")
	dm._empezar_tarea(0, 9.0)
	await _corre(3.0, [0.6, 1.0, 1.5, 2.2], func(): return _que(dm))
	dm.descansar(9999.0)

func _d_rodillas() -> void:
	await _pon(Vector3(-0.5, 0.85, 6.6), Vector3(-0.5, 1.4, 3.0))
	var dm := _damian(Vector3(-0.5, 0.85, 4.4), "0", "")
	dm.set_physics_process(false)
	dm.rotation.y = PI
	dm._animar("rodillas")
	await _corre(1.4, [1.2], func(): return _que(dm))
	dm.descansar(9999.0)

## Lo que cuestan en el procesador (ES_SOLO=coste).
func _coste() -> void:
	await _pon(Vector3(-0.5, 0.85, 7.6), Vector3(-0.5, 1.9, 0.0))
	for q in ["nada", "manos", "damian", "todo", "nada"]:
		gw.evan.mano.set_meta("x", q)
		var con_m: bool = q in ["manos", "todo"]
		pa.sin_linterna = not con_m
		if q in ["damian", "todo"]:
			var dm := _damian(Vector3(-0.5, 0.85, 1.2), "0", "hacha")
			dm.objetivo = Vector3(-0.5, 0.8, -6.0)
			dm._poner(GwDamian.S.INVESTIGA)
		else:
			gw.damian.descansar(9999.0)
		for i in 60:
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		for i in 400:
			await get_tree().process_frame
		print("ES coste %s: %.2f ms por fotograma" % [q, (Time.get_ticks_usec() - t0) / 400000.0])
