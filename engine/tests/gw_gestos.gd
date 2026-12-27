extends "res://tests/gw_nuevo.gd"
## Los gestos que Evan hace solo y las telas, los pomos y las puertas que se mueven. GE_SOLO=palmada,apoya,boca,herida,seca,tropieza,ramas,sabanas,telarana,pomo,golpe
## Con RE_FOTOS saca fotos de cada uno. Sin pantalla comprueba que salen y que devuelven el mando: «GESTOS OK».
var ge: GwGestos
func _parte1() -> void:
	await _prepara()
	var solo := OS.get_environment("GE_SOLO").split(",", false)
	ge = gw.evan.mano.gestos
	gw.evan.mano.en_prueba = true
	for q in ["palmada", "apoya", "boca", "herida", "seca", "tropieza", "ramas", "sabanas", "telarana", "pomo", "golpe", "libres", "empuja", "oido"]:
		if solo.is_empty() or q in solo:
			carga(int(GwRelato.F.POZO), {"nora": true, "hoja": true})
			re.recolocar()
			gw.damian.visible = false
			gw.madre.visible = false
			gw.flash.visible = true
			pl.frozen = false
			pl.set_look(pl._yaw, 0.0)
			gw.evan._miedo = 0.0
			for k in ["_t_palmada", "_t_aparta", "_t_apoya", "_t_trop", "_t_seca"]:
				ge.set(k, 0.0)
			await call("_g_" + q)
			ge.forzar = ""
			pl.move_override = Vector2.ZERO
			await _corre(2.0)
	print("GESTOS %s" % ("OK" if mal == 0 else "MAL %d" % mal))
	get_tree().quit()

func _tras(n: String, ts: Array) -> void:
	var a: AnimationPlayer = gw.evan.mano.ev.anim_d
	for i in ts.size():
		await espera(func(): return a.current_animation != n or a.current_animation_position >= float(ts[i]), 6.0)
		await foto("%s_%d" % [n, i])

func _porque() -> String:
	var m: GwManos = gw.evan.mano
	return "activas %s vis %s cam %s frozen %s gesto %s sosten %s trop %.1f preso %s diario %s ocupado %s aparte %s camara %s mirando %s acoso %.1f" % [m.activas(), m.raiz.visible, pl.camera.current, pl.frozen, m.ev.gesto, m.ev.sosten, ge._trop, pa.preso, pa.diario.visible, re.ocupado(), pa.aparte(), pa.camara.abierta, pa.bloqueos.mirando, ge._acoso()]

func _sale(n: String, seg := 4.0) -> bool:
	var ok := await espera(func(): return int(ge.hechos.get(n, 0)) > 0, seg)
	dice(ok, "sale «%s»" % n)
	if not ok:
		print("GE no sale: ", _porque())
	return ok

func _g_palmada() -> void:
	await pon(Vector3(-0.5, 0.8, 1.5))
	pl.set_look(0.3, -0.05)
	gw.falla_linterna = 3.4
	if await _sale("palmada"):
		await _tras("palmada", [0.38, 0.52, 0.93])
		await _corre(0.5)
		dice(gw.falla_linterna <= 0.13, "al tercer golpe vuelve la luz (%.2f)" % gw.falla_linterna)

func _g_apoya() -> void:
	# junto a la pared del pasillo de arriba, y en el marco de una puerta
	var n := 0
	for q in [[Vector3(-3.35, 4.42, 0.6), PI * 0.5 + 0.35], [Vector3(-3.35, 4.42, 2.6), PI * 0.5 + 0.6], [Vector3(-3.35, 4.42, -1.0), PI * 0.5 + 0.1], [Vector3(-3.4, 4.42, 4.75), PI * 0.5 + 0.3]]:
		ge.hechos.erase("apoya")
		ge._t_apoya = 0.0
		await pon(q[0])
		pl.set_look(q[1], -0.06)
		pl.stamina = 0.5
		ge.forzar = "apoya"
		await espera(func(): return ge.apoyado, 3.0)
		if ge.apoyado:
			n += 1
			await espera(func(): return float(ge._pared.get("k", 0.0)) >= 1.0, 3.0)
			await _corre(0.2)
			var ev: GwEvanBrazos = gw.evan.mano.ev
			var sk := ev.esqueleto
			# (fuera del ajuste, los huesos vuelven a su sitio: se leen justo cuando acaba)
			var xs := {}
			var lee := func():
				for b in ["Index3", "Middle3", "Ring3", "Pinky3", "Index1", "Pinky1"]:
					xs[b] = snappedf(((sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_RightHand" + b)).origin) - (ge._pared["p"] as Vector3)).dot(ge._pared["n"]) * 100.0, 0.1)
			sk.skeleton_updated.connect(lee, CONNECT_ONE_SHOT)
			await get_tree().process_frame
			await get_tree().process_frame
			print("GE cm de cada dedo a la pared: ", xs)
			dice(xs.values().min() > 1.6 and xs.values().min() < 4.0 and absf(float(xs["Index3"]) - float(xs["Pinky3"])) < 1.2, "la palma, plana en la pared")
			await foto("apoya_%d" % n)
			pl.move_override = Vector2(0, -1)
			await _corre(0.5)
			dice(not ge.apoyado, "al andar la suelta")
			pl.move_override = Vector2.ZERO
			await _corre(0.6)
	dice(n > 0, "se apoya en %d de 4 sitios" % n)

func _g_boca() -> void:
	var e := _escondite("armario")
	await _metete(e)
	await _corre(1.0)
	gw.damian.visible = true
	gw.damian.global_position = pl.global_position + Vector3(0, 0, 2.5)      # con él cerca se tapa la boca solo
	await _corre(1.0)
	dice(ge.tapando and gw.evan.mano.raiz.visible, "la mano en la boca")
	await foto("boca")
	gw.damian.global_position = pl.global_position + Vector3(0, 0, 14.0)
	await _corre(0.6)
	dice(not ge.tapando, "la quita")
	gw.historia.salir()
	await _corre(0.4)

func _g_herida() -> void:
	await pon(Vector3(-0.5, 0.8, 1.5))
	pl.set_look(0.3, -0.12)
	ge._herida = false
	pa.sangrando = true
	if await _sale("mira_mano", 8.0):
		await _tras("mira_mano", [1.2, 1.6, 2.3, 2.7])
	pa.sangrando = false

func _g_seca() -> void:
	await pon(Vector3(6.0, 0.02, 24.0))
	ge._mojado = 1.0
	if await _sale("seca"):
		await _tras("seca", [0.38, 0.5, 0.66, 0.9])

func _g_tropieza() -> void:
	await pon(Vector3(-30.2, 0.02, 71.2))
	pl.set_look(2.74, 0.0)
	pl.move_override = Vector2(0, -1)
	pl.run_override = true
	await _corre(0.8)
	ge.forzar = "tropieza"
	if await _sale("tropieza"):
		var y0 := pl.camera.global_position.y
		await _tras("tropieza", [0.2, 0.5, 0.85, 1.2])
		await _corre(1.6)
		dice(ge._trop < 0.0 and not pl.pies_quietos and pl.caida == 0.0 and absf(pl.camera.global_position.y - y0) < 0.35, "se levanta y sigue corriendo (%.2f → %.2f)" % [y0, pl.camera.global_position.y])
	pl.run_override = false

func _g_ramas() -> void:
	var g: Dictionary = gw.bosque._grupos.get("arbusto_1_0", {}) if gw.bosque else {}
	if g.is_empty():
		print("GE sin arbustos")
		return
	var q: Vector2 = g.pos[20]
	await pon(Vector3(q.x + 1.7, 0.02, q.y))
	pl.set_look(PI * 0.5, 0.0)
	pl.move_override = Vector2(0, -1)
	if await _sale("aparta", 3.0):
		await _tras("aparta", [0.3, 0.55])
	ge.hechos.erase("aparta")

func _g_sabanas() -> void:
	ge.hechos.erase("aparta")
	await pon(Vector3(10.2, 0.82, -9.75))
	pl.set_look(0.0, 0.0)
	await _corre(0.3)
	await foto("sabana_0")
	pl.move_override = Vector2(0, -0.7)
	var ok := await _sale("aparta", 3.0)
	if ok:
		await _tras("aparta", [0.3, 0.45, 0.6, 0.9])
	await _corre(0.7)
	pl.move_override = Vector2.ZERO
	pl.set_look(PI, 0.0)
	await _corre(0.15)
	await foto("sabana_1")
	var mx := 0.0
	for t in gw.telas.telas:
		mx = maxf(mx, absf(float(t["emp"])) + (t["pen"] as Vector2).length())
	dice(mx > 0.02 and pl.global_position.z < -11.0, "atraviesa la sábana y se queda balanceando (%.2f m; z %.1f)" % [mx, pl.global_position.z])
	ge.hechos.erase("aparta")

func _g_telarana() -> void:
	print("GE telarañas: %d · %s" % [gw.telas.webs.size(), gw.telas.webs.map(func(w): return (w["c"] as Vector3).snapped(Vector3.ONE * 0.1))])
	dice(gw.telas.webs.size() > 2, "hay telarañas en los túneles")
	for w in gw.telas.webs.slice(0, 1 if dir == "" else 2):
		ge.hechos.erase("aparta")
		ge._t_aparta = 0.0
		var c: Vector3 = w["c"]
		var p := c - (w["nor"] as Vector3) * 1.9
		await pon(Vector3(p.x, c.y - float(w["h"]) * 0.62 + 0.05, p.z))
		pl.set_look(atan2(-(w["nor"] as Vector3).x, -(w["nor"] as Vector3).z), 0.0)
		await _corre(0.3)
		await foto("telarana_a")
		pl.move_override = Vector2(0, -0.7)
		await _sale("aparta", 3.0)
		await _tras("aparta", [0.35, 0.6])
		await _corre(0.8)
		pl.move_override = Vector2.ZERO
		dice(w["yendo"], "se rompe al pasar")

func _g_pomo() -> void:
	var d: Dictionary = gw.puertas.por_id("2:8:4")
	d.erase("libre")
	var c: Vector3 = gw.puertas.centro(d)
	await pon(c + Vector3(-1.0, -1.1, 0.15) if gw.puertas.sala_jugador(d, c + Vector3(-1, 0, 0)) != "Habitación cerrada" else c + Vector3(1.0, -1.1, 0.15))
	mira(gw.puertas.centro(d))
	await _corre(0.3)
	var giro := 0.0
	gw.puertas._no_cede(d)
	for i in 70:
		await get_tree().process_frame
		giro = maxf(giro, absf((d["pomo_n"] as Node3D).rotation.z))
		if i == 34:
			await foto("pomo_a")
	dice(giro > 0.3, "el pomo gira %.0f° y no abre" % rad_to_deg(giro))
	dice(not d["abierta"], "sigue cerrada")
	var d2: Dictionary = gw.puertas.por_id("0:-5.5:2")
	if d2["abierta"]:
		gw.puertas.abrir(d2, false)
		await _corre(1.0)
	c = gw.puertas.centro(d2)
	await pon(c + Vector3(-1.0, -1.1, 0.1))
	mira(c)
	await _corre(0.3)
	giro = 0.0
	gw.puertas.usar({"d": d2}, pl.global_position)
	for i in 60:
		await get_tree().process_frame
		giro = maxf(giro, absf((d2["pomo_n"] as Node3D).rotation.z))
		if i == 26:
			await foto("pomo_b")
	dice(giro > 0.4 and d2["abierta"], "al abrir gira %.0f° y abre" % rad_to_deg(giro))

func _g_golpe() -> void:
	var d: Dictionary = gw.puertas.por_id("0:-5.5:2")
	gw.puertas.abrir(d, false)
	await _corre(1.0)
	var piv: Node3D = d["nodos"][0]["piv"]
	var b := piv.basis
	gw.puertas.tiembla(d, 1.0)
	var mx := 0.0
	for i in 24:
		await get_tree().process_frame
		mx = maxf(mx, b.get_rotation_quaternion().angle_to(piv.basis.get_rotation_quaternion()))
		if i == 14:
			await foto("golpe")
	dice(mx > 0.015 and b.is_equal_approx(piv.basis), "tiembla %.1f° y queda en su sitio" % rad_to_deg(mx))
	gw.puertas.abrir(d, true, pl.global_position, 0.0, true)
	await _corre(1.6)
	dice(absf(wrapf(piv.basis.get_euler().y - (d["nodos"][0]["base"] as Basis).get_euler().y, -PI, PI)) > 1.3, "de una patada queda abierta")

func _g_libres() -> void:
	await pon(Vector3(-0.5, 0.8, 1.5))
	pl.set_look(0.3, -0.05)
	gw.flash.visible = false
	await _corre(1.6)
	var ev: GwEvanBrazos = gw.evan.mano.ev
	dice(ev.libres and ev.anim.current_animation == "t_quieto" and ev.anim_d.current_animation == "t_quieto" and gw.evan.mano.raiz.visible and ev._guarda < 0.1, "sin linterna se ven las dos manos")
	await foto("libres_0")
	pl.move_override = Vector2(0, -1)
	await _corre(1.0)
	dice(ev.anim.current_animation == "t_anda", "y al andar")
	await foto("libres_1")
	pl.run_override = true
	await _corre(1.2)
	await foto("libres_2")
	pl.run_override = false
	pl.move_override = Vector2.ZERO
	gw.flash.visible = true
	await _corre(1.4)
	dice(not ev.libres and ev._que.get("Left", "") == "linterna" and ev._guarda < 0.1, "la vuelve a sacar")

func _g_empuja() -> void:
	var dm: GwDamian = gw.damian
	await pon(Vector3(-0.5, 0.8, 1.5))
	pl.set_look(PI, 0.0)
	dm.vivir(3)
	dm.visible = true
	dm.escena = false
	gw.prueba_viva = true
	dm.global_position = pl.global_position + Vector3(0, 0, 2.2)
	dm._poner(GwDamian.S.PERSIGUE)
	pa._t_empuje = 0.0
	var ok := await espera(func(): return pa._puede_empujar(dm), 3.0)
	dice(ok and gw.touch.has_method("set_visible_button"), "se puede empujar")
	var d0 := dm.global_position.distance_to(pl.global_position)
	pa.empujar()
	await _corre(0.24)
	await foto("empuja_0")
	await _corre(0.45)
	await foto("empuja_1")
	dice(dm.estado == GwDamian.S.FUERA and dm.global_position.distance_to(pl.global_position) > d0 + 0.2, "trastabilla (%s, %.1f → %.1f m)" % [GwDamian.S.keys()[dm.estado], d0, dm.global_position.distance_to(pl.global_position)])
	var t0: float = pa.tiempo
	await espera(func(): return dm.estado != GwDamian.S.FUERA, 8.0)
	dice(pa.tiempo - t0 > 1.5, "%.1f s de ventaja; después %s; el próximo empujón en %.0f s" % [pa.tiempo - t0, GwDamian.S.keys()[dm.estado], pa._t_empuje])
	gw.prueba_viva = false
	dm.visible = false

func _g_oido() -> void:
	var dm: GwDamian = gw.damian
	await pon(Vector3(-9.0, 0.8, 6.0))
	dm.vivir(3)
	dm.visible = true
	dm.escena = false
	gw.prueba_viva = true
	dm.tregua = 0.0
	dm._t_calma = 0.0
	dm._t_sordo = 0.0
	await _corre(0.2)
	dm.oir(dm.global_position + Vector3(-5, 0, 0), 7.0)
	await _corre(0.2)
	dice(dm.estado == GwDamian.S.PATRULLA and dm._t_escucha > 1.0, "un ruido suelto: se para a escuchar (%s)" % GwDamian.S.keys()[dm.estado])
	await _corre(1.6)
	dm.oir(dm.global_position + Vector3(-5, 0, 0), 7.0)
	await _corre(0.1)
	dice(dm.estado == GwDamian.S.INVESTIGA, "el segundo: va (%s)" % GwDamian.S.keys()[dm.estado])
	dm._poner(GwDamian.S.PERSIGUE)
	dm._poner(GwDamian.S.VUELVE)
	await _corre(0.3)
	dice(dm.tregua > 200.0, "tras una persecución, %.0f s de respiro; se va a «%s» en la planta %s" % [dm.tregua, dm._cita.get("que", "?"), dm._cita.get("lv", "?")])
	gw.prueba_viva = false
	dm.visible = false
