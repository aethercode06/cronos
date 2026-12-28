extends "res://tests/gw_mis.gd"
## El miedo de cada misión (greywood/acoso.gd): MI_SOLO=a,b. Con RE_FOTOS=carpeta y AC_T="dedos:1.5,2.6;flota:2": fotos a esos segundos de cada acto.
## AC_ATRAS=1: a ratos mira atrás, con el botón. AC_MANOS=1: después de la misión espera a lo que venga con las manos libres.
var _fotos := {}
var _hechas := {}

func _una(ms: GwMisiones, id: String) -> void:
	ms.ac.en_prueba = true
	for q in OS.get_environment("AC_T").split(";", false):
		_fotos[q.get_slice(":", 0)] = Array(q.get_slice(":", 1).split(",")).map(func(x): return float(x))
	gw.madre.libre_en_prueba = true
	gw.madre.mansa = false
	if int(ms.lista[id]["de"]) >= GwRelato.F.INES:
		re.abel.suelta_madre()
		gw.madre.t_proxima = 9999.0
		gw.madre._t_cita = 9999.0

	_ojo(ms, id)
	if OS.get_environment("VER_ACOSO") != "":
		print("AC libre ella: ", ms.ac._ma_libre(), " caza ", gw.madre.caza, " vive ", gw.madre.vive, " mansa ", gw.madre.mansa, " en ", gw.madre.global_position, " · él: ", ms.ac._dm_libre(), " ", gw.damian.planta)
	await super(ms, id)
	var u := 0.0
	while u < 24.0 and (ms.ac.acto != "" or u < 1.0 or OS.get_environment("AC_MIRA") != "" and not ms.ac._pend.is_empty()):
		await get_tree().process_frame
		u += 1.0 / 60.0
		if OS.get_environment("AC_MIRA") != "":
			_mira_a(ms)
	dice(ms.ac.acto == "" or u >= 24.0 and ms.ac.acto in ["en_la_nube"], "%s: el acto acaba (%s)" % [id, ms.ac.acto])

func _mira_a(ms: GwMisiones) -> void:
	match ms.ac.acto if ms.ac.acto != "" or ms.ac._pend.is_empty() else String(ms.ac._pend.keys()[0]):
		"en_la_nube":
			var p: Vector3 = ms.ac._p_nube()
			if ms.ac.acto == "":
				pl.global_position = p + Vector3(-0.6, 0.05, -3.6)
			mira(p + Vector3(0, 1.4, 0))
		"bajo_la_puerta":
			mira(gw.puertas.centro(gw.puertas.por_id(GwMadre.PUERTA_M)) - Vector3(0, 1.0, 0))
		"destapada":
			var c: Vector3 = ms.ac._cara_nora()
			if ms.ac.acto == "" and not ms.ac._nora_ya:
				pl.global_position = re.nora_p + re.nora_d * 3.2 + Vector3(0, 0.05, 0)
				mira(pl.global_position + re.nora_d * 5.0)
			else:
				mira(c)

func _ojo(ms: GwMisiones, id: String) -> void:
	var n := 0
	var atras := OS.get_environment("AC_ATRAS") != ""
	var ta := 0.0
	var boton := OS.get_environment("AC_BOTON") != ""
	while not ms.hecha(id) or ms.ac.acto != "" or not ms.ac._pend.is_empty():
		await get_tree().process_frame
		if boton and re.gesto.abierto and re.gesto._t > 1.2:      # el botón, con otro dedo
			boton = false
			var bt: TouchScreenButton = null
			for b in gw.touch._btns:
				if b.action == "atras":
					bt = b
			var r: float = (bt.shape as CircleShape2D).radius
			var e := InputEventScreenTouch.new()
			e.index = 3
			e.pressed = true
			e.position = get_viewport().get_final_transform() * (bt.global_position + Vector2(r, r))
			Input.parse_input_event(e)
			var k0 := re.gesto.k
			for i in 50:
				await get_tree().process_frame
			dice(bt.visible and re.gesto.vuelto(), "MIRAR ATRÁS con el dedo: se vuelve (%.2f), en %s" % [re.gesto.atr, bt.position])
			dice(absf(re.gesto.k - k0) < 0.12, "y mientras no avanza")
			e = e.duplicate()
			e.pressed = false
			Input.parse_input_event(e)
			for i in 40:
				await get_tree().process_frame
			dice(re.gesto.atr < 0.05 or not re.gesto.abierto, "y al soltarlo vuelve a lo suyo")
		var a: String = ms.ac.acto
		if a != "" and _fotos.has(a) and dir != "":
			var i: int = _hechas.get(a, 0)
			if i < (_fotos[a] as Array).size() and ms.ac._t - ms.ac._t0 >= float(_fotos[a][i]):
				_hechas[a] = i + 1
				await foto("%s_%s_%.1f" % [id, a, ms.ac._t - ms.ac._t0])
		if atras and re.gesto.abierto:
			ta += 1.0 / 60.0
			if fmod(ta, 6.0) > 4.4:
				Input.action_press("atras")
			else:
				Input.action_release("atras")
		elif atras:
			Input.action_release("atras")
