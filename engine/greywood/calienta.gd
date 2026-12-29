class_name GwCalienta
## La primera vez tras cada actualización, la gráfica del teléfono tiene que preparar los sombreados de la casa. Lo hacía durante la partida: mientras
## tanto dibuja con una versión lenta y el procesador va a tope (vídeo del usuario, 29 dic 2026: 44 ms por fotograma recién llegado al vestíbulo y 19
## veinte segundos después, en la misma casa). Aquí, con la pantalla de carga delante, Evan pasa por las salas con la linterna y se espera a que acabe.
## Lo preparado lo guarda el motor en el teléfono: no se repite hasta la actualización siguiente.
const HECHO := "user://gw_sombreados.json"
const TOPE := 55.0               # segundos como mucho
const POR_PLANTA := {"0": 6, "1": 3, "2": 2, "-1": 4}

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
static func _sitios(gw: Node3D) -> Array:
	var l := [["fuera", Vector3(0, 0.3, 22.0)], ["fuera", Vector3(24, 0.1, -30)]]
	for lv: String in POR_PLANTA:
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
		for s in salas.slice(0, POR_PLANTA[lv]):
			l.append([s[1], s[2]])
	return l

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
	pl.camera.make_current()
	var l := _sitios(gw)
	var t0 := Time.get_ticks_msec()
	var antes := _preparados()
	var n := 0
	if gw._carga_archivo:
		gw._carga_archivo.text = "Solo la primera vez tras una actualización"
		gw._carga_archivo.add_theme_font_size_override("font_size", 18)
		gw._carga_archivo.add_theme_color_override("font_color", Color(0.45, 0.42, 0.38))
	for s in l:
		pl.global_position = s[1]
		gw._t_sala = 0.0
		gw._t_bienvenida = 0.0            # que no crea que ha entrado
		for k in 4:
			pl.set_look(k * PI * 0.5 + 0.4, -0.12 if k % 2 == 0 else 0.1)
			gw.flash.visible = k != 3      # y una vuelta con la linterna apagada: son otros sombreados
			n += 1
			await gw._paso("Preparando la casa para tu teléfono · %d %%" % int(100.0 * n / (l.size() * 4)), 0.97, 3)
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
