class_name ZarekAgarre
extends SkeletonModifier3D
## Mano que agarra de verdad (la derecha en el juego: `lado`): cinemática inversa de dos huesos (hombro → codo → muñeca), orientación de
## la mano (hacia dónde apuntan los dedos y hacia dónde mira la palma) y cierre de los dedos según el tamaño de lo
## que coge. Se aplica encima de la animación con `peso` (0 = solo animación, 1 = solo agarre).
## Es la misma cuenta que `brazo()` de tools/objaverse/brazos_fp.py, pero en el juego y cada fotograma.

var lado := "l"                        # "l" o "r"
var peso := 0.0
var palma_punto := Vector3.ZERO        # centro de la palma, en el mundo
var dedos_dir := Vector3.FORWARD       # hacia dónde apuntan los dedos (mundo)
var palma_dir := Vector3.DOWN          # hacia dónde mira la palma (mundo)
var codo_dir := Vector3(-1, -1, 0)     # hacia dónde sale el codo (mundo)
var curl := Vector3(0.15, 0.2, 0.15)   # cierre de los dedos (base, medio, punta), radianes
var pulgar := Vector3(0.1, 0.1, 0.1)
## lo que lleva en la mano: se mueve con la mano tal como quedó al agarrarlo (offset respecto a la mano)
var llevando: Node3D
var _offset := Transform3D.IDENTITY
var mano_mundo := Transform3D.IDENTITY   # la mano tal como queda al final (mundo)

func llevar(n: Node3D) -> void:
	llevando = n
	if n:
		_offset = mano_mundo.affine_inverse() * n.global_transform

const BRAZO0 := ["def_arm_upper_%s", "def_arm_lower_%s", "def_forearm_upper_%s", "def_forearm_lower_%s", "def_hand_%s"]
var BRAZO: Array = []
const DEDOS := ["index", "middle", "ring", "pinky"]
var _i := {}
var _dedos: Array = []   # [índice del hueso, segmento 0..2]
var _pulgar: Array = []

func _ensure() -> bool:
	if not _i.is_empty():
		return true
	var sk := get_skeleton()
	if sk == null:
		return false
	BRAZO = BRAZO0.map(func(x): return x % lado)
	for n in BRAZO:
		_i[n] = sk.find_bone(n)
		if int(_i[n]) < 0:
			_i.clear()
			return false
	for n in ["middle", "ring", "index", "pinky"]:
		_i[n] = sk.find_bone("def_f_%s_03_%s" % [n, lado])
	for d in DEDOS:
		for s in 3:
			var b := sk.find_bone("def_f_%s_0%d_%s" % [d, 3 - s, lado])
			if b >= 0:
				_dedos.append([b, s])
	for s in 3:
		var b := sk.find_bone("def_f_thumb_0%d_%s" % [3 - s, lado])
		if b >= 0:
			_pulgar.append([b, s])
	return true

func _process_modification_with_delta(_delta: float) -> void:
	if peso <= 0.001 or not _ensure():
		return
	var sk := get_skeleton()
	# la pose animada de cada hueso que vamos a tocar (para mezclar al final)
	var tocados: Array = BRAZO.map(func(n): return int(_i[n]))
	for d in _dedos:
		tocados.append(int(d[0]))
	for d in _pulgar:
		tocados.append(int(d[0]))
	var antes := {}
	for b in tocados:
		antes[b] = sk.get_bone_pose_rotation(b)
	# al espacio del esqueleto (va escalado: las direcciones se normalizan)
	var S := sk.global_transform
	var Si := S.affine_inverse()
	var Bi := S.basis.inverse()
	var f2 := (Bi * dedos_dir).normalized()
	var n2 := (Bi * palma_dir).normalized()
	n2 = (n2 - f2 * n2.dot(f2)).normalized()
	var k2 := n2.cross(f2).normalized()
	if lado == "r":
		k2 = -k2
	var c := Si * palma_punto
	var pole := (Bi * codo_dir).normalized()
	var ib := func(n: String) -> int: return int(_i[n])
	var g := func(b: int) -> Transform3D: return sk.get_bone_global_pose(b)
	# la muñeca: detrás del centro de la palma (la palma está a ~9 cm de la muñeca, en la dirección de los dedos)
	var largo_palma: float = (g.call(int(_i.middle)).origin - g.call(int(_i[BRAZO[4]])).origin).length() * 0.75
	var W := c - f2 * largo_palma - n2 * largo_palma * 0.25
	# dos huesos
	var hom: Vector3 = g.call(int(_i[BRAZO[0]])).origin
	var e0: Vector3 = g.call(int(_i[BRAZO[2]])).origin
	var w0: Vector3 = g.call(int(_i[BRAZO[4]])).origin
	var L1 := (e0 - hom).length()
	var L2 := (w0 - e0).length()
	var d := W - hom
	var D := minf(d.length(), (L1 + L2) * 0.995)
	var dn := d.normalized()
	var x := (L1 * L1 - L2 * L2 + D * D) / (2.0 * D)
	var h := sqrt(maxf(L1 * L1 - x * x, 0.0))
	var pl := (pole - dn * pole.dot(dn)).normalized()
	var E := hom + dn * x + pl * h
	var Wr := hom + dn * D
	_alinear(sk, int(_i[BRAZO[0]]), e0 - hom, E - hom)
	var e1: Vector3 = g.call(int(_i[BRAZO[2]])).origin
	var w1: Vector3 = g.call(int(_i[BRAZO[4]])).origin
	_alinear(sk, int(_i[BRAZO[2]]), w1 - e1, Wr - e1)
	# la mano: marco actual (dedos, nudillos, palma) → el que queremos
	var hb: int = int(_i[BRAZO[4]])
	var marco := func() -> Basis:
		var w: Vector3 = g.call(hb).origin
		var f: Vector3 = ((g.call(int(_i.middle)).origin + g.call(int(_i.ring)).origin) * 0.5 - w).normalized()
		var k: Vector3 = (g.call(int(_i.index)).origin - g.call(int(_i.pinky)).origin).normalized()
		var n := f.cross(k).normalized()
		k = n.cross(f).normalized()
		if lado == "r":
			n = -n   # en la mano derecha la palma mira al otro lado (la base queda zurda, igual que Md)
		return Basis(f, k, n)
	var Md := Basis(f2, k2, n2)
	var R: Basis = Md * (marco.call() as Basis).inverse()
	# media vuelta del giro se la lleva el antebrazo (si no, la muñeca se retuerce como un caramelo)
	var eje := (Wr - e1).normalized()
	var q := R.get_rotation_quaternion()
	var giro := 2.0 * atan2(Vector3(q.x, q.y, q.z).dot(eje), q.w)
	var fl: int = int(_i[BRAZO[3]])
	var gfl: Transform3D = g.call(fl)
	sk.set_bone_global_pose(fl, Transform3D(Basis(Quaternion(eje, giro * 0.5)) * gfl.basis, gfl.origin))
	R = Md * (marco.call() as Basis).inverse()
	var gh: Transform3D = g.call(hb)
	sk.set_bone_global_pose(hb, Transform3D(R.orthonormalized() * gh.basis, gh.origin))
	# dedos
	for dd in _dedos:
		var b: int = dd[0]
		var a: float = [curl.x, curl.y, curl.z][dd[1]]
		sk.set_bone_pose_rotation(b, sk.get_bone_rest(b).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, a))
	for dd in _pulgar:
		var b: int = dd[0]
		var a: float = [pulgar.x, pulgar.y, pulgar.z][dd[1]]
		sk.set_bone_pose_rotation(b, sk.get_bone_rest(b).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, a))
	# mezcla con la animación
	if peso < 0.999:
		for b in tocados:
			sk.set_bone_pose_rotation(b, (antes[b] as Quaternion).slerp(sk.get_bone_pose_rotation(b), peso))
	mano_mundo = S * sk.get_bone_global_pose(hb)
	if llevando and is_instance_valid(llevando):
		llevando.global_transform = mano_mundo * _offset

## Gira el hueso b (y con él sus hijos) alrededor de su cabeza para que el vector `desde` pase a apuntar a `hacia`.
func _alinear(sk: Skeleton3D, b: int, desde: Vector3, hacia: Vector3) -> void:
	if desde.length() < 1e-6 or hacia.length() < 1e-6:
		return
	var q := Quaternion(desde.normalized(), hacia.normalized())
	var gt := sk.get_bone_global_pose(b)
	sk.set_bone_global_pose(b, Transform3D(Basis(q) * gt.basis, gt.origin))
