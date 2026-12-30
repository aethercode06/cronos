class_name GwCalienta
## La primera vez tras cada actualización, la gráfica del teléfono tiene que preparar los sombreados de la casa. Lo hacía durante la partida: mientras
## tanto dibuja con una versión lenta y el procesador va a tope (vídeo del usuario, 29 dic 2026: 44 ms por fotograma recién llegado al vestíbulo y 19
## veinte segundos después, en la misma casa). Aquí, con la pantalla de carga delante, Evan pasa por las salas con la linterna y se espera a que acabe.
## Lo preparado lo guarda el motor en el teléfono: no se repite hasta la actualización siguiente.
## Primero, el MUESTRARIO: un sombreado se prepara aparte para cada número de luces que le dan (ninguna, una o varias, de cada clase), con la luna y sin
## ella. Pasando por las salas solo salía lo que tocaba en cada una, y el resto se preparaba jugando. Así que se pone una muestra de cada material con
## cada clase de malla delante de una cámara, lejos de la casa, y se le dan todas las combinaciones.
## El motor los prepara en segundo plano y hasta que están dibuja con la versión lenta: hay que esperar a que acabe de VERDAD, no a que deje de pedir.
## Detrás de cada tanda va una marca en la misma cola: cuando le llega el turno, los de delante ya están.
## Y para eso deja dos hilos de los ocho del teléfono. Pero una tarea de esa cola que ESPERA a otra va cediendo el sitio mientras espera: puesta delante de
## los encargos y esperando a la marca, trabajan todos los núcleos (120 encargos de 40 ms: de 2,4 s a 0,7). OJO: a la marca la borra quien la espera;
## hay que mirar si ha acabado la que espera, no la marca.
## Y OTRA COSA (30 dic 2026): el motor escribe en el disco lo preparado cuando ha crecido tres megas, y esa tarea también se pone a la cola. Con mil
## pendientes no llegaba nunca: quien cerraba el juego antes lo perdía todo, y la vez siguiente empezaba otra vez de cero, a tirones. Por eso se pide
## tanda a tanda (entre una y otra se escribe), al acabar se escribe el resto (`guarda`) y también al dejar el juego (calidad.gd).
const HECHO := "user://gw_sombreados.json"
const TOPE := 240.0              # segundos como mucho para las PRIMERAS tandas; las demás solo empiezan si no se han pasado los de RESTO
const PRIMERAS := 6
const RESTO := 120.0
const TROZO := "rendering/rendering_device/pipeline_cache/save_chunk_size_mb"
const POR_PLANTA := {"0": 3, "1": 1, "2": 1, "-1": 1}
const TODAS := {"0": 12, "1": 8, "2": 4, "-1": 8}
## Las combinaciones de luces: [luna, lámparas de alrededor, focos], de lo que más se ve a lo que menos (2 = varias). La linterna son dos focos y
## la luz que rebota, una de alrededor.
const TANDAS := [[false, 1, 2], [false, 2, 2], [false, 0, 2], [true, 1, 2], [true, 0, 2], [false, 0, 1], [false, 1, 1], [false, 0, 0], [true, 0, 1], [true, 2, 2],
	[false, 1, 0], [false, 2, 0], [false, 2, 1], [true, 1, 1], [true, 0, 0], [true, 1, 0], [true, 2, 0], [true, 2, 1]]
static var pedidos := 0          # cuántos se han preparado en la carga, y en cuántos segundos (sale en la portada, con lo medido)
static var segundos := 0.0

static func _preparados() -> int:
	return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))

## [pantalla, al cargar cada malla, al ponerle el material, de prisa y corriendo al dibujar, por luces]
static func _clases() -> Array:
	return [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW,
		Performance.PIPELINE_COMPILATIONS_SPECIALIZATION].map(func(x): return int(Performance.get_monitor(x)))

## Si cambia el juego o el programa de la gráfica del teléfono (la tienda de Samsung lo actualiza aparte), lo guardado ya no vale.
static func _version() -> String:
	var rd := RenderingServer.get_rendering_device()
	return "%s|%s|%s" % [Engine.get_meta("gw_contenido", 0), RenderingServer.get_video_adapter_name(), rd.get_device_pipeline_cache_uuid() if rd else ""]

static func _apuntado() -> String:
	return FileAccess.get_file_as_string(HECHO) if FileAccess.file_exists(HECHO) else ""

static func _apunta(t: String) -> void:
	var f := FileAccess.open(HECHO, FileAccess.WRITE)
	if f:
		f.store_string(t)
		f.close()

## Las veces que se ha empezado con esta versión sin llegar al final (-1: ya está hecho). Si el teléfono cerró el juego a medias (o lo cerró él), la segunda
## va corta y sin apretar; y si tampoco, se juega y ya: que nunca se quede dando vueltas en la carga.
static func _intentos() -> int:
	var a := _apuntado()
	var v := _version()
	if OS.get_environment("GW_CALIENTA") != "":
		return int(OS.get_environment("GW_INTENTO"))
	if a == v:
		return -1
	return int(a.trim_prefix(v + "|")) if a.begins_with(v + "|") else 0

static func hace_falta() -> bool:
	if OS.get_environment("GW_CALIENTA") != "":
		return true
	if OS.get_name() != "Android" or RenderingServer.get_rendering_device() == null:
		return false
	return _intentos() >= 0

static var _todos := true              # todos los núcleos, o los dos hilos que deja el motor
static var _marca: Array = []
static var _vale: Semaphore
static var _reloj := -1

## Antes de pedir una tanda: la tarea que espera. Siempre después, `_espera` (si no, se queda con un hilo para ella).
static func _abre() -> void:
	_reloj = -1
	if not _todos:
		return
	var ma := [-1]
	var va := Semaphore.new()
	_marca = ma
	_vale = va
	_reloj = WorkerThreadPool.add_task(func():
		va.wait()
		WorkerThreadPool.wait_for_task_completion(ma[0]), false)

## Hasta que acabe lo pedido desde `_abre`, sin dibujar la casa (la gráfica descansa y el procesador es para esto). `de` y `a`: qué tanto por ciento es.
## Dice si ha llegado a tiempo.
static func _espera(gw: Node3D, hasta: int, de: float, a: float, dura: float) -> bool:
	var q := WorkerThreadPool.add_task(func(): pass, false)
	if _reloj >= 0:
		_marca[0] = q
		_vale.post()
		q = _reloj
	var vp := gw.get_viewport()
	vp.disable_3d = true
	PhysicsServer3D.set_active(false)      # (la física reparte su trabajo entre los mismos hilos: cada paso esperaría su turno y la vela iría a saltos)
	var t := Time.get_ticks_msec()
	while not WorkerThreadPool.is_task_completed(q) and Time.get_ticks_msec() < hasta:
		await gw._paso(TEXTO % int(lerpf(de, a, 1.0 - exp(-1.5 * (Time.get_ticks_msec() - t) / maxf(1.0, dura)))), 0.98, 1)
	vp.disable_3d = false
	PhysicsServer3D.set_active(true)
	if not WorkerThreadPool.is_task_completed(q):
		return false                     # (se queda en su cola: esperarla aquí pararía la pantalla)
	WorkerThreadPool.wait_for_task_completion(q)
	return true

const TEXTO := "Preparando la casa para tu teléfono · %d %%"

## Lo que ocupa en el teléfono lo preparado, en MB.
static func megas() -> int:
	var t := 0
	if not DirAccess.dir_exists_absolute("user://vulkan"):
		return 0
	for f in DirAccess.get_files_at("user://vulkan"):
		var a := FileAccess.open("user://vulkan/" + f, FileAccess.READ)
		if a:
			t += a.get_length()
	return t / 1048576

## Lo preparado, al disco ya: el motor lo mira cada vez que se crea uno, así que se crea uno de nada.
static func guarda() -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null:
		return
	var antes: Variant = ProjectSettings.get_setting(TROZO, 3.0)
	ProjectSettings.set_setting(TROZO, 0.0001)
	var f := RDShaderSource.new()
	f.source_compute = "#version 450\nlayout(local_size_x = 1) in;\nlayout(set = 0, binding = 0, std430) restrict buffer B { uint v[]; } b;\nvoid main() { b.v[0] = %du; }\n" % (Time.get_ticks_usec() & 0x7FFFFFFF)
	var sp := rd.shader_compile_spirv_from_source(f, false)
	if sp and sp.compile_error_compute == "":
		var sh := rd.shader_create_from_spirv(sp)
		if sh.is_valid():
			rd.compute_pipeline_create(sh)
			rd.free_rid(sh)              # (se lleva lo creado con él)
	ProjectSettings.set_setting(TROZO, antes)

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

## Las parejas [sombreado, clase de malla] que hay en la casa y en el bosque y que no están en `ya`: [nodo, malla, clase] de cada una.
static func _parejas(gw: Node3D, ya: Dictionary) -> Array:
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
	return l

## Una muestra de cada [sombreado, clase de malla] que hay en la casa y en el bosque, en un corcho a 400 m de altura. (Las piezas de las misiones, que
## salen con la partida en marcha, no añaden ninguna: comprobado con las 99.)
static func _muestras(gw: Node3D, raiz: Node3D) -> int:
	var l := _parejas(gw, {})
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

## Dice cuántas tandas ha dado tiempo a preparar.
static func _muestrario(gw: Node3D, t0: int) -> int:
	var arbol := gw.get_tree()
	var largo := OS.get_environment("GW_CALIENTA") == "largo"      # (en el banco: sin prisa, para contarlos todos)
	var raiz := Node3D.new()
	raiz.name = "Muestrario"
	raiz.position = Vector3(0, 400, 0)
	arbol.root.add_child(raiz)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 84.0
	cam.far = 60.0
	raiz.add_child(cam)
	cam.make_current()
	# lo primero, mirando al cielo: en cuanto dibuja una vez, el motor pide la versión lenta de todos los materiales de la casa. Con algo delante, se
	# quedaría parado hasta tener las suyas
	_abre()
	await gw._paso(TEXTO % 0, 0.97, 2)
	if not await _espera(gw, t0 + int(TOPE * 1000.0) + (7200000 if largo else 0), 0.0, 12.0, 9000.0):
		raiz.queue_free()
		return 0
	if OS.get_environment("GW_CALIENTA") != "":
		print("GREYWOOD la versión lenta de todo: %d ms · %s" % [Time.get_ticks_msec() - t0, _clases()])
	var n := _muestras(gw, raiz)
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
	var hechas := 0
	var dura := 9000.0                   # lo que tarda una tanda: la primera, a ojo; luego, lo que tardó la de antes
	for j in (TANDAS.size() if _todos else PRIMERAS):
		if Time.get_ticks_msec() - t0 > (TOPE if j < PRIMERAS else RESTO) * 1000.0 and not largo:
			break
		var q: Array = TANDAS[j]
		var lu: bool = q[0]
		var pre := _preparados()
		_abre()
		gw.luna.visible = lu
		gw.env.fog_height_density = 0.26 if lu else 0.0      # (van con la luna: greywood._miedo_tick)
		gw.env.fog_sun_scatter = 0.012 if lu else 0.0
		for i in 2:
			(om[i] as Node3D).visible = int(q[1]) > i
			(sp[i] as Node3D).visible = int(q[2]) > i
		var t := Time.get_ticks_msec()
		var de := 12.0 + 76.0 * j / TANDAS.size()
		await gw._paso(TEXTO % int(de), 0.97, 2)
		if not await _espera(gw, t0 + int(TOPE * 1000.0) + (7200000 if largo else 0), de, 12.0 + 76.0 * (j + 1) / TANDAS.size(), dura):
			break
		dura = maxf(300.0, Time.get_ticks_msec() - t)
		hechas = j + 1
		if OS.get_environment("GW_CALIENTA") != "":
			print("GREYWOOD tanda %s: %d en %d ms · %s" % [q, _preparados() - pre, dura, _clases()])
	print("GREYWOOD muestrario: %d muestras · %d tandas de %d" % [n, hechas, TANDAS.size()])
	gw.luna.visible = luna
	gw.set_process(anda)
	raiz.queue_free()
	return hechas

static func haz(gw: Node3D) -> void:
	if not hace_falta() or gw.player == null:
		return
	var van := _intentos()
	if van >= 2:
		_apunta(_version())
		return
	_apunta(_version() + "|%d" % (van + 1))
	_todos = van == 0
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
	if OS.get_environment("GW_CALIENTA") != "":
		print("GREYWOOD antes de empezar: ", _clases())
	var todo := true
	if gw._carga_archivo:
		gw._carga_archivo.text = "Solo esta vez, tras la actualización: de uno a tres minutos. No lo cierres: así no se repite."
		gw._carga_archivo.add_theme_font_size_override("font_size", 18)
		gw._carga_archivo.add_theme_color_override("font_color", Color(0.45, 0.42, 0.38))
	if not "muestrario" in OS.get_environment("GW_SIN").split(","):
		var hechas := await _muestrario(gw, t0)
		todo = hechas >= PRIMERAS
		print("GREYWOOD sombreados: %d en el muestrario, %d ms" % [_preparados() - antes, Time.get_ticks_msec() - t0])
	pl.camera.make_current()
	var l := _sitios(gw)
	var n := 0
	if todo:
		_abre()
	for s in l:
		if not todo:
			break
		pl.global_position = s[1]
		gw._t_sala = 0.0
		gw._t_bienvenida = 0.0            # que no crea que ha entrado
		for k in 4:
			pl.set_look(k * PI * 0.5 + 0.4, -0.12 if k % 2 == 0 else 0.1)
			gw.flash.visible = k != 3      # y una vuelta con la linterna apagada: son otros sombreados
			n += 1
			await gw._paso(TEXTO % int(88.0 + 8.0 * n / (l.size() * 4)), 0.99, 4)
	if OS.get_environment("GW_CALIENTA") != "":
		print("GREYWOOD tras el paseo: ", _clases())
	if todo:
		todo = await _espera(gw, Time.get_ticks_msec() + 45000 * (40 if OS.get_environment("GW_CALIENTA") == "largo" else 1), 96.0, 100.0, 6000.0)
		await gw.get_tree().create_timer(0.8, true, false, true).timeout      # (los últimos, que aún están en otros hilos)
		guarda()
	pedidos = _preparados() - antes
	segundos = (Time.get_ticks_msec() - t0) / 1000.0
	print("GREYWOOD sombreados: %d en total, %d vistas, %s en %.0f s" % [pedidos, n, "todos listos" if todo else "SIN ACABAR", segundos])
	gw.flash.visible = true
	if todo and not "medida" in OS.get_environment("GW_SIN").split(","):      # (con sombreados a medias mediría la versión lenta)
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
	if todo:
		_apunta(_version())      # (sin acabar, se queda como empezado: la próxima vez va corta, y lo que ya estaba lo tiene guardado el motor)
