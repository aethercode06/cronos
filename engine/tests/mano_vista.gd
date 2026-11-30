extends Node3D
## Foto de la mano de Sofía tal como va en el juego (misma posición respecto a la cámara) y de lado.
func _ready() -> void:
	var cam := Camera3D.new()
	cam.fov = 75
	add_child(cam)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.25, 0.25, 0.3)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.5)
	add_child(env)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-40, 30, 0)
	add_child(sol)
	var fn := Node3D.new()
	add_child(fn)
	fn.position = Vector3(0.17, -0.19, -0.48)
	var mano: Node3D = load("res://zarek/modelos/sofia_mano.glb").instantiate()
	mano.rotation = Vector3(-0.5, PI - 0.1, 0.3)
	fn.add_child(mano)
	await get_tree().process_frame
	var aabb := AABB()
	for g in mano.find_children("*", "VisualInstance3D", true, false):
		var b: AABB = (g as VisualInstance3D).global_transform * (g as VisualInstance3D).get_aabb()
		aabb = b if aabb.size == Vector3.ZERO else aabb.merge(b)
		print("MANO pieza ", g.name, " ", b)
	print("MANO caja ", aabb)
	# variantes: MANO="px,py,pz,rx,ry,rz;..." → /tmp/mano_v<n>.png
	var n := 0
	for v in OS.get_environment("MANO").split(";", false):
		var q := v.split(",")
		fn.position = Vector3(float(q[0]), float(q[1]), float(q[2]))
		mano.rotation = Vector3(float(q[3]), float(q[4]), float(q[5]))
		for f in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/mano_v%d.png" % n)
		n += 1
	fn.position = Vector3(0.17, -0.19, -0.48)
	mano.rotation = Vector3(-0.5, PI - 0.1, 0.3)
	for f in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/mano_juego.png")
	cam.position = aabb.get_center() + Vector3(1.2, 0.3, 0.6)
	cam.look_at(aabb.get_center())
	for f in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/mano_lado.png")
	get_tree().quit()
