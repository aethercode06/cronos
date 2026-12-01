extends Node
## Depurar dónde quedan los brazos dentro del juego.
func _ready() -> void:
	var g = load("res://zarek/zarek.tscn").instantiate()
	g.set_meta("bot", true)
	add_child(g)
	while g.mansion == null or not g.mansion.nav_ready or g.player == null:
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		RenderingServer.render_loop_enabled = false
	g._jugar(1)
	while g.state == "intro":
		g._saltar_intro = true
		await get_tree().physics_frame
	for i in 120:
		await get_tree().physics_frame
	var b = g.brazos
	print("DBG brazos ", b != null)
	if b:
		var cam: Camera3D = g.player.camera
		var inv := cam.global_transform.affine_inverse()
		print("DBG raiz vis ", b.raiz.is_visible_in_tree(), " raiz cam ", inv * b.raiz.global_position, " fn cam ", inv * g.flash_node.global_position, " estado ", g.state, " hidden ", g.hidden_in)
		for nb in ["def_hand_l", "def_hand_r", "linterna_2"]:
			var ib: int = b.skel.find_bone(nb)
			print("DBG ", nb, " ", inv * (b.skel.global_transform * b.skel.get_bone_global_pose(ib)).origin)
		for mi in b.raiz.find_children("*", "MeshInstance3D", true, false):
			print("DBG malla0 ", mi.name, " rango ", (mi as GeometryInstance3D).visibility_range_end, " transp ", (mi as GeometryInstance3D).transparency, " mat ", (mi as MeshInstance3D).get_active_material(0))
		print("DBG anim ", b.ap_l.current_animation, " / ", b.ap_r.current_animation, " pecho ", b._pecho, " capas ", cam.cull_mask & (1 << 19))
	if DisplayServer.get_name() != "headless":
		RenderingServer.render_loop_enabled = true
		print("DBG foto pegada ", b.pegada, " recoge ", b._recoge, " vis ", b.raiz.is_visible_in_tree(), " escala ", b.raiz.scale)
		for f in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("/tmp/dbg_juego.jpg", 0.9)
		RenderingServer.render_loop_enabled = false
		g.defensa.arma = OS.get_environment("ARMA") if OS.get_environment("ARMA") != "" else "palanca"
		g.defensa.usos = 5
		for f in 40:
			await get_tree().physics_frame
		for mi in b.raiz.find_children("*", "MeshInstance3D", true, false):
			print("DBG malla ", mi.name, " aabb ", (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb(), " capas ", (mi as MeshInstance3D).layers, " vis ", (mi as Node3D).is_visible_in_tree(), " rango ", (mi as GeometryInstance3D).visibility_range_end, " transp ", (mi as GeometryInstance3D).transparency)
		RenderingServer.render_loop_enabled = true
		print("DBG cam ", g.player.camera.global_position, " near ", g.player.camera.near)
		for f in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("/tmp/dbg_juego2.jpg", 0.9)
	get_tree().quit()
