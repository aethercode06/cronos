extends "res://tests/gw_relato.gd"
## El color de cada parte y de cada sitio (color.gd). CO=partes|sitios
func _parte1() -> void:
	await _prepara()
	carga(GwRelato.F.LLAVE, {})
	await get_tree().process_frame
	pa.mision.visible = false
	gw.damian.global_position = Vector3(8, -2.6, -7)
	gw.damian.set_meta("no_ve", true)
	gw.flash.visible = true
	var co := OS.get_environment("CO")
	if co != "sitios":
		pl.global_position = Vector3(-0.5, 0.85, 6.5)
		mira(Vector3(-0.8, 2.0, -4.0))
		for f in [GwRelato.F.ARMARIO, GwRelato.F.LLAVE, GwRelato.F.ROTA, GwRelato.F.FLASH, GwRelato.F.INES, GwRelato.F.DESPENSA]:
			re.fase = f
			pa.color._puesto = false
			pa.color._t = 0.0
			await espera(func(): return false, 0.3)
			await foto("parte_%d" % f)
	else:
		for q in [["cocina", GwRelato.F.LLAVE, Vector3(5.0, 0.85, -5.0), Vector3(7.0, 1.6, -8.6)], ["taller", GwRelato.F.CORTAR, Vector3(7.0, -2.5, -7.0), Vector3(9.0, -1.4, -3.5)], ["fuera", GwRelato.F.BOSQUE, Vector3(2.0, 0.1, 22.0), Vector3(-1.0, 4.0, 9.0)], ["pasillo", GwRelato.F.INES, Vector3(2.4, 4.45, -5.5), Vector3(0.0, 5.6, 4.0)]]:
			re.fase = q[1]
			pl.global_position = q[2]
			mira(q[3])
			await espera(func(): return false, 0.5)
			mira(q[3])
			pa.color._puesto = false
			pa.color._t = 0.0
			await espera(func(): return false, 0.2)
			await foto(q[0])
