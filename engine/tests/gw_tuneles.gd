extends "res://tests/gw_relato.gd"
## Anda todos los túneles con el mando y la física de verdad, de ida y vuelta: que se quepa. TU_SIN=1: sin agacharse solo ni con botón (como en la 15).
func _parte1() -> void:
	await _prepara()
	pa.explorar = false
	pa.prueba = false
	pa.dif = 1
	gw.madre.set_meta("foto", true)
	var mu: GwMundo = pa.lugares.mundo
	if OS.get_environment("TU_SIN") != "":
		pa.set_meta("sin_techo", true)
	carga(GwRelato.F.AGUA, {})
	mu.abrir_cueva()
	for id in re.mis.lista:      # la compuerta y la reja, abiertas
		re.mis.salta(id)
	for i in 40:
		await get_tree().physics_frame
	pl.frozen = false
	for n: String in mu.ejes:
		if OS.get_environment("TU_SOLO") != "" and not OS.get_environment("TU_SOLO") in n:
			continue
		var l: Array = mu.ejes[n].duplicate()
		if n == "Fondo del pozo":
			l = l.slice(3)            # el nicho ciego del fondo no es paso
		if n == "Cueva":
			l = l.slice(4)
		for ida in 2:
			if ida == 1:
				l.reverse()
			await _recorre(n + (" (ida)" if ida == 0 else " (vuelta)"), l)
func _recorre(n: String, l: Array) -> void:
	pl.move_override = Vector2.ZERO
	pl.crouching = false
	await pon((l[1] as Vector3) + Vector3(0, 0.12, 0))
	var agach := 0.0
	var t := 0.0
	for i in range(2, l.size() - 1):
		var q: Vector3 = l[i]
		var a := pl.global_position
		var quieto := 0.0
		while Vector2(pl.global_position.x - q.x, pl.global_position.z - q.z).length() > 0.3:
			var v: Vector3 = q - pl.global_position
			pl.set_look(atan2(-v.x, -v.z), 0.0)
			pl.move_override = Vector2(0, -0.98)
			await get_tree().physics_frame
			t += get_process_delta_time()
			quieto += get_process_delta_time()
			if pl.crouching:
				agach += get_process_delta_time()
			if pl.global_position.distance_to(a) > 0.2:
				a = pl.global_position
				quieto = 0.0
			if quieto > 2.5:
				pl.move_override = Vector2.ZERO
				for al: float in [0.3, 0.9, 1.5]:
					for an in 8:
						var o := pl.global_position + Vector3(0, al, 0)
						var dd := Vector3(cos(an * PI / 4), 0, sin(an * PI / 4))
						var h := gw.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dd * 0.6, 1))
						if not h.is_empty():
							var sh = h["collider"].shape_owner_get_owner(h["collider"].shape_find_owner(h["shape"]))
							print("TU a %.1f m de alto, hacia (%.1f, %.1f), a %.2f m: %s %s %s" % [al, dd.x, dd.z, o.distance_to(h["position"]), sh.name, sh.shape.get_class(), sh.global_position.snapped(Vector3.ONE * 0.1)])
				dice(false, "%s: NO CABE en %s (punto %d de %d, agachado %s, cápsula %.2f)" % [n, pl.global_position.snapped(Vector3.ONE * 0.1), i, l.size(), pl.crouching, (pl._shape.shape as CapsuleShape3D).height])
				return
	pl.move_override = Vector2.ZERO
	await espera(func(): return false, 0.3)
	dice(true, "%s: pasa en %.0f s (%.0f s agachado), acaba %s" % [n, t, agach, "agachado" if pl.crouching else "de pie"])
