extends "res://tests/gw_susto.gd"
## Cara a cara con la madre (madre_trato.gd): cada cosa que hace el jugador, su reacción.
## SU_SOLO=mira,corre,espalda,cerca,linterna,agachado,atras,falla,lampara,sombra,esconde,puerta
var tr: GwMadreTrato
const A := Vector3(2.4, 4.45, -7.0)
const B := Vector3(2.4, 4.4, -0.6)
func _pon_t(l := B, luz := false) -> void:
	if not gw.historia.escondido.is_empty():
		gw.historia.salir()
	_suelta(l)
	ma._planta = "1"
	ma._poner(GwMadre.C.VAGA)
	ma._mo = {}
	ma.avistadas = 5
	ma.t_proxima = 60.0
	ma.mente._t_som = 900.0
	ma.mente._t_acude = 900.0
	tr._libre = 0.0
	tr.veces = 6
	tr.adelas = 9
	tr.hechos = {}
	tr._nota = 0.0
	pa.salud = 100.0
	pa.tiempo += 60.0
	pa.dif = 1
	pl.crouching = false
	pl.velocity = Vector3.ZERO
	pl.global_position = A
	gw.elec.corriente = false          # como en la historia después del apagón
	gw.interior.corriente = false
	gw.interior.aplicar_estado()
	gw.flash.visible = luz
	ma.rotation.y = atan2(A.x - l.x, A.z - l.z)
	print("RE   empieza caso: caza %s mansa %s vive %s preso %s matando %s panel %s jugando %s fin %s act %s fase %d ret %.1f" % [GwMadre.C.keys()[ma.caza], ma.mansa, ma.vive, pa.preso, pa.matando, gw.historia.panel.visible, pa.jugando, pa.fin, ma.activa, re.fase, ma._ret])

func _cara_a() -> void:
	mira(ma.global_position + Vector3(0, 1.0, 0))      # la mira al pecho, no a los ojos

func _parte1() -> void:
	ma = gw.madre
	mi = re.miedo
	tr = ma.trato
	await _prepara()
	gw.damian.set_physics_process(false)
	gw.damian.global_position = Vector3(9.0, -2.57, -7.6)
	gw.damian.set_meta("no_ve", true)
	pa.explorar = false
	pa.sin_linterna = false
	if _toca("media"):
		# la interrumpen en mitad de cada escalera, paseando y cazando: la acaba, sin meterse en el suelo
		carga(GwRelato.F.CASA, {"nora": true, "hoja": true})
		for k in 3:
			var l: float = ma._linea(k)["l"]
			for vez in 4:
				_pon_t(B)
				var s0: float = l * [0.35, 0.65, 0.5, 0.45][vez]
				var q: Vector3 = gw.damian.punto(k, s0)
				q.y = float(ma._en_linea(k, s0)[0])
				pl.global_position = Vector3(11.0, 8.0, -6.0) if vez % 2 == 0 else Vector3(-9.0, 0.95, 5.2)
				ma.global_position = q
				ma._planta = gw.damian._planta_de(q.y + 0.2)
				if vez < 2:
					ma._sig_dom()
				else:
					ma._poner(GwMadre.C.VIENE)
				var peor := 0.0
				var t := 0.0
				while t < 14.0 and ma.caza in [GwMadre.C.VAGA, GwMadre.C.ESCALERA, GwMadre.C.VIENE] and not (t > 1.5 and ma._es.get("en", false) == false):
					await get_tree().physics_frame
					t += get_physics_process_delta_time()
					var su: float = ma._suelo(ma.global_position)
					peor = maxf(peor, absf(su - ma.global_position.y))
				dice(peor < 0.35, "a media escalera %d, vez %d: la acaba (%.1f s, separada del suelo %.2f m, %s en %s, a %s)" % [k, vez, t, peor, GwMadre.C.keys()[ma.caza], ma._planta, ma.global_position.snapped(Vector3.ONE * 0.1)])
	if _toca("puerta"):
		carga(GwRelato.F.CASA, {"nora": true, "hoja": true})
		pa.recuerda = false
		re.recolocar()
		ma.libre_en_prueba = true
		ma.global_position = Vector3(-8.2, 4.4, 4.2)
		ma._planta = "1"
		ma._poner(GwMadre.C.VAGA)
		ma._t_rend = 0.0
		gw.flash.visible = true
		await _pon2(Vector3(-1.2, 4.45, 3.2), Vector3(-4, 5.7, 5.5), 60)
		await espera(func():
			mira(Vector3(-4, 5.7, 5.4))
			if Engine.get_process_frames() % 90 == 0:
				print("REN h %s t %.1f · en %s · dist %.1f · abierta %s" % [ma._mo.get("h"), float(ma._mo.get("t", 0)), ma.global_position, pl.global_position.distance_to(Vector3(-4, pl.global_position.y, 5.5)), ma._mo.get("d", {}).get("abierta")])
			return int(ma._mo.get("h", 0)) == 2, 16.0)
		print("RE   rendija: mo %s cuenta %s t_rend %.0f mansa %s caza %s · y %.2f fase %d" % [ma._mo, ma._cuenta, ma._t_rend, ma.mansa, GwMadre.C.keys()[ma.caza], pl.global_position.y, re.fase])
		pa.salud = 100.0
		var pu := Vector3(-3.1, 4.45, 5.0)
		pl.global_position = pu
		dice(await espera(func(): mira(Vector3(-4.2, 5.9, 5.1)); return ma._mo.has("zarpa"), 5.0), "encerrada: si te arrimas a la rendija, saca el brazo")
		await _s2(0.2)
		await foto("zarpa_0")
		await _s2(0.12)
		await foto("zarpa")
		await _s2(0.3)
		dice(pa.salud < 95.0, "y te hace daño (salud %.0f)" % pa.salud)
		await espera(func(): return ma._mo.is_empty(), 5.0)
		ma.libre_en_prueba = false
	carga(GwRelato.F.INES, {"nora": true, "hoja": true})
	mi.hechos = {"m1": 1, "m2": 1, "m3": 1, "m4": 1, "m5": 1, "m6": 1}
	tr.en_prueba = true
	_abre_todo()
	var C := GwMadre.C
	if _toca("mira"):
		_pon_t()
		tr.adelas = 0
		tr.veces = 0
		dice(await espera(func(): _cara_a(); return ma.caza == C.CARA, 4.0), "le nota y se encara (a %.1f m)" % ma.global_position.distance_to(pl.global_position))
		var vio := {}
		var t0 := pa.tiempo
		var fo := [0]
		var ok := await espera(func(): _cara_a(); vio[ma.anim.current_animation] = 1; return ma.caza == C.VIENE, 30.0)
		dice(ok, "mirándola quieto, acaba atacando: %.1f s · hace %s · %s" % [pa.tiempo - t0, vio.keys(), tr.hechos])
		dice(await espera(func(): _cara_a(); return ma.caza == C.ATACA, 8.0), "y llega a golpear")
	if _toca("adela"):
		_pon_t()
		tr.adelas = 0
		tr.veces = 0
		await espera(func(): _cara_a(); return tr.fase == "adela" and tr.t > 1.4, 6.0)
		await foto("adela")
		await espera(func(): _cara_a(); return tr.fase == "mide" and tr.t > 0.35, 4.0)
		await foto("tuerce")
		await espera(func(): _cara_a(); return tr.ira > 0.8, 14.0)
		await foto("ira")
		await espera(func(): _cara_a(); return ma.caza == C.VIENE and ma._corre, 6.0)
		await foto("corre")
	if _toca("corre"):
		_pon_t()
		await espera(func(): _cara_a(); return ma.caza == C.CARA, 4.0)
		await _s2(0.5)
		pl.velocity = Vector3(0, 0, -4.6)
		dice(await espera(func(): pl.velocity = Vector3(0, 0, -4.6); return ma.caza == C.VIENE and ma._corre, 1.0), "si corre, corre ella")
	if _toca("espalda"):
		_pon_t()
		await espera(func(): _cara_a(); return ma.caza == C.CARA and tr.fase == "mide", 6.0)
		var d0 := ma.global_position.distance_to(pl.global_position)
		var t1 := pa.tiempo
		var ok2 := await espera(func(): pl.set_look(0.0, 0.0); return ma.caza in [C.VIENE, C.ATACA], 9.0)
		dice(ok2 and tr.hechos.has("espalda"), "de espaldas se le echa encima: %.1f m en %.1f s · %s" % [d0, pa.tiempo - t1, tr.hechos])
	if _toca("cerca"):
		_pon_t()
		await espera(func(): _cara_a(); return ma.caza == C.CARA and tr.fase == "mide", 6.0)
		pl.global_position = ma.global_position + (pl.global_position - ma.global_position).normalized() * 2.2
		dice(await espera(func(): _cara_a(); return ma.caza in [C.VIENE, C.ATACA], 2.0), "acercarse a dos metros: ataca")
	if _toca("linterna"):
		_pon_t(B, true)
		await espera(func(): _cara_a(); return ma.caza == C.CARA and tr.fase == "mide", 6.0)
		dice(await espera(func(): mira(ma.cara()); ma._t_ojos = 1.0; return tr.fase == "tapa", 4.0), "la linterna en la cara: se tapa")
		await _s2(0.6)
		await foto("tapa")
		gw.flash.visible = true
		dice(await espera(func(): mira(ma.cara()); ma._t_ojos = 1.0; return ma.caza == C.VIENE, 8.0), "a la segunda, ataca · %s" % tr.hechos)
	if _toca("agachado"):
		_pon_t()
		await espera(func(): _cara_a(); return ma.caza == C.CARA and tr.fase == "mide", 6.0)
		pl.crouching = true
		dice(await espera(func(): pl.crouching = true; _cara_a(); return tr.fase == "pierde", 12.0), "agachado a oscuras, la pierde (huele: %s)" % ma.anim.current_animation)
		await foto("pierde")
		dice(await espera(func(): pl.crouching = true; _cara_a(); return ma.caza == C.VAGA, 8.0), "y se va")
		pl.crouching = false
	if _toca("atras"):
		_pon_t(Vector3(2.4, 4.4, -2.6))
		await espera(func(): _cara_a(); return ma.caza == C.CARA and tr.fase == "mide", 6.0)
		var i0 := tr.ira
		pl.global_position = Vector3(2.4, 4.45, -6.4)
		var t2 := 0.0
		while t2 < 1.6:
			_cara_a()
			pl.velocity = Vector3(0, 0, -1.2)
			await get_tree().physics_frame
			t2 += 1.0 / 60.0
		dice(tr.ira - i0 < 0.2 and ma.caza == C.CARA, "retroceder despacio la enfada poco (%.2f → %.2f)" % [i0, tr.ira])
	if _toca("falla"):
		_pon_t()
		ma._poner(C.VIENE)
		ma.global_position = A + Vector3(0, 0, 1.3)
		await espera(func(): _cara_a(); return ma.caza == C.ATACA, 3.0)
		pl.global_position = A + Vector3(-1.4, 0, -1.4)
		await espera(func(): return ma._dado, 2.0)
		dice(await espera(func(): return tr.hechos.has("otra_vez"), 2.0) and ma.caza == C.VIENE, "falla y lo vuelve a intentar")
	if _toca("lampara"):
		var cid := "1|Pasillo de la segunda planta"
		_pon_t()
		gw.elec.corriente = true
		gw.interior.corriente = true
		gw.interior.solo_lv = ""
		gw.elec.averia = false
		gw.elec.circuitos[cid]["on"] = true
		gw.interior.circ_on[cid] = true
		gw.interior.aplicar_estado()
		await _pon2(Vector3(0.5, 4.45, 2.0), Vector3(2.4, 5.5, -4.0), 30)
		ma.global_position = Vector3(2.4, 4.4, -4.6)
		ma._poner(C.VIENE)
		print("RE   sala %s · con luz %s" % [gw.lbl_sala.text, gw.interior.sala_con_luz(gw.lbl_sala.text.get_slice(" · ", 0))])
		var t3 := pa.tiempo
		dice(await espera(func(): _cara_a(); return tr.hechos.has("apaga"), 22.0) and not gw.interior.sala_con_luz(gw.lbl_sala.text.get_slice(" · ", 0)), "la lámpara la frena y acaba apagándola (%.1f s)" % (pa.tiempo - t3))
		dice(await espera(func(): _cara_a(); return ma.caza == C.ATACA, 12.0), "y entra")

func _s2(seg: float) -> void:
	var t := 0.0
	while t < seg:
		_cara_a()
		await get_tree().process_frame
		t += 1.0 / 60.0
