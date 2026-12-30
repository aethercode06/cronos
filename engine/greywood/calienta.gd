class_name GwCalienta
## La primera vez tras cada actualización, la gráfica del teléfono tiene que preparar los sombreados de la casa. Lo hacía durante la partida: mientras
## tanto dibuja con una versión lenta y el procesador va a tope (vídeo del usuario, 29 dic 2026: 44 ms por fotograma recién llegado al vestíbulo y 19
## veinte segundos después, en la misma casa). Aquí, con la pantalla de carga delante, Evan pasa por las salas con la linterna y se espera a que acabe.
## Lo preparado lo guarda el motor en el teléfono: no se repite hasta la actualización siguiente.
## Primero, el MUESTRARIO: un sombreado se prepara aparte para cada número de luces que le dan (ninguna, una o varias, de cada clase), con la luna y sin
## ella. Pasando por las salas solo salía lo que tocaba en cada una, y el resto se preparaba jugando. Así que se pone una muestra de cada material con
## cada clase de malla delante de una cámara, lejos de la casa, y se le dan todas las combinaciones.
const HECHO := "user://gw_sombreados.json"
const TOPE := 60.0               # segundos como mucho
const POR_PLANTA := {"0": 3, "1": 1, "2": 1, "-1": 1}
const TODAS := {"0": 12, "1": 8, "2": 4, "-1": 8}

static func _preparados() -> int:
	return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))

static func _marca() -> String:
	return "%s|%s|%s" % [Engine.get_meta("gw_contenido", 0), RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()]

static func hace_falta() -> bool:
	if OS.get_environment("GW_CALIENTA") != "":
		return true
	if OS.get_name() != "Android" or RenderingServer.get_rendering_device() == null:
		return false
	return not FileAccess.file_exists(HECHO) or FileAccess.get_file_as_string(HECHO) != _marca()

## Dónde: el centro de las salas más grandes de cada planta, y fuera.
static func _sitios(gw: Node3D, cuantas := POR_PLANTA) -> Array:
	var l := [["fuera", Vector3(0, 0.3, 22.0)], ["fuera", Vector3(24, 0.1, -30)]]
	for lv: String in cuantas:
		var salas := []
		for s in gw.datos["suelos"]:
			if String(s["lv"]) != lv or s.get("ext", false):
				continue
			var po := PackedVector2Array()
			var c := Vector2.ZERO
			for q in s["p"]:
				po.append(Vector2(float(q[0]), float(q[1])))
				c += po[-1] / float((s["p"] as Array).size())
			if not Geometry2D.is_point_in_polygon(c, po):
				continue
			var a := 0.0
			for i in po.size():
				a += po[i].cross(po[(i + 1) % po.size()]) * 0.5
			salas.append([absf(a), String(s["n"]), Vector3(c.x, float(s["y"]) + 0.05, c.y)])
		salas.sort_custom(func(x, y): return x[0] > y[0])
		for s in salas.slice(0, cuantas[lv]):
			l.append([s[1], s[2]])
	return l

## Una muestra de cada [sombreado, clase de malla] que hay en la casa y en el bosque, en un corcho a 400 m de altura.
static func _muestras(gw: Node3D, raiz: Node3D) -> int:
	var ya := {}
	var l := []
	for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
		var m: Mesh = null
		var clase := "m"
		if g is MeshInstance3D:
			m = (g as MeshInstance3D).mesh
			if (g as MeshInstance3D).skin != null:
				clase = "p"
			elif g.is_inside_tree() and g.global_transform.basis.determinant() < 0.0:
				clase = "e"
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			m = (g as MultiMeshInstance3D).multimesh.mesh
			clase = "v%s%s" % [(g as MultiMeshInstance3D).multimesh.use_colors, (g as MultiMeshInstance3D).multimesh.use_custom_data]
		if m == null or m.get_surface_count() == 0:
			continue
		var nueva := false
		for i in m.get_surface_count():
			var ma: Material = g.material_override
			if ma == null and g is MeshInstance3D and i < (g as MeshInstance3D).get_surface_override_material_count():
				ma = (g as MeshInstance3D).get_surface_override_material(i)
			if ma == null:
				ma = m.surface_get_material(i)
			var so: Variant = (ma as ShaderMaterial).shader if ma is ShaderMaterial else _firma(ma)
			var fo: int = (m as ArrayMesh).surface_get_format(i) if m is ArrayMesh else -1
			var k := [so, fo, clase, g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF]
			if not ya.has(k):
				ya[k] = true
				nueva = true
		if nueva:
			l.append([g, m, clase])
	for j in l.size():
		var g: GeometryInstance3D = l[j][0]
		var m: Mesh = l[j][1]
		var n: GeometryInstance3D
		if String(l[j][2]).begins_with("v"):
			var de: MultiMesh = (g as MultiMeshInstance3D).multimesh
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = de.use_colors
			mm.use_custom_data = de.use_custom_data
			mm.mesh = m
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D.IDENTITY)
			n = MultiMeshInstance3D.new()
			(n as MultiMeshInstance3D).multimesh = mm
		else:
			n = MeshInstance3D.new()
			(n as MeshInstance3D).mesh = m
			for i in mini((g as MeshInstance3D).get_surface_override_material_count(), m.get_surface_count()):
				(n as MeshInstance3D).set_surface_override_material(i, (g as MeshInstance3D).get_surface_override_material(i))
			if l[j][2] == "p":
				(n as MeshInstance3D).skin = (g as MeshInstance3D).skin
		n.material_override = g.material_override
		n.material_overlay = g.material_overlay
		n.cast_shadow = g.cast_shadow
		n.custom_aabb = AABB(Vector3(-0.2, -0.2, -0.2), Vector3(0.4, 0.4, 0.4))      # (que ninguna quede fuera de la vista ni de las luces)
		var ab := m.get_aabb()
		var e := 0.4 / maxf(0.01, ab.get_longest_axis_size())
		raiz.add_child(n)
		n.transform = Transform3D(Basis.from_scale(Vector3(-e if l[j][2] == "e" else e, e, e)), Vector3((j % 40 - 19.5) * 0.55, (j / 40 % 24 - 11.5) * 0.5, -14.0))
		if l[j][2] == "p":      # con esqueleto se dibuja con sus huesos (es otra clase de malla para el motor)
			var es := (g as MeshInstance3D).get_node_or_null((g as MeshInstance3D).skeleton)
			if es is Skeleton3D:
				(n as MeshInstance3D).skeleton = n.get_path_to(es)
	return l.size()

## Los materiales corrientes comparten sombreado si son de la misma clase.
static func _firma(ma: Material) -> String:
	if not ma is BaseMaterial3D:
		return "nada"
	var b := ma as BaseMaterial3D
	var s := PackedStringArray()
	for p in ["transparency", "blend_mode", "cull_mode", "depth_draw_mode", "no_depth_test", "shading_mode", "diffuse_mode", "specular_mode", "disable_ambient_light", "disable_fog", "vertex_color_use_as_albedo", "vertex_color_is_srgb",
			"albedo_texture_force_srgb", "metallic_texture_channel", "roughness_texture_channel", "emission_enabled", "normal_enabled", "rim_enabled", "clearcoat_enabled", "anisotropy_enabled", "ao_enabled", "heightmap_enabled",
			"subsurf_scatter_enabled", "backlight_enabled", "refraction_enabled", "detail_enabled", "uv1_triplanar", "uv1_world_triplanar", "uv2_triplanar", "texture_filter", "texture_repeat", "disable_receive_shadows", "shadow_to_opacity",
			"billboard_mode", "billboard_keep_scale", "grow", "fixed_size", "use_point_size", "proximity_fade_enabled", "distance_fade_mode"]:
		s.append(str(b.get(p)))
	return "|".join(s)

static func _muestrario(gw: Node3D, hasta: int) -> void:
	var arbol := gw.get_tree()
	var raiz := Node3D.new()
	raiz.name = "Muestrario"
	raiz.position = Vector3(0, 400, 0)
	arbol.root.add_child(raiz)
	var n := _muestras(gw, raiz)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 84.0
	cam.far = 60.0
	raiz.add_child(cam)
	cam.make_current()
	# dos de cada clase, casi apagadas. La primera de foco, con sombra: así se preparan también los sombreados de la sombra
	var om := []
	var sp := []
	for i in 2:
		var o := OmniLight3D.new()
		o.omni_range = 60.0
		o.light_energy = 0.02
		raiz.add_child(o)
		om.append(o)
		var f := SpotLight3D.new()
		f.spot_range = 60.0
		f.spot_angle = 75.0
		f.light_energy = 0.02
		f.shadow_enabled = i == 0
		raiz.add_child(f)
		sp.append(f)
	var anda := gw.is_processing()
	gw.set_process(false)            # (manda en la luna y en la niebla)
	var luna: bool = gw.luna.visible
	var pasos := 0
	for lu in [false, true]:         # dentro de la casa no hay luna: es lo que más se ve, primero
		gw.luna.visible = lu
		gw.env.fog_height_density = 0.26 if lu else 0.0      # (van con la luna: greywood._miedo_tick)
		gw.env.fog_sun_scatter = 0.012 if lu else 0.0
		for c in 9:
			for i in 2:
				(om[i] as Node3D).visible = c % 3 > i
				(sp[i] as Node3D).visible = c / 3 > i
			pasos += 1
			await gw._paso("Preparando la casa para tu teléfono · %d %%" % int(60.0 * pasos / 18.0), 0.97, 2)
			if Time.get_ticks_msec() > hasta:
				break
	# los que quedan en la cola del motor: cuando le llegue el turno a estos, los de delante ya están
	var cola := []
	for i in 24:
		cola.append(WorkerThreadPool.add_task(func(): OS.delay_msec(2), false))
	var k := 0
	for t in cola:
		while not WorkerThreadPool.is_task_completed(t) and Time.get_ticks_msec() < hasta:
			k += 1
			await gw._paso("Preparando la casa para tu teléfono · %d %%" % int(60.0 + 25.0 * (1.0 - exp(-k / 400.0))), 0.98, 1)
		if WorkerThreadPool.is_task_completed(t):      # (y si no, se queda en la cola: esperarla aquí pararía la pantalla)
			WorkerThreadPool.wait_for_task_completion(t)
	print("GREYWOOD muestrario: %d muestras" % n)
	gw.luna.visible = luna
	gw.set_process(anda)
	raiz.queue_free()

static func haz(gw: Node3D) -> void:
	if not hace_falta() or gw.player == null:
		return
	var pl: AetherPlayerFP = gw.player
	var arbol := gw.get_tree()
	var pos := pl.global_position
	var gira := Vector2(pl._yaw, pl._pitch)
	var cam := gw.get_viewport().get_camera_3d()
	var modo := pl.process_mode
	var luz: bool = gw.flash.visible
	var viva: Node = gw.partida.viva if gw.partida else null
	var modo_v := viva.process_mode if viva else Node.PROCESS_MODE_INHERIT
	if viva:
		viva.process_mode = Node.PROCESS_MODE_DISABLED
	pl.process_mode = Node.PROCESS_MODE_DISABLED      # ni cae ni anda: solo mira
	var t0 := Time.get_ticks_msec()
	var antes := _preparados()
	if gw._carga_archivo:
		gw._carga_archivo.text = "Solo la primera vez tras una actualización"
		gw._carga_archivo.add_theme_font_size_override("font_size", 18)
		gw._carga_archivo.add_theme_color_override("font_color", Color(0.45, 0.42, 0.38))
	if not "muestrario" in OS.get_environment("GW_SIN").split(","):
		await _muestrario(gw, t0 + int(TOPE * 700.0))
	print("GREYWOOD sombreados: %d preparados en el muestrario, %d ms" % [_preparados() - antes, Time.get_ticks_msec() - t0])
	antes = _preparados()
	pl.camera.make_current()
	var l := _sitios(gw)
	var n := 0
	for s in l:
		pl.global_position = s[1]
		gw._t_sala = 0.0
		gw._t_bienvenida = 0.0            # que no crea que ha entrado
		for k in 4:
			pl.set_look(k * PI * 0.5 + 0.4, -0.12 if k % 2 == 0 else 0.1)
			gw.flash.visible = k != 3      # y una vuelta con la linterna apagada: son otros sombreados
			n += 1
			await gw._paso("Preparando la casa para tu teléfono · %d %%" % int(85.0 + 15.0 * n / (l.size() * 4)), 0.99, 3)
			var quietos := 0
			var c := _preparados()
			var t := Time.get_ticks_msec()
			while quietos < 5 and Time.get_ticks_msec() - t < 1800 and Time.get_ticks_msec() - t0 < TOPE * 1000.0:
				await arbol.process_frame
				var c2 := _preparados()
				quietos = quietos + 1 if c2 == c else 0
				c = c2
		if Time.get_ticks_msec() - t0 > TOPE * 1000.0:
			break
	print("GREYWOOD sombreados: %d preparados en %d vistas, %d ms" % [_preparados() - antes, n, Time.get_ticks_msec() - t0])
	gw.flash.visible = true
	if not "medida" in OS.get_environment("GW_SIN").split(","):
		await GwMedida.haz(gw)
	pl.global_position = pos
	pl.set_look(gira.x, gira.y)
	pl.velocity = Vector3.ZERO
	pl.process_mode = modo
	gw.flash.visible = luz
	gw._t_bienvenida = -1.0
	gw._t_sala = 0.0
	if viva:
		viva.process_mode = modo_v
	if cam and is_instance_valid(cam):
		cam.make_current()
	for i in 3:
		await arbol.process_frame
	var f := FileAccess.open(HECHO, FileAccess.WRITE)
	if f:
		f.store_string(_marca())
