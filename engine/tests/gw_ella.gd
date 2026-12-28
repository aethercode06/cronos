extends "res://tests/gw_susto.gd"
## Lo que siente la madre (madre_mente.gd): SU_SOLO=sombra,mirada,vuelve,deja,esconde,flash,quema,rodea
var me: GwMadreMente
func _pon_e(evan: Vector3, ella: Vector3, miedo: float) -> void:
	if not gw.historia.escondido.is_empty():
		gw.historia.salir()
	_suelta(ella)
	ma._planta = "1"
	ma._poner(GwMadre.C.VAGA)
	pl.global_position = evan
	pl.velocity = Vector3.ZERO
	gw.elec.corriente = false          # como en la historia después del apagón
	gw.interior.corriente = false
	gw.interior.aplicar_estado()
	me.som = {}
	me._t_som = 0.0
	me._t_acude = 99.0
	me.miedo = miedo
	ma.t_proxima = 60.0
	pa.salud = 100.0

func _parte1() -> void:
	ma = gw.madre
	mi = re.miedo
	me = ma.mente
	await _prepara()
	gw.damian.set_physics_process(false)
	gw.damian.global_position = Vector3(9.0, -2.57, -7.6)
	gw.damian.set_meta("no_ve", true)
	pa.explorar = false
	pa.sin_linterna = false
	gw.flash.visible = true
	carga(GwRelato.F.INES, {"nora": true, "hoja": true})
	mi.hechos = {"m1": 1, "m2": 1, "m3": 1, "m4": 1, "m5": 1, "m6": 1}
	me.en_prueba = true
	_abre_todo()
	var A := Vector3(2.4, 4.45, -1.0)
	var B := Vector3(2.4, 4.45, -7.4)
	var L := Vector3(-6.4, 4.4, 4.1)
	var cam: GwCamino = gw.damian.camino
	if OS.get_environment("SU_SOLO") == "isla":
		for lv in cam._rejas:
			var g: AStarGrid2D = cam._rejas[lv]
			var vis := {}
			var t0 := Time.get_ticks_msec()
			for i in range(g.region.position.x, g.region.end.x):
				for k in range(g.region.position.y, g.region.end.y):
					var id := Vector2i(i, k)
					if vis.has(id) or g.is_point_solid(id):
						continue
					var cola := [id]
					vis[id] = true
					var c := 0
					while c < cola.size():
						var u: Vector2i = cola[c]
						c += 1
						for w2 in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
							var n2: Vector2i = u + w2
							if g.region.has_point(n2) and not vis.has(n2) and not g.is_point_solid(n2):
								vis[n2] = true
								cola.append(n2)
					print("ISLA ", lv, " ", cola.size(), " en ", g.get_point_position(id))
			print("ISLA ms ", Time.get_ticks_msec() - t0)
		var ru2 := cam.ruta("0", Vector3(3.954, 0.8, -1.385), Vector3(-3.1, 0.8, -3.6))
		print("ISLA ruta ", ru2.size(), " casilla ", cam._libre_cerca(cam._rejas["0"], cam._casilla(cam._rejas["0"], Vector2(3.954, -1.385))), " sala ", gw._donde(Vector3(3.95, 0.8, -1.385)))
	if _toca("sombra"):
		_pon_e(A, L, 0.9)
		pl.set_look(0.0, 0.0)
		dice(await espera(func(): return not me.som.is_empty(), 2.0), "con miedo, empieza a seguirle")
		me.som["dura"] = 60.0
		var d0 := ma.global_position.distance_to(pl.global_position)
		await anda([Vector3(2.4, 4.45, -6.4), Vector3(1.0, 4.45, -7.6), Vector3(2.4, 4.45, -7.6)])
		var d1 := ma.global_position.distance_to(pl.global_position)
		dice(d1 < 14.0 and ma.global_position.x > -1.5, "anda detrás de él: %.1f m → %.1f m (en %s)" % [d0, d1, ma.global_position.snapped(Vector3.ONE * 0.1)])
		await espera(func(): return false, 1.2)
		var q := ma.global_position
		await espera(func(): return false, 1.0)
		dice(q.distance_to(ma.global_position) < 0.03, "se para cuando él se para")
		await _pon2(pl.global_position, ma.global_position + Vector3(0, 1.5, 0), 40)
		await foto("sombra")
		dice(int(me.som.get("vistas", 0)) == 1, "si la mira, se queda quieta")
		dice(await espera(func(): mira(ma.global_position + Vector3(0, 1.5, 0)); return ma._ret >= 0.0, 4.0), "si la sigue mirando, se va hacia atrás")
		await espera(func(): return ma._ret < 0.0, 6.0)
		dice(ma.caza == GwMadre.C.VAGA, "y no ataca (%d)" % ma.caza)
	if _toca("vuelve"):
		_pon_e(A, L, 0.95)
		pl.set_look(0.0, 0.0)
		await espera(func(): return not me.som.is_empty(), 2.0)
		me.som["t"] = 99.0
		me.miedo = 0.95
		await espera(func(): return me.som.is_empty(), 1.0)
		dice(me.hechos.has("vuelve") and ma.t_proxima < 10.0 and ma._t_cita < 11.0, "si sigue con miedo, vuelve a por él")
	if _toca("deja"):
		_pon_e(A, L, 0.9)
		pl.set_look(0.0, 0.0)
		await espera(func(): return not me.som.is_empty(), 2.0)
		me.som["t"] = 99.0
		me.miedo = 0.2
		await espera(func(): return me.som.is_empty(), 1.0)
		dice(me.hechos.has("lo_deja") and ma.t_proxima >= 29.0, "si se ha calmado, lo deja")
	if _toca("esconde"):
		var e := {}
		var w := Vector3.INF
		var ev := Vector3.INF
		for x in gw.historia.escondites:
			if not String(x["tipo"]) in ["armario", "cortina"] or not e.is_empty():
				continue
			var sa: Vector3 = x["pos"]
			var lv: String = gw.damian._planta_de(sa.y + 0.1)
			for a in 72:
				var q := sa + Vector3(cos(a * 0.26), 0, sin(a * 0.26)) * (7.0 + (a / 24) * 1.2)
				var ru := cam.ruta(lv, q, sa)
				var largo := 0.0
				for k in range(1, ru.size()):
					largo += ru[k].distance_to(ru[k - 1])
				if ru.size() > 4 and largo < 22.0 and ru[0].distance_to(Vector2(sa.x, sa.z)) > 7.0:
					e = x
					ev = Vector3(ru[ru.size() - 1].x, float(gw.datos["niveles"][lv]["y"]) + 0.05, ru[ru.size() - 1].y)
					w = Vector3(ru[0].x, float(gw.datos["niveles"][lv]["y"]), ru[0].y)
					break
		_pon_e(ev, w, 0.95)
		ma._planta = gw.damian._planta_de(w.y + 0.1)
		await _pon2(pl.global_position, pl.global_position * 2.0 - ma.global_position + Vector3(0, 1.5, 0), 5)
		dice(await espera(func(): me.miedo = 0.95; return not me.som.is_empty(), 6.0), "le sigue (armario en %s, ella a %.1f m)" % [(e["pos"] as Vector3).snapped(Vector3.ONE * 0.1), pl.global_position.distance_to(ma.global_position)])
		gw.historia.esconderse(e)
		e = gw.historia.escondido
		dice(await espera(func(): return me.hechos.has("huele_dentro"), 2.0), "se esconde: va a olerlo")
		dice(await espera(func(): _h(); return ma.anim.current_animation in ["huele", "busca"], 40.0), "huele el armario a %.1f m" % ma.global_position.distance_to(e["pos"]))
		await foto("huele_dentro")
		gw.historia.salir()
		dice(await espera(func(): return ma.caza == GwMadre.C.VIENE, 2.0), "si sale con ella delante, ataca")
		ma._poner(GwMadre.C.VAGA)
	if _toca("flash"):
		_pon_e(A, L, 0.9)
		pl.set_look(0.0, 0.0)
		await espera(func(): return not me.som.is_empty(), 2.0)
		me.som["dura"] = 60.0
		await anda([Vector3(2.4, 4.45, -6.1)])
		ma.global_position = Vector3(2.4, 4.4, -0.7)
		await _pon2(pl.global_position, ma.global_position + Vector3(0, 1.5, 0), 10)
		ma.fogonazo()
		dice(ma.caza == GwMadre.C.HUYE and me.quemas.size() == 1, "el flash la echa también mientras le sigue (a %.1f m)" % ma.global_position.distance_to(pl.global_position))
		await espera(func(): return ma.caza == GwMadre.C.VAGA, 12.0)
	if _toca("quema"):
		_pon_e(B, A, 0.5)
		me.quemas = [{"lv": "1", "p": B, "t": 300.0}]
		me.flashes = 0
		ma.t_proxima = 0.0
		ma._poner(GwMadre.C.VIENE)
		await _pon2(B, ma.global_position + Vector3(0, 1.5, 0), 5)
		dice(await espera(func(): mira(ma.global_position + Vector3(0, 1.5, 0)); return me.hechos.has("duda") or ma.caza == GwMadre.C.ATACA, 25.0) and me.hechos.has("duda"), "donde se quemó, duda (a %.1f m)" % ma.global_position.distance_to(pl.global_position))
		await espera(func(): return false, 0.8)
		await foto("duda")
		dice(ma.anim.current_animation == "alcanza" and ma.caza == GwMadre.C.VIENE, "alarga la mano")
		var c := ma.global_position
		await espera(func(): return me._duda <= 0.0, 6.0)
		dice(await espera(func(): return ma.global_position.distance_to(c) > 0.6, 5.0), "y luego sigue")
		ma._poner(GwMadre.C.VAGA)
		var g := me.estado()
		me.aplicar(JSON.parse_string(JSON.stringify(g)))
		dice(me.quemas.size() == 1 and (me.quemas[0]["p"] as Vector3).distance_to(B) < 0.1, "se guarda con la partida")
	if _toca("rodea"):
		me.flashes = 3
		var mal_ := 0
		var n := 0
		for i in 10:
			_pon_e(A, L, 0.5)
			pl.set_look(i * 0.7, 0.0)
			await get_tree().physics_frame
			ma._cuenta = {"cama": 9, "espalda": 9}
			ma.cazas = 0
			if ma._salir():
				n += 1
				if ma.pl_frente(ma.global_position) > 0.2:
					mal_ += 1
		dice(n > 6 and mal_ <= 2, "con el flash aprendido no viene de frente (%d de %d)" % [mal_, n])

func _h() -> void:
	if Engine.get_process_frames() % 120 == 0:
		print("H ", ma._bu, ma._hito, " ", ma._ci, " en ", ma.global_position, " act ", ma._t_act, " cam ", ma._camino.size(), " ", GwMadre.C.keys()[ma.caza], " ", ma.anim.current_animation)
