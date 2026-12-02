extends Node3D
## Fotos de los brazos de animador (ZarekBrazosH) con la cámara del juego. CASOS="arma,anim,t;…" (anim: reposo,
## andar, correr, golpe, golpe2; t de 0 a 1) → /tmp/bh_<n>.png
class Jugador:
	extends Node3D
	var camera: Camera3D
	var moving := 0.0
	var running := false

var player: Jugador

func _ready() -> void:
	player = Jugador.new()
	add_child(player)
	var cam := Camera3D.new()
	cam.fov = 82
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.near = 0.02
	player.add_child(cam)
	player.camera = cam
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.13, 0.12, 0.12)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.35, 0.32, 0.3)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var lm0 := DirectionalLight3D.new()
	lm0.light_energy = 1.0
	lm0.light_color = Color(1.0, 0.86, 0.7)
	lm0.rotation = Vector3(deg_to_rad(-55), deg_to_rad(-15), 0)
	cam.add_child(lm0)
	var br := ZarekBrazosH.crear(self, null)
	var df := ZarekDefensa.new()
	add_child(df)
	var casos := OS.get_environment("CASOS").split(";", false)
	if casos.is_empty():
		casos = PackedStringArray([",reposo,0", "hacha,reposo,0", "cuchillo,reposo,0", "martillo,reposo,0", "atizador,reposo,0", "palanca,reposo,0", "hacha,golpe,0.35"])
	for n in casos.size():
		var c := casos[n].split(",")
		var t := c[0]
		var mod: Node3D = null
		if t != "":
			mod = df._modelo_arma(t)
		br.poner_arma(t, mod)
		var an: String = br.ANIM.get(c[1], c[1])
		br.ap.play(an)
		br.ap.seek(br.ap.current_animation_length * float(c[2]), true)
		br.ap.speed_scale = 0.0
		br._una_vez = an if c[1].begins_with("golpe") else ""
		for f in 4:
			br.tick(0.016)
			if DisplayServer.get_name() == "headless":
				await get_tree().process_frame
			else:
				await RenderingServer.frame_post_draw
		if DisplayServer.get_name() != "headless":
			get_viewport().get_texture().get_image().save_png("/tmp/bh_%d.png" % n)
		if br.retarget:
			for L in ["L", "R"]:
				if not (br.retarget.medida[L] as Dictionary).is_empty():
					print("AGARRE ", casos[n], " ", L, " ", JSON.stringify(br.retarget.medida[L]))
			if br._mango_l:
				var ci: Transform3D = player.camera.global_transform.affine_inverse()
				var tl: Transform3D = br.linterna.global_transform
				var _ih: int = br.skel.find_bone(br._hueso("Hand_L"))
				var _iu: int = br.skel.find_bone(br._hueso("UpperArm_L"))
				print("MANO_L ", ci * (br.skel.global_transform * br.skel.get_bone_global_pose(_ih)).origin, " hombro ", ci * (br.skel.global_transform * br.skel.get_bone_global_pose(_iu)).origin, " raiz ", br.raiz.position, " ", br.ap_izq.current_animation, " ", br.ap_izq.current_animation_position)
				print("CAMARA fov ", player.camera.fov, " keep ", player.camera.keep_aspect, " raiz_rel ", player.camera.global_transform.affine_inverse() * br.raiz.global_transform, " skel_rel ", player.camera.global_transform.affine_inverse() * br.skel.global_transform, " reales ", player.camera.global_transform.affine_inverse() * br.reales_modelo.global_transform)
				print("LINTERNA cola ", ci * (tl * Vector3(br._mango_l.x0, 0, 0)), " cristal ", ci * (tl * br._mango_l.lente))
		print("FOTO ", casos[n])
	get_tree().quit()
