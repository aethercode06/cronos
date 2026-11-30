extends Node
## ¿La linterna (y la mano) siguen a la cámara? Gira la vista como el probador y mide el ángulo que queda.
func _ready() -> void:
	var g: ZarekJuego = load("res://zarek/zarek.tscn").instantiate()
	g.set_meta("diag", true)
	add_child(g)
	while g.mansion == null or not g.mansion.nav_ready or g.player == null:
		await get_tree().process_frame
	g._jugar(1)
	while g.state == "intro":
		g._saltar_intro = true
		await get_tree().physics_frame
	for k in 8:
		g.player.set_look(k * PI * 0.5, -0.1)
		for f in 53:
			await get_tree().physics_frame
		var cq: Quaternion = g.player.camera.global_transform.basis.get_rotation_quaternion()
		var fq: Quaternion = g.flash_node.global_transform.basis.get_rotation_quaternion()
		print("LAG giro %d: ángulo %.1f° estado %s cam %s" % [k, rad_to_deg(cq.angle_to(fq)), g.state, g.player.camera.global_rotation])
	get_tree().quit()
