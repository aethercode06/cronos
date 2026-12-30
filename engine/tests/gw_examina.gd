extends "res://tests/gw_relato.gd"
## EXAMINAR algo cogido, como en el teléfono (lo de detrás se oscurece). Con pantalla: RE_HASTA=1 RE_FOTOS=<carpeta> ZAREK_MOVIL=1 GW_SIN=bosque,veg
func _parte1() -> void:
	await _prepara()
	var fi: GwFisica = gw.fisica
	var mal := 0
	var hechos := 0
	var antes: CameraAttributes = pl.camera.attributes
	for rb: RigidBody3D in fi.cuerpos:
		if hechos >= 3 or not is_instance_valid(rb) or rb.mass > 2.5:
			continue
		var s: String = gw.sala_de(rb.global_position) if gw.has_method("sala_de") else ""
		if rb.global_position.y < 0.5 or rb.global_position.y > 3.5:
			continue
		pl.global_position = rb.global_position + Vector3(0.9, 0.0, 0.4)
		pl.global_position.y = 0.85
		pl.velocity = Vector3.ZERO
		mira(rb.global_position)
		await get_tree().process_frame
		fi.coger(rb)
		if fi.llevado == null:
			continue
		for i in 20: await get_tree().physics_frame
		await foto("lleva_%d" % hechos)
		fi.examinar(true)
		for i in 60: await get_tree().physics_frame
		await foto("examina_%d" % hechos)
		var bien := fi.examinando and fi.aparta > 0.9 and pl.camera.attributes == antes
		fi.examinar(false)
		for i in 10: await get_tree().physics_frame
		for i in 25: await get_tree().physics_frame
		bien = bien and not fi.examinando and fi.aparta < 0.1 and pl.camera.attributes == antes and not pl.frozen
		print("EX %s %s en %s" % ["bien" if bien else "MAL", fi._modelo_de(rb), s])
		mal += 0 if bien else 1
		fi.soltar(false)
		for i in 10: await get_tree().physics_frame
		hechos += 1
	print("EXAMINA OK" if mal == 0 and hechos > 0 else "EXAMINA MAL %d de %d" % [mal, hechos])
	get_tree().quit()
