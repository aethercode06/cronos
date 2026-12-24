extends "res://tests/gw_relato.gd"
## Lo que se lee en pantalla: cartel, tarjeta, marca, aviso, acción. RE_FOTOS=carpeta.
var dm: GwDamian
## Un dedo de verdad: baja y sube, en coordenadas de la interfaz.
func toca(p: Vector2) -> void:
	var q := get_viewport().get_final_transform() * p
	for b in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = q
		e.pressed = b
		Input.parse_input_event(e)
		await get_tree().process_frame

func _parte1() -> void:
	await _prepara()
	pa.explorar = false
	pa.dif = 1
	dm = gw.damian
	dm.set_meta("no_ve", true)
	gw.madre.set_meta("foto", true)
	var mm: GwMision = pa.mision
	var F := GwRelato.F
	carga(F.MESA, {})
	re.hechos.erase("mesa")
	pl.global_position = Vector3(-1.75, 0.85, -3.3)
	pl.set_look(-PI / 2, 0.0)
	await espera(func(): return mm._t_cartel > 1.2, 12.0)
	await foto("cartel")
	await espera(func(): return mm._t_cartel > GwMision.DURA + 0.25, 8.0)
	await foto("encoge")
	await espera(func(): return mm._t_cartel < 0.0, 8.0)
	await espera(func(): return false, 3.0)
	await foto("burbuja")
	dice(mm._flecha.visible and not mm._tarjeta.visible, "queda la burbuja sola")
	toca(mm.BUR_P + Vector2.ONE * 37.0)
	dice(await espera(func(): return mm._abre >= 1.0, 2.0), "un toque de dedo la abre")
	pl.global_position = Vector3(-0.5, 0.85, -1.0)
	pl.set_look(-2.0, 0.0)
	await espera(func(): return false, 1.5)
	gw.aviso("La cabeza me da vueltas. Estoy… dentro de un armario.")
	await espera(func(): return false, 0.3)
	await foto("tarjeta")
	await espera(func(): return false, 0.4)
	toca(mm.BUR_P + Vector2.ONE * 37.0)
	dice(await espera(func(): return not mm._tarjeta.visible, 2.0), "otro toque la cierra")
	toca(mm.BUR_P + Vector2.ONE * 37.0)
	dice(await espera(func(): return mm._abre >= 1.0, 2.0) and await espera(func(): return not mm._tarjeta.visible, 9.0), "y sola se cierra a los 7 segundos")
	carga(F.PUERTA, {})
	pl.global_position = Vector3(-0.5, 0.85, 6.6)
	mira(GwRelato.CADENA)
	await espera(func(): return mm._t_cartel < 0.0 and mm._flecha.visible, 9.0)
	mira(GwRelato.CADENA)
	await espera(func(): return false, 0.8)
	gw.aviso("Una cadena nueva, por dentro. Alguien la estaba cortando: van tres eslabones marcados. Tomás. Sus herramientas siguen aquí.")
	await foto("accion")
	carga(F.CUNA, {"nora": true, "hoja": true, "abel": true})
	pl.global_position = Vector3(-0.5, 0.85, 3.0)
	pl.set_look(0.3, 0.0)
	await espera(func(): return mm._t_cartel < 0.0 and mm._flecha.visible, 9.0)
	await espera(func(): return false, 0.8)
	mm._abierta = 7.0
	await espera(func(): return false, 0.6)
	await foto("subir")
	dm.set_meta("no_ve", false)
	dm.global_position = Vector3(1.5, 0.83, 5.0)
	dm._poner(GwDamian.S.PERSIGUE)
	await espera(func(): return false, 0.7)
	await foto("corre")
