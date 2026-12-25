extends Node3D
## El pelo de cerca: PE="nombre,quién,anim,segundo,giro,alto,dist,fov[,luz];…" PE_FOTOS=carpeta. luz: lado | linterna | contra | sala
func _ready() -> void:
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.03, 0.032, 0.036)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.45, 0.5, 0.6)
	we.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(we)
	var pa := MeshInstance3D.new()
	pa.mesh = QuadMesh.new()
	(pa.mesh as QuadMesh).size = Vector2(12, 7)
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.16, 0.15, 0.13)
	pa.material_override = pm
	add_child(pa)
	var cam := Camera3D.new()
	add_child(cam)
	var l := SpotLight3D.new()
	l.spot_range = 9.0
	l.shadow_enabled = true
	add_child(l)
	var b := OmniLight3D.new()
	b.omni_range = 6.0
	add_child(b)
	var ant := ""
	var m: Node3D
	for q in OS.get_environment("PE").split(";", false):
		var x := q.split(",")
		var nue: bool = ant != x[1] + x[2] + x[3]
		if nue:
			if m:
				m.queue_free()
				await get_tree().process_frame
			m = GwMadreModelo.new() if x[1] == "madre" else GwDamianModelo.new()
			add_child(m)
			m.haz(x[2])
			ant = x[1] + x[2] + x[3]
			RenderingServer.render_loop_enabled = false
			var t := 0.0
			while t < float(x[3]):
				await get_tree().process_frame
				t += get_process_delta_time()
		var es: Skeleton3D = m.esqueleto
		var ca := es.global_transform * es.get_bone_global_pose(m._hueso("mixamorig:Head")).origin + Vector3(0, 0.05, 0)
		var g := deg_to_rad(float(x[4]))
		var d := Vector3(sin(g), 0, cos(g))
		var luz := x[8] if x.size() > 8 else "lado"
		cam.position = ca + d * float(x[6]) + Vector3(0, float(x[5]), 0)
		cam.fov = float(x[7])
		cam.look_at(ca + Vector3(0, float(x[5]) * 0.45, 0))
		pa.position = ca - d * 1.6
		pa.rotation.y = g
		we.environment.ambient_light_energy = 0.12
		var la := Vector3(d.z, 0, -d.x)
		b.light_energy = 0.0
		l.spot_angle = 34.0
		l.light_color = Color(1, 0.95, 0.88)
		match luz:
			"linterna":
				l.position = cam.position - la * 0.16 - Vector3(0, 0.2, 0) + d * 0.6
				l.light_energy = 5.0
			"contra":
				l.position = ca - d * 1.2 + la * 0.5 + Vector3(0, 0.6, 0)
				l.light_energy = 6.0
			"sala":
				l.position = ca + Vector3(0.3, 1.0, 0.4)
				l.light_energy = 3.5
				l.spot_angle = 70.0
				l.light_color = Color(1, 0.78, 0.52)
				we.environment.ambient_light_energy = 0.3
			_:
				l.position = ca + d * 1.0 + la * 1.0 + Vector3(0, 0.65, 0)
				l.light_energy = 5.0
				b.position = ca - d * 0.9 - la * 0.9 + Vector3(0, 0.5, 0)
				b.light_color = Color(0.6, 0.75, 1)
				b.light_energy = 0.5
		l.look_at(ca)
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("PE_FOTOS"), x[0]], 0.95)
		print("PE ", x[0])
	get_tree().quit()
