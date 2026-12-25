## La instalación eléctrica de GREYWOOD (la coloca tools/greywood/amueblar.py en amueblado.json):
## - cada sala de la casa tiene su luz de techo (arañas, colgantes, bombillas desnudas) y a veces apliques, y un
##   interruptor de latón junto a la puerta que enciende o apaga toda la sala;
## - las lámparas de mesa y de pie se encienden en la propia lámpara (la llavecita del portalámparas);
## - en el sótano (Instalaciones), al lado del cuadro de fusibles, el interruptor general de cuchillas corta la
##   corriente de toda la casa;
## - al empezar, unas salas tienen la luz dada y otras no; algunas bombillas están fundidas y otras fallan.
## Las luces de verdad (OmniLight3D) y su brillo las lleva GwInterior; aquí, el estado y lo que se toca.
class_name GwElectricidad
extends Node3D

const KIT := "res://zarek/kit/"
## los interruptores, algo más grandes que uno de verdad (en la pantalla del teléfono uno de 10 cm casi no se ve)
const ESCALA_INT := 1.35
var interior: GwInterior
var corriente := true
var averia := false       # la línea de la calle está cortada: el general no hace nada
var circuitos := {}       # id -> {on, lv, sala, lampara, p}
var interruptores: Array = []   # {c, nodo, palanca, pos, normal}
var cuadro := {}          # {nodo, palanca, pos, normal}
var objetivo := {}        # lo que se puede tocar ahora mismo
var lbl: Label
var _t_aviso := 0.0

func construir(d: Dictionary, inter: GwInterior) -> void:
	interior = inter
	circuitos = d.get("circuitos", {})
	var base: PackedScene = load(KIT + "interruptor_base.glb")
	var pal: PackedScene = load(KIT + "interruptor_palanca.glb")
	for it in d.get("interruptores", []):
		var p: Array = it["p"]
		var n := Node3D.new()
		n.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		n.rotation.y = float(it["r"])
		n.scale = Vector3.ONE * ESCALA_INT
		add_child(n)
		var b := base.instantiate()
		n.add_child(b)
		var pv := Node3D.new()
		pv.position = Vector3(0, 0, 0.047)
		n.add_child(pv)
		pv.add_child(pal.instantiate())
		_capa(n)
		var e := {"c": String(it["c"]), "nodo": n, "palanca": pv, "pos": n.position + n.basis.z.normalized() * 0.06, "normal": n.basis.z.normalized()}
		interruptores.append(e)
	var cu: Dictionary = d.get("cuadro", {})
	if not cu.is_empty():
		var p: Array = cu["p"]
		var n := Node3D.new()
		n.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		n.rotation.y = float(cu["r"])
		add_child(n)
		n.add_child((load(KIT + "cuchillas_base.glb") as PackedScene).instantiate())
		var pv := Node3D.new()
		pv.position = Vector3(0, -0.11, 0.052)
		n.add_child(pv)
		pv.add_child((load(KIT + "cuchillas_palanca.glb") as PackedScene).instantiate())
		_capa(n)
		cuadro = {"nodo": n, "palanca": pv, "pos": n.position + n.basis.z * 0.12, "normal": n.basis.z}
	_mats(self)
	for it in interruptores:
		_poner_palanca(it, false)
	_poner_cuchillas(false)
	interior.circ_on = {}
	for cid in circuitos:
		interior.circ_on[cid] = bool(circuitos[cid]["on"])
	interior.corriente = corriente
	interior.aplicar_estado()
	print("GREYWOOD electricidad: %d circuitos (%d con la luz dada) · %d interruptores · cuadro %s" % [circuitos.size(),
		circuitos.values().filter(func(c): return bool(c["on"])).size(), interruptores.size(), "sí" if not cuadro.is_empty() else "no"])

func _capa(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = GwInterior.CAPA_MUEBLES
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(mi as MeshInstance3D).visibility_range_end = 14.0

## Materiales del kit (latón, porcelana, madera, pizarra, cobre...).
func _mats(raiz: Node) -> void:
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		for i in g.mesh.get_surface_count():
			var m := g.mesh.surface_get_material(i)
			var km := interior._mat_kit(m.resource_name if m else "")
			if km:
				g.set_surface_override_material(i, km)

# ------------------------------------------------------------------ estado
func sala_encendida(cid: String) -> bool:
	return bool(circuitos.get(cid, {}).get("on", false))

## (ines.gd) El generador del sótano: da luz solo abajo, y cada sala se enciende con su interruptor.
func generador(si: bool) -> void:
	averia = true
	corriente = si
	interior.corriente = si
	interior.solo_lv = "-1"
	interior.aplicar_estado()

## Apaga una sala (la madre, al pasar).
func apagar(cid: String) -> void:
	if not sala_encendida(cid):
		return
	circuitos[cid]["on"] = false
	interior.circ_on[cid] = false
	for o in interruptores:
		if o["c"] == cid:
			_poner_palanca(o, true)
			ZarekSonido.en(self, "interruptor", o["pos"], 0.0, 26.0, 0.9)
			break
	interior.aplicar_estado()

func pulsar_interruptor(it: Dictionary) -> void:
	var cid: String = it["c"]
	var on := not sala_encendida(cid)
	circuitos[cid]["on"] = on
	interior.circ_on[cid] = on
	for o in interruptores:
		if o["c"] == cid:
			_poner_palanca(o, true)
	ZarekSonido.en(self, "interruptor", it["pos"], -6.0, 14.0, randf_range(0.95, 1.08))
	interior.aplicar_estado()
	if on:
		if averia and (not corriente or interior.solo_lv != "" and String(circuitos[cid]["lv"]) != interior.solo_lv):
			aviso("Aquí no llega la corriente")
		elif not corriente:
			aviso("No hay corriente: el general del cuadro está bajado (sótano, Instalaciones)")
		elif interior.todas_fundidas(cid):
			aviso("No se enciende: la bombilla está fundida")

func pulsar_lampara(cid: String) -> void:
	var on := not sala_encendida(cid)
	circuitos[cid]["on"] = on
	interior.circ_on[cid] = on
	var p: Array = circuitos[cid]["p"]
	ZarekSonido.en(self, "interruptor", Vector3(float(p[0]), float(p[1]), float(p[2])), -10.0, 10.0, 1.35)
	interior.aplicar_estado()
	if on and not corriente and not averia:
		aviso("No hay corriente: el general del cuadro está bajado (sótano, Instalaciones)")

func pulsar_general() -> void:
	if averia:
		_poner_cuchillas(true)
		ZarekSonido.en(self, "impacto_metal", cuadro["pos"], -2.0, 30.0, 0.7)
		aviso("Sube y baja, y nada. No llega corriente de fuera: han cortado la línea")
		return
	corriente = not corriente
	interior.corriente = corriente
	_poner_cuchillas(true)
	ZarekSonido.en(self, "impacto_metal", cuadro["pos"], -2.0, 30.0, 0.7)
	ZarekSonido.en(self, "interruptor", cuadro["pos"], 0.0, 20.0, 0.6)
	interior.aplicar_estado()
	aviso("Has cortado la corriente de toda la casa" if not corriente else "Vuelve la corriente")

func _poner_palanca(it: Dictionary, animar: bool) -> void:
	var ang := -0.5 if sala_encendida(it["c"]) else 0.5
	var pv: Node3D = it["palanca"]
	if animar:
		create_tween().tween_property(pv, "rotation:x", ang, 0.08)
	else:
		pv.rotation.x = ang

func _poner_cuchillas(animar: bool) -> void:
	if cuadro.is_empty():
		return
	var pv: Node3D = cuadro["palanca"]
	var ang := 0.0 if corriente else 1.25
	if animar:
		var tw := create_tween()
		tw.tween_property(pv, "rotation:x", ang, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		pv.rotation.x = ang

# ------------------------------------------------------------------ qué se puede tocar
## Lo más cercano delante de la cámara a menos de 1,9 m (interruptor, lámpara o el general).
func buscar(cam: Camera3D) -> Dictionary:
	var o := cam.global_position
	var f := -cam.global_transform.basis.z
	var mejor := {}
	var bs := 99.0
	for it in interruptores:
		var s := _puntua(o, f, it["pos"], 1.9, 0.82)
		# solo por delante de la pared
		if s < bs and (o - (it["pos"] as Vector3)).dot(it["normal"]) > 0.0:
			bs = s
			mejor = {"k": "interruptor", "it": it}
	for cid in circuitos:
		var c: Dictionary = circuitos[cid]
		if not bool(c.get("lampara", false)):
			continue
		var p: Array = c["p"]
		var s := _puntua(o, f, Vector3(float(p[0]), float(p[1]) - 0.08, float(p[2])), 2.1, 0.75)
		if s < bs:
			bs = s
			mejor = {"k": "lampara", "c": cid}
	if not cuadro.is_empty():
		var s := _puntua(o, f, cuadro["pos"], 2.0, 0.75)
		if s < bs and (o - (cuadro["pos"] as Vector3)).dot(cuadro["normal"]) > 0.0:
			bs = s
			mejor = {"k": "general"}
	if not mejor.is_empty():
		mejor["s"] = bs
	return mejor

func _puntua(o: Vector3, f: Vector3, p: Vector3, alcance: float, cos_min: float) -> float:
	var d := p - o
	var dist := d.length()
	if dist > alcance or dist < 0.05:
		return 99.0
	var c := f.dot(d / dist)
	if c < cos_min:
		return 99.0
	return dist * (1.0 + (1.0 - c) * 4.0)

func texto(obj: Dictionary) -> String:
	match String(obj.get("k", "")):
		"interruptor":
			return "APAGAR" if sala_encendida(obj["it"]["c"]) else "ENCENDER"
		"lampara":
			return "APAGAR" if sala_encendida(obj["c"]) else "ENCENDER"
		"general":
			return "CORTAR" if corriente else "DAR LUZ"
	return ""

func usar(obj: Dictionary) -> void:
	match String(obj.get("k", "")):
		"interruptor":
			pulsar_interruptor(obj["it"])
			var ci: Dictionary = circuitos[obj["it"]["c"]]
			var dm = get_parent().get("damian")
			if ci["on"] and dm != null:
				ci["evan"] = dm.t_reloj
			else:
				ci.erase("evan")
		"lampara":
			pulsar_lampara(obj["c"])
		"general":
			pulsar_general()

func aviso(t: String) -> void:
	var pa = get_parent().get("partida")
	if pa and pa.burbujas:      # en su burbuja (burbujas.gd)
		if lbl:
			lbl.text = t
		pa.burbujas.di(t)
		return
	if lbl:
		lbl.text = t
		lbl.modulate.a = 1.0
		# el fondo, a la medida de lo que dice
		var an := minf(780.0, lbl.get_theme_font("font").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.get_theme_font_size("font_size")).x + 134.0)
		lbl.offset_left = -an / 2.0
		lbl.offset_right = an / 2.0
		lbl.offset_top = lbl.offset_bottom - 10.0
	_t_aviso = clampf(2.0 + t.length() / 18.0, 3.5, 12.0)

func tick(delta: float) -> void:
	var juego = get_parent()
	if lbl and juego.historia and juego.ui:
		lbl.visible = juego.ui.visible and not juego.historia.panel.visible and (juego.partida == null or juego.partida.acertijos.activo == "")
	if lbl and _t_aviso > 0.0:
		_t_aviso -= delta
		if _t_aviso < 0.6:
			lbl.modulate.a = maxf(0.0, _t_aviso / 0.6)
