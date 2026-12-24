extends "res://tests/gw_relato.gd"
## Sujetar la puerta, proteger la llama, la mirada y la casa de los vecinos. NU_SOLO=puerta,llama,ojos,vecinos. Con RE_FOTOS saca fotos.
## Sin pantalla comprueba las reglas: «NUEVO OK».
func _parte1() -> void:
	await _prepara()
	var solo := OS.get_environment("NU_SOLO").split(",", false)
	for q in ["puerta", "llama", "ojos", "vecinos"]:
		if solo.is_empty() or q in solo:
			carga(int(GwRelato.F.POZO), {"nora": true, "hoja": true})
			re.recolocar()
			await call("_n_" + q)
	print("NUEVO %s" % ("OK" if mal == 0 else "MAL %d" % mal))
	get_tree().quit()

func _corre(s: float) -> void:
	for i in int(s * 60.0):
		await get_tree().process_frame

func _escondite(tipo: String) -> Dictionary:
	for e in gw.historia.escondites:
		if String(e["tipo"]) == tipo and not e["ext"] and String(e["t"]).begins_with(OS.get_environment("NU_ARMARIO")) and (e["pos"] as Vector3).y > -0.5 and (e["pos"] as Vector3).y < 3.0:
			return e
	return {}

## Delante de un armario hacia donde haya sitio, y dentro.
func _metete(e: Dictionary) -> void:
	var p: Vector3 = e["pos"]
	var mejor := 0.0
	var ang := 0.0
	var sp := gw.get_world_3d().direct_space_state
	for i in 16:
		var a := TAU * i / 16.0
		var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0) + Vector3(sin(a), 0, cos(a)) * 0.6, p + Vector3(0, 1.0, 0) + Vector3(sin(a), 0, cos(a)) * 4.0, 1))
		var l: float = 4.0 if r.is_empty() else (r["position"] as Vector3).distance_to(p)
		if l > mejor:
			mejor = l
			ang = a
	pl.global_position = p + Vector3(sin(ang), 0, cos(ang)) * 1.3
	await _corre(0.3)
	gw.historia.esconderse(e)

func _dm(e: Dictionary) -> void:
	var dm: GwDamian = gw.damian
	dm.escena = false
	dm.visible = true
	dm.vive = false
	dm.set_meta("no_ve", true)
	dm.set_meta("tira", true)
	dm.planta = "0"
	var f: Vector3 = (gw.historia.escondido["salida"] - (e["pos"] as Vector3))
	f.y = 0.0
	dm.global_position = e["pos"] + f.normalized() * 1.25
	dm.vio_esconderse = false
	dm._poner(GwDamian.S.REVISA)
	dm._t_revisa = 0.0

func _n_puerta() -> void:
	var dm: GwDamian = gw.damian
	var e := _escondite("armario")
	print("NU armario: ", e.get("t", "?"), " ", e.get("pos", ""))
	for caso in ([[1.0, "gana"], [0.0, "pierde"]] if dir == "" else [[1.0, "gana"]]):
		await _metete(e)
		_dm(e)
		pa.aguanta.auto = caso[0]
		gw.prueba_viva = true
		var ok := await espera(func(): return pa.aguanta.activo, 9.0)
		dice(ok, "tira de la puerta (%s)" % caso[1])
		if dir != "":
			await _corre(0.7)
			await foto("puerta_a")
			await espera(func(): return pa.aguanta._fase == 1 and pa.aguanta._tf > 0.42, 3.0)
			await foto("puerta_b")
			await espera(func(): return pa.aguanta._fase == 2, 3.0)
			await foto("puerta_c")
			pa.aguanta.auto = 0.0
			await espera(func(): return pa.aguanta._fase == 1 and pa.aguanta.ab > 0.6, 4.0)
			await foto("puerta_d")
		var t0: float = pa.tiempo
		await espera(func(): return not pa.aguanta.activo, 14.0)
		await get_tree().process_frame
		if caso[0] > 0.5 and dir == "":
			dice(dm.estado == GwDamian.S.VUELVE or dm.estado == GwDamian.S.PATRULLA, "aguanta %.1f s y él se va (%s)" % [pa.tiempo - t0, GwDamian.S.keys()[dm.estado]])
			dice(not gw.historia.escondido.is_empty() and gw.historia._rendija.visible and not pl.frozen and pl.camera.current, "sigue escondido, con la vista y el mando de vuelta")
		elif dir == "":
			dice(dm.estado == GwDamian.S.GOLPE, "la suelta y le saca (%s)" % GwDamian.S.keys()[dm.estado])
		gw.prueba_viva = false
		pa.salud = 100.0
		if not gw.historia.escondido.is_empty():
			gw.historia.salir()
		dm.global_position = Vector3(9.0, 0.8, -7.0)
		dm._poner(GwDamian.S.PATRULLA)
		pl.frozen = false
		await _corre(0.5)

func _n_llama() -> void:
	gw.damian.visible = false
	await pon(Vector3(-0.5, 0.8, 1.5))
	gw.flash.visible = false
	pa.inventos.llevo["cerillas"] = 6
	gw.evan.mano.en_prueba = true
	gw.evan.mano.raiz.visible = true
	# sin mano: la primera racha la apaga
	pa.con_la_mano = false
	pa.encender_cerilla()
	var t0: float = pa.tiempo
	if dir != "":
		await _corre(2.0)
		await foto("llama_a")
	await espera(func(): return pa._t_cerilla <= 0.0, 16.0)
	var sin: float = pa.tiempo - t0
	dice(sin < 6.5 or dir != "", "sin mano dura %.1f s" % sin)
	await _corre(1.5)
	pa.encender_cerilla()
	t0 = pa.tiempo
	await _corre(1.8)
	pa.con_la_mano = true
	await _corre(0.8)
	dice(pa.protege and gw.evan.mano.ev.sosten.get("Left", "") == "protege", "la mano delante de la llama")
	if dir != "":
		await foto("llama_b")
		pl.move_override = Vector2(0, -1)
		await _corre(0.8)
		await foto("llama_c")
		pl.move_override = Vector2.ZERO
	await espera(func(): return pa._t_cerilla <= 0.0, 30.0)
	dice(pa.tiempo - t0 > 14.0, "con la mano dura %.1f s" % (pa.tiempo - t0))
	pa.con_la_mano = false
	await _corre(1.0)
	dice(gw.evan.mano.ev.sosten.is_empty(), "las manos vuelven a lo suyo")
	gw.evan.mano.en_prueba = false
	gw.flash.visible = true

const EVAN_O := Vector3(-2.6, 4.42, 4.7)
const ELLA_O := Vector3(1.4, 4.4, 4.7)
func _n_ojos() -> void:
	var ma: GwMadre = gw.madre
	gw.damian.visible = false
	ma.set_meta("mirada", true)
	ma.libre_en_prueba = false
	for luz in [false]:
		await pon(EVAN_O)
		pa.salud = 100.0
		ma.mansa = false
		ma._mo = {}
		ma.vivir(GwMadre.ARRIBA, 1)
		ma.t_proxima = 0.0
		ma._t_cita = 999.0
		ma.global_position = ELLA_O
		ma._planta = "1"
		gw.interior.corriente = false
		gw.interior.aplicar_estado()
		gw.prueba_viva = true
		var t := 0.0
		var hasta := 0.0
		# primero mirando al suelo: no pasa nada con los ojos
		for i in 60:
			pl.global_position = EVAN_O
			ma.global_position = ELLA_O
			ma.rotation.y = -PI / 2
			mira(ma.global_position + Vector3(-1.5, 0.0, 0))
			await get_tree().process_frame
		dice(ma.ojos < 0.05, "con la vista baja no cuenta (%.2f)" % ma.ojos)
		while t < 8.0 and ma._t_fija <= 0.0:
			pl.global_position = EVAN_O
			if ma.caza != GwMadre.C.VIENE:
				ma.global_position = ELLA_O
				ma.rotation.y = -PI / 2
			mira(ma.cara())
			await get_tree().process_frame
			t += 1.0 / 60.0
			if OS.get_environment("NU_VER") != "" and Engine.get_process_frames() % 60 == 0:
				var cc: Vector3 = pl.camera.global_position
				print("NU ojos %.2f cuenta %s caza %s fijo %.0f d %.1f ang %.2f frente %.2f libre %s prox %.1f mo %s esc %s ocup %s cam %s" % [ma.ojos, ma._cuenta_mirada(), GwMadre.C.keys()[ma.caza], ma.mira_fijo, cc.distance_to(ma.cara()), (-pl.camera.global_basis.z).angle_to(ma.cara() - cc), ma.global_basis.z.dot((cc - ma.cara()).normalized()), ma._libre(cc, ma.cara()), ma.t_proxima, ma._mo, gw.historia.escondido, re.ocupado(), pl.camera.current])
			if dir != "" and hasta == 0.0 and ma.ojos > 0.12:
				hasta = 0.1
				await foto("ojos_a")
			if dir != "" and hasta == 0.1 and ma.ojos > 0.8:
				hasta = 1.0
				await foto("ojos_b")
		dice(ma._t_fija > 0.0 and ma.caza == GwMadre.C.VIENE, "se fija en él a los %.1f s y viene (%s)" % [t, GwMadre.C.keys()[ma.caza]])
		var d0 := ma.global_position.distance_to(pl.global_position)
		for i in 40:
			mira(ma.global_position)
			await get_tree().process_frame
		if dir != "":
			await foto("ojos_c")
		dice(ma._corre, "corre: de %.1f a %.1f m en 0,7 s" % [d0, ma.global_position.distance_to(pl.global_position)])
		gw.prueba_viva = false
		ma.calmar(500.0)
		ma.remove_meta("mirada")
		gw.interior.corriente = true
		gw.interior.aplicar_estado()

func _n_vecinos() -> void:
	pass
