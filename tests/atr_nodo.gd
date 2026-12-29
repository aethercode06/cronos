extends Node
## Se cuelga del juego en cualquier prueba (ATR=1) y al salir dice qué parte de los dos se ha metido en algo.
var gw: Node3D
var atr = preload("res://tests/atraviesa.gd").new()
static func pon(g: Node3D) -> void:
	if OS.get_environment("ATR") == "":
		return
	var n = load("res://tests/atr_nodo.gd").new()
	n.gw = g
	g.add_child(n)
func _physics_process(_d: float) -> void:
	var dm = gw.get("damian")
	var ma = gw.get("madre")
	var fuera: Array[RID] = [gw.player.get_rid()]
	for n in [dm, ma]:
		if n and n is CollisionObject3D:
			fuera.append(n.get_rid())
	if dm and dm.visible and dm.model:
		atr.mira("Damian", dm.model.esqueleto, fuera, "%s · e%d" % [dm.model.anim.current_animation, dm.estado], dm.model._nodo_arma, 0.52)
	for n in [dm, ma]:
		if n and n.visible and n.model:
			var lv: String = n.planta if n == dm else n._planta
			var niv: Dictionary = gw.datos["niveles"]
			if niv.has(lv):
				var y: float = n.global_position.y
				if y < float(niv[lv]["y"]) - 0.35 and gw.damian.escalera_cerca(n.global_position).is_empty() and Engine.get_physics_frames() % 10 == 0:
					print("HUNDIDO %s y %.2f planta %s en %s anim %s estado %s" % ["Damian" if n == dm else "Madre", y, lv, n.global_position.snapped(Vector3.ONE * 0.1), n.model.anim.current_animation, n.estado if n == dm else n.caza])
	if ma and ma.visible and ma.model:
		atr.mira("Madre", ma.model.esqueleto, fuera, "%s · %s" % [ma.model.anim.current_animation, GwMadre.C.keys()[ma.caza]])
func _exit_tree() -> void:
	atr.dice()
