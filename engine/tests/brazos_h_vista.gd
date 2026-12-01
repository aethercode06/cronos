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
		if t != "" and t != "hacha":
			mod = df._modelo_arma(t)
		br.poner_arma(t, mod)
		var an: String = br.ANIM.get(c[1], c[1])
		br.ap.play(an)
		br.ap.seek(br.ap.current_animation_length * float(c[2]), true)
		br.ap.speed_scale = 0.0
		br._una_vez = an if c[1].begins_with("golpe") else ""
		for f in 4:
			br.tick(0.016)
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/bh_%d.png" % n)
		if br.reales_skel:
			var G: Skeleton3D = br.skel
			var D: Skeleton3D = br.reales_skel
			var ci := cam.global_transform.affine_inverse()
			for par in [["Hand_R", "R_wrist"], ["Middle_Proximal_R", "R_middle1"], ["Index_Proximal_R", "R_point1"], ["Index_Intermediate_R", "R_point2"], ["Index_Distal_R", "R_point3"], ["Little_Proximal_R", "R_pink1"], ["Thumb_Proximal_R", "R_thumb1"], ["Thumb_Distal_R", "R_thumb3"]]:
				var a := G.global_transform * G.get_bone_global_pose(br.retarget._buscar(G, par[0])).origin
				var b := D.global_transform * D.get_bone_global_pose(br.retarget._buscar(D, par[1])).origin
				print("PAR ", par, " guia ", ci * a, " real ", ci * b)
		var ih := br.skel.find_bone(br._hueso("Hand_R"))
		var ish := br.skel.find_bone(br._hueso("Shoulder_R"))
		var _ih: int = br.skel.find_bone(br._hueso("Hand_L"))
		var _ip: int = br.skel.find_bone(br._hueso("pec"))
		print("MANO_L ", cam.global_transform.affine_inverse() * (br.skel.global_transform * br.skel.get_bone_global_pose(_ih)).origin, " pec ", cam.global_transform.affine_inverse() * (br.skel.global_transform * br.skel.get_bone_global_pose(_ip)).origin, " izq ", br.ap_izq.is_playing(), " ", br.ap_izq.current_animation, " cam_esc ", cam.global_transform.basis.get_scale())
		print("FOTO ", casos[n], " lente ", br.lente(), " mano_r ", cam.global_transform.affine_inverse() * (br.skel.global_transform * br.skel.get_bone_global_pose(ih)).origin, " esc_hombro ", br.skel.get_bone_pose_scale(ish), " anim ", br.ap.current_animation, " vis_hacha ", br._hacha.visible, " arma ", br._arma_nodo.global_position if br._arma_nodo else Vector3.ZERO)
	get_tree().quit()
