extends Node3D
## Fotos de los brazos con esqueleto tal como se ven en el juego: cada animación en varios instantes.
## BRAZOS="r_anim,l_anim,arma;…" (arma = atizador/cuchillo/… o vacío) → /tmp/brazos_<n>_<k>.png
func _ready() -> void:
	var cam := Camera3D.new()
	cam.fov = 72
	add_child(cam)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.16, 0.15, 0.15)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.45, 0.42, 0.4)
	add_child(env)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-35, 25, 0)
	add_child(sol)
	var fn := Node3D.new()
	cam.add_child(fn)
	fn.position = ZarekBrazos.LENTE
	var br := ZarekBrazos.crear(self, fn)
	var df := ZarekDefensa.new()
	add_child(df)
	await get_tree().process_frame
	var sk := br.skel
	for nb in ["root", "def_arm_upper_r", "def_hand_r", "def_hand_l", "arma"]:
		var i := sk.find_bone(nb)
		if i >= 0:
			print("HUESO ", nb, " ", (sk.global_transform * sk.get_bone_global_pose(i)).origin, " cam ", cam.global_position)
	for mi in br.raiz.find_children("*", "MeshInstance3D", true, false):
		print("MALLA ", mi.name, " ", (mi as Node3D).global_position, " visible ", (mi as Node3D).is_visible_in_tree(), " skin ", (mi as MeshInstance3D).skin != null)
	var casos := OS.get_environment("BRAZOS").split(";", false)
	if casos.is_empty():
		casos = PackedStringArray(["fuera,reposo,", "arma_andar,andar,cuchillo", "golpe,reposo,atizador", "golpe2,reposo,martillo", "barra,barra,palanca", "barra_golpe,barra_golpe,palanca", "escopeta,escopeta,escopeta", "escopeta_disparo,escopeta_disparo,escopeta", "forcejeo,forcejeo,"])
	for n in casos.size():
		var c := casos[n].split(",")
		var dos := ZarekBrazos.DOS_MANOS.has(c[2])
		br.poner_arma(c[2], (df._modelo_arma(c[2]) if dos else df._orientado(df._modelo_arma(c[2]), Vector3.UP)) if c[2] != "" else null)
		br._pecho = 1.0 if dos or c[0] == "forcejeo" else 0.0
		br.skel.set_bone_pose_scale(br._hueso_linterna, Vector3.ONE * (0.001 if br._pecho > 0.5 else 1.0))
		fn.position = br.lente()
		br.raiz.position = -br.lente()
		for k in int(OS.get_environment("NK") if OS.get_environment("NK") != "" else "4"):
			for ap_n in [[br.ap_r, c[0]], [br.ap_l, c[1]]]:
				var ap: AnimationPlayer = ap_n[0]
				ap.play(ap_n[1])
				ap.seek(ap.current_animation_length * k / 3.0 * 0.999, true)
			for f in 3:
				await RenderingServer.frame_post_draw
			if k == 0 and br._arma_nodo:
				var mis := br._arma_nodo.find_children("*", "MeshInstance3D", true, false)
				print("ARMA ", br._arma_nodo.global_position, " mallas ", mis.size(), " ", (mis[0] as MeshInstance3D).global_position if mis.size() > 0 else Vector3.ZERO, " visible ", br._arma_nodo.is_visible_in_tree(), " escala ", (mis[0] as Node3D).global_transform.basis.get_scale() if mis.size() > 0 else Vector3.ZERO)
			if k == 0:
				for nb in ["def_hand_r", "def_hand_l"]:
					var ib := br.skel.find_bone(nb)
					print("TRAS ", c[0], "/", c[1], " ", nb, " ", (br.skel.global_transform * br.skel.get_bone_global_pose(ib)).origin, " anim ", br.ap_r.current_animation, " pistas ", br.ap_r.get_animation(br.ap_r.current_animation).get_track_count() if br.ap_r.current_animation != "" else -1, " ", "")
			get_viewport().get_texture().get_image().save_png("/tmp/brazos_%d_%d.png" % [n, k])
		print("BRAZOS ", casos[n])
	get_tree().quit()
