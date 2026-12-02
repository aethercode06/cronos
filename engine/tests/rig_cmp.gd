extends Node
func _ready() -> void:
	for ruta in ["res://zarek/modelos/brazos_reales.glb", "res://zarek/objetos/agarres_ref/g_cuchillo_anim.glb", "res://zarek/objetos/agarres_ref/e_anim_bumstrum2.glb"]:
		var m: Node3D = (load(ruta) as PackedScene).instantiate()
		var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
		var s := ""
		for nm in ["R_wrist", "R_point1", "R_point2", "R_thumb1", "R_thumb2", "R_middle1"]:
			for i in sk.get_bone_count():
				if sk.get_bone_name(i).begins_with(nm + "_") or sk.get_bone_name(i) == nm:
					var r := sk.get_bone_rest(i)
					var q := r.basis.orthonormalized().get_rotation_quaternion()
					s += "%s q(%.2f,%.2f,%.2f,%.2f) o%s | " % [nm, q.x, q.y, q.z, q.w, str(r.origin.snapped(Vector3.ONE * 0.01))]
					break
		print("RIG ", ruta.get_file(), " ", s)
		m.free()
	get_tree().quit()
