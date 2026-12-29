extends "res://tests/gw_relato.gd"
## Las misiones, claras: para cada paso, qué dice la tarjeta, y siguiendo solo la marca (como alguien que se fía de la flecha) se llega
## al sitio. MI_SOLO=MESA,CAJA…  RE_FOTOS=carpeta para ver la pantalla.
var dm: GwDamian
func _pon3(p: Vector3) -> void:
	pl.global_position = p
	pl.velocity = Vector3.ZERO

func _parte1() -> void:
	await _prepara()
	pa.explorar = false
	pa.dif = 1
	dm = gw.damian
	pa.prueba = true
	var F := GwRelato.F
	var solo := OS.get_environment("MI_SOLO")
	var mm: GwMision = pa.mision
	mm.guia = 0      # con la marca SIEMPRE: cada misión tiene que llevar a su sitio exacto
	dm.set_meta("no_ve", true)
	gw.madre.set_meta("foto", true)
	var DES := {"MESA": Vector3(-1.75, 0.85, -3.3), "CORTAR": Vector3(8.4, -2.55, -1.3), "ROTA": Vector3(-0.5, 0.85, 7.0), "CASA": Vector3(-0.5, 0.85, -7.0), "FLASH": Vector3(-0.5, 0.85, 7.0), "CAJA": Vector3(-8.5, 7.95, 0.8), "CUNA": Vector3(-10.0, 0.85, 1.0),
		"ABRIR": Vector3(-8.5, 4.45, 5.0), "TORRE": Vector3(-10.0, 0.85, 1.0), "LUZ": Vector3(-9.6, 7.95, 5.0), "INES": Vector3(-9.6, 7.95, 5.0), "GENERADOR": Vector3(4.5, -2.55, 0.0), "DESPENSA": Vector3(8.0, -2.55, 5.5), "ESLABON": Vector3(4.5, 0.85, -6.9), "DECIDE": Vector3(-0.5, 0.85, 7.0)}
	for k: String in F.keys():
		if k == "NO" or solo != "" and not k in solo.split(","):
			continue
		var f: int = F[k]
		if f > F.SALIR:
			carga(f, _hechos(f))
		else:
			re.fase = f
		for d in gw.puertas.puertas:
			if String(d["id"]) in ["-1:-0.5:-9"] and f >= F.AGUA:
				d["libre"] = true
		if DES.has(k):
			_pon3(DES[k])
		await espera(func(): return false, 0.8)
		var m: Dictionary = mm.meta()
		if m.is_empty():
			dice(k in ["AGUA"], "%s: sin misión" % k)
			continue
		print("MI %-10s %s | %s | %s" % [k, m["t"], m["d"], mm._d.text])
		if m["p"] == Vector3.INF:
			continue
		if not DES.has(k):
			continue
		# se fía de la marca
		var n := 0
		var lv := mm._lv(pl.global_position)
		var pasos := PackedStringArray()
		while n < 60:
			n += 1
			mm._camino(pl.global_position, mm.meta()["p"])
			var h: Vector3 = mm.hito
			var a := pl.global_position
			if Vector2(a.x - h.x, a.z - h.z).length() < 0.8:
				if mm.hito_txt in ["SUBE", "BAJA"]:
					var l2 := mm._lv(mm.meta()["p"])
					var s := signi(GwMision.ORDEN.find(l2) - GwMision.ORDEN.find(lv)) if l2 != "ext" else signi(GwMision.ORDEN.find("0") - GwMision.ORDEN.find(lv))
					var nl: String = GwMision.ORDEN[GwMision.ORDEN.find(lv) + s]
					var q: Vector2 = mm._paso(lv, nl)[1]
					lv = nl
					_pon3(Vector3(q.x, {"-2": -7.95, "-1": -2.55, "0": 0.85, "1": 4.45, "2": 7.95}[nl], q.y))
					pasos.append(nl)
					await espera(func(): return false, 0.1)
					continue
				if h.distance_to(mm.meta()["p"]) < 0.5 or mm.hito_txt != "":
					break
			var v := Vector3(h.x - a.x, 0, h.z - a.z)
			_pon3(a + v)
			await get_tree().physics_frame
		var fin: Vector3 = mm.meta()["p"]
		var e := Vector2(pl.global_position.x - fin.x, pl.global_position.z - fin.z).length()
		dice(e < 2.6 and absf(pl.global_position.y - fin.y) < 3.0, "%s: la flecha lleva hasta %.1f m del sitio (%d marcas, plantas %s)" % [k, e, n, " ".join(pasos)])

func _hechos(f: int) -> Dictionary:
	var F := GwRelato.F
	var h := {}
	for x in [["mesa", F.RADIO], ["tomas", F.CORTAR], ["rota", F.ROTA], ["nora", F.VUELTA], ["hoja", F.VUELTA], ["abel", F.LUZ], ["golpe", F.INES], ["es_el", F.HUYE]]:
		if f >= int(x[1]):
			h[x[0]] = true
	return h
