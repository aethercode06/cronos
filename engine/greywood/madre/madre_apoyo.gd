class_name GwMadreApoyo
extends SkeletonModifier3D
## Manos y pies que se apoyan de verdad. Va después de la animación y antes del pelo.
## - `patas` (techo, pared, a cuatro patas): cada mano y cada pie buscan la superficie real que tienen debajo y se ponen
##   encima, girados con ella; los dedos se levantan o se cierran hasta tocarla sin meterse.
## - de pie: si un brazo iba a atravesar una pared, un mueble o una puerta, la mano se queda apoyada en ella.
const MASCARA := 1
const PIEL := 0.009            # media yema de dedo
const LADOS := ["Left", "Right"]
const DEDOS := ["Index", "Middle", "Ring", "Pinky", "Thumb"]

var patas := false
## Bajando una escalera a gatas: cuánto apoya cada mano y cada pie (0-1), según el momento del ciclo. Vacío = suelo liso
var peldanos := {}
var activo := true
var excluye: Array[RID] = []
var toca := {}                 # limbo → {p, n} donde se apoya (para sonidos y pruebas)
var medida := {}               # para las pruebas: lo más hondo que entra un dedo
var que := ""                  # la animación (la pone el modelo)
var ancho := 0.33              # el radio del cuerpo
var _cad := -1
var _pecho := -1
## Aquí el propio movimiento es estar pegada a algo o metida en un hueco: el cuerpo no se aparta (los brazos y las piernas, sí).
const PEGADA := ["asoma", "mete", "saca", "golpea", "golpea_alza", "come", "come_baja", "come_pone", "sale", "busca", "abraza", "abrazada", "atrapa", "derriba", "cae", "calma", "clavada", "arde", "vacia", "frente"]
var _i := {}
var _suave := {}

func _hueso(sk: Skeleton3D, n: String) -> int:
	var i := sk.find_bone("mixamorig:" + n)
	return i if i >= 0 else sk.find_bone("mixamorig_" + n)

func _ensure(sk: Skeleton3D) -> bool:
	if not _i.is_empty():
		return true
	_cad = _hueso(sk, "Hips")
	_pecho = _hueso(sk, "Spine2")
	for l: String in LADOS:
		_i[l + "mano"] = [_hueso(sk, l + "Arm"), _hueso(sk, l + "ForeArm"), _hueso(sk, l + "Hand")]
		_i[l + "pie"] = [_hueso(sk, l + "UpLeg"), _hueso(sk, l + "Leg"), _hueso(sk, l + "Foot")]
		_i[l + "punta"] = _hueso(sk, l + "ToeBase")
		var dd: Array = []
		for d: String in DEDOS:
			var f: Array = []
			for k in [1, 2, 3]:
				var b := _hueso(sk, "%sHand%s%d" % [l, d, k])
				if b >= 0:
					f.append(b)
			if f.size() == 3:
				# lo que mide la última falange: como la anterior, algo más corta
				var a := sk.get_bone_global_rest(f[1]).origin
				var b2 := sk.get_bone_global_rest(f[2]).origin
				f.append(a.distance_to(b2) * 0.95)
				dd.append(f)
		_i[l + "dedos"] = dd
	return true

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or not activo or not is_inside_tree() or not _ensure(sk):
		return
	var esp := get_world_3d().direct_space_state
	if esp == null:
		return
	var raiz: Node3D = sk.get_parent_node_3d()
	var arriba := raiz.global_transform.basis.y.normalized()
	var base := raiz.global_position
	medida.clear()
	if not patas:
		_clava_pies(sk, delta)
	if not patas and not que in ["sube", "atrapa", "derriba", "abraza", "abrazada"]:
		if not que in PEGADA:
			_cuerpo(sk, esp, delta)
		if not que in ["cae", "calma", "vacia", "arde", "clavada"]:
			for l: String in LADOS:
				_pierna(sk, esp, l, delta)
	if que == "sube":
		for l: String in LADOS:
			_planta_pie(sk, esp, l, delta)
	for l: String in LADOS:
		if patas:
			_pata(sk, esp, l, "mano", arriba, base, delta)
			_pata(sk, esp, l, "pie", arriba, base, delta)
		else:
			_brazo(sk, esp, l, delta)
			_codo(sk, esp, l, delta)

func _mundo(sk: Skeleton3D, b: int) -> Transform3D:
	return sk.global_transform * sk.get_bone_global_pose(b)

func _rayo(esp: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, MASCARA, excluye)
	q.hit_from_inside = false
	return esp.intersect_ray(q)

func _suaviza(k: String, v: Vector3, delta: float, vel := 16.0) -> Vector3:
	var a: Vector3 = _suave.get(k, v)
	a = a.lerp(v, 1.0 - exp(-delta * vel))
	_suave[k] = a
	return a

# ---- a cuatro patas: la superficie manda
func _pata(sk: Skeleton3D, esp: PhysicsDirectSpaceState3D, l: String, que: String, U: Vector3, base: Vector3, delta: float) -> void:
	var h: Array = _i[l + que]
	var C := _mundo(sk, h[2]).origin
	var r := _rayo(esp, C + U * 0.34, C - U * 0.36)
	var alto := maxf((C - base).dot(U), 0.02)          # a qué altura la lleva la animación
	var quiere := Vector3.ZERO
	var N := U
	if not peldanos.is_empty():      # cada una en su peldaño: la que apoya baja o sube hasta tocarlo; la que va por el aire, a su aire
		var k: float = peldanos.get(l + que, 0.0)
		alto = lerpf(0.2, 0.075 if que == "mano" else 0.10, k)
		if not r.is_empty() and (r["normal"] as Vector3).dot(U) > 0.8:
			quiere = U * (alto - (C - (r["position"] as Vector3)).dot(U)) * k
		else:
			r = {}
	elif not r.is_empty() and (r["normal"] as Vector3).dot(U) > 0.45:
		N = r["normal"]
		quiere = (r["position"] as Vector3) + N * alto - C
	quiere = _suaviza(l + que, quiere, delta, 22.0)
	if not r.is_empty():      # la suavidad nunca la mete dentro
		var falta := minf(alto, 0.06) - (C + quiere - (r["position"] as Vector3)).dot(N)
		if falta > 0.0:
			quiere += N * falta
			_suave[l + que] = quiere
	if quiere.length() > 0.002:
		_ik(sk, h, C + quiere)
	var P: Vector3 = r["position"] if not r.is_empty() else C + quiere - U * alto
	var apoya := clampf(1.0 - (alto - 0.10) / 0.06, 0.0, 1.0)
	if N.dot(U) < 0.9995:
		_gira(sk, h[2], Quaternion.IDENTITY.slerp(Quaternion(U, N), apoya))
	if que == "mano":
		_nudillos(sk, l, h[2], P, N)
		_dedos(sk, l, P, N, apoya)
		if r.is_empty():
			medida.erase(l)      # en el aire no hay nada que tocar
	else:
		var pt := _mundo(sk, _i[l + "punta"])
		var d := (pt.origin - P).dot(N) - 0.022        # la bola del pie
		if d < 0.0 or apoya > 0.0:
			var C2 := _mundo(sk, h[2]).origin
			_inclina(sk, h[2], pt.origin - C2, N, -d if d < 0.0 else -d * apoya * 0.8)
	toca[l + que] = {"p": P, "n": N, "k": apoya}

## la muñeca de la animación no siempre da para dejar la mano plana: si algún nudillo quedaba dentro, la mano se levanta
func _nudillos(sk: Skeleton3D, l: String, mano: int, P: Vector3, N: Vector3) -> void:
	for vez in 2:
		var C := _mundo(sk, mano).origin
		var peor := 0.0
		var cual := Vector3.ZERO
		for f: Array in _i[l + "dedos"].slice(0, 4):
			var o := _mundo(sk, f[0]).origin
			var d := (o - P).dot(N) - 0.017
			if d < peor:
				peor = d
				cual = o
		if peor > -0.001:
			return
		_inclina(sk, mano, cual - C, N, -peor)

# ---- de pie: que el brazo no atraviese nada
func _brazo(sk: Skeleton3D, esp: PhysicsDirectSpaceState3D, l: String, delta: float) -> void:
	var h: Array = _i[l + "mano"]
	var A := _mundo(sk, h[0]).origin
	var C := _mundo(sk, h[2]).origin
	var med: Array = _i[l + "dedos"][1]
	var T := _mundo(sk, med[2]).origin
	T += (T - C).normalized() * 0.035
	var r := _rayo(esp, A, T)
	if r.is_empty():
		r = _rayo(esp, _mundo(sk, h[1]).origin, T)
	var quiere := Vector3.ZERO
	if not r.is_empty():
		var N: Vector3 = r["normal"]
		quiere = N * maxf(0.0, ((r["position"] as Vector3) - T).dot(N) + 0.018)
		quiere = quiere.limit_length(0.62)
	quiere = _suaviza(l + "aparta", quiere, delta, 26.0 if quiere.length() > 0.01 else 7.0)
	if quiere.length() < 0.003:
		toca.erase(l + "mano")
		return
	_ik(sk, h, C + quiere)
	if not r.is_empty():
		_dedos(sk, l, r["position"], r["normal"], 0.6)
		toca[l + "mano"] = {"p": r["position"], "n": r["normal"], "k": 1.0}

# ---- el cuerpo, los codos y las piernas
func _cuerpo(sk: Skeleton3D, esp: PhysicsDirectSpaceState3D, delta: float) -> void:
	var g := _mundo(sk, _pecho).origin
	var y := sk.global_position.y
	var alto := clampf(g.y - y, 0.5, 1.45)
	var ap := separa(esp, Vector3(g.x, y, g.z), ancho, [alto * 0.62, alto], excluye)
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
		_codo(sk, esp, l, delta, "pie")          # agachada, lo que entra es la rodilla: se abre o se cierra
	elif _giro.get(l + "pie", 0.0) != 0.0:
		_codo(sk, esp, l, delta, "pie")

## Los pies que pisan, clavados donde pisaron hasta que se levantan: en las curvas y al girar en el sitio el cuerpo pasa por encima del pie,
## no lo arrastra. Lo pisado se sabe por la animación: el tobillo está abajo y va hacia atrás (respecto al cuerpo).
const CLAVA := ["anda", "anda_lleva", "pasea", "arrastra", "furia", "cojo", "sierra_anda", "viene", "pared", "lleva", "quieto", "quieta", "quieta2", "sierra_quieto", "gira_izq", "gira_der",
	"espera_1", "espera_2", "espera_3", "busca", "anda_2", "anda_3", "jadea", "seca_cara", "limpia_arma", "sacude", "truena", "asoma_d", "rie", "escalofrio", "balancea", "ladea", "manos", "arana", "convulsion", "frente"]
const SUELTA := 0.17         # más lejos que esto de su sitio, se levanta
var _pie := {}
func _clava_pies(sk: Skeleton3D, delta: float) -> void:
	if not que in CLAVA:
		_pie.clear()
		return
	var suelo := (sk.get_parent_node_3d() as Node3D).global_position.y
	for l: String in LADOS:
		var h: Array = _i[l + "pie"]
		var g := _mundo(sk, h[2])
		var P := g.origin
		var e: Dictionary = _pie.get_or_add(l, {"clavado": false, "k": 0.0, "p": P, "y": 0.0, "u": P, "zm": 9.0, "o": Vector3.ZERO, "w": 0.0})
		var z := P.y - suelo
		e["zm"] = minf(float(e["zm"]) + delta * 0.01, z)          # lo más bajo que llega este tobillo
		var va: Vector3 = (P - (e["u"] as Vector3)) / maxf(delta, 0.0001)
		if va.length() > 12.0:                                      # le han cambiado de sitio
			e["clavado"] = false
			e["o"] = Vector3.ZERO
			va = Vector3.ZERO
		e["u"] = P
		var q := _mundo(sk, h[2]).basis.get_rotation_quaternion()
		var abajo := z < float(e["zm"]) + 0.035
		var lento := Vector2(va.x, va.z).length() < 0.75
		var otro: Dictionary = _pie.get("Right" if l == "Left" else "Left", {})
		if not e["clavado"] and abajo and lento:
			e["clavado"] = true
			e["p"] = P + (e["o"] as Vector3)
			e["q"] = q
		elif e["clavado"]:
			var lejos_ := Vector2(e["p"].x - P.x, e["p"].z - P.z).length()
			if not abajo or not lento and z > float(e["zm"]) + 0.02 or lejos_ > SUELTA and (otro.is_empty() or otro.get("clavado", false)) or lejos_ > SUELTA * 1.5:
				e["clavado"] = false
		if e["clavado"]:
			e["o"] = Vector3(e["p"].x - P.x, 0, e["p"].z - P.z)
		else:                                                       # en el aire vuelve a lo que dice la animación
			e["o"] = (e["o"] as Vector3) * exp(-delta * 11.0)
		var o: Vector3 = e["o"]
		if o.length() > 0.003:
			# si acaba de pisar lejos de donde tocaba, el paso lo da en el aire, no a rastras
			_ik(sk, h, P + o + Vector3(0, 0.0 if e["clavado"] else minf(0.05, o.length() * 0.35), 0))
		if e["clavado"] and e.has("q"):                             # y la punta, mirando a donde pisó
			var gi := wrapf((Basis(e["q"]) * Basis(q).inverse()).get_euler().y, -PI, PI)
			e["w"] = clampf(gi, -0.5, 0.5)
		else:
			e["w"] = float(e["w"]) * exp(-delta * 11.0)
		if absf(float(e["w"])) > 0.01:
			_gira(sk, h[2], Quaternion(Vector3.UP, float(e["w"])))

## Subiendo: el pie nunca por dentro del peldaño ni del rellano.
func _planta_pie(sk: Skeleton3D, esp: PhysicsDirectSpaceState3D, l: String, delta: float) -> void:
	var h: Array = _i[l + "pie"]
	var P := _mundo(sk, h[2]).origin
	var r := _rayo(esp, P + Vector3(0, 0.42, 0), P - Vector3(0, 0.07, 0))
	var q := 0.0
	if not r.is_empty() and (r["normal"] as Vector3).y > 0.7:
		q = maxf(0.0, (r["position"] as Vector3).y + 0.075 - P.y)
	var v := _suaviza(l + "planta", Vector3(0, minf(q, 0.3), 0), delta, 30.0 if q > 0.005 else 8.0)
	if v.y > 0.003:
		_ik(sk, h, P + v)

## El codo: la mano ya está bien, pero doblado el brazo puede meterlo en la pared o en el marco. Se gira el brazo alrededor de la línea
## hombro-mano hasta que el codo quede fuera; si no cabe por ningún lado, se queda en el que menos entra.
func _codo(sk: Skeleton3D, esp: PhysicsDirectSpaceState3D, l: String, delta: float, que_ := "mano") -> void:
	var h: Array = _i[l + que_]
	var cen := _mundo(sk, _pecho if que_ == "mano" else _cad).origin
	var A := _mundo(sk, h[0]).origin
	var B := _mundo(sk, h[1]).origin
	var C := _mundo(sk, h[2]).origin
	var u := C - A
	var meta := 0.0
	if u.length() > 0.05:
		u = u.normalized()
		var giros := [0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.5, -1.5, 2.0, -2.0] if que_ == "mano" else [0.3, -0.3, 0.6, -0.6, 0.9, -0.9, 1.2, -1.2]
		var w := (B - A) - u * (B - A).dot(u)
		if w.length() > 0.03:
			var o := A + u * (B - A).dot(u)
			var m := 0.055
			var hondo := func(g: float) -> float:
				var p := o + w.rotated(u, g)
				var x := 0.0
				for t: Array in [[A, p + (p - A).normalized() * m], [cen, p + w.rotated(u, g).normalized() * m], [p, C]]:
					var r := _rayo(esp, t[0], t[1])
					if not r.is_empty():
						x = maxf(x, (r["position"] as Vector3).distance_to(t[1]))
				return x
			var peor: float = hondo.call(0.0)
			if peor > 0.005:
				var mejor := peor
				for g: float in giros:
					var x: float = hondo.call(g)
					if x < mejor - 0.01:
						mejor = x
						meta = g
					if x < 0.005:
						break
	var g: float = _giro.get(l + que_, 0.0)
	g = lerpf(g, meta, 1.0 - exp(-delta * (22.0 if meta != 0.0 else 6.0)))
	_giro[l + que_] = g
	if absf(g) < 0.01:
		return
	var w2 := (B - A) - u * (B - A).dot(u)
	var B2 := A + u * (B - A).dot(u) + w2.rotated(u, g)
	var gc := sk.get_bone_global_pose(h[2])
	_gira(sk, h[0], Quaternion((B - A).normalized(), (B2 - A).normalized()))
	var B3 := _mundo(sk, h[1]).origin
	var C3 := _mundo(sk, h[2]).origin
	_gira(sk, h[1], Quaternion((C3 - B3).normalized(), (C - B3).normalized()))
	sk.set_bone_global_pose(h[2], Transform3D(gc.basis, sk.get_bone_global_pose(h[2]).origin))
var _giro := {}

# ---- cada falange, contra el plano donde está la mano: si entra, se levanta; si queda en el aire, se cierra
func _dedos(sk: Skeleton3D, l: String, P: Vector3, N: Vector3, apoya: float) -> void:
	var hondo := 0.0
	for f: Array in _i[l + "dedos"]:
		hondo = minf(hondo, (_mundo(sk, f[0]).origin - P).dot(N))
		for k in 3:
			var o := _mundo(sk, f[k]).origin
			var e := _mundo(sk, f[k + 1]).origin if k < 2 else o + (_mundo(sk, f[2]).basis * _eje(sk, f)).normalized() * float(f[3])
			var d := (e - P).dot(N) - PIEL
			if d < 0.0:
				_inclina(sk, f[k], e - o, N, -d)
			elif apoya > 0.05 and d > 0.004 and k > 0:
				_inclina(sk, f[k], e - o, N, -minf(d, 0.022) * apoya)
			if k == 2:
				var e2 := o + (_mundo(sk, f[2]).basis * _eje(sk, f)).normalized() * float(f[3])
				hondo = minf(hondo, (e2 - P).dot(N))
	medida[l] = hondo

var _ejes := {}
## hacia dónde sigue la última falange, en su propio hueso
func _eje(sk: Skeleton3D, f: Array) -> Vector3:
	if not _ejes.has(f[2]):
		var g := sk.get_bone_global_rest(f[2])
		var v := g.origin - sk.get_bone_global_rest(f[1]).origin
		_ejes[f[2]] = (g.basis.inverse() * v).normalized()
	return _ejes[f[2]]

## gira un hueso para que su punta (dir desde su origen) suba `sube` metros a lo largo de N
func _inclina(sk: Skeleton3D, b: int, dir: Vector3, N: Vector3, sube: float) -> void:
	var L := dir.length()
	if L < 0.004:
		return
	var s := clampf(dir.dot(N) / L, -1.0, 1.0)
	var s2 := clampf(s + sube / L, -0.98, 0.98)
	var eje := dir.cross(N)
	if eje.length() < 0.0001:
		return
	_gira(sk, b, Quaternion(eje.normalized(), clampf(asin(s2) - asin(s), -0.9, 1.3)))

func _gira(sk: Skeleton3D, b: int, q: Quaternion) -> void:
	var Q := sk.global_transform.basis.orthonormalized()
	var ql := Quaternion(Q.inverse() * Basis(q) * Q)
	var g := sk.get_bone_global_pose(b)
	sk.set_bone_global_pose(b, Transform3D(Basis(ql) * g.basis, g.origin))

func _ik(sk: Skeleton3D, h: Array, destino: Vector3) -> void:
	var gc := _mundo(sk, h[2])
	var A := _mundo(sk, h[0]).origin
	var B := _mundo(sk, h[1]).origin
	var C := gc.origin
	var l1 := A.distance_to(B)
	var l2 := B.distance_to(C)
	var v := destino - A
	var d := clampf(v.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.998)
	var u := v.normalized()
	var w := (B - A) - u * (B - A).dot(u)
	if w.length() < 0.004:
		w = (sk.global_transform.basis.y).cross(u)
	w = w.normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var B2 := A + u * (l1 * ca) + w * (l1 * sqrt(maxf(0.0, 1.0 - ca * ca)))
	_gira(sk, h[0], Quaternion((B - A).normalized(), (B2 - A).normalized()))
	var B3 := _mundo(sk, h[1]).origin
	var C3 := _mundo(sk, h[2]).origin
	_gira(sk, h[1], Quaternion((C3 - B3).normalized(), (A + u * d - B3).normalized()))
	# la mano conserva su orientación
	var S := sk.global_transform.affine_inverse()
	sk.set_bone_global_pose(h[2], Transform3D((S * gc).basis, sk.get_bone_global_pose(h[2]).origin))

## Lo que hay que apartar el cuerpo de paredes y muebles para que no se meta (radio en metros), a tres alturas.
static func separa(esp: PhysicsDirectSpaceState3D, p: Vector3, radio := 0.36, alturas := [0.35, 0.95, 1.5], fuera: Array[RID] = []) -> Vector3:
	var o := Vector3.ZERO
	for h: float in alturas:
		var c := p + Vector3(0, h, 0)
		var m := Vector3.ZERO
		for k in 8:
			var d := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 8.0)
			var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + d * radio, MASCARA, fuera))
			if r.is_empty():
				continue
			var n: Vector3 = r["normal"]
			n.y = 0.0
			if n.length() < 0.3:
				continue
			var e := n.normalized() * (radio - c.distance_to(r["position"])) * absf(d.dot(n.normalized()))
			if e.length() > m.length():
				m = e
		if m.length() > o.length():
			o = m
	return o
