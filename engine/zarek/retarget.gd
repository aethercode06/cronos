class_name ZarekRetarget
extends SkeletonModifier3D
## Copia en vivo la pose de los brazos del hacha (esqueleto «guía», invisible, que mueven las animaciones de animador,
## la mano de la linterna y las armas) a los brazos realistas de bumstrum («First Person arms», CC-BY: chaqueta y
## guantes sin dedos). Va el último en el esqueleto guía. Cada hueso del brazo real apunta como su par: hombro →
## codo → muñeca con cinemática inversa de dos huesos (la muñeca cae justo donde la guía, el codo hacia el suyo), la
## mano con la misma línea de nudillos y cada falange hacia la siguiente articulación de la guía.
## Es lo mismo que tools/objaverse/brazos_reales_ver.py, que lo comprueba en Blender.

var destino: Skeleton3D   # el esqueleto de los brazos reales

const DEDOS := [["thumb", "Thumb"], ["point", "Index"], ["middle", "Middle"], ["ring", "Ring"], ["pink", "Little"]]
const SEG := ["Proximal", "Intermediate", "Distal"]
var _g := {}   # nombre corto → índice en la guía
var _d := {}   # nombre corto → índice en el destino
var _rest := {}
var listo := false

func _buscar(sk: Skeleton3D, base: String) -> int:
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if n.begins_with(base + "_") and not n.ends_with("scaleCompensation"):
			return i
	return -1

func _ensure(g: Skeleton3D) -> bool:
	if listo:
		return true
	if destino == null:
		return false
	for L in ["L", "R"]:
		for k in ["UpperArm", "LowerArm", "Hand", "Shoulder"]:
			_g[k + L] = _buscar(g, "%s_%s" % [k, L])
		for d in DEDOS:
			for s in SEG:
				_g[d[1] + s + L] = _buscar(g, "%s_%s_%s" % [d[1], s, L])
		for k in ["arm", "elbow", "wrist"]:
			_d[k + L] = _buscar(destino, "%s_%s" % [L, k])
		for d in DEDOS:
			for i in range(1, 5):
				_d[d[0] + str(i) + L] = _buscar(destino, "%s_%s%d" % [L, d[0], i])
	for i in destino.get_bone_count():
		_rest[i] = destino.get_bone_rest(i)
	listo = true
	return true

func _process_modification_with_delta(_delta: float) -> void:
	var g := get_skeleton()
	if g == null or not _ensure(g):
		return
	var D := destino
	# todo a la pose de reposo, y luego se orienta hueso a hueso
	for i in _rest:
		D.set_bone_pose(i, _rest[i])
	var a_dest: Transform3D = D.global_transform.affine_inverse() * g.global_transform
	var pg := func(k: String) -> Vector3: return a_dest * g.get_bone_global_pose(int(_g[k])).origin
	for L in ["L", "R"]:
		var b_arm: int = _d["arm" + L]
		var b_elb: int = _d["elbow" + L]
		var b_wr: int = _d["wrist" + L]
		# brazo oculto en la guía (sin arma): oculto aquí también
		var esc_h: float = g.get_bone_pose_scale(int(_g["Shoulder" + L])).x if int(_g["Shoulder" + L]) >= 0 else 1.0
		if esc_h < 0.01:
			var ta := D.get_bone_pose(b_arm)
			D.set_bone_pose(b_arm, Transform3D(ta.basis.scaled(Vector3.ONE * 0.0001), ta.origin))
			continue
		# el hombro en su sitio; si el brazo real es más corto que lo que pide la guía, el hombro se adelanta
		# hacia la muñeca (la mano tiene que llegar justo a donde está la de la guía: el arma va en ella)
		var S0: Vector3 = pg.call("UpperArm" + L)
		var Wt: Vector3 = pg.call("Hand" + L)
		var Ep: Vector3 = pg.call("LowerArm" + L)
		var L1 := (D.get_bone_global_pose(b_elb).origin - D.get_bone_global_pose(b_arm).origin).length()
		var L2 := (D.get_bone_global_pose(b_wr).origin - D.get_bone_global_pose(b_elb).origin).length()
		var falta := (Wt - S0).length() - (L1 + L2) * 0.97
		if falta > 0.0:
			S0 += (Wt - S0).normalized() * falta
		var ga := D.get_bone_global_pose(b_arm)
		D.set_bone_global_pose(b_arm, Transform3D(ga.basis, S0))
		# dos huesos
		var S := S0
		var dv := Wt - S
		var dist := minf(dv.length(), (L1 + L2) * 0.999)
		var dn := dv.normalized()
		var x := (L1 * L1 - L2 * L2 + dist * dist) / (2.0 * dist)
		var h := sqrt(maxf(L1 * L1 - x * x, 0.0))
		var pole := Ep - S
		pole = (pole - dn * pole.dot(dn)).normalized()
		var E := S + dn * x + pole * h
		_alinear(D, b_arm, E - S, b_elb)
		_alinear(D, b_elb, (S + dn * dist) - E, b_wr)
		# la mano: misma dirección hacia el nudillo del medio y misma línea de nudillos
		var w: Vector3 = D.get_bone_global_pose(b_wr).origin
		var f_b := (D.get_bone_global_pose(int(_d["middle1" + L])).origin - w).normalized()
		var k_b := (D.get_bone_global_pose(int(_d["point1" + L])).origin - D.get_bone_global_pose(int(_d["pink1" + L])).origin).normalized()
		var f_t: Vector3 = ((pg.call("MiddleProximal" + L) as Vector3) - Wt).normalized()
		var k_t: Vector3 = ((pg.call("IndexProximal" + L) as Vector3) - (pg.call("LittleProximal" + L) as Vector3)).normalized()
		var R := _base(f_t, k_t) * _base(f_b, k_b).inverse()
		var gw := D.get_bone_global_pose(b_wr)
		D.set_bone_global_pose(b_wr, Transform3D(R.orthonormalized() * gw.basis, gw.origin))
		# dedos
		for d in DEDOS:
			for i in 3:
				var b: int = _d[d[0] + str(i + 1) + L]
				var hijo: int = _d[d[0] + str(i + 2) + L] if i < 2 or int(_d[d[0] + "4" + L]) >= 0 else -1
				if b < 0:
					continue
				var dir: Vector3
				if i < 2:
					dir = (pg.call(d[1] + SEG[i + 1] + L) as Vector3) - (pg.call(d[1] + SEG[i] + L) as Vector3)
				else:
					# la última falange sigue a la anterior (los ejes de los huesos de la guía no apuntan al hijo)
					dir = (pg.call(d[1] + SEG[2] + L) as Vector3) - (pg.call(d[1] + SEG[1] + L) as Vector3)
				_alinear(D, b, dir, hijo)

static func _base(f: Vector3, k: Vector3) -> Basis:
	k = (k - f * k.dot(f)).normalized()
	return Basis(f, k, f.cross(k))

## Gira el hueso b para que la dirección hacia su hijo (o su eje Y) pase a ser `hacia`.
func _alinear(D: Skeleton3D, b: int, hacia: Vector3, hijo: int) -> void:
	if b < 0 or hacia.length() < 1e-6:
		return
	var g := D.get_bone_global_pose(b)
	var act: Vector3 = (D.get_bone_global_pose(hijo).origin - g.origin) if hijo >= 0 else g.basis.y
	if act.length() < 1e-6:
		return
	var q := Quaternion(act.normalized(), hacia.normalized())
	D.set_bone_global_pose(b, Transform3D(Basis(q) * g.basis, g.origin))
