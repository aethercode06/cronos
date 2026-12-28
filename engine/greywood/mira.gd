class_name GwMira
extends SkeletonModifier3D
## Lo que no puede ir dentro de una animación porque depende de lo que pasa en la partida (Damian y la madre):
## - la CABEZA se vuelve hacia un punto antes que el cuerpo, o sin él (`mira(punto)` / `deja()`);
## - se ENCORVA al pasar por un sitio bajo (`encorva`, radianes);
## - TICS: tirones del cuello, un hombro o una muñeca, nunca dos veces iguales (`tics`, 0-1).
## Va después de la animación y antes de los choques, el pelo y la ropa.

var tope := 1.25              # cuánto puede girar respecto al pecho
var rapidez := 5.0            # lo deprisa que llega (cuánto le falta por segundo)
var encorva := 0.0
var tics := 0.0
var ojos := Vector2.ZERO      # los ojos, en radianes respecto a la cara (lado, arriba): llegan antes que la cabeza
var _oj := Vector2.ZERO
var _t_oj := 0.0
var _punto := Vector3.ZERO
var _peso := 0.0
var _meta := 0.0
var _gi := Vector2.ZERO       # giro y cabeceo de ahora, respecto a lo que hace la animación
var _enc := 0.0
var _b := {}
var _t_tic := 1.0
var _tic := {}
var _rng := RandomNumberGenerator.new()

func mira(p: Vector3, k := 1.0) -> void:
	_punto = p
	_meta = k

func deja() -> void:
	_meta = 0.0

## Cuánto está mirando ya (0-1).
func llega() -> float:
	return _peso

func _hueso(sk: Skeleton3D, n: String) -> int:
	if not _b.has(n):
		var i := sk.find_bone("mixamorig:" + n)
		if i < 0:
			i = sk.find_bone("mixamorig_" + n)
		_b[n] = i if i >= 0 else sk.find_bone(n)
	return _b[n]

func _gira(sk: Skeleton3D, i: int, r: Basis) -> void:
	if i < 0:
		return
	var g := sk.get_bone_global_pose(i)
	g.basis = r * g.basis
	sk.set_bone_global_pose(i, g)

func _cara(sk: Skeleton3D, n: String) -> Vector3:
	var i := _hueso(sk, n)
	return (sk.get_bone_global_pose(i).basis.orthonormalized() * sk.get_bone_global_rest(i).basis.orthonormalized().inverse()) * Vector3(0, 0, 1)

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or not is_inside_tree():
		return
	_enc = lerpf(_enc, encorva, 1.0 - exp(-delta * 5.0))
	if _enc > 0.004:
		var lado := Vector3(1, 0, 0)
		for q: Array in [["Spine", 0.25], ["Spine1", 0.35], ["Spine2", 0.4], ["Neck", 0.35], ["Head", -0.55]]:
			_gira(sk, _hueso(sk, q[0]), Basis(lado, _enc * float(q[1])))
	_peso = move_toward(_peso, _meta, delta * 3.2)
	if _peso > 0.001 or _gi.length() > 0.005:
		var h := _hueso(sk, "Head")
		var c := _cara(sk, "Head")
		var pe := _cara(sk, "Spine2")
		var v := sk.global_transform.affine_inverse() * _punto - sk.get_bone_global_pose(h).origin
		var q := Vector2.ZERO
		if _meta > 0.0 and v.length() > 0.2:
			v = v.normalized()
			var yc := atan2(c.x, c.z)
			var yp := atan2(pe.x, pe.z)
			# el giro se mide desde el pecho: el cuello no da la vuelta
			var yo := yp + clampf(wrapf(atan2(v.x, v.z) - yp, -PI, PI), -tope, tope)
			q = Vector2(wrapf(yo - yc, -PI, PI), clampf(asin(clampf(v.y, -1.0, 1.0)), -0.7, 0.6) - asin(clampf(c.y, -1.0, 1.0))) * _meta
		_gi = _gi.lerp(q, 1.0 - exp(-delta * rapidez))
		if _meta > 0.0:
			_oj = (q - _gi).clamp(Vector2(-0.45, -0.3), Vector2(0.45, 0.3))      # lo que a la cabeza le falta
			_t_oj = 0.15
		# repartido por el cuello; la cabeza, lo que falte
		var partes: Array = [["Spine2", 0.12], ["Neck", 0.28], ["Neck1", 0.25], ["Head", 0.35]] if _hueso(sk, "Neck1") >= 0 else [["Spine2", 0.15], ["Neck", 0.35], ["Head", 0.5]]
		for w: Array in partes:
			var y := _gi.x * float(w[1])
			var cc := _cara(sk, "Head")
			var eje := Vector3(-cc.z, 0, cc.x)
			var r := Basis(Vector3.UP, y)
			if eje.length() > 0.05:
				r = r * Basis(eje.normalized(), _gi.y * float(w[1]))
			_gira(sk, _hueso(sk, w[0]), r)
	# sin nada que mirar, saltan de un sitio a otro
	_t_oj -= delta
	if _t_oj <= 0.0:
		_t_oj = _rng.randf_range(0.35, 2.6)
		_oj = Vector2(_rng.randf_range(-0.32, 0.32), _rng.randf_range(-0.16, 0.10))
	ojos = ojos.lerp(_oj, 1.0 - exp(-delta * 32.0))
	if tics > 0.01:
		_tics(sk, delta)

func _tics(sk: Skeleton3D, delta: float) -> void:
	if _tic.is_empty():
		_t_tic -= delta
		if _t_tic > 0.0:
			return
		var l: Array = ["Neck", "Head", "Head", "LeftShoulder", "RightShoulder", "LeftHand", "RightHand", "Spine2"]
		var n: String = l[_rng.randi() % l.size()]
		var a := {"Neck": 0.24, "Head": 0.30, "LeftShoulder": 0.20, "RightShoulder": 0.20, "LeftHand": 0.5, "RightHand": 0.5, "Spine2": 0.12}
		_tic = {"n": n, "e": Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized(), "a": float(a[n]) * _rng.randf_range(0.5, 1.0), "t": 0.0, "d": _rng.randf_range(0.10, 0.34)}
	_tic["t"] += delta
	var t := float(_tic["t"])
	var d := float(_tic["d"])
	var k := smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(d, d + 0.16, t))
	_gira(sk, _hueso(sk, _tic["n"]), Basis(_tic["e"], float(_tic["a"]) * k * tics))
	if t > d + 0.17:
		_tic = {}
		# a veces dos o tres seguidos; a veces, ninguno en un buen rato
		_t_tic = _rng.randf_range(0.03, 0.15) if _rng.randf() < 0.4 else _rng.randf_range(0.7, 4.0)
