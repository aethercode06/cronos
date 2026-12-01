extends Node3D
## Fotos de las armas en la mano tal como van en el juego (reposo, amago y golpe), con la mano de la linterna.
func _ready() -> void:
	var cam := Camera3D.new()
	cam.fov = 75
	add_child(cam)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.22, 0.2, 0.2)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.5, 0.45)
	add_child(env)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-40, 30, 0)
	add_child(sol)
	var fn := Node3D.new()
	cam.add_child(fn)
	fn.position = Vector3(0.2, -0.18, -0.45)
	var mano: Node3D = load("res://zarek/modelos/sofia_mano.glb").instantiate()
	mano.rotation = Vector3(-0.08, 2.95, 0.45)
	fn.add_child(mano)
	var df := ZarekDefensa.new()
	add_child(df)
	var base: Vector3 = df._mano_base
	var poses := [[base, ZarekDefensa.POSE_REPOSO], [base + ZarekDefensa.POSE_AMAGO[0], ZarekDefensa.POSE_AMAGO[1]], [base + ZarekDefensa.POSE_GOLPE[0], ZarekDefensa.POSE_GOLPE[1]]]
	var n := 0
	var extra := OS.get_environment("POSES")
	if extra != "":
		poses = []
		for v in extra.split(";", false):
			var q := v.split(",")
			poses.append([base + Vector3(float(q[0]), float(q[1]), float(q[2])), Vector3(float(q[3]), float(q[4]), float(q[5]))])
	for t in (["atizador"] if extra != "" else ZarekDefensa.ARMAS.keys()):
		var a := df.mano_con_arma(t)
		cam.add_child(a)
		for k in poses.size():
			a.position = poses[k][0]
			a.rotation = poses[k][1]
			a.scale = Vector3(-1, 1, 1)
			for f in 3:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/arma_%s_%d.png" % [t, k])
			print("POSE ", k, " ", poses[k])
			n += 1
		a.queue_free()
	print("ARMAS FOTOS ", n)
	get_tree().quit()
