extends "res://tests/gw_relato.gd"
## Los momentos de la madre dentro de la partida, viviendo en la casa: MO_SOLO=rendija,ventana,asoma,cama,techo,espalda,borde RE_FOTOS=carpeta.
var ma: GwMadre
func _toca(id: String) -> bool:
	var so := OS.get_environment("MO_SOLO")
	return so == "" or id in so.split(",")

func _pon2(p: Vector3, m: Vector3, n := 30) -> void:
	pl.global_position = p
	pl.velocity = Vector3.ZERO
	for i in n:
		mira(m)
		await get_tree().process_frame

func _sigue(seg: float, ella := false) -> void:
	var t := 0.0
	while t < seg:
		if ella:
			mira(ma.model.global_position + Vector3(0, 1.3 if ma.caza != GwMadre.C.TECHO else -0.2, 0))
		await get_tree().process_frame
		t += 1.0 / 60.0

func _parte1() -> void:
	ma = gw.madre
	await _prepara()
	gw.damian.set_physics_process(false)
	gw.damian.visible = false
	gw.damian.global_position = Vector3(9.0, -2.57, -7.6)
	gw.damian.set_meta("no_ve", true)
	pa.explorar = false
	if _toca("rendija"):
		carga(GwRelato.F.CASA, {"nora": true, "hoja": true})
		re.recolocar()
		await _pon2(Vector3(-1.2, 4.45, 3.2), Vector3(-4, 5.7, 5.5), 60)
		var ok := await espera(func():
			mira(Vector3(-4, 5.7, 5.4))
			return int(ma._mo.get("h", 0)) == 2, 16.0)
		dice(ok, "la puerta se abre un palmo")
		await _sigue(1.2)
		await foto("rendija_1")
		await _pon2(Vector3(-2.6, 4.45, 4.6), Vector3(-4.2, 6.0, 4.95), 60)
		await foto("rendija_2")
		dice(await espera(func(): return ma._mo.is_empty(), 6.0) and not gw.puertas.por_id(GwMadre.PUERTA_M)["abierta"], "y se cierra de golpe")
		dice(int(ma._cuenta.get("rendija", 0)) == 1, "solo una vez")
	if _toca("ventana"):
		carga(GwRelato.F.BOSQUE, {"nora": true, "hoja": true})
		re.recolocar()
		for q in [Vector3(-24, 0.1, 8.0), Vector3(-9.0, 0.1, 24.0)]:
			ma._cuenta.erase("ventana")
			await _pon2(q, Vector3(-12, 5.8, 7.0), 30)
			var ok := await espera(func(): return int(ma._mo.get("h", 0)) == 1, 14.0)
			dice(ok, "se pone en la ventana (%s)" % [ma.global_position])
			if ok:
				await _sigue(2.6, true)
				await foto("ventana")
				dice(await espera(func(): mira(ma.global_position + Vector3(0, 1.4, 0)); return ma._mo.is_empty(), 9.0) and int(ma._cuenta.get("ventana", 0)) == 1, "te mira y se apaga la vela")
	carga(GwRelato.F.INES, {"nora": true, "hoja": true, "abel": true})
	pa.recuerda = true
	re.recolocar()
	var sitios := {"asoma": [Vector3(-9.0, 0.85, 5.0), Vector3(9.0, 0.85, 4.0), Vector3(-10.0, 0.85, -5.0), Vector3(-0.5, 0.85, 3.0), Vector3(0.0, 4.45, 0.5)], "cama": [Vector3(8.9, 4.45, 3.4)],
		"techo": [Vector3(-0.5, 0.85, 6.0), Vector3(-9.0, 0.85, 6.0), Vector3(-11.0, 0.85, -2.5), Vector3(-3.0, 4.45, 3.0), Vector3(9.0, 0.85, 7.0)], "espalda": [Vector3(-0.5, 0.85, 6.0), Vector3(8.0, 4.45, 0.5), Vector3(-9, 0.85, 5)], "nada": [Vector3(-0.5, 0.85, 6.0)]}
	for n in ["asoma", "cama", "techo", "espalda", "nada"]:
		if not _toca(n):
			continue
		var hecho := false
		if n == "asoma":
			for x in gw.puertas.puertas:
				if not x["abierta"] and (x["cerrojo"] as Dictionary).is_empty() and String(x["k"]) == "puerta":
					gw.puertas._poner(x, 1.5 * (1.0 if x["id"].length() % 2 == 0 else -1.0))
					x["abierta"] = true
		for q in sitios[n]:
			for a in 4:
				ma._planta = "1"
				ma._es = {}
				ma.dominio = [["1", Vector2(-8.2, 4.2), Vector2(-9.6, 4.2), "mece", 60.0]]
				ma.calmar(0.0)
				ma.t_proxima = 0.0
				ma._t_cita = 0.0
				ma.global_position = Vector3(-8.2, 4.4, 4.2)
				ma._cuenta["asoma"] = 0 if n == "asoma" else 1
				ma._ult_t = -999.0
				ma.forzado = "" if n in ["asoma", "nada"] else n
				if n == "nada":
					ma._ult_t = ma._reloj
				pa.salud = 100.0
				await _pon2(q, q + Vector3(0, 1.6, 5).rotated(Vector3.UP, a * TAU / 4.0), 8)
				var visto := false
				var en := await espera(func(): return ma.activa or ma.caza in [GwMadre.C.CAMA, GwMadre.C.TECHO, GwMadre.C.ESPALDA, GwMadre.C.VIENE], 7.0)
				if not en:
					print("RE   %s en %s: caza %s · cita %.1f · prox %.1f · preso %s · esc %s · guarda %s · gesto %s · pantalla %s · donde %s · busco %s t %.1f · dam %s" % [n, q, GwMadre.C.keys()[ma.caza], ma._t_cita, ma.t_proxima, pa.preso, gw.historia.escondido.size(), re.no_guarda, re.gesto.abierto, ma._en_pantalla(), gw._donde(pl.global_position), ma._busco, ma.t_caza, gw.damian.global_position])
				if not en or n == "asoma" and not ma.activa:
					continue
				hecho = true
				var pantalla: bool = ma._en_pantalla() and n != "asoma" and n != "cama"
				dice(not pantalla, "%s: nadie la ve llegar (%s, Evan en %s)" % [n, ma.global_position.snapped(Vector3.ONE * 0.1), q])
				if n == "asoma":
					await _sigue(3.6, true)
					await foto(n)
				elif n == "espalda":
					await _pon2(ma.global_position - ma.global_basis.z * 4.6 + Vector3(0, 0.05, 0), ma.global_position + Vector3(0, 1.3, 0), 10)
					await foto("espalda_1")
					await _pon2(ma.global_position - ma.global_basis.z * 3.4 + Vector3(0, 0.05, 0), ma.global_position + Vector3(0, 1.3, 0), 2)
					await _sigue(1.4, true)
					await foto("espalda_2")
				else:
					for k in 5:
						await _sigue(1.1, true)
						if pa.matando or pa.preso:
							break
						await foto("%s_%d" % [n, k])
				break
			if hecho:
				break
		dice(hecho, "%s: pasa" % n)
		await espera(func(): return not pa.matando and not pa.preso, 8.0)
		pa._negro.color.a = 0.0
		pl.frozen = false
		gw.player.camera.current = true
