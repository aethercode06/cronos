extends RefCounted
## Mide si un cuerpo se mete en algo: rayos de hueso a hueso (caderas → pecho → cabeza, hombro → codo → mano → punta del arma, cadera →
## rodilla → pie). Si algo sólido corta el rayo, lo que queda al otro lado está metido. Junta por quién, qué parte y contra qué.
const M := "mixamorig_"
const TRAMOS := [["Hips", "Spine2", "torso"], ["Spine2", "Head", "cabeza"], ["Spine2", "LeftArm", "hombro"], ["LeftArm", "LeftForeArm", "codo"], ["LeftForeArm", "LeftHand", "mano"],
	["Spine2", "RightArm", "hombro"], ["RightArm", "RightForeArm", "codo"], ["RightForeArm", "RightHand", "mano"], ["Hips", "LeftLeg", "rodilla"], ["LeftLeg", "LeftFoot", "pie"], ["Hips", "RightLeg", "rodilla"], ["RightLeg", "RightFoot", "pie"]]
var _ix := {}
var tabla := {}          # "quién|parte|qué" -> {n, hondo, p, t, anim}
var muestras := {}
var _antes := {}

func _hueso(sk: Skeleton3D, n: String) -> int:
	var k := "%d%s" % [sk.get_instance_id(), n]
	if not _ix.has(k):
		var i := sk.find_bone(M + n)
		if i < 0:
			i = sk.find_bone("mixamorig:" + n)
		_ix[k] = i
	return _ix[k]

static func nombre(c: Node) -> String:
	var ns: PackedStringArray = []
	var n := c
	while n and ns.size() < 3 and not n is Window:
		if not String(n.name).begins_with("@"):
			ns.append(String(n.name))
		n = n.get_parent()
	return " < ".join(ns)

## Los huesos tal como se dibujan: la postura final solo se puede leer al acabar los modificadores (la que devuelve el esqueleto en cualquier otro
## momento es la de la animación, sin lo que apartan las manos y el cuerpo).
var _final := {}
func _guarda(sk: Skeleton3D) -> void:
	var d := {}
	for t in TRAMOS:
		for k in 2:
			var i := _hueso(sk, t[k])
			if i >= 0:
				d[i] = sk.global_transform * sk.get_bone_global_pose(i).origin
	_final[sk] = d

func mira(quien: String, sk: Skeleton3D, fuera: Array[RID], que_hace: String, arma: Node3D = null, largo := 0.0) -> void:
	muestras[quien] = int(muestras.get(quien, 0)) + 1
	if not _final.has(sk):
		sk.skeleton_updated.connect(_guarda.bind(sk))
		_final[sk] = {}
		return
	var fi: Dictionary = _final[sk]
	if fi.is_empty():
		return
	var sp := sk.get_world_3d().direct_space_state
	var tr := []
	for t in TRAMOS:
		var a := _hueso(sk, t[0])
		var b := _hueso(sk, t[1])
		if a >= 0 and b >= 0:
			tr.append([fi[a], fi[b], t[2]])
	if arma and arma.is_visible_in_tree():
		tr.append([arma.global_position, arma.global_position + arma.global_basis.y.normalized() * largo, "arma"])
	for t in tr:
		var q := PhysicsRayQueryParameters3D.create(t[0], t[1], 1, fuera)
		var r := sp.intersect_ray(q)
		if r.is_empty():
			continue
		apunta(quien, t[2], r["collider"], (r["position"] as Vector3).distance_to(t[1]), t[1], que_hace)

func apunta(quien: String, parte: String, c: Node, hondo: float, p: Vector3, que_hace: String) -> void:
	if hondo < 0.03:
		return
	if OS.get_environment("ATR_PUERTAS") != "" and hondo > 0.25 and quien == "Damian" and parte in ["pie", "rodilla"] and nombre(c).begins_with("Puertas"):
		var g: Node = c
		while g and g.get("damian") == null:
			g = g.get_parent()
		var pu = g.puertas
		for d in pu.puertas:
			for h in d["nodos"]:
				if (h["piv"] as Node).is_ancestor_of(c):
					var dm = g.damian
					var dd: Dictionary = d.duplicate()
					dd.erase("nodos")
					print("PUD ", dd, " prisa ", dm.prisa, " esc ", dm._esc, " escena ", dm.escena, " carga ", dm.carga)
					print("PU %d %s ang %.2f abierta %s abre %s · %s nodo %s vel %s estado %d %s rodeo %.1f cam %s" % [Engine.get_physics_frames(), d["id"], h["ang"], d["abierta"], dm._abre.get("k", dm._abre.keys()), que_hace, dm.global_position.snapped(Vector3.ONE*0.01), dm.velocity.snapped(Vector3.ONE*0.1), dm.estado, String(dm.tarea.get("que","")), dm._t_rodeo, dm._cita.get("que","-") ])
	var k := "%s|%s|%s" % [quien, parte, nombre(c)]
	if not tabla.has(k):
		tabla[k] = {"n": 0, "hondo": 0.0, "p": p, "anim": que_hace}
	var e: Dictionary = tabla[k]
	e["n"] += 1
	if hondo > e["hondo"]:
		e["hondo"] = hondo
		e["p"] = p
		e["anim"] = que_hace

func dice() -> void:
	print("ATR muestras ", muestras)
	var ks := tabla.keys()
	ks.sort_custom(func(a, b): return tabla[a]["n"] * tabla[a]["hondo"] > tabla[b]["n"] * tabla[b]["hondo"])
	for k in ks.slice(0, 160):
		var e: Dictionary = tabla[k]
		print("ATR %4d veces · %2.0f cm · %s · (%.2f, %.2f, %.2f) · %s" % [e["n"], e["hondo"] * 100.0, k, e["p"].x, e["p"].y, e["p"].z, e["anim"]])
