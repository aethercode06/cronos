extends Node
## ¿Se mueven como personas? (NAT=1 en gw_dia y en lo que herede de gw_relato). De cada uno: giros bruscos, arranques y frenazos de golpe,
## cuánto patinan los pies (el pie que menos se mueve debería estar clavado) y cuánto rato repite la misma animación quieto.
var gw: Node3D
var _u := {}
var _fin := {}
var m := {}
static func pon(g: Node3D) -> void:
	if OS.get_environment("NAT") == "":
		return
	var n = load("res://tests/nat_nodo.gd").new()
	n.gw = g
	g.add_child(n)
func _physics_process(delta: float) -> void:
	for q: Array in [["Damian", gw.get("damian")], ["Madre", gw.get("madre")]]:
		var n: Node3D = q[1]
		if n == null or not n.visible or n.model == null:
			_u.erase(q[0])
			continue
		var sk: Skeleton3D = n.model.esqueleto
		var a := String(n.model.anim.current_animation)
		if not _fin.has(sk):
			_fin[sk] = {}
			sk.skeleton_updated.connect(func():
				for l in ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
					var b := sk.find_bone("mixamorig:" + l)
					if b < 0:
						b = sk.find_bone("mixamorig_" + l)
					_fin[sk][b] = sk.get_bone_global_pose(b))
		var p := n.global_position
		var pies := []
		for l in ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
			var b := sk.find_bone("mixamorig:" + l)
			if b < 0:
				b = sk.find_bone("mixamorig_" + l)
			pies.append(sk.global_transform * ((_fin.get(sk, {}) as Dictionary).get(b, sk.get_bone_global_pose(b)) as Transform3D).origin)
		if _u.has(q[0]):
			var u: Dictionary = _u[q[0]]
			var v := Vector2(p.x - u["p"].x, p.z - u["p"].z) / delta
			var w := wrapf(n.rotation.y - float(u["y"]), -PI, PI) / delta
			var d: Dictionary = m.get_or_add(q[0], {"s": 0.0, "giro_max": 0.0, "sin_pasos": 0.0, "tirones_giro": 0, "tirones_paso": 0, "patina": 0.0, "patina_s": 0.0, "an": {}, "pat": {}})
			if v.length() < 9.0:
				d["s"] += delta
				d["giro_max"] = maxf(d["giro_max"], absf(w))
				if absf(w - float(u["w"])) / delta > 60.0:
					d["tirones_giro"] += 1
				if v.distance_to(u["v"]) / delta > 14.0:
					d["tirones_paso"] += 1
					if OS.get_environment("NAT_TIRON") != "":
						print("NT %s f%d %s v %s -> %s emp %s dist %.2f" % [q[0], Engine.get_physics_frames(), a, (u["v"] as Vector2).snapped(Vector2.ONE * 0.01), v.snapped(Vector2.ONE * 0.01), str((n.get("_empuje") if q[0] == "Madre" else n.get("_aparta_v")).snapped(Vector3.ONE * 0.01)), p.y])
				var s := 9.0
				for i in 4:
					var x: Vector3 = pies[i] - u["pies"][i]
					s = minf(s, Vector2(x.x, x.z).length() / delta)
				if OS.get_environment("NAT_VER") == q[0] and a == OS.get_environment("NAT_AN"):
					var r0: Vector3 = (pies[0] - u["pies"][0]) / delta
					var r1: Vector3 = (pies[1] - u["pies"][1]) / delta
					print("NV t%.2f v %.2f w %.2f esc %.2f pos %.2f · pie i %.2f d %.2f" % [d["s"], v.length(), w, n.model.anim.speed_scale, n.model.anim.current_animation_position, Vector2(r0.x, r0.z).length(), Vector2(r1.x, r1.z).length()])
				if absf(p.y - u["p"].y) < 0.0005 and (v.length() > 0.05 or absf(w) > 0.1):
					d["patina"] += s * delta
					d["patina_s"] += delta
					var pa: Array = d["pat"].get_or_add(a, [0.0, 0.0])
					pa[0] += s * delta
					pa[1] += delta
				if absf(w) > 0.6 and v.length() < 0.15 and not a.begins_with("gira"):
					d["sin_pasos"] += delta
				d["an"][a] = float(d["an"].get(a, 0.0)) + delta
			_u[q[0]] = {"p": p, "y": n.rotation.y, "v": v, "w": w, "pies": pies}
		else:
			_u[q[0]] = {"p": p, "y": n.rotation.y, "v": Vector2.ZERO, "w": 0.0, "pies": pies}
func _exit_tree() -> void:
	for k in m:
		var d: Dictionary = m[k]
		print("NAT %s · %d s · giro máx %.1f rad/s · tirones al girar %d · al andar %d · gira sin mover los pies %.0f s · patina %.1f cm/s" % [k, d["s"], d["giro_max"], d["tirones_giro"], d["tirones_paso"], d["sin_pasos"], 100.0 * d["patina"] / maxf(0.01, d["patina_s"])])
		var l := []
		for a in d["an"]:
			var pa: Array = d["pat"].get(a, [0.0, 0.0])
			l.append([d["an"][a], "%s %.0fs (%.0f cm/s)" % [a, d["an"][a], 100.0 * pa[0] / maxf(0.01, pa[1])]])
		l.sort_custom(func(x, y): return x[0] > y[0])
		print("NAT   ", ", ".join(l.slice(0, 16).map(func(x): return x[1])))
