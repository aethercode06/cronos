extends "res://tests/gw_relato.gd"
## Las manos en cada cosa que se hace: MF_SOLO=corte,venda,… RE_FOTOS=carpeta (xvfb + opengl3).
func _toca(id: String) -> bool:
	var so := OS.get_environment("MF_SOLO")
	return so == "" or id in so.split(",")

func _pon2(p: Vector3, m: Vector3) -> void:
	pl.global_position = p
	pl.velocity = Vector3.ZERO
	for i in 40:
		mira(m)
		await get_tree().process_frame

func _saca(n: String, fs: Array) -> void:
	var k := 0
	for f in fs:
		while k < int(f):
			if re.gesto.abierto:
				_mueve_gesto(k / 60.0)
			elif re.corte.abierto:
				re.corte._apoya = true
				re.corte.mover(0.011 if k % 40 < 26 else 0.0)
			await get_tree().process_frame
			k += 1
		await foto("%s_%d" % [n, f])

func _parte1() -> void:
	await _prepara()
	gw.evan.mano.en_prueba = true
	gw.damian.sacar() if gw.damian.has_method("sacar") else null
	pa.explorar = false
	if _toca("corte"):
		carga(GwRelato.F.CORTAR)
		re.corte.i = 2
		re.corte.nueva = true
		re.corte.hecho = [1.0, 1.0, 0.0]
		await _pon2(Vector3(-0.5, 0.85, 7.6), GwRelato.CADENA)
		re.corte.abrir()
		await _saca("corte", [44, 90, 150])
		re.corte.cerrar()
	carga(GwRelato.F.CASA, {"nora": true, "hoja": true})
	pa._negro.color.a = 0.0
	if _toca("venda"):
		await _pon2(Vector3(0.4, 0.85, 0.6), Vector3(0.4, 1.9, -4))
		pa.vendas = 2
		pa.salud = 30.0
		pa.curar()
		await _saca("venda", [50, 75, 100, 132])
	if _toca("come"):
		pa.salud = 30.0
		await _pon2(Vector3(7.2, 0.85, -7.5), GwRelato.OLLA)
		re.hechos["olla"] = true
		re.usar({"id": "olla", "p": GwRelato.OLLA + Vector3(0, 0.15, 0)})
		await _saca("come", [32, 58])
	if _toca("bebe"):
		for i in [0, 1, 6]:
			var q: Vector3 = GwRelato.GRIFOS[i][0]
			var de: Vector3 = [Vector3(0, 0, 0.7), Vector3(0.7, 0, 0), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0, 0, -0.75)][i]
			await _pon2(Vector3(q.x, q.y - 0.83, q.z) + de, q)
			re._beber(i)
			await _saca("bebe%d" % i, [58, 100])
			for k in 60:
				await get_tree().process_frame
	if _toca("suelo"):
		await _pon2(Vector3(0.4, 0.85, 2.6), Vector3(0.4, 1.2, -4))
		pa.linterna.cae(Vector3(0.6, 1.0, -1.6))
		await _saca("cae", [14, 90])
		pa.linterna.coge()
		await _pon2(Vector3(0.4, 0.85, 2.6), Vector3(0.4, 0.6, 0))
		pa.linterna.deja()
		await _saca("deja", [40])
		pa.linterna.coge()
	if _toca("despensa"):
		carga(GwRelato.F.DESPENSA, {"nora": true, "hoja": true, "abel": true})
		re.parte6.montar_fase()
		await _pon2(Vector3(4.75, 0.85, -7.3), Vector3(4.75, 1.7, -5.5))
		await _saca("despensa", [30])
		await _pon2(Vector3(4.6, 0.85, -7.0), Vector3(3.42, 1.4, -7.0))
		await _saca("bandeja", [30])
		carga(GwRelato.F.CASA, {"nora": true, "hoja": true})
	if _toca("gancho"):
		re.aplicar({"fase": GwRelato.F.TALLER, "radio": true, "bateria": 100.0, "hechos": {"mesa": true}})
		pa._negro.color.a = 0.0
		await _pon2(GwRelato.GANCHO + Vector3(-1.9, 0.0, 1.2), GwRelato.GANCHO + Vector3(0, 1.3, 0))
		await _saca("gancho", [6, 130])
		pa.linterna.coge()
		carga(GwRelato.F.CASA, {"nora": true, "hoja": true})
	if _toca("lanza"):
		await _pon2(Vector3(0.4, 0.85, 0.6), Vector3(0.4, 1.9, -4))
		gw.evan.mano.accion("lanzar")
		await _saca("lanza", [3, 9, 18])
	if _toca("ganzua"):
		var d: Dictionary = gw.puertas.por_id("0:-10:2")
		d["libre"] = false
		await _pon2(Vector3(-10.0, 0.82, 3.1), gw.puertas.centro(d))
		gw.puertas.usar({"d": d}, pl.global_position)
		await espera(func(): return re.gesto.abierto, 1.5)
		await _saca("ganzua", [70])
		re.gesto.cerrar()
	for id in GwGesto.MANO:
		if id in ["ganzua", "hog2", "lazo", "red"] or not _toca("g_" + id):
			continue
		# cada postura delante de una pared cualquiera: que la mano quede en su sitio y no tape lo que se hace
		var ti: String = {"cepo": "quieto", "hilo": "quieto", "borne": "gira", "atar": "gira", "llenar": "quieto", "mano": "quieto", "empapar": "frota"}.get(id, "tira")
		await _pon2(Vector3(7.2, 0.85, -7.5), GwRelato.OLLA)
		re.gesto.abrir({"id": id, "tipo": ti, "dir": Vector2.DOWN, "meta": 50.0, "ojo": GwRelato.OLLA + Vector3(0.15, 0.55, 0.6), "mira": GwRelato.OLLA + Vector3(0, 0.12, 0), "txt": id})
		await _saca("g_" + id, [55, 66])
		re.gesto.cerrar()
	get_tree().quit()
