class_name GwInercia
extends RefCounted
## Un cuerpo pesa: no gira ni arranca ni se para de golpe. Uno por personaje.
var w := 0.0            # rad/s con los que está girando
var v := 0.0            # m/s con los que anda
var _y := INF
var _fr := 0

## El giro nuevo: empieza despacio, coge velocidad y frena antes de llegar (antes salía disparado y frenaba al final: un robot).
## k = lo deprisa que llega; tope = rad/s como mucho.
func giro(de: float, a: float, k: float, delta: float, tope := 0.0) -> float:
	if delta <= 0.0:
		return de
	if tope <= 0.0:
		tope = 2.0 + k * 0.45
	var fr := Engine.get_process_frames()
	if fr - _fr > 3:                                          # hacía rato que no giraba
		w = 0.0
	_fr = fr
	if _y == INF or absf(wrapf(de - _y, -PI, PI)) > 0.03:      # alguien le ha colocado: empieza de cero
		w = 0.0
	var falta := wrapf(a - de, -PI, PI)
	# casi de espaldas, sigue girando hacia donde ya iba (si no, dudaba entre un lado y el otro)
	if absf(falta) > 2.9 and w != 0.0 and signf(w) != signf(falta):
		falta -= signf(falta) * TAU
	var om := k * 0.95
	var ac := om * om * falta - 2.0 * om * w
	var lim := tope * om * 0.9
	ac = clampf(ac, -lim, lim)
	w = clampf(w + ac * delta, -tope, tope)
	var paso := w * delta
	if absf(falta) < 0.002 and absf(w) < 0.05:
		paso = falta
		w = 0.0
	_y = wrapf(de + paso, -PI, PI)
	return _y

func anda(meta: float, delta: float, acel := 1.9, freno := 2.6) -> float:
	v = move_toward(v, meta, delta * (acel if meta > v else freno))
	return v

## Hacia dónde avanza (la dirección tampoco salta de un fotograma a otro).
var _d := Vector3.ZERO
var _dfr := 0
func rumbo(q: Vector3, delta: float, k := 11.0) -> Vector3:
	var fr := Engine.get_process_frames()
	if _d == Vector3.ZERO or fr - _dfr > 6 or _d.dot(q) < -0.3:
		_d = q
	_dfr = fr
	_d = _d.lerp(q, 1.0 - exp(-delta * k)).normalized()
	return _d

## Suelta la velocidad poco a poco hacia un sitio (para ponerse justo delante de algo): el paso de este fotograma.
var _s := Vector3.ZERO
var _sfr := 0
func arrimo(de: Vector3, a: Vector3, delta: float, k := 6.5, tope := 1.25) -> Vector3:
	var fr := Engine.get_process_frames()
	if fr - _sfr > 6:
		_s = Vector3.ZERO
	_sfr = fr
	var f := Vector3(a.x - de.x, 0, a.z - de.z)
	_s += (f * k * k - _s * 2.0 * k).limit_length(9.0) * delta
	_s = _s.limit_length(tope)
	return _s * delta

func para() -> void:
	v = 0.0
