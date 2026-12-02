extends Node3D
## Mira las escopetas animadas de bumstrum (mismos brazos que los nuestros): duración, huesos y fotos.
## MODELO=res://... TIEMPOS="0,1,2" VISTA="x,y,z" (cámara relativa al origen del modelo)
func _ready() -> void:
	var ruta := OS.get_environment("MODELO")
	var m: Node3D = (load(ruta) as PackedScene).instantiate()
	add_child(m)
	var aps := m.find_children("*", "AnimationPlayer", true, false)
	var ap: AnimationPlayer = aps[0] if aps.size() > 0 else null
	var an: String = ap.get_animation_list()[0] if ap else ""
	var sks := m.find_children("*", "Skeleton3D", true, false)
	var sk: Skeleton3D = sks[0] if sks.size() > 0 else null
	var luz := DirectionalLight3D.new()
	luz.rotation = Vector3(-0.8, 0.5, 0)
	add_child(luz)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.13, 0.13, 0.14)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	add_child(env)
	var cam := Camera3D.new()
	cam.fov = 70
	cam.near = 0.01
	add_child(cam)
	cam.make_current()
	if ap:
		ap.play(an)
		ap.pause()
	var tiempos := OS.get_environment("TIEMPOS").split(",", false)
	var n := 0
	for ts in tiempos:
		if ap:
			ap.seek(float(ts), true)
		for f in 3:
			await get_tree().process_frame
		# caja de todas las mallas
		var caja := AABB()
		var pri := true
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var bb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			caja = bb if pri else caja.merge(bb)
			pri = false
		var w := func(nm: String) -> Vector3:
			if sk == null:
				return Vector3.INF
			var i := sk.find_bone(nm)
			return sk.global_transform * sk.get_bone_global_pose(i).origin if i >= 0 else Vector3.INF
		print("REF t ", ts, " caja ", caja, " Lw ", w.call("L_wrist_03"), " Rw ", w.call("R_wrist_025"), " Rw2 ", w.call("R_wrist_026"))
		if DisplayServer.get_name() != "headless":
			var v := OS.get_environment("VISTA").split(",")
			if OS.get_environment("AUTO") != "":
				# de lado, a la distancia justa para que quepa entero
				var lado := caja.size.length()
				v = [str(caja.get_center().x + lado * 0.15), str(caja.get_center().y + lado * 0.25), str(caja.get_center().z + lado * 0.9)]
				if caja.size.z > caja.size.x:
					v = [str(caja.get_center().x + lado * 0.9), str(caja.get_center().y + lado * 0.25), str(caja.get_center().z + lado * 0.15)]
			cam.global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
			if OS.get_environment("MIRA") != "":
				var mi := OS.get_environment("MIRA").split(",")
				cam.look_at(Vector3(float(mi[0]), float(mi[1]), float(mi[2])))
			else:
				cam.look_at(caja.get_center())
			for f in 3:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/ref_%d.png" % n)
		n += 1
	get_tree().quit()
