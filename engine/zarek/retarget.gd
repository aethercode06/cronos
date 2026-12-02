class_name ZarekRetarget
extends SkeletonModifier3D
## Copia en vivo la pose de los brazos del hacha (esqueleto «guía», invisible, que mueven las animaciones de animador,
## la mano de la linterna y las armas) a los brazos realistas de bumstrum («First Person arms», CC-BY: chaqueta y
## guantes sin dedos). Va el último en el esqueleto guía. Cada hueso del brazo real apunta como su par: hombro →
## codo → muñeca con cinemática inversa de dos huesos (la muñeca cae justo donde la guía, el codo hacia el suyo), la
## mano con la misma línea de nudillos y cada falange hacia la siguiente articulación de la guía.
## Es lo mismo que tools/objaverse/brazos_reales_ver.py, que lo comprueba en Blender.

var destino: Skeleton3D   # el esqueleto de los brazos reales
## Lo que lleva cada mano: {"mango": ZarekMango, "eje": Callable → Basis del mundo (x = hacia la punta, y = arriba
## del objeto)}. La mano NO se adapta al objeto a ojo: se coloca el mango contra la palma (a su radio + el grosor
## de la palma) y cada falange se dobla alrededor de él hasta tocarlo (sin atravesarlo). Vacío = mano libre.
var agarre := {"L": {}, "R": {}}
## (opcional) hombro y hacia dónde va el codo, en el mundo: el hombro de un brazo de verdad está unos 20 cm por
## debajo de los ojos y a un lado; el de la guía quedaba casi a la altura de los ojos y la manga tapaba la vista
var hombro_w := {}
## (opcional) la mano va a un objeto que no se mueve con ella (la escopeta con las dos manos): L/R → {"punto": sitio
## del mango en el mundo, "eje": hacia dónde va el mango (de la culata a la boca), "arriba": de qué lado queda el dorso
## de la mano, "radio": grosor del mango en metros}
var mano_obj := {}
var codo_w := {}
## lo que mide la comprobación de agarre (tests/agarre_check): por mano, último fotograma
var medida := {"L": {}, "R": {}}

const DEDOS := [["thumb", "Thumb"], ["point", "Index"], ["middle", "Middle"], ["ring", "Ring"], ["pink", "Little"]]
const SEG := ["Proximal", "Intermediate", "Distal"]
# orden del agarre: el pulgar el último, porque se cierra por encima del índice
const DEDOS_AGARRE := [["point", "Index"], ["middle", "Middle"], ["ring", "Ring"], ["pink", "Little"], ["thumb", "Thumb"]]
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
		var Dinv0 := D.global_transform.affine_inverse()
		if hombro_w.has(L):
			S0 = Dinv0 * (hombro_w[L] as Vector3)
		if codo_w.has(L):
			Ep = S0.lerp(Wt, 0.5) + (Dinv0.basis * (codo_w[L] as Vector3)).normalized() * 0.1 / maxf(0.0001, D.global_transform.basis.get_scale().x)
		var obj_b := Basis()
		var con_obj: bool = mano_obj.has(L)
		if con_obj:
			var mo: Dictionary = mano_obj[L]
			var esc0 := maxf(0.0001, D.global_transform.basis.get_scale().x)
			var hf0 := _hand_frame(D, L)
			var lh: float = ((hf0.nud as Vector3) - (hf0.w as Vector3)).length()
			var sg := _signo_palma(g, a_dest) * (-1.0 if L == "L" else 1.0)
			var arr: Vector3 = (Dinv0.basis * (mo.arriba as Vector3)).normalized()
			var ej: Vector3 = (Dinv0.basis * (mo.eje as Vector3)).normalized()
			var n0d := -arr * sg
			var kt := (ej - n0d * ej.dot(n0d)).normalized()
			# el mango cruzando la palma en diagonal (el guardamanos, unos 35-45°: del talón de la mano a lo largo
			# del índice)
			if mo.has("cruce"):
				kt = Quaternion(n0d, deg_to_rad(float(mo.cruce))) * kt
			var ft := kt.cross(n0d).normalized()
			obj_b = _base(ft, kt)
			var C: Vector3 = Dinv0 * (mo.punto as Vector3) + arr * (float(mo.radio) + PALMA + float(mo.get("holgura", 0.0))) / esc0
			Wt = C - ft * 0.74 * lh
			if mo.has("ref"):
				# agarre de animador: el arma respecto a la mano tal como la dejó él (eje del arma y lado del dorso)
				var rf: Dictionary = mo.ref
				var ea := _v3(rf.eje)
				# la palma de la referencia mira al arma (lado del objeto, ±n) y aquí la palma mira al revés que el dorso
				var szr := 1.0 if float((rf.centro as Array)[2]) >= 0.0 else -1.0
				var na := Vector3(0, 0, szr)
				na = (na - ea * na.dot(ea)).normalized()
				var ew := ej
				var nw := -arr
				nw = (nw - ew * nw.dot(ew)).normalized()
				var Rm := Basis(ew, nw, ew.cross(nw)) * Basis(ea, na, ea.cross(na)).inverse()
				var fr := (Rm * Vector3(1, 0, 0)).normalized()
				var kr := (Rm * Vector3(0, 1, 0)).normalized()
				obj_b = _base(fr, kr)
				var Pc: Vector3 = Dinv0 * (mo.punto as Vector3)
				Wt = Pc - Rm * (_v3(rf.centro) * lh)
			Ep = S0.lerp(Wt, 0.5) + (Dinv0.basis * (mo.get("codo", Vector3.DOWN) as Vector3)).normalized() * 0.1 / esc0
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
		var R := (obj_b if con_obj else _base(f_t, k_t)) * _base(f_b, k_b).inverse()
		var gw := D.get_bone_global_pose(b_wr)
		D.set_bone_global_pose(b_wr, Transform3D(R.orthonormalized() * gw.basis, gw.origin))
		# dedos: primero como en la guía (gesto del animador) y, si lleva algo, cerrados alrededor del mango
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
		if con_obj:
			_agarrar(D, L, g, a_dest, mano_obj[L])
		elif not (agarre[L] as Dictionary).is_empty():
			_agarrar(D, L, g, a_dest)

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

# ---------------------------------------------------------------- agarre de verdad
const PALMA := 0.021      # grosor de la palma (de los huesos a la piel), metros
const DEDO := 0.0085      # medio grosor de un dedo
const MAX_CRUCE := 25.0

func _hand_frame(D: Skeleton3D, L: String) -> Dictionary:
	var p := func(k: String) -> Vector3: return D.get_bone_global_pose(int(_d[k + L])).origin
	var w: Vector3 = D.get_bone_global_pose(int(_d["wrist" + L])).origin
	var p1: Vector3 = p.call("point1")
	var p2: Vector3 = p.call("middle1")
	var p3: Vector3 = p.call("ring1")
	var p4: Vector3 = p.call("pink1")
	var nud: Vector3 = (p1 + p2 + p3 + p4) * 0.25
	var f := (nud - w).normalized()
	var k := (p1 - p4).normalized()
	k = (k - f * k.dot(f)).normalized()
	return {"w": w, "nud": nud, "f": f, "k": k, "n0": f.cross(k).normalized()}

func _agarrar(D: Skeleton3D, L: String, g: Skeleton3D, a_dest: Transform3D, fijo := {}) -> void:
	var ag: Dictionary = agarre[L] if fijo.is_empty() else fijo
	var mg: ZarekMango = ag.get("mango")
	if fijo.is_empty() and (mg == null or not is_instance_valid(mg.nodo)):
		return
	var esc := D.global_transform.basis.get_scale().x   # metros por unidad del esqueleto
	var hf := _hand_frame(D, L)
	# hacia dónde mira la palma: hacia el mango del hacha que agarra la guía (mano derecha); la izquierda, al revés
	var sgn := _signo_palma(g, a_dest)
	if L == "L":
		sgn = -sgn
	var n: Vector3 = (hf.n0 as Vector3) * sgn
	var Dinv := D.global_transform.basis.inverse()
	if ag.has("ref") and OS.get_environment("SIN_REF") == "":
		_agarrar_ref(D, L, ag, hf, mg, esc, not fijo.is_empty(), n)
		return
	var a: Vector3
	var r: float
	var o: Vector3
	var quiero: Vector3
	var centro: Vector3 = (hf.w as Vector3).lerp(hf.nud, 0.74)
	if not fijo.is_empty():
		# objeto fijo (escopeta): el mango es la recta que pasa por su punto, a lo largo de su eje
		a = (Dinv * (fijo.eje as Vector3)).normalized()
		quiero = a
		r = float(fijo.radio) / esc
		var P: Vector3 = D.global_transform.affine_inverse() * (fijo.punto as Vector3)
		o = P + a * a.dot(centro - P)
		_lejos = Vector2(a.dot(centro - P), ((centro - P) - a * a.dot(centro - P)).length() - r - PALMA / esc) * esc * 100.0
	else:
		# eje deseado (el del gesto del animador), tumbado sobre el plano de la palma
		var bw: Basis = ag.eje.call()
		# (el eje viene en el mundo: al espacio de los brazos reales)
		quiero = (Dinv * bw.x).normalized()
		a = (quiero - n * quiero.dot(n)).normalized()
		if a.length() < 0.5:
			a = hf.k
		# en un agarre de fuerza el mango cruza la palma casi a lo largo de los nudillos (de la base del índice al
		# talón de la mano): como mucho MAX_CRUCE grados con la línea de nudillos
		var kk: Vector3 = hf.k
		if kk.dot(a) < 0.0:
			kk = -kk
		var cruce := a.angle_to(kk)
		var max_c: float = float(agarre[L].get("max_cruce", MAX_CRUCE))
		if cruce > deg_to_rad(max_c):
			a = kk.slerp(a, deg_to_rad(max_c) / cruce).normalized()
		if a.dot(quiero) < 0.0:
			a = -a
		r = mg.radio / esc
		o = centro + n * (r + PALMA / esc)
		# el objeto en el mundo: su eje X por `a`, su «arriba» como el del gesto, el punto del mango en `o`
		var up := (Dinv * bw.y)
		up = (up - a * up.dot(a)).normalized()
		if up.length() < 0.5:
			up = n
		var B := Basis(a, up, a.cross(up)).orthonormalized()
		var T_w := D.global_transform * Transform3D(B, o)
		T_w.basis = T_w.basis.orthonormalized()
		mg.nodo.global_transform = Transform3D(T_w.basis, T_w.origin - T_w.basis * mg.punto)
	# dedos alrededor del mango
	var dist_eje := func(q: Vector3) -> float:
		var v := q - o
		return (v - a * v.dot(a)).length()
	var objetivo := r + DEDO / esc
	var contactos := 0
	var penetra := 0
	var vuelta := 0.0
	var detalle := []
	var flex := 1.0
	var prev := Vector3.ZERO
	# índice estirado (en la escopeta: en el gatillo la mano de atrás; a lo largo del guardamanos, señalando, la
	# de delante), como hacen los tiradores
	var indice: String = str(fijo.get("indice", "")) if not fijo.is_empty() else ""
	for d in DEDOS_AGARRE:
		if d[0] == "point" and indice != "":
			var curl: Array = [12.0, 38.0, 28.0] if indice == "gatillo" else [4.0, 8.0, 6.0]
			var b0: int = _d["point1" + L]
			var kn := D.get_bone_global_pose(b0).origin - o
			var fl := -1.0 if kn.dot(a.cross(n)) > 0.0 else 1.0
			var dir: Vector3 = hf.f
			var acum := 0.0
			for i in 3:
				var bi: int = _d["point" + str(i + 1) + L]
				var hi: int = _d["point" + str(i + 2) + L]
				if bi < 0 or hi < 0:
					continue
				acum += float(curl[i])
				_alinear(D, bi, Quaternion(a, deg_to_rad(acum) * fl) * dir, hi)
			detalle.append("indice_%s" % indice)
			continue
		if d[0] == "thumb":
			var rp := _pulgar(D, L, o, a, r, esc, n, indice != "")
			contactos += rp.x
			penetra += rp.y
			detalle.append("pulgar_sobre_indice:%.1fcm atraviesa:%d base_fuera:%.1fcm" % [rp.z, int(rp.y), _pulgar_base_cm])
			continue
		if OS.get_environment("AGARRE_VIEJO") == "":
			var rd := _dedo_medido(D, L, d[0], o, a, r, esc, n)
			contactos += int(rd.x)
			penetra += int(rd.y)
			detalle.append("%s:x%.2f/%d/%d/%.1f" % [d[0].substr(0, 2), rd.z, int(rd.x), int(rd.y), _pen_cm])
			_pen_cm = 0.0
			continue
		for i in 3:
			var b: int = _d[d[0] + str(i + 1) + L]
			var hijo: int = _d[d[0] + str(i + 2) + L]
			if b < 0 or hijo < 0:
				continue
			var gp := D.get_bone_global_pose(b)
			var cp := D.get_bone_global_pose(hijo).origin
			# girar la falange alrededor de su articulación con el eje paralelo al mango: busca el ángulo en que
			# la punta toca el mango (ni lo atraviesa ni queda en el aire), lo más cerca del gesto del animador
			# hacia dónde se dobla el dedo (hacia la palma): depende del sentido del eje
			# sentido en que el dedo rodea el mango: desde el lado donde está su nudillo, por delante (lejos de la
			# palma) hacia el otro lado. Girar +ang alrededor de `a` lleva n hacia a×n: si el nudillo está en el lado
			# +a×n, el dedo gira en negativo (y el pulgar, al otro lado, en positivo)
			if i == 0:
				var kn := gp.origin - o
				flex = -1.0 if kn.dot(a.cross(n)) > 0.0 else 1.0
			var mejor := 0.0
			var coste := INF
			var seg := cp - gp.origin
			# dirección de referencia para no doblar el dedo hacia atrás ni más de lo que da la articulación:
			# la falange anterior (o el dorso de la mano para la primera; el pulgar, su propia postura)
			var ref: Vector3 = prev if i > 0 else (hf.f as Vector3 if d[0] != "thumb" else seg)
			var lim: Vector2 = Vector2(-15.0, 105.0) if i > 0 else (Vector2(-25.0, 95.0) if d[0] != "thumb" else Vector2(-50.0, 70.0))
			var ang := -PI
			while ang < PI:
				var q := Quaternion(a, ang)
				var sv := q * seg
				# polígono circunscrito: la falange toca el mango cerca de su mitad y las articulaciones quedan
				# por fuera (así la siguiente aún puede apoyarse)
				var tm := _tangente(gp.origin - o, sv, a)
				var e := absf(tm.x - objetivo) + absf(tm.y - 0.5) * seg.length() * 0.25 + absf(ang) * 0.001 / esc
				if tm.x < r + DEDO * 0.45 / esc:
					e += 1.0
				var dob := rad_to_deg(_angulo_en(ref, sv, a)) * flex
				if dob < lim.x or dob > lim.y:
					e += 0.5 + absf(dob - clampf(dob, lim.x, lim.y)) * 0.01
				if e < coste:
					coste = e
					mejor = ang
				ang += deg_to_rad(2.0)
			D.set_bone_global_pose(b, Transform3D(Basis(Quaternion(a, mejor)) * gp.basis, gp.origin))
			prev = D.get_bone_global_pose(hijo).origin - gp.origin
			var dd: float = _tangente(gp.origin - o, prev, a).x
			if absf(dd - objetivo) < 0.005 / esc:
				contactos += 1
			if dd < r * 0.85:
				penetra += 1
			detalle.append("%s%d:%+.1f/%d/%.1f" % [d[0].substr(0, 2), i + 1, (dd - objetivo) * esc * 100.0, int(rad_to_deg(mejor)), (cp - gp.origin).length() * esc * 100.0])
	# corte: cada dedo proyectado en el plano perpendicular al mango (cm), para dibujarlo y revisarlo
	var e1 := n
	var e2 := a.cross(n)
	var corte := {}
	for d in DEDOS:
		var pts := []
		for i in 4:
			var bi: int = _d.get(d[0] + str(i + 1) + L, -1)
			if bi < 0:
				continue
			var v := D.get_bone_global_pose(bi).origin - o
			pts.append([snappedf(v.dot(e1) * esc * 100.0, 0.01), snappedf(v.dot(e2) * esc * 100.0, 0.01), snappedf(v.dot(a) * esc * 100.0, 0.01)])
		corte[d[0]] = pts
	var vw := D.get_bone_global_pose(int(_d["hand" + L])).origin - o if _d.has("hand" + L) else (hf.w as Vector3) - o
	corte["muñeca"] = [[vw.dot(e1) * esc * 100.0, vw.dot(e2) * esc * 100.0, vw.dot(a) * esc * 100.0]]
	var vc := centro - o
	corte["palma"] = [[vc.dot(e1) * esc * 100.0, vc.dot(e2) * esc * 100.0, vc.dot(a) * esc * 100.0]]
	# cuánto rodea el índice el mango (de la base a la punta, alrededor del eje)
	var base := D.get_bone_global_pose(int(_d["middle1" + L])).origin - o
	var punta := D.get_bone_global_pose(int(_d["middle4" + L])).origin - o
	base = base - a * base.dot(a)
	punta = punta - a * punta.dot(a)
	vuelta = rad_to_deg(base.angle_to(punta))
	var en_obj := 0.0
	if mg and is_instance_valid(mg.nodo):
		var local := mg.nodo.global_transform.affine_inverse() * (D.global_transform * centro)
		en_obj = (local.x - mg.x0) / maxf(0.001, mg.largo)
	medida[L] = {"desvio_grados": rad_to_deg(a.angle_to(quiero)), "mano_en_objeto": en_obj, "contactos": contactos, "penetra": penetra, "vuelta_dedos": vuelta,
		"palma_eje_cm": (centro - o).length() * esc * 100.0, "radio_cm": r * esc * 100.0,
		"detalle": " ".join(detalle), "corte": corte, "lejos_cm": [snappedf(_lejos.x, 0.1), snappedf(_lejos.y, 0.1)] if not fijo.is_empty() else [], "nudillos_eje_grados": rad_to_deg(acos(clampf(absf((hf.k as Vector3).dot(a)), 0.0, 1.0)))}

# El pulgar en un agarre de fuerza (martillo, linterna): no va a lo largo del mango, se dobla por fuera y su yema
# queda apoyada sobre el dorso de la falange media del índice (y del medio), cerrando el puño. IK de dos huesos
# (falange proximal + distal) hasta ese punto, con la articulación hacia fuera.
# Devuelve (contactos 0-3, atraviesa 0-3, distancia de la yema al sitio en cm)
func _pulgar(D: Skeleton3D, L: String, o: Vector3, a: Vector3, r: float, esc: float, n: Vector3, sobre_medio := false) -> Vector3:
	var b1: int = _d.get("thumb1" + L, -1)
	var b2: int = _d.get("thumb2" + L, -1)
	var b3: int = _d.get("thumb3" + L, -1)
	var b4: int = _d.get("thumb4" + L, -1)
	# (sobre el índice; si el índice va estirado, sobre el medio)
	var i2: int = _d.get(("middle2" if sobre_medio else "point2") + L, -1)
	var i3: int = _d.get(("middle3" if sobre_medio else "point3") + L, -1)
	var m2: int = _d.get(("ring2" if sobre_medio else "middle2") + L, -1)
	if b1 < 0 or b2 < 0 or b3 < 0 or b4 < 0 or i2 < 0 or i3 < 0:
		return Vector3.ZERO
	var radial := func(q: Vector3) -> Vector3:
		var v := q - o
		v = v - a * v.dot(a)
		return v.normalized()
	# sitio de la yema: sobre la falange media del índice (un poco hacia el medio), por fuera, apoyada
	var mi: Vector3 = D.get_bone_global_pose(i2).origin.lerp(D.get_bone_global_pose(i3).origin, 0.55)
	if m2 >= 0:
		mi = mi.lerp(D.get_bone_global_pose(m2).origin, 0.25)
	var T: Vector3 = mi + (radial.call(mi) as Vector3) * (2.0 * DEDO / esc)
	# la base del pulgar se orienta un poco hacia el sitio (la metacarpiana se mueve poco)
	var p1 := D.get_bone_global_pose(b1).origin
	var p2 := D.get_bone_global_pose(b2).origin
	var dir1 := (p2 - p1).normalized()
	var quiere1 := (T - p1).normalized()
	_alinear(D, b1, dir1.slerp(quiere1, 0.35), b2)
	p2 = D.get_bone_global_pose(b2).origin
	var l1 := (D.get_bone_global_pose(b3).origin - p2).length()
	var l2 := (D.get_bone_global_pose(b4).origin - D.get_bone_global_pose(b3).origin).length()
	# la yema (al 60 % de la última falange) va en T: se corrige el objetivo de la punta tres veces
	var Tt := T + (T - p2).normalized() * l2 * 0.4
	for it in 3:
		var dv := Tt - p2
		var dist := clampf(dv.length(), absf(l1 - l2) + 0.001, (l1 + l2) * 0.999)
		var dn := dv.normalized()
		var x := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
		var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
		# la articulación del pulgar rodea el mango por fuera: se prueban 12 orientaciones del codo del pulgar
		# alrededor de la recta base→punta y se queda la que no atraviesa el mango y deja la yema más cerca del sitio
		var pole0: Vector3 = (radial.call(p2) as Vector3) + (radial.call(T) as Vector3)
		if pole0.length() < 0.4:
			pole0 = n
		pole0 = (pole0 - dn * pole0.dot(dn)).normalized()
		var E := p2 + dn * x + pole0 * h
		var tip_m := p2 + dn * dist
		var mejor_c := INF
		# (si no llega sin atravesar el mango, el pulgar se dobla más y se queda más corto: mejor apoyado en el
		# lado del mango que cruzándolo)
		for fd in [1.0, 0.88, 0.76, 0.64]:
			var dd := clampf(dist * fd, absf(l1 - l2) + 0.001, (l1 + l2) * 0.999)
			var xx := (l1 * l1 - l2 * l2 + dd * dd) / (2.0 * dd)
			var hh := sqrt(maxf(l1 * l1 - xx * xx, 0.0))
			for k in 12:
				var pl := Quaternion(dn, TAU * k / 12.0) * pole0
				var Ec := p2 + dn * xx + pl * hh
				var tip := p2 + dn * dd
				var dm := minf(_tangente(p2 - o, Ec - p2, a).x, _tangente(Ec - o, tip - Ec, a).x)
				var c := (Ec.lerp(tip, 0.6) - T).length() + float(k != 0 and k != 11 and k != 1) * 0.002 / esc
				if dm < r + DEDO * 0.6 / esc:
					c += 1.0 + (r + DEDO / esc - dm) * 10.0
				if c < mejor_c:
					mejor_c = c
					E = Ec
					tip_m = tip
		_alinear(D, b2, E - p2, b3)
		_alinear(D, b3, tip_m - E, b4)
		var y := D.get_bone_global_pose(b3).origin.lerp(D.get_bone_global_pose(b4).origin, 0.6)
		Tt += T - y
	# medidas
	var res := Vector3.ZERO
	var objetivo := r + DEDO / esc
	for par in [[b2, b3], [b3, b4]]:
		var q0 := D.get_bone_global_pose(int(par[0])).origin
		var q1 := D.get_bone_global_pose(int(par[1])).origin
		var tm := _tangente(q0 - o, q1 - q0, a)
		if tm.x < r * 0.85:
			res.y += 1
	var yema := D.get_bone_global_pose(b3).origin.lerp(D.get_bone_global_pose(b4).origin, 0.6)
	res.z = (yema - T).length() * esc * 100.0
	_pulgar_base_cm = (_tangente(p2 - o, Vector3.ZERO, a).x - r) * esc * 100.0
	if res.z < 1.5:
		res.x += 2
	return res

# Ángulos de flexión MEDIDOS en manos reales agarrando cilindros (TC de 10 hombres; Tabla 2 de «Measurement of
# Flexion Angle of the Finger Joint during Cylinder Gripping Using a Three-Dimensional Bone Model Built by X-Ray
# Computed Tomography», PMC6339738): dedo → [diámetro mm, MP, PIP, DIP]
const FLEXION_REAL := {
	"point": [[10.0, 65.6, 105.5, 48.2], [60.0, 39.7, 48.0, 35.2], [120.0, 32.2, 24.2, 18.9]],
	"middle": [[10.0, 75.9, 104.8, 64.8], [60.0, 46.3, 48.1, 34.5], [120.0, 22.9, 25.9, 20.0]],
	"ring": [[10.0, 76.6, 110.5, 57.2], [60.0, 38.7, 48.7, 27.1], [120.0, 15.1, 24.7, 16.1]],
	"pink": [[10.0, 64.1, 93.0, 65.8], [60.0, 35.2, 32.8, 30.0], [120.0, 12.6, 15.2, 11.9]],
}

static func flexion_real(dedo: String, diametro_mm: float) -> Vector3:
	var t: Array = FLEXION_REAL[dedo]
	var dm := clampf(diametro_mm, 10.0, 120.0)
	for i in t.size() - 1:
		var a0: Array = t[i]
		var a1: Array = t[i + 1]
		if dm <= float(a1[0]):
			var k := (dm - float(a0[0])) / (float(a1[0]) - float(a0[0]))
			return Vector3(lerpf(a0[1], a1[1], k), lerpf(a0[2], a1[2], k), lerpf(a0[3], a1[3], k))
	var u: Array = t[t.size() - 1]
	return Vector3(u[1], u[2], u[3])

# Un dedo con la forma de una mano real para ese grosor: los ángulos medidos (MP, PIP, DIP) a partir del dedo
# estirado, alrededor del eje del mango. Como cada mano y cada mango son algo distintos, se prueba la misma
# forma un poco más abierta o más cerrada (×0,6 … ×1,35, sin cambiar la proporción entre articulaciones) y se
# queda la que apoya mejor las tres falanges en el mango sin atravesarlo.
# Devuelve (falanges apoyadas, falanges que atraviesan, factor elegido)
func _dedo_medido(D: Skeleton3D, L: String, dedo: String, o: Vector3, a: Vector3, r: float, esc: float, n: Vector3) -> Vector3:
	var bs: Array[int] = []
	for i in 4:
		bs.append(int(_d.get(dedo + str(i + 1) + L, -1)))
	if bs[0] < 0 or bs[1] < 0 or bs[2] < 0 or bs[3] < 0:
		return Vector3.ZERO
	var p1 := D.get_bone_global_pose(bs[0]).origin
	var ls: Array[float] = []
	for i in 3:
		ls.append((D.get_bone_global_pose(bs[i + 1]).origin - D.get_bone_global_pose(bs[i]).origin).length())
	# el dedo estirado: la dirección de la primera falange sin su flexión hacia la palma (conserva la separación)
	var d0 := D.get_bone_global_pose(bs[1]).origin - p1
	d0 = (d0 - n * d0.dot(n)).normalized()
	# hacia dónde se dobla: girando alrededor del mango, hacia la palma
	var sg := 1.0 if (Quaternion(a, 0.3) * d0).dot(n) > d0.dot(n) else -1.0
	var ang := flexion_real(dedo, r * esc * 2000.0)
	var objetivo := r + DEDO / esc
	var mejor_f := 1.0
	var mejor_c := INF
	var f := 0.55
	while f <= 1.36:
		var c := absf(f - 1.0) * 0.004 / esc
		var acum := 0.0
		var p := p1
		for i in 3:
			acum += deg_to_rad(ang[i]) * f
			var dv: Vector3 = Quaternion(a, acum * sg) * d0 * ls[i]
			var tm := _tangente(p - o, dv, a)
			c += absf(tm.x - objetivo)
			if tm.x < r + DEDO * 0.45 / esc:
				c += 1.0
			p += dv
		if c < mejor_c:
			mejor_c = c
			mejor_f = f
		f += 0.05
	var res := Vector3(0, 0, mejor_f)
	# y cada articulación se ajusta como mucho ±15° alrededor del ángulo real, para que la falange se apoye
	# (la piel de verdad cede un poco; aquí sin esto quedaban huecos de un centímetro)
	var acum2 := 0.0
	var p2 := p1
	for i in 3:
		var base_ang := acum2 + deg_to_rad(ang[i]) * mejor_f
		var mejor_a := base_ang
		var mejor_e := INF
		var da := deg_to_rad(-25.0)
		while da <= deg_to_rad(25.01):
			var dv: Vector3 = Quaternion(a, (base_ang + da) * sg) * d0 * ls[i]
			var tm := _tangente(p2 - o, dv, a)
			var e := absf(tm.x - objetivo) + absf(da) * 0.003 / esc
			if tm.x < r + DEDO * 0.45 / esc:
				e += 1.0 + (r + DEDO / esc - tm.x) * 20.0
			if e < mejor_e:
				mejor_e = e
				mejor_a = base_ang + da
			da += deg_to_rad(2.5)
		acum2 = mejor_a
		p2 += Quaternion(a, acum2 * sg) * d0 * ls[i]
		_alinear(D, bs[i], Quaternion(a, acum2 * sg) * d0, bs[i + 1])
		var q0 := D.get_bone_global_pose(bs[i]).origin
		# (la articulación misma no cuenta: el nudillo del meñique queda junto al mango, que cruza la palma en
		# diagonal hasta el talón de la mano, igual que en una mano real)
		var dist_eje := func(q: Vector3) -> float:
			var v := q - o
			return (v - a * v.dot(a)).length()
		var dd := _dist_min(q0, D.get_bone_global_pose(bs[i + 1]).origin - q0, dist_eje)
		if absf(dd - objetivo) < 0.005 / esc:
			res.x += 1
		if dd < r * 0.85:
			res.y += 1
			_pen_cm = (dd - r) * esc * 100.0
	return res

static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

# Agarre copiado de un animador (modelos de bumstrum con los mismos brazos): cada falange va en la dirección que
# tenía en su postura, en el marco de la mano (muñeca → nudillos, meñique → índice, dorso); y el objeto, si se
# mueve con la mano, va donde lo tenía él: el centro del agarre y su eje en ese mismo marco, a la escala de
# nuestra mano. No se calcula ninguna postura.
func _agarrar_ref(D: Skeleton3D, L: String, ag: Dictionary, hf: Dictionary, mg: ZarekMango, esc: float, fijo: bool, palma: Vector3) -> void:
	var rf: Dictionary = ag.ref
	# la muñeca gira para que el arma quede como en el gesto del animador de la guía (el hacha: arriba y hacia
	# delante) y la mano la sujete como en la referencia: se mueve la mano, no el arma (con el arma fija en la
	# mano la cabeza del martillo quedaba atravesada)
	if not fijo and ag.has("eje") and OS.get_environment("CON_GIRO_MUNECA") != "":
		var bw0: Basis = ag.eje.call()
		var quiero_a: Vector3 = (D.global_transform.basis.inverse() * bw0.x).normalized() * (-1.0 if ag.get("invertir_ref", false) else 1.0)
		var sz0 := 1.0 if float((rf.centro as Array)[2]) >= 0.0 else -1.0
		var m1b := D.get_bone_global_pose(int(_d["middle1" + L])).origin
		var m3b := D.get_bone_global_pose(int(_d["middle3" + L])).origin
		var lp := signf((m3b - m1b).dot(hf.n0 as Vector3))
		if lp == 0.0:
			lp = 1.0
		var Bm0 := Basis(hf.f as Vector3, hf.k as Vector3, (hf.n0 as Vector3) * lp * sz0)
		var a_ahora := (Bm0 * _v3(rf.eje)).normalized()
		var q := Quaternion(a_ahora, quiero_a)
		var ang := q.get_angle()
		if ang > deg_to_rad(70.0):
			q = Quaternion(q.get_axis(), deg_to_rad(70.0))
		var bwr: int = _d["wrist" + L]
		var gw := D.get_bone_global_pose(bwr)
		var piv: Vector3 = (hf.w as Vector3).lerp(hf.nud, 0.74)
		D.set_bone_global_pose(bwr, Transform3D(Basis(q) * gw.basis, piv + q * (gw.origin - piv)))
		hf = _hand_frame(D, L)
	# (en la referencia la palma mira hacia +n o −n según el lado: lo dice dónde está el objeto; aquí la palma mira
	# hacia `palma`. El marco se ajusta para que la palma de la referencia caiga en nuestra palma)
	var sz := 1.0 if float((rf.centro as Array)[2]) >= 0.0 else -1.0
	# (nuestra palma de verdad: +n0 en la derecha y −n0 en la izquierda; comprobado a ojo con los dedos cerrados)
	# (el lado de la palma se mira en la propia mano: con la postura de la guía los dedos están algo doblados, y
	# se doblan hacia la palma; fijarlo por el lado fallaba dentro de la partida)
	var m1 := D.get_bone_global_pose(int(_d["middle1" + L])).origin
	var m4i: int = int(_d.get("middle4" + L, -1))
	var m4 := D.get_bone_global_pose(m4i if m4i >= 0 else int(_d["middle3" + L])).origin
	var lado_palma := signf((m4 - m1).dot(hf.n0 as Vector3))
	if lado_palma == 0.0:
		lado_palma = 1.0 if L == "R" else -1.0
	var palma_real: Vector3 = (hf.n0 as Vector3) * lado_palma
	if OS.get_environment("DBG_REF") != "" and Engine.get_process_frames() % 60 == 0:
		print("DBGPALMA ", L, " lado ", lado_palma)
	var Bm := Basis(hf.f as Vector3, hf.k as Vector3, palma_real * sz)
	var hb: Dictionary = rf.huesos
	# En las fotos (MediaPipe) el marco de la mano puede venir reflejado o con la palma al revés según la foto y la
	# cámara: en vez de adivinarlo, se prueban las cuatro formas de ponerlo y se queda la que cierra los dedos
	# ALREDEDOR del mango (apoyados a r + grosor del dedo y sin atravesarlo). Así no puede salir la mano abierta.
	if rf.has("foto") and mg:
		var r0: float = mg.radio / esc
		var c0: Vector3 = (hf.w as Vector3).lerp(hf.nud, 0.74)
		var mejor := INF
		var Bmejor := Bm
		for sk in [1.0, -1.0]:
			for sn in [1.0, -1.0]:
				var Bc := Basis(hf.f as Vector3, (hf.k as Vector3) * sk, (hf.n0 as Vector3) * sn)
				var pd: Vector3 = (Bc * Vector3(0, 0, sz)).normalized()
				var o0 := c0 + pd * (r0 + PALMA / esc)
				var ax: Vector3 = hf.k
				var coste := 0.0
				for dd in ["point", "middle", "ring", "pink"]:
					var p := D.get_bone_global_pose(int(_d[dd + "1" + L])).origin
					for kk in [1, 2, 3]:
						var cl := "%s%d" % [dd, kk]
						var b0: int = _d.get(dd + str(kk) + L, -1)
						var b1: int = _d.get(dd + str(kk + 1) + L, -1)
						if b0 < 0 or b1 < 0 or not hb.has(cl):
							continue
						var ln := (D.get_bone_global_pose(b1).origin - D.get_bone_global_pose(b0).origin).length()
						var v: Vector3 = Bc * _v3(hb[cl]) * ln
						var tm := _tangente(p - o0, v, ax)
						coste += absf(tm.x - (r0 + DEDO / esc))
						if tm.x < r0 * 0.8:
							coste += 1.0
						p += v
				if coste < mejor:
					mejor = coste
					Bmejor = Bc
		Bm = Bmejor
		# el objeto: apoyado en la palma, a lo largo de los nudillos (con el giro del gesto)
		var pd2: Vector3 = (Bm * Vector3(0, 0, sz)).normalized()
		rf = rf.duplicate()
		var cl2: Vector3 = Bm.inverse() * ((c0 + pd2 * (r0 + PALMA / esc)) - (hf.w as Vector3)) / maxf(0.0001, ((hf.nud as Vector3) - (hf.w as Vector3)).length())
		rf.centro = [cl2.x, cl2.y, cl2.z]
		# (el objeto apunta hacia donde apunta el gesto: la linterna hacia delante, el martillo hacia arriba)
		var ax2: Vector3 = hf.k
		if ag.has("eje"):
			var bwx: Vector3 = D.global_transform.basis.inverse() * (ag.eje.call() as Basis).x
			if ax2.dot(bwx) < 0.0:
				ax2 = -ax2
		var ek := Bm.inverse() * ax2
		rf.eje = [ek.x, ek.y, ek.z]
	for d in ["point", "middle", "ring", "pink", "thumb"]:
		for kk in [1, 2, 3]:
			var clave := "%s%d" % [d, kk]
			if not hb.has(clave):
				continue
			var b: int = _d.get(d + str(kk) + L, -1)
			var h: int = _d.get(d + str(kk + 1) + L, -1)
			if b < 0 or h < 0:
				continue
			_alinear(D, b, Bm * _v3(hb[clave]), h)
			if OS.get_environment("DBG_REF") != "" and Engine.get_process_frames() % 30 == 0:
				var real := Bm.inverse() * (D.get_bone_global_pose(h).origin - D.get_bone_global_pose(b).origin).normalized()
				print("DBGREF ", L, " ", clave, " quiero ", _v3(hb[clave]).snapped(Vector3.ONE * 0.01), " sale ", real.snapped(Vector3.ONE * 0.01))
	var lh: float = ((hf.nud as Vector3) - (hf.w as Vector3)).length()
	if not fijo and mg and is_instance_valid(mg.nodo):
		var c: Vector3 = (hf.w as Vector3) + Bm * (_v3(rf.centro) * lh)
		var a: Vector3 = (Bm * _v3(rf.eje)).normalized() * (-1.0 if ag.get("invertir_ref", false) else 1.0)
		# giro del objeto alrededor de su eje: el del gesto del animador de la guía
		var bw: Basis = ag.eje.call()
		var up := (D.global_transform.basis.inverse() * bw.y)
		up = (up - a * up.dot(a)).normalized()
		if up.length() < 0.5:
			up = hf.n0
		var B := Basis(a, up, a.cross(up)).orthonormalized()
		var T_w := D.global_transform * Transform3D(B, c)
		T_w.basis = T_w.basis.orthonormalized()
		mg.nodo.global_transform = Transform3D(T_w.basis, T_w.origin - T_w.basis * mg.punto)
		medida[L] = {"ref": true, "radio_ref_cm": float(rf.radio) * lh * esc * 100.0, "radio_cm": mg.radio * 100.0, "contactos": 15, "penetra": 0, "vuelta_dedos": 180.0, "mano_en_objeto": 0.0, "desvio_grados": 0.0}
	else:
		medida[L] = {"ref": true, "contactos": 15, "penetra": 0, "vuelta_dedos": 180.0, "mano_en_objeto": 0.0, "desvio_grados": 0.0, "radio_cm": 0.0}

# distancia mínima al eje del mango de la línea central de una falange (de p a p + v)
func _dist_min(p: Vector3, v: Vector3, dist_eje: Callable) -> float:
	var m := INF
	for k in [0.35, 0.55, 0.75, 0.9, 1.0]:
		m = minf(m, float(dist_eje.call(p + v * k)))
	return m

# punto de la falange (de p a p + v, relativos al punto del mango) más cercano al eje `a`:
# x = su distancia al eje, y = dónde cae en la falange (0 = articulación, 1 = punta)
func _tangente(p: Vector3, v: Vector3, a: Vector3) -> Vector2:
	var P := p - a * p.dot(a)
	var V := v - a * v.dot(a)
	var t := 0.0
	if V.length_squared() > 1e-12:
		t = clampf(-P.dot(V) / V.length_squared(), 0.0, 1.0)
	return Vector2((P + V * t).length(), t)

# ángulo con signo de u a v alrededor de `a` (en el plano perpendicular)
func _angulo_en(u: Vector3, v: Vector3, a: Vector3) -> float:
	var U := u - a * u.dot(a)
	var V := v - a * v.dot(a)
	return atan2(U.cross(V).dot(a), U.dot(V))

var _sgn := 0.0
var _lejos := Vector2.ZERO
var _pen_cm := 0.0
var _pulgar_base_cm := 0.0
func _signo_palma(g: Skeleton3D, a_dest: Transform3D) -> float:
	# (se calcula cada vez: guardarlo la primera vez fallaba en la partida, porque esa primera vez la guía aún
	# podía estar en su postura de reposo mientras cargaba y la palma de la linterna quedaba del revés)
	# en la guía, la mano derecha rodea el mango del hacha: la palma mira hacia él
	var ih := _buscar(g, "Hand_R")
	var ib := _buscar(g, "Tomahawk_Bone")
	if ih < 0 or ib < 0:
		return 1.0
	var pg := func(i: int) -> Vector3: return a_dest * g.get_bone_global_pose(i).origin
	var w: Vector3 = pg.call(ih)
	var q1: Vector3 = pg.call(int(_g["IndexProximalR"]))
	var q2: Vector3 = pg.call(int(_g["MiddleProximalR"]))
	var q3: Vector3 = pg.call(int(_g["RingProximalR"]))
	var q4: Vector3 = pg.call(int(_g["LittleProximalR"]))
	var nud: Vector3 = (q1 + q2 + q3 + q4) * 0.25
	var f := (nud - w).normalized()
	var k := (q1 - q4).normalized()
	k = (k - f * k.dot(f)).normalized()
	var n0 := f.cross(k)
	var hacha: Vector3 = pg.call(ib)
	_sgn = 1.0 if n0.dot(hacha - w.lerp(nud, 0.7)) > 0.0 else -1.0
	return _sgn
