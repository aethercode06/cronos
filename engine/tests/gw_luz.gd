extends Node3D
## Prueba: casa de Greywood con un material gris y una linterna, sin nada más (¿llega la luz a todo?).
func _ready() -> void:
	var casa: Node3D = load("res://greywood/modelos/casa.glb").instantiate()
	add_child(casa)
	var gris := StandardMaterial3D.new()
	gris.albedo_color = Color(0.7, 0.7, 0.7)
	gris.cull_mode = BaseMaterial3D.CULL_DISABLED
	var n := 0
	for mi in casa.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = gris
		n += 1
		if OS.get_environment("AABB") == "1":
			print(mi.name, " ", (mi as MeshInstance3D).get_aabb())
	var cam := Camera3D.new()
	cam.fov = 72
	add_child(cam)
	cam.global_position = Vector3(0.8, 2.4, 7.6)
	cam.rotation = Vector3(0.08, 0.15, 0)
	var l := SpotLight3D.new()
	l.light_energy = 5
	l.spot_range = 28
	l.spot_angle = 26
	l.shadow_enabled = OS.get_environment("SOMBRA") == "1"
	cam.add_child(l)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.05, 0.05, 0.08)
	we.environment = e
	add_child(we)
	print("mallas ", n)
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("/tmp/gw/luz_prueba.jpg", 0.9)
	get_tree().quit()
