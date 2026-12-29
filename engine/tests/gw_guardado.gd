extends Node
## Carga cada partida guardada por gw_relato (RE_ESTADOS) en un juego nuevo y comprueba que sigue donde estaba: mismo paso, mismas cosas que
## tocar, Evan de pie en suelo firme. GG_DIR=carpeta [GG_SOLO=07,12]
var mal := 0
func _ready() -> void:
	var dir := OS.get_environment("GG_DIR")
	var solo := OS.get_environment("GG_SOLO").split(",", false)
	var l := Array(DirAccess.get_files_at(dir))
	l.sort()
	for n: String in l:
		if not solo.is_empty() and not n.get_basename() in solo:
			continue
		var d: Dictionary = str_to_var(FileAccess.get_file_as_string(dir + "/" + n))
		await _uno(n.get_basename(), d)
	print("GUARDADO %s" % ("OK" if mal == 0 else "MAL %d" % mal))
	get_tree().quit()

func _uno(n: String, d: Dictionary) -> void:
	seed(5)
	var gw: Node3D = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null or gw.partida.menu == null and not gw.partida.jugando:
		await get_tree().process_frame
	var pa: GwPartida = gw.partida
	Aether.save.set_value(GwPartida.CLAVE, JSON.parse_string(JSON.stringify(d["s"])))      # como en el teléfono: por el archivo solo pasan textos y números
	gw.damian.set_meta("no_ve", true)
	await pa._continuar()
	pa.prueba = true
	for i in 700:
		await get_tree().process_frame
	var pl: AetherPlayerFP = gw.player
	var re: GwRelato = pa.relato
	var ids: Array = re.puntos().map(func(o): return o["id"])
	var q: Array = d["s"]["punto"]["p"]
	var lejos := pl.global_position.distance_to(Vector3(q[0], q[1], q[2]))
	var falta: Array = (d["ids"] as Array).filter(func(x): return not x in ids)
	var sobra: Array = ids.filter(func(x): return not x in d["ids"])
	var bien: bool = int(re.fase) == int(d["s"]["relato"]["fase"]) and falta.is_empty() and lejos < 1.0 and pl.is_on_floor() and pa.objetivo() == d["obj"]
	if not bien:
		mal += 1
	print("GG %s paso %s → %d · se movió %.2f m · suelo %s · falta %s · sobra %s · «%s»%s" % ["bien " if bien else "FALLO", n, re.fase, lejos, pl.is_on_floor(), falta, sobra, pa.objetivo(), "" if pa.objetivo() == d["obj"] else " antes «%s»" % d["obj"]])
	gw.queue_free()
	for i in 5:
		await get_tree().process_frame
