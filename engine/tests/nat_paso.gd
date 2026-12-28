extends Node
## A qué velocidad pisa de verdad cada andar: la del pie que está en el suelo. Compara con PASO.
func _ready() -> void:
	for q: Array in [[GwDamianModelo.new(), GwDamianModelo.PASO, 1.0], [GwMadreModelo.new(), GwMadreModelo.PASO, 1.0]]:
		add_child(q[0])
		await get_tree().process_frame
		var sk: Skeleton3D = q[0].esqueleto
		var an: AnimationPlayer = q[0].anim
		q[0].process_mode = Node.PROCESS_MODE_DISABLED
		for a: String in q[1]:
			if not an.has_animation(a):
				continue
			an.play(a, 0.0)
			var L := an.get_animation(a).length
			var n := int(L * 60)
			var ps := []
			for i in n + 1:
				an.seek(minf(L * i / n, L - 0.0005), true)
				var f := []
				for l in ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
					var b := sk.find_bone("mixamorig:" + l)
					if b < 0: b = sk.find_bone("mixamorig_" + l)
					f.append(sk.global_transform * sk.get_bone_global_pose(b).origin)
				ps.append(f)
			var dt := L / n
			var mejor := 9.0
			var mv := 0.0
			for vi in range(4, 420, 2):
				var v := vi * 0.01
				var s := 0.0
				for i in n:
					var m := 9.0
					for j in 4:
						var d: Vector3 = (ps[i + 1][j] - ps[i][j]) / dt
						for sg in [1.0]:
							m = minf(m, Vector2(d.x, d.z + v).length())
					s += m
				s /= n
				if s < mejor:
					mejor = s
					mv = v
				for sg2 in [-1.0]:
					var s2 := 0.0
					for i in n:
						var m := 9.0
						for j in 4:
							var d: Vector3 = (ps[i + 1][j] - ps[i][j]) / dt
							m = minf(m, Vector2(d.x, d.z - v).length())
						s2 += m
					s2 /= n
					if s2 < mejor:
						mejor = s2
						mv = -v
			var fase := -1.0
			for i in n:
				var a0: float = ps[i][0].z - ps[i][1].z
				var a1: float = ps[i + 1][0].z - ps[i + 1][1].z
				if a0 <= 0.0 and a1 > 0.0 or a0 >= 0.0 and a1 < 0.0:
					var vi: float = absf(ps[i + 1][0].z - ps[i][0].z)
					var vd: float = absf(ps[i + 1][1].z - ps[i][1].z)
					print("   cruce %s a %.2f: z i-d %s · alto i %.2f d %.2f · v i %.2f d %.2f" % [a, L * i / n, "sube" if a1 > a0 else "baja", ps[i][0].y, ps[i][1].y, vi / dt, vd / dt])
			print("PASO %s: puesto %.2f, pisa a %.2f (patina %.0f cm/s) · dura %.2f" % [a, q[1][a], mv, mejor * 100, L])
	get_tree().quit()
