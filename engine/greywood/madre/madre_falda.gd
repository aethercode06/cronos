class_name GwMadreFalda
extends SkeletonModifier3D
## La falda va calculada dentro de cada animación. Al pasar de una a otra muy distinta (de gatas por la escalera a gatas por el
## suelo, de tumbada a de pie), mezclar los giros de sus 60 huesos la retuerce: aquí se mezcla hacia dónde cae cada tramo.
const CADENAS := 12
const TRAMOS := 5
var anim: AnimationPlayer
var _b: Array[PackedInt32Array] = []
var _cadera := -1
var _desde: Array[Basis] = []
var _ultimo: Array[Basis] = []
var _t := 1.0
var _dura := 0.3
var _pistas := {}

func empieza(dura: float) -> void:
	var sk := get_skeleton()
	if sk == null or not _ensure(sk):
		return
	if _t < 1.0 and _ultimo.size() == CADENAS * TRAMOS:
		_desde = _ultimo.duplicate()
	else:
		_desde.clear()
		var h := sk.get_bone_global_pose(_cadera).basis.orthonormalized().inverse()
		for c in _b:
			for i in c:
				_desde.append((h * sk.get_bone_global_pose(i).basis).orthonormalized())
	_dura = maxf(dura, 0.01)
	_t = 0.0

func _ensure(sk: Skeleton3D) -> bool:
	if _cadera >= 0:
		return true
	_cadera = sk.find_bone("mixamorig:Hips")
	if _cadera < 0:
		_cadera = sk.find_bone("mixamorig_Hips")
	for c in CADENAS:
		var l := PackedInt32Array()
		for k in TRAMOS:
			l.append(sk.find_bone("falda_%d_%d" % [c, k + 1]))
		_b.append(l)
	return _cadera >= 0 and _b[0][0] >= 0

func _pista(sk: Skeleton3D, n: String) -> Dictionary:
	if not _pistas.has(n):
		var a := anim.get_animation(n)
		var d := {}
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				var h := str(a.track_get_path(t).get_concatenated_subnames())
				if h.begins_with("falda_"):
					d[sk.find_bone(h)] = t
		_pistas[n] = d
	return _pistas[n]

func _process_modification_with_delta(delta: float) -> void:
	if _t >= 1.0 or anim == null or anim.current_animation == "":
		return
	var sk := get_skeleton()
	_t = minf(1.0, _t + delta / _dura)
	var k := smoothstep(0.0, 1.0, _t)
	var a := anim.get_animation(anim.current_animation)
	var pos := anim.current_animation_position
	var pistas := _pista(sk, anim.current_animation)
	var cad := sk.get_bone_global_pose(_cadera).basis.orthonormalized()
	_ultimo.clear()
	var n := 0
	for c in _b:
		var p1 := Basis.IDENTITY      # cómo la lleva la animación nueva, vista desde la cadera
		var p := cad                  # cómo queda
		for i in c:
			var q: Quaternion = a.rotation_track_interpolate(pistas[i], pos) if pistas.has(i) else sk.get_bone_pose_rotation(i)
			p1 = p1 * Basis(q)
			var d := _desde[n]
			var y := d.y.lerp(p1.y, k)
			if y.length() < 0.15:
				y += d.z * 0.3
			y = y.normalized()
			var z := d.z.lerp(p1.z, k)
			z -= y * z.dot(y)
			if z.length() < 0.05:
				z = p1.x.cross(y)
			z = z.normalized()
			var m := Basis(y.cross(z), y, z)
			_ultimo.append(m)
			var g := cad * m
			sk.set_bone_pose_rotation(i, (p.inverse() * g).get_rotation_quaternion())
			p = g
			n += 1
