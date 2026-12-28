extends "res://tests/gw_relato.gd"
## Fotos en sitios cualesquiera con la partida montada: SI_PUNTOS="nombre,x,y,z,mx,my,mz;…" (los pies de Evan y adónde mira). SI_FASE=n.
## SI_CUERDA=1 deja atada la cuerda del pozo.
func _parte1() -> void:
	await _prepara()
	gw.damian.set_physics_process(false)
	gw.damian.visible = false
	gw.damian.set_meta("no_ve", true)
	var f := int(OS.get_environment("SI_FASE")) if OS.get_environment("SI_FASE") != "" else int(GwRelato.F.POZO)
	carga(f, {"nora": true, "hoja": true})
	re.recolocar()
	if OS.get_environment("SI_CUERDA") != "":
		pa.lugares.mundo.cuerda.visible = true
		pa.lugares.mundo.ata(1.0)
	for l in OS.get_environment("SI_PUNTOS").replace("/", ";").split(";"):
		var q := l.split(",")
		var p := Vector3(float(q[1]), float(q[2]), float(q[3]))
		var m := Vector3(float(q[4]), float(q[5]), float(q[6]))
		if OS.get_environment("SI_LUZ") != "":      # n = la linterna apagada en este sitio
			gw.flash.visible = q.size() < 8
			pa.linterna.set("apagada", q.size() >= 8)
		for i in 40:
			pl.global_position = p
			pl.velocity = Vector3.ZERO
			mira(m)
			await get_tree().process_frame
		await foto(q[0])
	get_tree().quit()
