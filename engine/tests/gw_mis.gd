extends "res://tests/gw_relato.gd"
## Las 30 misiones, una a una, con el dedo, el ratón y el teclado de verdad. RE_HASTA=1 MI_SOLO=telefono,reja MI_MODO=dedo|raton|teclas (si no, por turnos).
## RE_FOTOS=carpeta: una foto de cada cosa. Imprime lo que tarda cada una.
var de: PruebaDedo
var total := 0.0

func _parte1() -> void:
	await _prepara()
	de = PruebaDedo.new()
	add_child(de)
	de.g = re.gesto
	var ms: GwMisiones = re.mis
	var solo := OS.get_environment("MI_SOLO").split(",", false)
	var modos := ["dedo", "raton", "teclas"]
	gw.damian.set_meta("no_ve", true)
	print("MI %d misiones" % ms.lista.size())
	var k := 0
	for id in ms.orden:
		k += 1
		if not solo.is_empty() and not id in solo:
			continue
		de.modo = OS.get_environment("MI_MODO") if OS.get_environment("MI_MODO") != "" else modos[k % 3]
		await _una(ms, id)
	print("MI en total, %.0f s con las manos puestas" % total)

## Lo que tiene que haber pasado antes para que la misión exista.
const ANTES := {"telefono": {"telefono": true}, "tronco": {}, "nora": {"nora": true, "hoja": true, "mochila_nora": true}, "caja_nora": {}, "camara": {"abel": true}, "ventana": {"abel": true}, "bujia": {"tose": true}, "capo": {"tablas_fuera": true, "clavada": true}, "bisagras": {"tomas": true}}
func _una(ms: GwMisiones, id: String) -> void:
	var m: Dictionary = ms.lista[id]
	var f := int(m["de"])
	pa.preso = false
	carga(f, ANTES.get(id, {}))

	for x in ANTES.get(id, {}):
		re.hechos[x] = ANTES[id][x]
	if id == "afila":
		re.corte.i = 1
	if id == "nora":
		pass
	if id in ["cables", "vapor"]:
		re.parte5._en_marcha(false)
		re.parte5.montar_fase()
	for o in ms.orden:
		if o != id and ms.lista[o].get("frena", false) and int(ms.lista[o]["de"]) <= f:
			if o == "compuerta" or o == "vapor" or o == "afila":
				ms.salta(o)
	pa.salud = 100.0
	pa._inv = 0.0
	gw.damian.estado = GwDamian.S.PATRULLA
	await espera(func(): return false, 0.6)
	if not ms.viva(id):
		dice(false, "%s: no está viva en la fase %d" % [id, re.fase])
		return
	var t0 := total
	var vueltas := 0
	while not ms.hecha(id) and vueltas < 24:
		vueltas += 1
		var l := ms.activos(id)
		var i: int = l[0]
		var q: Dictionary = m["pasos"][i]
		await espera(func(): return false, 0.5)
		var me: Dictionary = ms.meta() if m.get("frena", false) else {}
		if m.get("frena", false) and me.is_empty() and not m.has("calla"):
			dice(false, "%s: la burbuja no dice nada" % id)
		if q["k"] == "ve":
			pl.global_position = ms.donde(id, i) + Vector3(0.5, 0.1, 0.5)
			if not await espera(func(): return ms.paso_hecho(id, i), 3.0):
				dice(false, "%s · %d ve: no se cumple" % [id, i])
				return
			continue
		if q["k"] == "coge" and not await espera(func(): return ms.nodos.has("%s_%d" % [id, i]), 2.0):
			dice(false, "%s · %d: no sale «%s»" % [id, i, q["txt"]])
			ms.cumple(id, i)
			continue
		if not await _acerca(ms, id, i):
			dice(false, "%s · %d: no se puede tocar «%s» en %s" % [id, i, q["txt"], ms.donde(id, i)])
			ms.cumple(id, i)
			continue
		var o: Dictionary = pa.buscar(pl.camera)
		if q["k"] != "hace" or dir != "":
			await foto("%s_%d_%s" % [id, i, q["k"]])
		pa.usar(o)
		await get_tree().process_frame
		if q["k"] == "hace":
			var ta := 0.0
			var n := 0
			while not ms.paso_hecho(id, i) and n < 14:
				n += 1
				if re.gesto.abierto:
					var ti := String(re.gesto._g["tipo"])
					if dir != "":
						for z in 75:
							await get_tree().process_frame
						await foto("%s_%d_%d_%s" % [id, i, n, ti])
					re.gesto.cerrar() if false else null
					var g0: Dictionary = re.gesto._g
					var s := await _haz_uno()
					if s < 0.0:
						dice(false, "%s · %d · %s (%s): no se acaba (%.2f)" % [id, i, ti, de.modo, re.gesto.k])
						re.gesto.cerrar(true)
					ta += maxf(0.0, s)
				if not await espera(func(): return re.gesto.abierto or ms.paso_hecho(id, i), 22.0):
					break
			total += ta
			if not ms.paso_hecho(id, i):
				dice(false, "%s · %d: «%s» no llega al final" % [id, i, q["txt"]])
				ms.cumple(id, i)
			elif dir != "":
				await espera(func(): return false, 0.8)
				await foto("%s_%d_fin" % [id, i])
		elif not ms.paso_hecho(id, i):
			dice(false, "%s · %d: usar no lo cumple" % [id, i])
			ms.cumple(id, i)
		if gw.historia.panel.visible:
			gw.historia.cerrar_nota()
	dice(ms.hecha(id), "%-12s %-6s %2d pasos, %.0f s de manos · salud %.0f" % [id, de.modo, m["pasos"].size(), total - t0, pa.salud])
	await espera(func(): return false, 1.0)

## Un gesto solo (los que van en cadena, de uno en uno, para la foto).
func _haz_uno() -> float:
	var g0: Dictionary = re.gesto._g
	var t := 0.0
	de.t = 0.0
	while re.gesto.abierto and is_same(re.gesto._g, g0) and t < 80.0:
		if de.t > 0.65:
			de._uno(1.0 / 60.0)
		await get_tree().process_frame
		de.t += 1.0 / 60.0
		t += 1.0 / 60.0
	de._suelta()
	await get_tree().process_frame
	return t if not (re.gesto.abierto and is_same(re.gesto._g, g0)) else -1.0

## Se pone donde cabe una persona y desde donde se puede tocar.
func _acerca(ms: GwMisiones, id: String, i: int) -> bool:
	var p := ms.donde(id, i)
	var w := gw.get_world_3d().direct_space_state
	var cs := CapsuleShape3D.new()
	cs.radius = 0.27
	cs.height = 1.45
	for r in [1.15, 0.85, 1.5, 1.85]:
		for k in 16:
			var a := TAU * k / 16.0
			var q := p + Vector3(cos(a) * r, 0, sin(a) * r)
			var h := w.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.45, 0), q - Vector3(0, 2.6, 0), 1))
			if h.is_empty() or (h["normal"] as Vector3).y < 0.7:
				continue
			var s: Vector3 = h["position"]
			var qs := PhysicsShapeQueryParameters3D.new()
			qs.shape = cs
			qs.collision_mask = 1
			qs.transform = Transform3D(Basis(), s + Vector3(0, 0.9, 0))
			if not w.intersect_shape(qs, 1).is_empty():
				continue
			pl.crouching = false
			await pon(s + Vector3(0, 0.05, 0))
			mira(p + Vector3(0, 0.04, 0))
			for z in 4:
				await get_tree().process_frame
			mira(p + Vector3(0, 0.04, 0))
			await get_tree().process_frame
			var o: Dictionary = pa.buscar(pl.camera)
			if String(o.get("id", "")) == "mis_%s_%d" % [id, i]:
				return true
	print("MI   aquí sale: ", pa.buscar(pl.camera).get("txt", "nada"))
	return false
