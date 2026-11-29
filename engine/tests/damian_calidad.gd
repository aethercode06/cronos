extends Node3D
## Damián de cerca con luz de linterna: varias poses, y la misma vista movida 3 mm para ver si algo parpadea.
## SIN_ARREGLO=1 no corrige los materiales (para comparar).
func _ready() -> void:
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.04, 0.04, 0.05)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.12, 0.12, 0.14)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var e: Node3D = load("res://zarek/modelos/damian.glb").instantiate()
	add_child(e)
	if OS.get_environment("SIN_ARREGLO") == "":
		ZarekMateriales.arreglar(e)
	var ap: AnimationPlayer = e.find_children("*", "AnimationPlayer", true, false)[0]
	var cam := Camera3D.new(); add_child(cam)
	var foco := SpotLight3D.new(); foco.light_color = Color(1.0, 0.9, 0.75); foco.light_energy = 6.0; foco.spot_range = 12.0; foco.spot_angle = 22.0; foco.shadow_enabled = true
	cam.add_child(foco)
	var dir := OS.get_environment("SALIDA") if OS.get_environment("SALIDA") != "" else "/tmp/dcal"
	DirAccess.make_dir_recursive_absolute(dir)
	var tomas := [["cuerpo", "hacha_caminar", 0.3, Vector3(0.6, 1.3, 2.6), Vector3(0, 1.0, 0)], ["cara", "hacha_caminar", 0.6, Vector3(0.2, 1.75, 0.9), Vector3(0, 1.65, 0)], ["ataque", ap.get_animation_list()[0], 0.5, Vector3(-1.0, 1.4, 2.2), Vector3(0, 1.0, 0)]]
	for t in tomas:
		ap.play(t[1])
		ap.seek(t[2], true)
		ap.pause()
		await RenderingServer.frame_post_draw
		var sk: Skeleton3D = e.find_children("*", "Skeleton3D", true, false)[0]
		var hb := -1
		for nb in ["head", "Head", "mixamorig:Head", "cabeza"]:
			hb = sk.find_bone(nb)
			if hb >= 0:
				break
		var cabeza: Vector3 = (sk.global_transform * sk.get_bone_global_pose(hb)).origin if hb >= 0 else Vector3(0, 1.7, 0)
		var pies := sk.global_position
		var alto := maxf(cabeza.y - pies.y, 0.5) + 0.15
		var objetivo: Vector3 = pies + (t[4] as Vector3) * (alto / 1.85)
		objetivo.x = cabeza.x; objetivo.z = cabeza.z
		cam.position = objetivo + ((t[3] as Vector3) - (t[4] as Vector3)) * (alto / 1.85)
		cam.look_at(objetivo)
		for f in 6:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, t[0]])
		cam.position += cam.global_transform.basis.x * 0.003
		for f in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_b.png" % [dir, t[0]])
	print("DCAL OK ", ap.get_animation_list())
	get_tree().quit()
