extends "res://tests/gw_ella.gd"
## Cuando ella aparece (panico.gd) y la marca (marca.gd). SU_SOLO=ve,viene,toca,quema,olla,huele,delata
func _parte1() -> void:
	ma = gw.madre
	mi = re.miedo
	me = ma.mente
	await _prepara()
	var dm: GwDamian = gw.damian
	dm.set_physics_process(false)
	dm.global_position = Vector3(9.0, -2.57, -7.6)
	dm.set_meta("no_ve", true)
	pa.explorar = false
	pa.sin_linterna = false
	gw.flash.visible = true
	carga(GwRelato.F.INES, {"nora": true, "hoja": true})
	mi.hechos = {"m1": 1, "m2": 1, "m3": 1, "m4": 1, "m5": 1, "m6": 1}
	me.en_prueba = true
	var A := Vector3(2.4, 4.45, -7.4)
	var L := Vector3(2.4, 4.4, 3.6)
	var mk := pa.marca
	var pn := pa.panico
	pa.mision.visible = false
	if _toca("ve"):
		_pon_e(A, L, 0.3)
		me._t_som = 99.0
		mk.v = 0.0
		ma.t_proxima = 0.0
		ma._poner(GwMadre.C.VIENE)
		var d0 := ma.global_position.distance_to(pl.global_position)
		var mir := func(): mira(ma.global_position + Vector3(0, 1.45, 0))
		await _pon2(A, ma.global_position + Vector3(0, 1.5, 0), 4)
		await _sigue(0.5, func(): return ma.global_position + Vector3(0, 1.45, 0))
		dice(pn.golpes == 1 and pn.drena > 0.8, "al verla: suena el golpe y se va el color (%.2f, a %.1f m)" % [pn.drena, d0])
		await foto("ve")
		var antes := pn.saltos
		var dd := 0.0
		dice(await espera(func(): mir.call(); dd = ma.global_position.distance_to(pl.global_position); return pn.saltos > antes or ma.caza == GwMadre.C.ATACA, 9.0) and pn.saltos > antes, "falla la linterna a %.1f m" % ma.global_position.distance_to(pl.global_position))
		var d1 := ma.global_position.distance_to(pl.global_position)
		await espera(func(): mir.call(); return not pn.corre(), 2.0)
		await _sigue(0.12, func(): return ma.global_position + Vector3(0, 1.45, 0))
		var d2 := ma.global_position.distance_to(pl.global_position)
		dice(d2 < d1 - 0.8 and d2 > 2.5 and ma.anim.current_animation == "quieta", "y al volver está quieta y más cerca: %.1f → %.1f m" % [d1, d2])
		await foto("salto")
		dice(mk.v > 0.03, "mirarla marca (%.2f)" % mk.v)
		ma.fogonazo()
		await espera(func(): return ma.caza == GwMadre.C.VAGA, 12.0)
		pl.set_look(pl.rotation.y + PI, 0.0)
		dice(await espera(func(): return pn.drena < 0.05, 9.0), "al irse vuelve el color")
	if _toca("viene"):
		_pon_e(A, Vector3(-10.0, 7.9, 0.0), 0.3)
		ma._planta = "2"
		pn._avisado = false
		ma._busco = true
		ma._poner(GwMadre.C.AVISO)
		await espera(func(): return false, 3.5)
		dice(pn._a.playing and pn.frente < 11.0, "antes de llegar: cuerdas y luces que se apagan (viven las de %.1f m)" % pn.frente)
		dice(await espera(func(): return ma.caza in [GwMadre.C.VIENE, GwMadre.C.CAMA, GwMadre.C.TECHO, GwMadre.C.ESPALDA], 14.0), "llega (%s)" % GwMadre.C.keys()[ma.caza])
		ma._busco = false
		ma._poner(GwMadre.C.VAGA)
	if _toca("mano"):
		_pon_e(A, Vector3(-10.0, 7.9, 0.0), 0.3)
		pl.set_look(PI * 0.5, -0.05)
		await espera(func(): return false, 1.0)
		for q in [0.2, 0.45, 0.75, 1.0]:
			mk.v = q
			mk._vista = q
			await espera(func(): return false, 0.2)
			await foto("mano_%d" % int(q * 100))
	if _toca("toca"):
		_pon_e(A, L, 0.3)
		mk.v = 0.1
		pa._t_tocado = -99.0
		pa._librado()
		dice(mk.nivel() == 1 and pa.salud < 100.0, "que te toque marca de golpe y hiere (%.2f, salud %.0f)" % [mk.v, pa.salud])
		await espera(func(): return false, 7.0)
		await foto("mano_1")
		mk.v = 0.75
		mk._vista = 0.75
		await espera(func(): return false, 0.4)
		await foto("mano_2")
	if _toca("quema"):
		_pon_e(A, Vector3(-10.0, 7.9, 0.0), 0.3)
		mk.v = 0.5
		mk._vista = 0.5
		dice(not mk.puede(), "sin fuego no se puede")
		pa.inventos.llevo["cerillas"] = 2
		pa.encender_cerilla()
		await espera(func(): return pa._t_cerilla > 0.0, 3.0)
		dice(mk.puede(), "con una cerilla encendida, sí")
		mk.quema()
		await espera(func(): return mk.quemando > 1.0, 3.0)
		await foto("quema")
		await espera(func(): return mk.quemando < 0.0, 3.0)
		dice(mk.v < 0.2 and pa.salud < 95.0 and not pl.pies_quietos, "duele y baja (%.2f, salud %.0f)" % [mk.v, pa.salud])
	if _toca("ultima"):
		mk.v = 0.6
		mk._vista = 0.6
		pa.salud = 90.0
		dice(mk.ultima(), "al final, lo que lleva en la mano arde con la piedra")
		await espera(func(): return mk._ult < 0.0, 6.0)
		dice(mk.v == 0.0 and mk._vista < 0.05 and pa.salud >= 89.0, "y se va, sin coste (%.2f)" % mk._vista)
	if _toca("olla"):
		mk.v = 0.0
		pa.salud = 40.0
		re.hechos["olla"] = true
		re.usar({"id": "olla", "p": GwRelato.OLLA})
		dice(pa.salud > 80.0 and mk.v > 0.1, "la olla cura y marca (salud %.0f, marca %.2f)" % [pa.salud, mk.v])
		re.comido = 0
	if _toca("huele"):
		dm.set_physics_process(true)
		for m2 in [0.2, 0.8]:
			ma.sacar_lejos() if ma.has_method("sacar_lejos") else null
			ma.global_position = Vector3(-10, 7.9, 0)
			mk.v = m2
			mk._t_huele = 0.0
			pa.salud = 100.0
			pa._inv = 0.0
			pl.global_position = Vector3(-0.5, 0.85, 6.0)
			dm._poner(GwDamian.S.VUELVE)
			dm.global_position = Vector3(-0.5, 0.8, 3.4)
			dm.planta = "0"
			dm.remove_meta("no_ve")
			dm.tregua = 0.0
			dm._poner(GwDamian.S.PERSIGUE)
			var golpe: bool = await espera(func(): return dm.estado == GwDamian.S.GOLPE or dm._cur == "olfatea", 6.0) and dm.estado == GwDamian.S.GOLPE
			dice(golpe == (m2 < 0.5), "con marca %.1f, Damian %s" % [m2, "golpea" if golpe else "le huele y le deja"])
			if not golpe:
				await espera(func(): return false, 1.2)
				await foto("huele")
				await espera(func(): return false, 5.0)
				dice(pa.salud > 99.0, "y no le hace nada (salud %.0f)" % pa.salud)
		dm.set_meta("no_ve", true)
		dm.set_physics_process(false)
		dm.global_position = Vector3(9.0, -2.57, -7.6)
	if _toca("delata"):
		for m3 in [0.2, 0.8]:
			var e: Dictionary = {}
			for x in gw.historia.escondites:
				if String(x["tipo"]) == "armario" and absf((x["pos"] as Vector3).y - 0.8) < 1.0 and e.is_empty():
					e = x
			_pon_e(Vector3(-2.4, 0.85, -3.2), Vector3(0.5, 0.8, -1.5), 0.3)
			ma._planta = "0"
			mk.v = m3
			gw.historia.esconderse(e)
			ma._va_a_buscar()
			ma._bu["tope"] = 20.0
			var saca: bool = await espera(func(): mk.v = m3; return ma.caza == GwMadre.C.VIENE or ma.caza == GwMadre.C.VAGA and ma._ret < 0.0, 40.0) and ma.caza == GwMadre.C.VIENE
			dice(saca == (m3 > 0.5) and gw.historia.escondido.is_empty() == saca, "escondido con marca %.1f: %s" % [m3, "le encuentra" if saca else "se va"])
			ma._poner(GwMadre.C.VAGA)
	var g: Dictionary = JSON.parse_string(JSON.stringify(pa.estado_partida()))
	mk.v = 0.0
	mk.aplicar(g["marca"])
	dice(g.has("marca") and mk.v > 0.0, "la marca se guarda (%.2f)" % mk.v)
