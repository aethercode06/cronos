class_name ZarekManoCierra
extends SkeletonModifier3D
## Cierra una mano de los brazos animados (brazos_hacha.glb, animaciones de animador) alrededor de un mango: gira
## solo la mano (el brazo sigue con su animación de verdad) para que el mango quede a lo largo de los nudillos en la
## dirección `eje` (espacio de la cámara) y dobla los dedos alrededor. Lo que se lleva (`llevar`) va pegado a la
## palma cada fotograma.

var lado := "L"
var cam: Node3D                         # la cámara (para las direcciones)
var eje := Vector3(0.08, 0.05, -1.0)    # hacia dónde apunta el mango (y la linterna), en la cámara
var dedos_hacia := Vector3(0.15, -1.0, 0.1)   # hacia dónde irían los dedos estirados (abajo: agarre de martillo)
var cierre := Vector3(1.25, 1.35, 0.9)  # proximal, medio y punta (radianes)
var pulgar := Vector3(0.35, 0.5, 0.4)
var peso := 1.0
var giro_eje := -1.0                    # signo del giro de los dedos (probado en las fotos)
var desplazar := Vector3.ZERO           # mueve el brazo entero (desde el hombro, sin cambiar su forma), en la cámara
var largo_mano := 0.0
## los dedos copian el agarre de la otra mano (la que sujeta el hacha, animada por un animador) en vez de doblarse
## con una cuenta: 0 = no, 1 = tal cual, 2 = reflejado (y, z cambiados de signo)
var copiar_dedos := 0
var extra_cierre := Vector3.ZERO
var extra_pulgar := Vector3.ZERO
## lo que lleva va donde la otra mano lleva el hacha (reflejado): el mango queda dentro del puño de verdad.
## eje_local: el eje del hueso del hacha a lo largo del mango; el objeto apunta con su +x por ahí
var como_el_hacha := false
var eje_local := Vector3.UP
var apuntar := true   # gira la mano para que lo que lleva apunte a `eje`
## modo arma (mano derecha con la escopeta): gira la mano para que el eje z del hueso del hacha (lo que lleva en el
## puño) apunte a `eje`, sin tocar los dedos (siguen el agarre del animador)
var modo_arma := false
## llevar la palma hasta este punto (mundo) moviendo el brazo entero: la mano izquierda bajo el cañón
var palma_a := Vector3.INF                   # de la muñeca a la punta del dedo medio (mundo): para escalar lo que lleva
var llevando: Node3D
var llevar_tf := Transform3D.IDENTITY   # el objeto respecto a la palma (x = eje del mango)
var palma_mundo := Transform3D.IDENTITY

const DEDOS := ["Index", "Middle", "Ring", "Little"]
var _rel := Transform3D.IDENTITY
var _rel_ok := false
var _rel_n := 0
var _b := {}

func _hueso(sk: Skeleton3D, base: String) -> int:
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if n.begins_with(base + "_") and not n.ends_with("scaleCompensation"):
			return i
	return -1

func _ensure(sk: Skeleton3D) -> bool:
	if not _b.is_empty():
		return true
	_b.mano = _hueso(sk, "Hand_" + lado)
	_b.hombro = _hueso(sk, "Shoulder_" + lado)
	_b.otra = _hueso(sk, "Hand_" + ("R" if lado == "L" else "L"))
	_b.hacha = _hueso(sk, "Tomahawk_Bone")
	for d in DEDOS + ["Thumb"]:
		for s in ["Proximal", "Intermediate", "Distal"]:
			_b[d + s] = _hueso(sk, "%s_%s_%s" % [d, s, lado])
			_b["o" + d + s] = _hueso(sk, "%s_%s_%s" % [d, s, "R" if lado == "L" else "L"])
	return int(_b.mano) >= 0

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or cam == null or peso <= 0.0 or not _ensure(sk):
		return
	var S := sk.global_transform
	var Bi := S.basis.inverse()
	var g := func(n: String) -> Vector3: return sk.get_bone_global_pose(int(_b[n])).origin
	var mano: int = _b.mano
	if modo_arma:
		_modo_arma(sk, S, Bi, mano)
		return
	if palma_a != Vector3.INF and int(_b.hombro) >= 0:
		var w0: Vector3 = sk.get_bone_global_pose(mano).origin
		var nud0: Vector3 = (g.call("MiddleProximal") + g.call("RingProximal")) * 0.5
		var falta: Vector3 = S.affine_inverse() * palma_a - w0.lerp(nud0, 0.8)
		var th0 := sk.get_bone_global_pose(int(_b.hombro))
		sk.set_bone_global_pose(int(_b.hombro), Transform3D(th0.basis, th0.origin + falta * peso))
	elif desplazar != Vector3.ZERO and int(_b.hombro) >= 0:
		var th := sk.get_bone_global_pose(int(_b.hombro))
		sk.set_bone_global_pose(int(_b.hombro), Transform3D(th.basis, th.origin + S.affine_inverse().basis * (cam.global_basis * desplazar) * peso))
	# marco actual de la mano: k = del meñique al índice, f = hacia los dedos
	var marco := func() -> Basis:
		var w: Vector3 = sk.get_bone_global_pose(mano).origin
		var k: Vector3 = (g.call("IndexProximal") - g.call("LittleProximal")).normalized()
		var f: Vector3 = ((g.call("MiddleProximal") + g.call("RingProximal")) * 0.5 - w).normalized()
		f = (f - k * f.dot(k)).normalized()
		return Basis(k, f, k.cross(f))
	var kt := (Bi * (cam.global_basis * eje)).normalized()
	var ft := (Bi * (cam.global_basis * dedos_hacia)).normalized()
	ft = (ft - kt * ft.dot(kt)).normalized()
	var objetivo := Basis(kt, ft, kt.cross(ft))
	var R: Basis = (objetivo * (marco.call() as Basis).inverse()).orthonormalized()
	var gh := sk.get_bone_global_pose(mano)
	var antes := gh.basis.get_rotation_quaternion()
	var nueva := Quaternion(R) * antes
	sk.set_bone_global_pose(mano, Transform3D(Basis(antes.slerp(nueva, peso)).scaled(gh.basis.get_scale()), gh.origin))
	if copiar_dedos > 0:
		for d in DEDOS + ["Thumb"]:
			for sg in ["Proximal", "Intermediate", "Distal"]:
				var b: int = _b[d + sg]
				var o: int = _b["o" + d + sg]
				if b < 0 or o < 0:
					continue
				var q := sk.get_bone_pose_rotation(o)
				if copiar_dedos == 2:
					q = Quaternion(q.x, -q.y, -q.z, q.w)
				elif copiar_dedos == 3:
					q = Quaternion(-q.x, q.y, -q.z, q.w)
				elif copiar_dedos == 4:
					q = Quaternion(-q.x, -q.y, q.z, q.w)
				sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(q, peso))
		# un poco más cerrada que la mano del hacha: los brazos reales tienen la mano más pequeña y si no los
		# dedos quedaban por debajo del mango
		if extra_cierre != Vector3.ZERO:
			var c0 := cierre
			var p0 := pulgar
			cierre = extra_cierre
			pulgar = extra_pulgar
			_doblar(sk, g, mano)
			cierre = c0
			pulgar = p0
	else:
		_doblar(sk, g, mano)
	if como_el_hacha and int(_b.hacha) >= 0:
		# la relación mano-mango se toma una vez (en reposo): en los golpes el hacha gira dentro de la otra mano
		# (se espera unos fotogramas: el primero puede llegar antes que la animación, con el esqueleto en reposo)
		if not _rel_ok:
			_rel = sk.get_bone_global_pose(int(_b.otra)).affine_inverse() * sk.get_bone_global_pose(int(_b.hacha))
			_rel_n += 1
			_rel_ok = _rel_n >= 6
		var rel := _rel
		var Mx := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
		var relm := Transform3D(Mx * rel.basis * Mx, Vector3(-rel.origin.x, rel.origin.y, rel.origin.z))
		var ej := (relm.basis * eje_local).normalized()      # el eje del mango en la mano
		var T := sk.get_bone_global_pose(mano) * relm
		if apuntar:
			var a_sk := (sk.get_bone_global_pose(mano).basis * ej).normalized()
			var R2 := Quaternion(a_sk, (Bi * (cam.global_basis * eje)).normalized())
			var gh2 := sk.get_bone_global_pose(mano)
			sk.set_bone_global_pose(mano, Transform3D(Basis(R2) * gh2.basis, gh2.origin))
			T = sk.get_bone_global_pose(mano) * relm
		# el objeto: +x a lo largo del mango
		var x := (sk.get_bone_global_pose(mano).basis * ej).normalized()
		var y0 := (T.basis * Vector3(0, 0, 1)).normalized()
		y0 = (y0 - x * y0.dot(x)).normalized()
		palma_mundo = S * Transform3D(Basis(x, y0, x.cross(y0)), T.origin)
		palma_mundo.basis = palma_mundo.basis.orthonormalized()
		var w3: Vector3 = sk.get_bone_global_pose(mano).origin
		largo_mano = (S * g.call("MiddleDistal") - S * w3).length() * 1.15
	else:
		_palma(sk, S, g, mano)
	if llevando and is_instance_valid(llevando):
		llevando.global_transform = palma_mundo * llevar_tf

func _doblar(sk: Skeleton3D, g: Callable, mano: int) -> void:
	# los dedos: cada falange gira alrededor de la línea de los nudillos
	var k_eje: Vector3 = (g.call("IndexProximal") - g.call("LittleProximal")).normalized() * giro_eje
	for d in DEDOS:
		var a := [cierre.x, cierre.y, cierre.z]
		for s in 3:
			var b: int = _b[d + ["Proximal", "Intermediate", "Distal"][s]]
			if b < 0:
				continue
			var t := sk.get_bone_global_pose(b)
			sk.set_bone_global_pose(b, Transform3D(Basis(Vector3(k_eje), float(a[s]) * peso) * t.basis, t.origin))
	var f_eje: Vector3 = ((g.call("MiddleProximal") - sk.get_bone_global_pose(mano).origin)).normalized() * giro_eje
	var p := [pulgar.x, pulgar.y, pulgar.z]
	for s in 3:
		var b: int = _b["Thumb" + ["Proximal", "Intermediate", "Distal"][s]]
		if b < 0:
			continue
		var t := sk.get_bone_global_pose(b)
		sk.set_bone_global_pose(b, Transform3D(Basis(f_eje, float(p[s]) * peso) * t.basis, t.origin))

func _palma(sk: Skeleton3D, S: Transform3D, g: Callable, mano: int) -> void:
	var w2: Vector3 = sk.get_bone_global_pose(mano).origin
	var nud: Vector3 = (g.call("MiddleProximal") + g.call("RingProximal")) * 0.5
	var k2: Vector3 = (g.call("IndexProximal") - g.call("LittleProximal")).normalized()
	var f2: Vector3 = (nud - w2).normalized()
	var n2 := k2.cross(f2).normalized()
	palma_mundo = S * Transform3D(Basis(k2, f2, n2), w2.lerp(nud, 0.8))
	palma_mundo.basis = palma_mundo.basis.orthonormalized()
	largo_mano = (S * g.call("MiddleDistal") - S * w2).length() * 1.15

func _modo_arma(sk: Skeleton3D, S: Transform3D, Bi: Basis, mano: int) -> void:
	if int(_b.hacha) < 0:
		return
	if desplazar != Vector3.ZERO and int(_b.hombro) >= 0:
		var th := sk.get_bone_global_pose(int(_b.hombro))
		sk.set_bone_global_pose(int(_b.hombro), Transform3D(th.basis, th.origin + Bi * (cam.global_basis * desplazar) * peso))
	var gh := sk.get_bone_global_pose(mano)
	var gb := sk.get_bone_global_pose(int(_b.hacha))
	var z := gb.basis.z.normalized()
	var x := gb.basis.x.normalized()
	var zt := (Bi * (cam.global_basis * eje)).normalized()
	var xt := (Bi * (cam.global_basis * dedos_hacia)).normalized()
	xt = (xt - zt * xt.dot(zt)).normalized()
	var actual := Basis(x, z.cross(x), z).orthonormalized()
	var quiero := Basis(xt, zt.cross(xt), zt).orthonormalized()
	var R := (quiero * actual.inverse()).orthonormalized()
	var nueva := Basis(Quaternion(R) * gh.basis.get_rotation_quaternion()).scaled(gh.basis.get_scale())
	sk.set_bone_global_pose(mano, Transform3D(Basis(gh.basis.get_rotation_quaternion().slerp(nueva.get_rotation_quaternion(), peso)).scaled(gh.basis.get_scale()), gh.origin))
