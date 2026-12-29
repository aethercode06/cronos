extends "res://tests/gw_relato.gd"
## Fotos de todo lo que se lee: portada, dificultad, ajustes, pausa, papeles, diario y la pantalla de juego. RE_FOTOS=carpeta ME=portada,ajustes…
func _quiere(n: String) -> bool:
	var s := OS.get_environment("ME")
	return s == "" or n in s.split(",")
func _para(t := 0.5) -> void:
	await get_tree().create_timer(t, true).timeout

func _parte1() -> void:
	if OS.get_environment("ME_2D") != "":          # solo lo escrito, sin la casa detrás: cabe en la memoria de aquí
		get_viewport().disable_3d = true
	await _prepara()
	pa.explorar = false
	pa.dif = 1
	gw.damian.set_meta("no_ve", true)
	gw.madre.set_meta("foto", true)
	var F := GwRelato.F
	carga(F.LLAVE, {})
	Aether.save.set_value("gw_aviso", true)
	await _para(0.2)
	pa.viva_en_prueba = OS.get_environment("ME_VIVA") != ""
	if _quiere("viva"):            # la mesa de la portada: ME_POSE=,damian,ella0,ella3…
		for q in OS.get_environment("ME_POSE").split(","):
			Aether.save.set_value(GwPartida.CLAVE, {} if q != "medio" else {"relato": {"fase": F.POZO}, "dif": 1})
			pa.viva_en_prueba = true
			if pa.viva:
				pa.viva.deja()
				pa.viva = null
				await _para(0.2)
			pa._titulo_visto = true
			pa.portada()
			pa.viva.foto = q
			await _para(1.2)
			await _para(1.6)
			await foto("viva_" + q)
	if _quiere("portada"):
		pa._negro.color.a = 0.0
		Aether.save.set_value(GwPartida.CLAVE, {"relato": {"fase": F.CORTAR}, "dif": 1})
		pa.portada()
		await _para()
		await foto("portada")
		var b: Button = null
		for x in pa._col.get_children():
			if x is Button and (x as Button).text.begins_with("Nueva"):
				b = x
		dice(b != null, "la portada tiene sus botones")
		b.button_down.emit()
		await _para(0.4)
		await foto("tocado")
		pa._elegir_dif()
		await _para()
		await foto("dificultad")
	if _quiere("ajustes"):
		for q in GwAjustes.SECCIONES:
			pa.ajustes.abrir(pa.portada, q[0])
			await _para(0.7)
			await foto("aj_" + String(q[0]).to_lower().replace("é", "e"))
	pa._cerrar_menu()
	pa.jugando = true
	pl.frozen = false
	pa._negro.color.a = 0.0
	carga(F.LLAVE, {})
	pl.global_position = Vector3(-0.5, 0.85, 3.0)
	pl.set_look(0.3, 0.0)
	if _quiere("pausa"):
		pa.pausa()
		await _para()
		await foto("pausa")
		pa._seguir()
	if _quiere("papeles"):
		var h: GwHistoria = gw.historia
		h.nota_extra("papel de Inés", "La letra de Inés", GwRelato.PAPEL)
		h.leer("papel de Inés")
		await _para()
		await foto("ines")
		var mayor := ""
		for id in h.NOTAS:
			if mayor == "" or String(h.NOTAS[id][1]).length() > String(h.NOTAS[mayor][1]).length():
				mayor = id
		h.leer(mayor)
		await _para()
		await foto("larga")
		var f: Font = h._lbl_texto.get_theme_font("font")
		for id in h.NOTAS:
			h.leer(id)
			f = h._lbl_texto.get_theme_font("font")
			var tam := h._lbl_texto.get_theme_font_size("font_size")
			var al := GwArte.alto(h._lbl_texto)
			if al > GwHistoria.HUECO_PAPEL.y + 2.0 or tam < 20:
				dice(al <= GwHistoria.HUECO_PAPEL.y + 2.0, "papel «%s»: letra %d, alto %.0f" % [id, tam, al])
		h.cerrar_nota()
	if _quiere("diario"):
		for k in ["aceite", "cerillas", "cuerda", "vela", "clavos"]:
			pa.inventos.llevo[k] = 5 if k == "cerillas" else 1
		pa.vendas = 2
		gw.historia.llevo.append("llave de la torre")
		gw.historia.llevo.append("cámara de Abel")
		for k in ["al_carta", "al_libreta", "mesa_sitios", "olla", "carne", "costumbre", "contesto", "al_camas", "al_movil", "al_medidas"]:
			re.hechos[k] = true
		re.preguntas.contesta("dormido", 2)
		pa.diario.abrir()
		pa.diario.preg = "toques"
		for p in ["preguntas", "ellos", "mision", "mapa", "notas", "trampas", "cosas"]:
			pa.diario.mostrar(p)
			await _para()
			await foto("d_" + p)
		pa.diario.cerrar()
	if _quiere("hasta"):
		pa._negro.color.a = 1.0
		pa._hasta_ahora({"relato": {"fase": F.FLASH}})
		await espera(func(): return false, 4.6)
		await foto("hasta")
		await espera(func(): return false, 7.0)
		pa._negro.color.a = 0.0
	if _quiere("juego"):
		var mm: GwMision = pa.mision
		await espera(func(): return mm._t_cartel > 1.0, 9.0)
		await foto("cartel")
		await espera(func(): return mm._t_cartel < 0.0, 9.0)
		mm._abierta = 6.0
		await espera(func(): return false, 0.8)
		gw.aviso("La cabeza me da vueltas. Estoy… dentro de un armario.")
		await espera(func(): return false, 0.2)
		await foto("tarjeta")
		mm.urgente("¡ESCÓNDETE DEBAJO DE LA MESA!", "Acércate a la mesa y toca USAR", Vector3(8.4, 0.8, 5.6), 20.0)
		await espera(func(): return false, 1.0)
		await foto("urgente")
	if _quiere("botones"):          # los botones de la pantalla, casi todos a la vez
		for b in ["linterna", "agachar", "usar", "extra", "poner", "campanilla", "cerilla", "foto", "curar", "flash", "cambiar"]:
			gw.touch.set_visible_button(b, true)
		gw.touch.set_label("extra", "BLOQUEAR")
		gw.touch.set_label("poner", "ACEITE EN LA\nESCALERA")
		pa.salud = 38.0
		pl.stamina = pl.stamina_max * 0.5
		pa._barra.queue_redraw()
		get_tree().paused = true
		await foto("botones1")
		get_tree().paused = false
		for b in ["extra", "poner", "campanilla", "foto", "curar", "cambiar", "usar"]:
			gw.touch.set_visible_button(b, false)
		for b in ["lanzar", "examinar", "empujar", "proteger", "quemar"]:
			gw.touch.set_visible_button(b, true)
		gw.touch.set_label("agachar", "METERSE DEBAJO")
		get_tree().paused = true
		await foto("botones2")
		get_tree().paused = false
	if _quiere("otras") and not _quiere("rotulo"):
		pa.ajustes._logros()
		await _para()
		await foto("logros")
		pa.ajustes._creditos()
		await _para()
		await foto("creditos")
		pa._cerrar_menu()
	if _quiere("rotulo"):
		pa.titulo("PARTE 3", "Nora")
		await espera(func(): return false, 1.6)
		await foto("parte")
		await espera(func(): return false, 4.0)
		pa.refugio._raiz.visible = true
		pa.refugio._pintar()
		await foto("refugio")
		pa.refugio._raiz.visible = false
	if _quiere("puzles"):
		await espera(func(): return pa.mision._t_cartel < 0.0 and pa.mision._cola.is_empty(), 9.0)
		for id in ["caja", "fusibles", "revelado"]:
			pa.acertijos.abrir(id)
			await _para()
			await foto(id)
			pa.acertijos.cerrar()
	if _quiere("dibujos"):
		var fa: int = pa.relato.fase
		pa.relato.fase = GwRelato.F.HOGUERA
		pa.relato.miedo.hechos["mv"] = 1
		pa.diario.abrir()
		dice(pa.diario.dibujos().size() == 15, "hojas del cuaderno: %d" % pa.diario.dibujos().size())
		for i in [2, 5, 7]:
			pa.diario.dib = i
			pa.diario.mostrar("mision")
			await _para()
			await foto("dib_%d" % i)
		pa.diario.dib = -1
		pa.diario.cerrar()
		pa.relato.fase = fa
	if _quiere("muerte"):
		for c in ["damian", "madre"]:
			pa._menu_nuevo("EVAN NO SALIÓ DE GREYWOOD", "Damian no te ha perdonado esta vez." if c == "damian" else "Una mano fría en la nuca. Nada más.")
			pa._lamina("muerte_" + c)
			pa._boton("VOLVER AL ÚLTIMO PUNTO", func(): pass)
			pa._boton("SALIR AL TÍTULO", func(): pass)
			await get_tree().create_timer(3.0).timeout
			await foto("muerte_" + c)
		pa._cerrar_menu()
	if _quiere("final"):
		pa.final("amanecer")
		await espera(func(): return pa.menu != null, 6.0)
		await _para(2.5)
		await foto("final_solo")
		await _para(4.0)
		await foto("final")
		for id in ["cena", "huida", "sello"]:
			pa._menu_nuevo(String(pa.FINALES[id][0]), String(pa.FINALES[id][1]), "Tiempo 3:12 · te atrapó 2 veces · finales 2 de 4")
			pa._lamina("final_" + id, 0.8)
			pa._boton("JUGAR OTRA VEZ", func(): pass)
			pa._boton("SALIR AL TÍTULO", func(): pass)
			await _para(6.5)
			await foto(id)
