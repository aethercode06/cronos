class_name ZarekOcultaBrazo
extends SkeletonModifier3D
## Esconde un brazo (lo encoge desde el hombro) cuando no lleva nada: después de la animación, cada fotograma.
var lado := "R"
var oculto := false
var cam: Node3D
var desplazar := Vector3.ZERO   # mueve el brazo entero desde el hombro (en la cámara), sin cambiar su forma
var _b := -1

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _b < 0:
		for i in sk.get_bone_count():
			var n := sk.get_bone_name(i)
			if n.begins_with("Shoulder_" + lado) and not n.ends_with("scaleCompensation"):
				_b = i
		if _b < 0:
			return
	sk.set_bone_pose_scale(_b, Vector3.ONE * (0.0001 if oculto else 1.0))
	if cam and desplazar != Vector3.ZERO:
		var t := sk.get_bone_global_pose(_b)
		sk.set_bone_global_pose(_b, Transform3D(t.basis, t.origin + sk.global_transform.affine_inverse().basis * (cam.global_basis * desplazar)))
