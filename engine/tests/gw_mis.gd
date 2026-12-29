extends "res://tests/gw_relato.gd"
## Las 30 misiones, una a una, con el dedo, el ratón y el teclado de verdad. RE_HASTA=1 MI_SOLO=telefono,reja MI_MODO=dedo|raton|teclas (si no, por turnos).
## RE_FOTOS=carpeta: una foto de cada cosa. Imprime lo que tarda cada una.

func _parte1() -> void:
	await _prepara()
	dedo = PruebaDedo.new()
	add_child(dedo)
	dedo.g = re.gesto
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
		dedo.modo = OS.get_environment("MI_MODO") if OS.get_environment("MI_MODO") != "" else modos[k % 3]
		await _una(ms, id)
	print("MI en total, %.0f s con las manos puestas" % _manos)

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
	pa.salud = 45.0                  # con todos los botones que puede haber en pantalla: vendas, cerillas, cámara y flash
	pa.vendas = 2
	pa.bombillas = 3
	if not gw.historia.tiene("cámara de Abel") and id != "camara":
		gw.historia.llevo.append("cámara de Abel")
	pa._inv = 0.0
	gw.damian.estado = GwDamian.S.PATRULLA
	await espera(func(): return false, 0.6)
	await mision(id)
	await espera(func(): return false, 1.0)
