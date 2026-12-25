extends "res://tests/gw_relato.gd"
## El comienzo: la foto que se quema.
func _parte1() -> void:
	for q in [1.6, 4.0, 5.6, 7.2, 8.6, 9.6]:
		await espera(func(): return re.t >= q, 20.0)
		await foto("t%02d" % int(q * 10))
	dice(await espera(func(): return re._pro == null and re._foto_ini == null, 6.0), "acaba y se quita")
	await espera(func(): return re.t > 15.0, 10.0)
	await foto("despues")
