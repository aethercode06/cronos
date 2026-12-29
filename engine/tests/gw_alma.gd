extends "res://tests/gw_relato.gd"
## Los recuerdos, las preguntas del diario, el anillo, los tres toques, la máscara de su padre y las físicas de la casa. AL_SOLO=recuerdos,preguntas,…
func _toca_dedo(p: Vector2) -> void:
	var q := get_viewport().get_final_transform() * p
	for b in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = q
		e.pressed = b
		Input.parse_input_event(e)
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		m.position = q
		m.pressed = b
		Input.parse_input_event(m)
		await get_tree().process_frame
		await get_tree().process_frame

func _parte1() -> void:
	await _prepara()
	pa.explorar = false
	pa.dif = 1
	var F := GwRelato.F
	var solo := OS.get_environment("AL_SOLO").split(",", false)
	var va := func(n: String) -> bool: return solo.is_empty() or n in solo
	var al: GwAlma = re.alma
	gw.damian.set_meta("no_ve", true)
	gw.madre.set_meta("foto", true)
	if va.call("recuerdos"):
		carga(F.INES, {"nora": true, "hoja": true, "abel": true, "golpe": true})
		await espera(func(): return al._n.size() + al._sin.size() >= GwAlma.COSAS.size(), 40.0)
		dice(al._sin.is_empty(), "todos los recuerdos tienen sitio %s" % [al._sin.keys()])
		for id in al._n:
			var p: Vector3 = al._n[id]["p"]
			var sa: String = gw._donde(p)
			dice(sa.begins_with(String(GwAlma.COSAS[id][2])), "%s está en %s (%s) %s" % [id, GwAlma.COSAS[id][2], sa, p.snapped(Vector3.ONE * 0.01)])
			al.usar({"id": "alma_" + id, "p": p})
			await espera(func(): return false, 0.3)
			dice(al.visto(id), "  se mira")
			if gw.historia.panel.visible:
				gw.historia.cerrar_nota() if gw.historia.has_method("cerrar_nota") else gw.historia.panel.hide()
		print("AL recuerdos ", al.todos())
	if va.call("preguntas"):
		carga(F.CASA, {"nora": true, "hoja": true})
		var pr: GwPreguntas = re.preguntas
		pr.aplicar({})
		for k in ["al_carta", "al_libreta", "mesa_sitios", "golpe", "clara", "al_espejo", "al_dibujo", "carne", "olla", "al_informe", "al_medidas", "costumbre", "contesto"]:
			re.hechos[k] = true
		for k in ["registros del sello", "mora4", "diario de la madre"]:
			if not k in gw.historia.leidas:
				gw.historia.leidas.append(k)
		pa.prueba = false
		pa.diario._boton.visible = true
		await espera(func(): return false, 0.3)
		pa.diario.preg = "toques"
		pa.diario.abrir()
		pa.diario.mostrar("preguntas")
		for i in 12:
			await get_tree().process_frame
		await foto("preguntas")
		for id in GwPreguntas.LISTA:
			if pr.sabe(id) or not id in pr.abiertas():
				continue
			dice(pr.puede(id), "«%s»: %d pruebas" % [GwPreguntas.LISTA[id][0], pr.pruebas(id).size()])
			if id == "carta":
				pa.diario.preg = id
				pa.diario.mostrar("preguntas")
				for i in 12:
					await get_tree().process_frame
				var bs := pa.diario._cuerpo.find_children("*", "Button", true, false).filter(func(b): return (b as Button).text == GwPreguntas.LISTA[id][3][int(GwPreguntas.LISTA[id][4])])
				dice(not bs.is_empty(), "la respuesta está en la página")
				if not bs.is_empty():
					await _toca_dedo((bs[0] as Button).get_global_rect().get_center())
					for i in 6:
						await get_tree().process_frame
				dice(pr.sabe(id), "se contesta con el dedo")
				await foto("contestada")
				continue
			dice(not pr.contesta(id, (int(GwPreguntas.LISTA[id][4]) + 1) % 3) and pr.espera(id) > 0.0, "  si se falla, hay que pensarlo")
			dice(pr.contesta(id, int(GwPreguntas.LISTA[id][4])), "  la buena")
		pa.diario.mostrar("ellos")
		for i in 12:
			await get_tree().process_frame
		await foto("ellos")
		pa.diario.cerrar()
		pa.prueba = true
		var e: Dictionary = pr.estado()
		pr.aplicar(e)
		dice(pr.sabe("carta"), "se guarda lo contestado")
	if va.call("anillo"):
		carga(F.VUELTA, {"nora": true, "hoja": true, "mochila_nora": true})
		re.hechos.erase("valor")
		re.mis.hecho_["anillo"] = [false, false]
		re.mis._saltadas.erase("anillo")
		dedo = PruebaDedo.new()
		add_child(dedo)
		dedo.g = re.gesto
		await mision("anillo")
		dice(re.hechos.has("valor") and not "anillo de Tomás" in gw.historia.llevo, "Nora lo lleva puesto")
	if va.call("toques"):
		carga(F.LLAVE, {})
		for k in ["costumbre", "contesto"]:
			re.hechos.erase(k)
		pa.prueba = true
		re.tiene_radio = true
		gw.damian.estado = GwDamian.S.PATRULLA
		pl.global_position = Vector3(9.0, 0.85, 1.6)
		for k in ["costumbre", "contesto"]:
			re._t_radio = 0.1
			dice(await espera(func(): return re.hechos.has(k), 5.0), "la radio: %s" % k)
			await espera(func(): return false, 1.0)
		carga(F.PREPARA, {"apartada": true})
		pl.global_position = re.parte6.ines.global_position + Vector3(0.9, 0.1, 0.4)
		await espera(func(): return false, 0.6)
		dice(al.puntos().any(func(x): return x["id"] == "alma_mano"), "tiene algo en la mano")
		al.usar({"id": "alma_mano", "p": re.parte6.ines.global_position})
		gw.historia.panel.hide()
		pl.global_position = GwSeis.C + Vector3(1.3, 0.1, 1.3)
		await espera(func(): return false, 0.4)
		dice(al.puntos().any(func(x): return x["id"] == "alma_contesta"), "se puede contestar")
		al._contesta()
		await espera(func(): return false, 0.8)
		re.gesto.golpe()
		dice(await espera(func(): return re.hechos.has("contestado"), 4.0), "un golpe en la piedra")
		await espera(func(): return false, 16.0)
	if va.call("mascara"):
		carga(F.CORTAR, {"tomas": true})
		re.hechos["mascara"] = 1
		var dm: GwDamian = gw.damian
		dm.remove_meta("no_ve")
		dm.global_position = Vector3(-0.5, 0.82, -2.0)
		dm.planta = "0"
		pl.global_position = Vector3(-0.5, 0.85, 4.5)
		dm._poner(GwDamian.S.PATRULLA)
		dm._poner(GwDamian.S.PERSIGUE)
		dm.visto = pl.global_position
		var d0 := dm.global_position
		dice(int(re.hechos["mascara"]) == 2 and dm._t_desc > 4.0, "duda al ver la cara de su padre (%.1f s)" % dm._t_desc)
		await espera(func(): return false, 3.0)
		dice(dm.global_position.distance_to(d0) < 0.3, "y no se mueve")
		await foto("mascara")
		dice(await espera(func(): return dm.global_position.distance_to(d0) > 0.8, 9.0), "luego, a por ti")
	if va.call("fisica"):
		carga(F.LLAVE, {})
		var fi: GwFisica = gw.fisica
		pa.jugando = true
		var arriba := fi.cuerpos.filter(func(c): return is_instance_valid(c) and (c as RigidBody3D).mass < 4.0 and (c as RigidBody3D).global_position.y > 1.35 and (c as RigidBody3D).global_position.y < 2.2)
		print("AL cosas sueltas: %d, encima de muebles de abajo: %d, cuadros: %d" % [fi.cuerpos.size(), arriba.size(), fi._cuadros.size()])
		var c: RigidBody3D = arriba[0]
		var y0 := c.global_position.y
		pl.global_position = c.global_position + Vector3(0.9, 0, 0)
		pl.global_position.y = 0.85
		dice(fi.tiembla(c.global_position, 2.0, 0.5) > 0, "tiembla lo que hay cerca de un portazo")
		await espera(func(): return false, 2.0)
		dice(c.global_position.y > y0 - 0.15, "sin caerse (%.2f)" % (c.global_position.y - y0))
		pl.velocity = Vector3(-4.6, 0, 0)
		var cayo := false
		for x in arriba.slice(0, 8):
			var b: RigidBody3D = x
			var y1 := b.global_position.y
			pl.global_position = b.global_position + Vector3(0, 0, 0.75)
			pl.global_position.y = 0.85
			pl.rotation.y = PI / 2
			for l in [-1.0, 1.0]:
				pl.velocity = Vector3(-4.6, 0, 0)
				fi._roza(l)
			await espera(func(): return false, 1.4)
			cayo = cayo or b.global_position.y < y1 - 0.3
		dice(cayo, "corriendo pegado a un mueble, algo se cae")
		var n: Node3D = fi._cuadros[0]
		var q := n.global_position
		pl.global_position = q + Vector3(0.5, -1.3, 0.5)
		fi._t_cuadro = 0.0
		dice(fi.descuelga(q - Vector3(0, 1.4, 0), 1.0), "un cuadro se suelta")
		await espera(func(): return false, 2.5)
		dice(n.global_position.y < q.y - 0.5, "y llega al suelo (%.2f)" % (n.global_position.y - q.y))
		var de := (fi.cuerpos[0] as RigidBody3D).global_position
		fi.trueno()
		var malos := 0
		await espera(func(): return false, 4.0)
		for b in fi.cuerpos:
			if is_instance_valid(b) and ((b as RigidBody3D).global_position.y < -12.0 or (b as RigidBody3D).linear_velocity.length() > 4.0):
				malos += 1
		dice(malos == 0, "nada sale volando ni atraviesa el suelo")
