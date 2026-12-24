class_name GwDamianChoque
extends GwMadreApoyo
## Que nada de Damian atraviese muros, puertas ni muebles. Va después de la animación y antes del pelo: aparta el cuerpo entero si los hombros
## entran en algo, encoge el brazo, gira la muñeca para que el arma resbale por la pared y recoge la pierna.

## aquí el propio movimiento es meterse debajo o dentro de algo
const LIBRES := ["agacha", "saca", "abrazado", "sentado", "dormido", "corta", "posa", "friega", "llena", "recoge", "apaga", "cierra", "jala"]

var largo := 0.0               # lo que mide el arma desde el puño (0 = sin arma)
var dos_manos := false
var piernas := true            # en los peldaños cada pie ya cae en su sitio
var lejos := true               # lejos de la cámara no se calcula
var que := ""                  # la animación
var _arma := -1
var _cad := -1
var _pecho := -1

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or not activo or que in LIBRES or not is_inside_tree() or not _ensure(sk):
		return
	var cam := get_viewport().get_camera_3d()
	if lejos and cam and cam.global_position.distance_squared_to(sk.global_position) > 900.0:
		return
	var esp := get_world_3d().direct_space_state
	if esp == null:
		return
	if _cad < 0:
		_cad = _hueso(sk, "Hips")
		_pecho = _hueso(sk, "Spine2")
		_arma = sk.find_bone("arma_Right")
	_cuerpo(sk, esp, delta)
	if dos_manos:
		_a_dos_manos(sk, esp, delta)
	else:
		for l: String in LADOS:
			_brazo(sk, esp, l, delta)
		if largo > 0.0:
			_punta(sk, esp, delta)
	if piernas:
		for l: String in LADOS:
			_pierna(sk, esp, l, delta)

func _cuerpo(sk: Skeleton3D, esp: PhysicsDirectSpaceState3D, delta: float) -> void:
	var g := _mundo(sk, _pecho).origin
	var y := sk.global_position.y
	var alto := clampf(g.y - y, 0.5, 1.45)
	var ap := separa(esp, Vector3(g.x, y, g.z), 0.33, [alto * 0.62, alto], excluye)
	ap = _suaviza("cuerpo", ap.limit_length(0.24), delta, 16.0 if ap.length() > 0.01 else 5.0)
	if ap.length() < 0.003:
		return
	var c := sk.get_bone_global_pose(_cad)
	c.origin += sk.global_transform.basis.inverse() * ap
	sk.set_bone_global_pose(_cad, c)

## Lo que entra una punta (desde o hasta p): hacia dónde y cuánto hay que sacarla.
func _entra(esp: PhysicsDirectSpaceState3D, o: Vector3, p: Vector3, margen: float) -> Vector3:
	var r := _rayo(esp, o, p)
	if r.is_empty():
		return Vector3.ZERO
	var n: Vector3 = r["normal"]
	return n * maxf(0.0, ((r["position"] as Vector3) - p).dot(n) + margen)

func _filo(sk: Skeleton3D) -> Array:
	var t := _mundo(sk, _arma)
	return [t.origin, t.origin + t.basis.y.normalized() * largo]

## El arma resbala por la pared: gira la muñeca lo justo.
func _punta(sk: Skeleton3D, esp: PhysicsDirectSpaceState3D, delta: float) -> void:
	var f := _filo(sk)
	var q := _entra(esp, f[0], f[1], 0.02)
	if q == Vector3.ZERO:       # una esquina entre el cuerpo y la punta
		q = _entra(esp, _mundo(sk, _pecho).origin, f[1], 0.02)
	q = _suaviza("punta", q.limit_length(largo * 1.1), delta, 30.0 if q.length() > 0.01 else 6.0)
	if q.length() < 0.004:
		return
	var mano: int = _i["Rightmano"][2]
	_inclina(sk, mano, f[1] - f[0], q.normalized(), q.length())
	# lo que la muñeca no da, lo da el brazo
	f = _filo(sk)
	var falta := _entra(esp, f[0], f[1], 0.0).limit_length(0.3)
	if falta.length() > 0.01:
		_ik(sk, _i["Rightmano"], _mundo(sk, mano).origin + falta)

## La motosierra: las dos manos se apartan a la vez.
func _a_dos_manos(sk: Skeleton3D, esp: PhysicsDirectSpaceState3D, delta: float) -> void:
	var o := _mundo(sk, _pecho).origin
	var f := _filo(sk)
	var q := _entra(esp, o, f[1], 0.03)
	for l: String in LADOS:
		var e := _entra(esp, o, _mundo(sk, _i[l + "mano"][2]).origin, 0.08)
		if e.length() > q.length():
			q = e
	q = _suaviza("dos", q.limit_length(0.34), delta, 24.0 if q.length() > 0.01 else 6.0)
	if q.length() < 0.004:
		return
	for l: String in LADOS:
		_ik(sk, _i[l + "mano"], _mundo(sk, _i[l + "mano"][2]).origin + q)

func _pierna(sk: Skeleton3D, esp: PhysicsDirectSpaceState3D, l: String, delta: float) -> void:
	var h: Array = _i[l + "pie"]
	var o := _mundo(sk, _cad).origin
	var R := _mundo(sk, h[1]).origin
	var P := _mundo(sk, h[2]).origin
	var T := _mundo(sk, _i[l + "punta"]).origin
	var q := Vector3.ZERO
	for x in [[o, R, 0.07], [R, P, 0.06], [Vector3(o.x, P.y + 0.05, o.z), T + Vector3(0, 0.05, 0), 0.07]]:
		var e := _entra(esp, x[0], x[1], x[2])
		if absf(e.y) > e.length() * 0.6:       # el suelo no cuenta
			continue
		e.y = 0.0
		if e.length() > q.length():
			q = e
	q = _suaviza(l + "pierna", q.limit_length(0.42), delta, 24.0 if q.length() > 0.01 else 8.0)
	if q.length() > 0.004:
		_ik(sk, h, P + q)
