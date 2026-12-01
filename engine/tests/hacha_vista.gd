extends Node3D
## Fotos de los brazos del hacha (brazos_hacha.glb) desde los ojos. VISTA="anim,t;…" OJO="x,y,z" PITCH=grados
func _ready() -> void:
	var cam := Camera3D.new()
	cam.fov = 82
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.near = 0.02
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
	var m: Node3D = (load("res://zarek/modelos/brazos_hacha.glb") as PackedScene).instantiate()
	var piv := Node3D.new()
	cam.add_child(piv)
	piv.add_child(m)
	var ojo := Vector3(0, 1.5, -0.3)
	if OS.get_environment("OJO") != "":
		var o := OS.get_environment("OJO").split(",")
		ojo = Vector3(float(o[0]), float(o[1]), float(o[2]))
	m.rotation.y = PI
	m.position = -(Basis(Vector3.UP, PI) * ojo)
	piv.rotation.x = deg_to_rad(float(OS.get_environment("PITCH")) if OS.get_environment("PITCH") != "" else 0.0)
	var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
	print("ANIMS ", ap.get_animation_list())
	for g in m.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).extra_cull_margin = 16384.0
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var mc := ZarekManoCierra.new()
	mc.cam = cam
	mc.giro_eje = float(OS.get_environment("GIRO")) if OS.get_environment("GIRO") != "" else -1.0
	if OS.get_environment("CIERRE") != "":
		var c0 := OS.get_environment("CIERRE").split(",")
		mc.cierre = Vector3(float(c0[0]), float(c0[1]), float(c0[2]))
	if OS.get_environment("DEDOS") != "":
		var c1 := OS.get_environment("DEDOS").split(",")
		mc.dedos_hacia = Vector3(float(c1[0]), float(c1[1]), float(c1[2]))
	if OS.get_environment("DESP") != "":
		var c3 := OS.get_environment("DESP").split(",")
		mc.desplazar = Vector3(float(c3[0]), float(c3[1]), float(c3[2]))
	mc.como_el_hacha = OS.get_environment("AXL") != ""
	if mc.como_el_hacha:
		var c4 := OS.get_environment("AXL").split(",")
		mc.eje_local = Vector3(float(c4[0]), float(c4[1]), float(c4[2]))
	mc.copiar_dedos = int(OS.get_environment("COPIA")) if OS.get_environment("COPIA") != "" else 0
	sk.add_child(mc)
	# la linterna: el eje largo a lo largo de x (el cristal hacia +x)
	var lin: Node3D = (load("res://zarek/objetos/linterna_retro.glb") as PackedScene).instantiate()
	var caja := AABB()
	var pri := true
	for mi in lin.find_children("*", "MeshInstance3D", true, false):
		var b := ZarekDefensa._transform_rel(lin, mi as MeshInstance3D) * (mi as MeshInstance3D).get_aabb()
		caja = b if pri else caja.merge(b)
		pri = false
	var largo := caja.get_longest_axis()
	var hold := Node3D.new()
	add_child(hold)
	hold.add_child(lin)
	var q := Quaternion(largo.normalized(), Vector3.RIGHT * (-1.0 if OS.get_environment("FLIP") != "" else 1.0))
	lin.quaternion = q
	lin.position = -(q * caja.get_center())
	hold = _envolver(hold, 0.24 / maxf(0.001, caja.get_longest_axis_size()))
	print("LINTERNA largo ", largo, " tam ", caja.size)
	mc.llevando = hold.get_parent() as Node3D
	var off := Vector3(0.0, 0.03, 0.03)
	if OS.get_environment("OFF") != "":
		var c2 := OS.get_environment("OFF").split(",")
		off = Vector3(float(c2[0]), float(c2[1]), float(c2[2]))
	mc.llevar_tf = Transform3D(Basis(), off)
	var casos := OS.get_environment("VISTA").split(";", false)
	if casos.is_empty():
		casos = PackedStringArray(["Tomahawk_IDLE,0", "Tomahawk_WALK,0.3", "Tomahawk_ATK1(hit),0.3"])
	for n in casos.size():
		var c := casos[n].split(",")
		ap.play(c[0])
		ap.seek(ap.current_animation_length * float(c[1]), true)
		ap.speed_scale = 0.0
		for f in 2:
			await get_tree().process_frame
		# la linterna a escala de la mano (1,3 veces su largo)
		var esc := mc.largo_mano * 1.3 / 0.24
		(mc.llevando.get_child(0) as Node3D).scale = Vector3.ONE * (0.24 / 23.42) * esc
		mc.llevar_tf.origin = off * esc / 0.2 if not mc.como_el_hacha else Vector3.ZERO
		for f in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/hacha_%d.png" % n)
		print("PALMA ", cam.global_transform.affine_inverse() * mc.palma_mundo.origin, " lint ", cam.global_transform.affine_inverse() * mc.llevando.global_position)
		print("FOTO ", casos[n])
	get_tree().quit()

func _envolver(n: Node3D, esc: float) -> Node3D:
	# n queda dentro de un nodo escalado (el modelo viene en centímetros)
	var p := n.get_parent()
	var e := Node3D.new()
	p.remove_child(n)
	p.add_child(e)
	e.add_child(n)
	n.scale = Vector3.ONE * esc
	return n
