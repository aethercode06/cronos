extends "res://tests/gw_tareas.gd"
## Los sustos fuertes del principio: T1_SOLO=armario,mesa,mesa_no,escalera  RE_FOTOS=carpeta
var dm: GwDamian
var mi: GwMiedo
func _parte1() -> void:
	await _prepara()
	pa.explorar = false
	pa.dif = 1
	dm = gw.damian
	mi = re.miedo
	pa.prueba = true
	var s0 := OS.get_environment("T1_SOLO")
	for q in (s0.split(",") if s0 != "" else PackedStringArray(["mesa", "mesa_no", "escalera"])):
		if not gw.historia.escondido.is_empty():
			gw.historia.salir()
		dm.escena = false
		dm._esc = {}
		mi.guion = false
		match q:
			"mesa", "mesa_no":
				carga(GwRelato.F.PUERTA, {})
				dm.vivir(0)
				dm._t_sordo = 0.0
				await espera(func(): return false, 1.0)
				pl.global_position = Vector3(9.3, 0.85, 8.4)
				mira(Vector3(8.4, 0.9, 5.6))
				print("T1 Damian en ", dm.global_position.snapped(Vector3.ONE * 0.1), " ", dm.planta)
				mi.mesa()
				await espera(func(): return false, 1.5)
				await foto("aviso")
				if q == "mesa_no":
					dice(await espera(func(): return dm.estado == GwDamian.S.PERSIGUE or not mi.guion, 60.0), "sin esconderse: le persigue (%s, a %.1f m)" % [GwDamian.S.keys()[dm.estado], dm.global_position.distance_to(pl.global_position)])
					dice(await espera(func(): return not mi.guion, 3.0) and not dm.escena, "y la escena le suelta")
					continue
				var e := {}
				for x in gw.historia.escondites:
					if String(x["t"]) == "Bajo la mesa":
						e = x
				gw.historia.esconderse(e)
				pa.set_meta("aguanta_todo", true)
				var t0 := pa.tiempo
				dice(await espera(func(): return dm.escena, 60.0), "llega al comedor en %.0f s" % (pa.tiempo - t0))
				await espera(func(): return dm._cur == "x" or dm.model.anim.current_animation.ends_with("quieto"), 20.0)
				await espera(func(): return false, 1.0)
				await foto("botas")
				dice(dm.global_position.distance_to(e["pos"]) < 1.9, "se para al lado (%.1f m)" % dm.global_position.distance_to(e["pos"]))
				dice(await espera(func(): return dm.model.anim.current_animation.ends_with("agacha"), 12.0), "se agacha")
				for k in 170:          # se arrastra al otro lado, lejos de él
					var w: Vector3 = pl.global_basis.inverse() * (pl.global_position - dm.global_position)
					pl.move_override = Vector2(w.x, w.z).normalized()
					await get_tree().process_frame
				pl.move_override = Vector2.ZERO
				dice(pa.guaridas.lejos_de(dm.global_position), "se aparta de él")
				await foto("cara")
				dice(await espera(func(): return not dm.escena, 14.0) and dm.estado != GwDamian.S.PERSIGUE, "la campanilla se lo lleva (%s)" % GwDamian.S.keys()[dm.estado])
				for i in 12:
					await espera(func(): return dm.global_position.y > 3.5, 5.0)
					print("T1 va ", dm.global_position.snapped(Vector3.ONE * 0.1), " ", GwDamian.S.keys()[dm.estado], " cita ", dm._cita.get("que", ""), " ", dm._cita.get("lv", ""), " tarea ", dm.tarea.get("que", ""), " ", dm._cur, " pausa ", dm._pausa, " esc ", dm._t_escucha)
					if dm.global_position.y > 3.5:
						break
				dice(dm.global_position.y > 3.5, "sube")
			"escalera":
				carga(GwRelato.F.LLAVE, {})
				dm.vivir(3)
				dm.planta = "1"
				dm.global_position = Vector3(-1.0, 4.43, 5.0)
				pl.global_position = Vector3(-0.5, 0.85, 7.2)
				mira(GwRelato.CADENA)
				await espera(func(): return false, 0.5)
				var sp := gw.get_world_3d().direct_space_state
				var tr: Dictionary = dm.tramo(0)
				for k in 12:
					var pp := dm.punto(0, float(tr["l"]) * k / 12.0)
					var li := ""
					for al: float in [0.4, 0.8, 1.2, 1.5, 1.75]:
						li += "1" if sp.intersect_ray(PhysicsRayQueryParameters3D.create(pl.camera.global_position, pp + Vector3(0, al, 0), GwOido.CAPA)).is_empty() else "0"
					print("T1 k ", k, " ", pp.snapped(Vector3.ONE * 0.1), " ", li, " cam ", pl.camera.global_position)
				mi.escalera()
				dice(mi.hechos.has("mv") and mi.guion, "empieza")
				await espera(func(): return false, 3.0)
				mira(dm.global_position + Vector3(0, 1.3, 0))
				await get_tree().process_frame
				var ca := pl.camera
				var qq := PhysicsRayQueryParameters3D.create(ca.global_position, dm.global_position + Vector3(0, 1.5, 0), GwOido.CAPA)
				var rr := gw.get_world_3d().direct_space_state.intersect_ray(qq)
				print("T1 cam ", ca.global_position, " mira ", -ca.global_basis.z, " en cuadro ", ca.is_position_in_frustum(dm.global_position + Vector3(0, 1.5, 0)), " choca ", rr.get("position", ""), " ", rr.get("collider", ""))
				print("T1 en la escalera ", dm.global_position.snapped(Vector3.ONE * 0.1), " se le ve: ", pa.foto._visible_en_camara(dm.global_position + Vector3(0, 1.5, 0), 40.0))
				await espera(func(): return false, 0.42)
				await foto("relampago")
				await espera(func(): return false, 1.2)
				await foto("mira")
				dice(await espera(func(): return not mi.guion, 20.0) and dm.global_position.y > 4.0 and not dm.escena, "se va arriba (%s, %s)" % [dm.global_position.snapped(Vector3.ONE * 0.1), GwDamian.S.keys()[dm.estado]])
				var a := dm.global_position
				dice(await espera(func(): return dm.global_position.distance_to(a) > 2.0, 25.0), "y sigue con lo suyo")
