extends "res://tests/gw_botones.gd"
## Los escondites y agacharse: que se quepa, que se vea la sala, y que lo que haces dentro decida. GU=lista,entra,cama,armario,sombra
func _quiere(n: String) -> bool:
	var s := OS.get_environment("GU")
	return s == "" or n in s.split(",")
func _suelta() -> void:
	var dm: GwDamian = gw.damian
	pa.preso = false
	pa.salud = 100.0
	pa.sangrando = false
	pa._inv = 0.0
	dm._t_revisa = 0.0
	dm._saca = false
	dm.vio_esconderse = false
	dm._cur = ""
	if not gw.historia.escondido.is_empty():
		gw.historia.salir()
	pl.move_override = Vector2.ZERO
func _revisa(e: Dictionary, desde: Vector3) -> void:
	var dm: GwDamian = gw.damian
	dm.vivir(3)
	dm.planta = dm.planta_p(e["pos"])
	dm.global_position = desde
	dm.tarea = {}
	dm._t_revisa = 0.0
	dm._poner(GwDamian.S.REVISA)
func _parte1() -> void:
	await _prepara()
	pa.explorar = false
	pa.prueba = false
	pa.dif = 1
	pa._guia = -1
	var dm: GwDamian = gw.damian
	var h: GwHistoria = gw.historia
	var g: GwGuaridas = pa.guaridas
	gw.madre.set_meta("foto", true)
	carga(GwRelato.F.LLAVE, {})
	pl.frozen = false
	await _s(0.5)
	if _quiere("lista"):
		var sp := gw.get_world_3d().direct_space_state
		for e: Dictionary in h.escondites:
			if e["ext"]:
				continue
			var frente: Vector3 = e.get("frente", Vector3.INF)
			var ok := false
			var p: Vector3 = e["pos"]
			for i in 16:
				var q := p + Vector3(cos(i * TAU / 16), 0, sin(i * TAU / 16)) * 1.45 if frente == Vector3.INF else frente
				var r := dm.camino.ruta(dm.planta_p(p), dm.camino.cerca(dm.planta_p(p), q) if dm.camino.has_method("cerca") else q, q)
				if sp.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 1.4, 0), Vector3(p.x, q.y + 1.4, p.z), GwOido.CAPA)).is_empty() and r.size() > 0:
					ok = true
					break
			print("GU %s · %s · %s %s %s" % [e["t"], e["s"], p.snapped(Vector3.ONE * 0.1), e["tipo"] + (" ojos a %.2f" % e["ojo"] if e.has("ojo") else ""), "" if ok else "SIN SITIO DELANTE"])
			if dir != "":
				var q := frente if frente != Vector3.INF else p + (Vector3(0, 0, 1.5) if g._caja(e)["hx"] > g._caja(e)["hz"] else Vector3(1.5, 0, 0))
				pl.global_position = Vector3(q.x, p.y + 0.05, q.z)
				pa._guia = -1
				if pa._lbl_guia:
					pa._lbl_guia.modulate.a = 0.0
				h.esconderse(e)
				await _s(0.4)
				await foto(("%s_%s" % [e["t"], e["s"]]).replace(" ", "_"))
				h.salir()
	var mesa := {}
	var cama := {}
	var arm := {}
	for e in h.escondites:
		if e["t"] == "Bajo la mesa" and e["s"] == "Cocina": mesa = e
		if String(e["tipo"]) == "cama" and e["s"] in ["dormitorio", "Dormitorio"]: cama = e
		if e["t"] == "Armario" and String(e["s"]).begins_with("Vestíbulo"): arm = e
	if _quiere("entra"):
		dm.set_meta("no_ve", true)
		dm.global_position = Vector3(0, 7.95, 0)
		pl.crouching = false
		var c: Dictionary = mesa["caja"]
		pl.global_position = (mesa["pos"] as Vector3) + (c["x"] as Vector3) * (float(c["hx"]) + 0.9) + Vector3(0, 0.05, 0)
		mira((mesa["pos"] as Vector3) + Vector3(0, 0.6, 0))
		await _s(0.4)
		dice((gw.touch._labels["agachar"] as Label).text == "METERSE DEBAJO", "delante de la mesa el botón dice %s" % (gw.touch._labels["agachar"] as Label).text)
		await foto("boton_mesa")
		await _pulsa("agachar")
		await _s(0.6)
		dice(not h.escondido.is_empty() and h.escondido["tipo"] == "cama", "AGACHAR le mete debajo")
		var a := pl.global_position
		pl.move_override = Vector2(0.9, 0)
		await _s(1.0)
		pl.move_override = Vector2.ZERO
		dice(pl.global_position.distance_to(a) > 0.2, "debajo se arrastra (%.2f m)" % pl.global_position.distance_to(a))
		await _pulsa("usar")
		await _s(0.5)
		dice(h.escondido.is_empty(), "y sale")
		dm.remove_meta("no_ve")
	dm.remove_meta("no_ve")
	if _quiere("cama"):
		for caso in ["apartado", "quieto"]:
			_suelta()
			var c: Dictionary = cama["caja"]
			var eje: Vector3 = c["x"] if float(c["hx"]) < float(c["hz"]) else c["z"]
			var lado := eje
			for s: float in [1.0, -1.0]:
				if dm.camino.recto(dm.planta_p(cama["pos"]), Vector2((cama["pos"] + eje * s * 1.5).x, (cama["pos"] + eje * s * 1.5).z), Vector2((cama["pos"] + eje * s * 1.6).x, (cama["pos"] + eje * s * 1.6).z)):
					lado = eje * s
			pl.global_position = (cama["pos"] as Vector3) + lado * 1.4 + Vector3(0, 0.05, 0)
			h.esconderse(cama)
			pa.salud = 100.0
			_revisa(cama, (cama["pos"] as Vector3) + lado * 1.6)
			await espera(func(): return dm._cur == "agacha", 6.0)
			dice(dm._cur == "agacha", "%s: se agacha a mirar" % caso)
			if caso == "apartado":
				var t := 0.0
				while t < 2.4:
					var v: Vector3 = pl.global_basis.inverse() * (-lado)
					pl.move_override = Vector2(v.x, v.z)
					await get_tree().process_frame
					t += 1.0 / 60.0
				pl.move_override = Vector2.ZERO
			else:
				await _s(2.4)
			await foto("mira_" + caso)
			await _s(4.0)
			if caso == "quieto":
				dice(pa.salud < 100.0 or pa.preso or dm.estado in [GwDamian.S.GOLPE, GwDamian.S.PERSIGUE], "si no te apartas, te saca (salud %.0f, %s)" % [pa.salud, GwDamian.S.keys()[dm.estado]])
			else:
				dice(pa.salud >= 97.0 and not h.escondido.is_empty() and dm.estado != GwDamian.S.REVISA, "apartado, se va sin verte (salud %.0f, %s)" % [pa.salud, GwDamian.S.keys()[dm.estado]])
			await _s(2.0)
	if _quiere("armario"):
		for caso in ["quieto", "moviendo"]:
			_suelta()
			await _s(1.0)
			dm._tirones = 5
			pl.global_position = arm["frente"] + Vector3(0, 0.05, 0)
			h.esconderse(arm)
			dm._rng.seed = 11
			_revisa(arm, (arm["pos"] as Vector3) + ((arm["frente"] as Vector3) - (arm["pos"] as Vector3)).normalized() * 1.25)
			await espera(func(): return dm._t_revisa > 0.0, 5.0)
			dice(pa.conteniendo, "%s: se le corta el aliento solo" % caso)
			await _s(0.5)
			await foto("arm_" + caso)
			var oido := false
			var t := 0.0
			while t < 5.5 and dm.estado == GwDamian.S.REVISA and not pa.aguanta.activo:
				if caso == "moviendo":
					pl._turn(Vector2(0.02 if fmod(t, 0.8) < 0.4 else -0.02, 0.0))
				oido = oido or g.ruido >= 1.0
				await get_tree().process_frame
				t += 1.0 / 60.0
			if caso == "quieto":
				dice(not oido, "quieto no se le oye (%s%s)" % [GwDamian.S.keys()[dm.estado], ", tira de la puerta" if pa.aguanta.activo else ""])
			else:
				dice(oido or pa.aguanta.activo or dm.estado != GwDamian.S.REVISA, "moviéndose, le oye (ruido %.2f, %s%s)" % [g.ruido, GwDamian.S.keys()[dm.estado], ", tira de la puerta" if pa.aguanta.activo else ""])
			if pa.aguanta.activo:
				pa.aguanta.auto = 1.0
				await espera(func(): return not pa.aguanta.activo, 25.0)
				pa.aguanta.auto = -1.0
			await _s(1.5)
	if _quiere("luces"):
		var l := {}
		for e in gw.interior.luces:
			if not l.has(e.get("circ", "")) and String(e.get("circ", "")) != "" and not e.get("fundida", false):
				l[e["circ"]] = e
		for c in l.keys().slice(0, 14):
			var o: OmniLight3D = l[c]["luz"]
			pl.global_position = Vector3(o.global_position.x + 0.7, {"-2": -7.95, "-1": -2.55, "0": 0.85, "1": 4.45, "2": 7.95}[l[c]["lv"]], o.global_position.z)
			for si in [true, false]:
				gw.interior.circ_on[c] = si
				gw.interior.aplicar_estado()
				gw.flash.visible = false
				await _s(1.2)
				print("GU luz %s %s · %.2f · sombra %s" % [c, "dada" if si else "apagada", gw.interior.luz_en(pl.global_position + Vector3(0, 1.6, 0)), g.sombra])
	if _quiere("sombra"):
		dm.remove_meta("no_ve")
		_suelta()
		await _s(0.5)
		dm.vivir(3)
		dm.planta = "0"
		dm.set_physics_process(false)
		dm.set_process(false)
		dm._t_descanso = 0.0
		dm.tregua = 0.0
		dm._t_calma = 0.0
		dm.tarea = {}
		dm.estado = GwDamian.S.PATRULLA
		pl.global_position = Vector3(-0.5, 0.85, 4.0)
		dm.global_position = Vector3(-0.5, 0.82, -0.2)
		dm.rotation.y = atan2(0.0, 1.0) + PI
		gw.interior.circ_on["0|Vestíbulo y escalera principal"] = false      # (ahora empieza encendida)
		gw.interior.aplicar_estado()
		mira(dm.global_position + Vector3(0, 1.5, 0))
		var son: Array = []
		for luz in [true, false]:
			for ag in [false, true]:
				gw.flash.visible = luz
				pl.crouching = ag
				await _s(0.9)
				dm._mirando_te = false
				dm._sosp = 0.0
				await _s(0.2)
				son.append(dm._ve_a_evan())
				print("GU linterna %s agachado %s · le ve %s · sombra %s · ojo %d · luz %.2f" % [luz, ag, dm._ve_a_evan(), g.sombra, g.ojo, gw.interior.luz_en(pl.global_position + Vector3(0, 1.6, 0))])
				await foto("ojo_%s_%s" % ["luz" if luz else "oscuro", "agachado" if ag else "de_pie"])
		dice(son[0] and not son[3], "de pie con la linterna le ve; agachado y a oscuras, no")
		dm.set_physics_process(true)
		dm.set_process(true)
