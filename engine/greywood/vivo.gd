class_name GwVivo
extends SkeletonModifier3D
## Lo que hace que un cuerpo no parezca una máquina, encima de cualquier animación (Damian y la madre):
## - se ladea hacia dentro de las curvas, se echa hacia delante al arrancar y hacia atrás al frenar;
## - la cabeza entra en el giro antes que el pecho;
## - respira, más hondo y más deprisa cuanto más ha corrido, y tarda en recuperarse;
## - ningún paso ni ningún rato quieto es igual al anterior (deriva lenta de la espalda, los hombros, los brazos y la cabeza).
## - los dedos que no sujetan nada no están quietos (`dedos`);
## Lo mide solo del movimiento del nodo `cuerpo`. `k` = cuánto se nota (0 cuando las manos tocan algo de verdad).
## Va después de la animación y antes de GwMira.

var cuerpo: Node3D
var mira: GwMira
var k := 1.0
var brazos := 1.0             # 0 con las dos manos en la motosierra
var fuerza := 1.0
var dedos := {"Left": 1.0}
var esfuerzo := 0.0           # 0-1: lo cansado que está
var _k := 0.0
var _p := Vector3.INF
var _y := 0.0
var _v := 0.0
var _w := 0.0
var _a := 0.0
var _t := 0.0
var _r := 0.0
var _f := PackedFloat32Array()
var _b := {}

func _ready() -> void:
	for i in 32:
		_f.append(randf() * 100.0)

func _hueso(sk: Skeleton3D, n: String) -> int:
	if not _b.has(n):
		var i := sk.find_bone("mixamorig:" + n)
		if i < 0:
			i = sk.find_bone("mixamorig_" + n)
		_b[n] = i if i >= 0 else sk.find_bone(n)
	return _b[n]

func _gira(sk: Skeleton3D, n: String, r: Basis) -> void:
	var i := _hueso(sk, n)
	if i < 0:
		return
	var g := sk.get_bone_global_pose(i)
	g.basis = r * g.basis
	sk.set_bone_global_pose(i, g)

## Deriva suave que no se repite (-1 a 1).
func _onda(i: int, f: float) -> float:
	var t := _t * f + _f[i]
	return (sin(t * 6.283) + 0.6 * sin(t * 6.283 * 1.618 + _f[i] * 1.7) + 0.35 * sin(t * 6.283 * 2.71 + _f[i] * 2.9)) / 1.6

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or cuerpo == null or not is_inside_tree() or delta <= 0.0:
		return
	var p := cuerpo.global_position
	var y := cuerpo.global_rotation.y
	if _p != Vector3.INF and _p.distance_to(p) < 0.5:
		var q := Vector2(p.x - _p.x, p.z - _p.z).length() / delta
		var v := lerpf(_v, q, 1.0 - exp(-delta * 9.0))
		_a = lerpf(_a, (v - _v) / delta, 1.0 - exp(-delta * 7.0))
		_v = v
		_w = lerpf(_w, wrapf(y - _y, -PI, PI) / delta, 1.0 - exp(-delta * 9.0))
	else:
		_a = 0.0
		_w = 0.0
	_p = p
	_y = y
	_t += delta
	esfuerzo = clampf(esfuerzo + delta * (0.16 if _v > 2.2 else (-0.012 if _v > 0.6 else -0.035)), 0.0, 1.0)
	_r += delta * lerpf(0.24, 0.72, esfuerzo)
	_k = move_toward(_k, k, delta * 2.6)
	if _k < 0.01:
		return
	var z := _k * fuerza
	# curvas, arranques y frenazos
	var la := clampf(_v * _w * 0.06, -0.15, 0.15) * z + _onda(0, 0.11) * 0.014 * z
	var ca := clampf(_a * 0.034, -0.075, 0.085) * z + _onda(1, 0.09) * 0.012 * z
	var gi := clampf(_w * 0.05, -0.10, 0.10) * z + _onda(2, 0.07) * 0.02 * z
	var re := sin(_r * TAU)
	var ho := lerpf(0.010, 0.036, esfuerzo) * z
	for q: Array in [["Spine", 0.3], ["Spine1", 0.35], ["Spine2", 0.35]]:
		var e: float = q[1]
		_gira(sk, q[0], Basis(Vector3.UP, gi * e) * Basis(Vector3(0, 0, 1), -la * e) * Basis(Vector3(1, 0, 0), ca * e - (re * ho if e > 0.32 else 0.0)))
	# la cabeza: entra antes en la curva y compensa la respiración
	var sola := 1.0 - (mira.llega() if mira else 0.0)
	var cy := (clampf(_w * 0.26, -0.55, 0.55) + _onda(3, 0.06) * 0.07) * z * sola
	var cx := (re * ho * 1.4 + _onda(4, 0.08) * 0.035 * sola) * z
	var cz := _onda(5, 0.05) * 0.035 * z
	for q: Array in [["Neck", 0.45], ["Head", 0.55]]:
		_gira(sk, q[0], Basis(Vector3.UP, cy * float(q[1])) * Basis(Vector3(0, 0, 1), (la * 0.6 + cz) * float(q[1])) * Basis(Vector3(1, 0, 0), cx * float(q[1])))
	var cam := get_viewport().get_camera_3d()
	var cerca := cam != null and cam.global_position.distance_squared_to(p) < 64.0          # los dedos, de lejos, no se ven
	# hombros y brazos: cada braceo, un poco distinto
	for i in 2:
		var l: String = ["Left", "Right"][i]
		var s := 1.0 if i == 0 else -1.0
		_gira(sk, l + "Shoulder", Basis(Vector3(0, 0, 1), s * (re * ho * 0.9 + _onda(6 + i, 0.07) * 0.012 * z)))
		if brazos > 0.0:
			_gira(sk, l + "Arm", Basis(Vector3(1, 0, 0), _onda(8 + i, 0.21) * (0.022 + 0.055 * minf(_v, 1.5)) * z * brazos) * Basis(Vector3(0, 0, 1), s * (0.5 + 0.5 * _onda(10 + i, 0.10)) * 0.03 * z * brazos))
		var de := float(dedos.get(l, 0.0)) * z
		if de > 0.01 and cerca:
			var a := _hueso(sk, l + "HandIndex1")
			var b := _hueso(sk, l + "HandPinky1")
			if a >= 0 and b >= 0:
				var eje := (sk.get_bone_global_pose(a).origin - sk.get_bone_global_pose(b).origin).normalized()
				for j in 5:
					var q := (_onda(14 + i * 5 + j, 0.13 + j * 0.017) * 0.10 + sin(_t * 2.1 - j * 0.55) * maxf(0.0, _onda(24 + i, 0.05)) * 0.12) * de
					for h in ["1", "2"]:
						_gira(sk, l + "Hand" + ["Index", "Middle", "Ring", "Pinky", "Thumb"][j] + h, Basis(eje, q * (1.0 if j < 4 else 0.4)))
