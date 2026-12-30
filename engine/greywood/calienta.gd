class_name GwCalienta
## La primera vez tras cada actualización, la gráfica del teléfono tiene que preparar los sombreados de la casa. Lo hacía durante la partida: mientras
## tanto dibuja con una versión lenta y el procesador va a tope (vídeo del usuario, 29 dic 2026: 44 ms por fotograma recién llegado al vestíbulo y 19
## veinte segundos después, en la misma casa). Aquí se hace todo en la pantalla de carga, y lo guarda el motor en el teléfono: no se repite.
##
## MUESTRARIO: un sombreado se prepara aparte para cada número de luces que le dan (ninguna, una o varias, de cada clase), con la luna y sin ella. Pasando
## por las salas solo sale lo que toca en cada una. Así que se pone una muestra de cada pareja [sombreado, clase de malla] delante de una cámara, lejos de
## la casa, y se le dan todas las combinaciones (TANDAS): unas 140 parejas por 18.
## ESPERAR DE VERDAD: el motor los prepara en segundo plano. Detrás de cada tanda va una marca en la misma cola: cuando le llega el turno, los de delante
## ya están. Y para eso deja dos hilos de los ocho del teléfono, pero una tarea de esa cola que ESPERA a otra va cediendo el sitio mientras espera: puesta
## delante de los encargos y esperando a la marca, trabajan todos los núcleos (120 encargos de 40 ms: de 2,4 s a 0,7). OJO: a la marca la borra quien la
## espera; hay que mirar si ha acabado la que espera, no la marca.
## GUARDAR: el motor escribe en el disco lo preparado cuando ha crecido tres megas, y esa tarea también se pone a la cola. Con mil pendientes no llegaba
## nunca: quien cerraba el juego antes lo perdía todo, y la vez siguiente empezaba otra vez de cero, a tirones. Por eso se pide tanda a tanda (entre una
## y otra se escribe), al acabar se escribe el resto (`guarda`) y también al dejar el juego (calidad.gd).
## DOS VECES: en la carga (`haz`) y al empezar la partida, sobre el negro (`mas`): la historia pone ahí sus cosas (relato.montar), y traen otros.
const HECHO := "user://gw_sombreados_2.json"
const TOPE := 240.0              # segundos como mucho para las PRIMERAS tandas; las demás solo empiezan si no se han pasado los de RESTO
const PRIMERAS := 6
const RESTO := 120.0
const TROZO := "rendering/rendering_device/pipeline_cache/save_chunk_size_mb"
const TEXTO := "Preparando la casa para tu teléfono · %d %%"
const POR_PLANTA := {"0": 3, "1": 1, "2": 1, "-1": 1}
const TODAS := {"0": 12, "1": 8, "2": 4, "-1": 8}
## Las combinaciones de luces: [luna, lámparas de alrededor, focos], de lo que más se ve a lo que menos (2 = varias). La linterna son dos focos y
## la luz que rebota, una de alrededor.
const TANDAS := [[false, 1, 2], [false, 2, 2], [false, 0, 2], [true, 1, 2], [true, 0, 2], [false, 0, 1], [false, 1, 1], [false, 0, 0], [true, 0, 1], [true, 2, 2],
	[false, 1, 0], [false, 2, 0], [false, 2, 1], [true, 1, 1], [true, 0, 0], [true, 1, 0], [true, 2, 0], [true, 2, 1]]
static var pedidos := 0          # cuántos se han preparado en la carga, y en cuántos segundos (sale en la portada, con lo medido)
static var segundos := 0.0
static var carga := 0            # y lo que había tardado hasta ahí la carga, en segundos

# ================================================================================================== qué está hecho
static func _clases() -> Array:      # [pantalla, al cargar cada malla, al ponerle el material, de prisa y corriendo al dibujar, por luces]
	return [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW,
		Performance.PIPELINE_COMPILATIONS_SPECIALIZATION].map(func(x): return int(Performance.get_monitor(x)))

static func _preparados() -> int:
	return _clases().reduce(func(a, b): return a + b, 0)

static func _dice(t: String) -> void:
	if OS.get_environment("GW_CALIENTA") != "":
		print("GREYWOOD " + t)

## Si cambia el juego o el programa de la gráfica del teléfono (la tienda de Samsung lo actualiza aparte), lo guardado ya no vale.
static func _version() -> String:
	var rd := RenderingServer.get_rendering_device()
	return "%s|%s|%s" % [Engine.get_meta("gw_contenido", 0), RenderingServer.get_video_adapter_name(), rd.get_device_pipeline_cache_uuid() if rd else ""]

static func _apuntado() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(HECHO)) if FileAccess.file_exists(HECHO) else null
	return d if d is Dictionary and String(d.get("v", "")) == _version() else {"v": _version()}

static func _apunta(que: String, n: int) -> void:
	var d := _apuntado()
	d[que] = n
	var f := FileAccess.open(HECHO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()

## Las veces que se ha empezado con esta versión sin llegar al final (-1: ya está hecho). Si el teléfono cerró el juego a medias (o lo cerró él), la segunda
## va corta y sin apretar; y si tampoco, se juega y ya: que nunca se quede dando vueltas en la carga.
static func _intentos(que: String) -> int:
	if OS.get_environment("GW_CALIENTA") != "":
		return int(OS.get_environment("GW_INTENTO"))
	return int(_apuntado().get(que, 0))

## ¿Está sin hacer? (La pantalla de carga lo mira antes de empezar: deja media vela para esto.)
static func falta(que := "carga") -> bool:
	if OS.get_environment("GW_CALIENTA") == "" and (OS.get_name() != "Android" or RenderingServer.get_rendering_device() == null):
		return false
	return _intentos(que) in [0, 1]

## ¿Toca? Y si toca, lo apunta como empezado.
static func _toca(gw: Node3D, que: String) -> bool:
	if gw.player == null or OS.get_environment("GW_CALIENTA") == "" and (OS.get_name() != "Android" or RenderingServer.get_rendering_device() == null):
		return false
	var van := _intentos(que)
	if van < 0:
		return false
	_todos = van == 0
	_apunta(que, van + 1 if van < 2 else -1)
	return van < 2

# ================================================================================================== esperar y guardar
static var _todos := true              # todos los núcleos, o los dos hilos que deja el motor
static var _marca: Array = []
static var _vale: Semaphore
static var _reloj := -1
static var _avisa: Callable           # (tanto por ciento, fotogramas que se queda): lo que se ve mientras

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

## Hasta que acabe lo pedido desde `_abre`, sin dibujar la casa (la gráfica descansa y el procesador es para esto). `de` y `a`: qué tanto por ciento es;
## `dura`: lo que se cree que va a tardar. Dice si ha llegado a tiempo.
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
		await _avisa.call(lerpf(de, a, 1.0 - exp(-1.5 * (Time.get_ticks_msec() - t) / maxf(1.0, dura))), 1)
	vp.disable_3d = false
	PhysicsServer3D.set_active(true)
	if not WorkerThreadPool.is_task_completed(q):
		return false                     # (se queda en su cola: esperarla aquí pararía la pantalla)
	WorkerThreadPool.wait_for_task_completion(q)
	return true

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

# ================================================================================================== el muestrario
static var _ya := {}                   # las parejas ya vistas

static func _pareja(ma: Material, m: Mesh, i: int, clase: String) -> Array:
	return [(ma as ShaderMaterial).shader if ma is ShaderMaterial else _firma(ma), (m as ArrayMesh).surface_get_format(i) if m is ArrayMesh else -1, clase]

## Las parejas [sombreado, clase de malla] que hay en la escena y no están en `ya`: de cada una, [nodo, malla, clase, {superficie: material}].
static func _parejas(gw: Node3D, ya: Dictionary, donde: Node3D = null) -> Array:
	var l := []
	for g: GeometryInstance3D in (donde if donde else gw).find_children("*", "GeometryInstance3D", true, false):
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
		elif g is GPUParticles3D or g is CPUParticles3D:      # (para la gráfica, muchas copias con color y datos)
			m = (g as GPUParticles3D).draw_pass_1 if g is GPUParticles3D else (g as CPUParticles3D).mesh
			clase = "vtruetrue"
		if m == null:
			continue
		var nueva := false
		for i in m.get_surface_count():
			var ma: Material = g.material_override
			if ma == null and g is MeshInstance3D and i < (g as MeshInstance3D).get_surface_override_material_count():
				ma = (g as MeshInstance3D).get_surface_override_material(i)
			if ma == null:
				ma = m.surface_get_material(i)
			var k := _pareja(ma, m, i, clase)
			if not ya.has(k):
				ya[k] = true
				nueva = true
		if nueva:
			l.append([g, m, clase, {}])
	if gw.interior and donde == null:    # las lámparas, dadas y apagadas: al pulsar un interruptor cambian de material
		for e in gw.interior.luces:
			for b in e.get("brillos", []):
				for ma: Material in [b[2], b[3]]:
					var g := b[0] as MeshInstance3D
					if ma and is_instance_valid(g) and g.mesh:
						var k := _pareja(ma, g.mesh, int(b[1]), "m")
						if not ya.has(k):
							ya[k] = true
							l.append([g, g.mesh, "m", {int(b[1]): ma}])
	return l

## Una muestra de cada una, en un corcho a 400 m de altura. (Las piezas de las misiones, que salen con la partida en marcha, no añaden ninguna:
## comprobado con las 99.)
static func _muestras(raiz: Node3D, l: Array) -> void:
	for j in l.size():
		var g: GeometryInstance3D = l[j][0]
		var m: Mesh = l[j][1]
		var clase: String = l[j][2]
		var n: GeometryInstance3D
		if clase.begins_with("v"):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = clase.begins_with("vtrue")
			mm.use_custom_data = clase.ends_with("true") and clase != "vtruefalse"
			mm.mesh = m
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D.IDENTITY)
			n = MultiMeshInstance3D.new()
			(n as MultiMeshInstance3D).multimesh = mm
		else:
			n = MeshInstance3D.new()
			(n as MeshInstance3D).mesh = m
			for i in mini((g as MeshInstance3D).get_surface_override_material_count(), m.get_surface_count()):
				(n as MeshInstance3D).set_surface_override_material(i, l[j][3].get(i, (g as MeshInstance3D).get_surface_override_material(i)))
			if clase == "p":
				(n as MeshInstance3D).skin = (g as MeshInstance3D).skin
		n.material_override = g.material_override
		n.material_overlay = g.material_overlay
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON      # (haya o no en ese momento: Damian y la madre, escondidos, no la dan)
		n.custom_aabb = AABB(Vector3(-0.2, -0.2, -0.2), Vector3(0.4, 0.4, 0.4))      # (que ninguna quede fuera de la vista ni de las luces)
		var e := 0.4 / maxf(0.01, m.get_aabb().get_longest_axis_size())
		raiz.add_child(n)
		n.transform = Transform3D(Basis.from_scale(Vector3(-e if clase == "e" else e, e, e)), Vector3((j % 40 - 19.5) * 0.55, (j / 40 % 24 - 11.5) * 0.5, -14.0))
		if clase == "p":      # con esqueleto se dibuja con sus huesos (es otra clase de malla para el motor)
			var es := (g as MeshInstance3D).get_node_or_null((g as MeshInstance3D).skeleton)
			if es is Skeleton3D:
				(n as MeshInstance3D).skeleton = n.get_path_to(es)

## La clase de un material corriente: los que la comparten, comparten sombreado. Es todo lo que no sea un color, un número o una imagen.
static var _campos := PackedStringArray()
static func _firma(ma: Material) -> String:
	if not ma is BaseMaterial3D:
		return "nada"
	if _campos.is_empty():
		for p in ClassDB.class_get_property_list("BaseMaterial3D", true):
			if int(p["usage"]) & PROPERTY_USAGE_STORAGE and int(p["type"]) in [TYPE_BOOL, TYPE_INT] and not String(p["name"]).begins_with("particles_anim") and not String(p["name"]).begins_with("heightmap_m"):
				_campos.append(p["name"])
	var s := PackedStringArray(["orm" if ma is ORMMaterial3D else ""])
	for p in _campos:
		s.append(str(int(ma.get(p))))
	return "|".join(s)

## Lo que la historia saca más adelante y trae sombreados propios (los busca, jugándola entera, tests/gw_claves.tscn).
const LUEGO := ["greywood/amigos/nora", "greywood/amigos/abel", "greywood/amigos/ines", "greywood/amigos/tomas_asado", "greywood/amigos/tomas_mesa",
	"zarek/fauna/gato_real", "zarek/animales/ave_bat_flying", "zarek/objetos/obj_scroll", "zarek/objetos/linterna_retro", "zarek/kit/lampara_pie",
	"greywood/hogar/radio_mano", "greywood/hogar/plato_comido", "greywood/hogar/plato_guiso"]
static func _luego(gw: Node3D, raiz: Node3D, desde: int) -> void:
	var l: Array[Node3D] = [GwManoElla.new()]
	for f: String in LUEGO:
		var ru := "res://%s.glb" % f
		if ResourceLoader.exists(ru):
			var n := (load(ru) as PackedScene).instantiate() as Node3D
			ZarekMateriales.arreglar(n)
			l.append(n)
	for k in l.size():
		var n := l[k]
		var j := desde + k
		n.process_mode = Node.PROCESS_MODE_DISABLED
		var largo := 0.4
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if mi.mesh:
				largo = maxf(largo, mi.mesh.get_aabb().get_longest_axis_size())
		raiz.add_child(n)
		n.scale = Vector3.ONE * 0.4 / minf(largo, 3.0)
		n.position = Vector3((j % 40 - 19.5) * 0.55, (j / 40 % 24 - 11.5) * 0.5, -14.0)
		_parejas(gw, _ya, n)
	var mis: GwMisiones = gw.partida.relato.mis if gw.partida and gw.partida.relato else null
	if mis:
		var bo := mis.pon("bombilla_flash", Vector3.ZERO, 0.0, raiz)
		if bo:
			bo.position = Vector3(0, -4.0, -12.0)
			_parejas(gw, _ya, bo)

## Prepara las parejas de `l`. Dice cuántas tandas ha dado tiempo a hacer. `a`: a qué tanto por ciento llega.
static func _muestrario(gw: Node3D, t0: int, l: Array, a: float, historia := false) -> int:
	var largo := OS.get_environment("GW_CALIENTA") == "largo"      # (en el banco: sin prisa, para contarlos todos)
	var hasta := t0 + int(TOPE * 1000.0) + (7200000 if largo else 0)
	var raiz := Node3D.new()
	raiz.name = "Muestrario"
	raiz.position = Vector3(0, 400, 0)
	gw.get_tree().root.add_child(raiz)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 84.0
	cam.far = 60.0
	raiz.add_child(cam)
	cam.make_current()
	# lo primero, mirando al cielo: en cuanto dibuja una vez, el motor pide la versión lenta de todos los materiales de la escena. Con algo delante, se
	# quedaría parado hasta tener las suyas
	_abre()
	await _avisa.call(0.0, 2)
	if not await _espera(gw, hasta, 0.0, a * 0.14, 9000.0):
		raiz.queue_free()
		return 0
	_dice("la versión lenta de todo: %d ms · %s" % [Time.get_ticks_msec() - t0, _clases()])
	_muestras(raiz, l)
	if historia:
		_luego(gw, raiz, l.size())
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
	var cuantas := TANDAS.size() if _todos else PRIMERAS
	for j in cuantas:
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
		var de := a * (0.14 + 0.86 * j / cuantas)
		await _avisa.call(de, 2)
		if not await _espera(gw, hasta, de, a * (0.14 + 0.86 * (j + 1) / cuantas), dura):
			break
		dura = maxf(300.0, Time.get_ticks_msec() - t)
		hechas = j + 1
		_dice("tanda %s: %d en %d ms · %s" % [q, _preparados() - pre, dura, _clases()])
	print("GREYWOOD muestrario: %d parejas · %d tandas de %d" % [l.size(), hechas, TANDAS.size()])
	gw.luna.visible = luna
	gw.set_process(anda)
	raiz.queue_free()
	return hechas

# ================================================================================================== que no se tire nada
## El motor tira el sombreado de una clase de material cuando se va el último que la usa, y al salir otro lo prepara entero otra vez. Con la partida en
## marcha era un tirón cada vez que Evan sacaba la linterna, encendía una cerilla o cogía una llave: lo que lleva en la mano se dibuja por delante de las
## paredes, y es una clase suya (medido en un Mac el 30 dic 2026: de 0,4 a 0,9 s cada vez; tests/gw_super.tscn dice quién lo hace).
## El corcho: una muestra de cada cosa de esas, puesta desde la carga donde nadie la ve, y sin sus imágenes. Y de las clases nuevas que vayan saliendo,
## `_cuida` se queda un material para siempre.
static var _vivos := {}
static var _vistos := {}
static func corcho(gw: Node3D) -> void:
	var raiz := Node3D.new()
	raiz.name = "Corcho"
	raiz.position = Vector3(0, 400, 0)
	gw.add_child(raiz)
	var otras := Node3D.new()      # (de cada una sale su muestra)
	otras.visible = false
	otras.process_mode = Node.PROCESS_MODE_DISABLED
	raiz.add_child(otras)
	_recetas(gw, otras)
	_muestras(raiz, _parejas(gw, {}, otras))
	otras.free()
	for n: GeometryInstance3D in raiz.get_children():
		n.visibility_range_end = 1.0
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.set_meta("sin_salas", true)
		n.material_override = _desnudo(n.material_override)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			for i in (n as MeshInstance3D).mesh.get_surface_count():
				var ma := (n as MeshInstance3D).get_surface_override_material(i)
				(n as MeshInstance3D).set_surface_override_material(i, _desnudo(ma if ma else (n as MeshInstance3D).mesh.surface_get_material(i)))
	var a := gw.get_tree()
	if not a.node_added.is_connected(_nuevo):
		a.node_added.connect(_nuevo)
		gw.tree_exiting.connect(func(): a.node_added.disconnect(_nuevo))

static func _desnudo(ma: Material) -> Material:
	if not ma is BaseMaterial3D:
		return ma
	var c := ma.duplicate() as BaseMaterial3D
	for i in BaseMaterial3D.TEXTURE_MAX:
		c.set_texture(i, null)
	return c

static func _nuevo(n: Node) -> void:
	if n is GeometryInstance3D:
		_cuida.call_deferred(n)      # (los materiales se los suelen poner después de colgarlo)

static func _cuida(q: Variant) -> void:
	if not is_instance_valid(q):
		return
	var g := q as GeometryInstance3D
	var l := []
	if g.material_override:
		l.append(g.material_override)
	elif g is MeshInstance3D and (g as MeshInstance3D).mesh:
		for i in (g as MeshInstance3D).mesh.get_surface_count():
			l.append((g as MeshInstance3D).get_active_material(i))
	elif g is CPUParticles3D or g is GPUParticles3D:
		var m: Mesh = (g as CPUParticles3D).mesh if g is CPUParticles3D else (g as GPUParticles3D).draw_pass_1
		for i in m.get_surface_count() if m else 0:
			l.append(m.surface_get_material(i))
	for ma: Material in l:
		if ma == null or _vistos.has(ma.get_instance_id()):
			continue
		_vistos[ma.get_instance_id()] = true
		if ma is ShaderMaterial:
			if (ma as ShaderMaterial).shader:
				_vivos[(ma as ShaderMaterial).shader] = true
			continue
		var k := _firma(ma)
		if not _vivos.has(k):
			_vivos[k] = _desnudo(ma)

## Lo que va saliendo y no está desde el principio: lo que Evan coge, y lo que algunas escenas visten a mano (las fotos colgadas de Abel; la sombra en la
## pared y el bulto que sale a flote, acoso.gd; el fuego con su lecho de brasas; la máscara de Damian; el polvo que cae).
static func _recetas(gw: Node3D, en: Node3D) -> void:
	var foto := StandardMaterial3D.new()
	foto.emission_enabled = true
	foto.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sombra := StandardMaterial3D.new()
	sombra.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sombra.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sombra.cull_mode = BaseMaterial3D.CULL_DISABLED
	for m: Material in [foto, sombra]:
		var n := MeshInstance3D.new()
		n.mesh = QuadMesh.new()
		n.material_override = m
		en.add_child(n)
	var bulto := (load("res://zarek/kit/bulto_envuelto.glb") as PackedScene).instantiate() as Node3D
	en.add_child(bulto)
	var tela: StandardMaterial3D = gw._pbr("lino", 0.35, Color.WHITE, 0.5, 0.0)
	tela.uv1_world_triplanar = false
	for mi: MeshInstance3D in bulto.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count() if gw.interior else 0:      # (como lo viste relato._pon: las cuerdas son otra superficie)
			var mm := mi.mesh.surface_get_material(i)
			var mk: Material = gw.interior._mat_kit(mm.resource_name if mm else "")
			mi.set_surface_override_material(i, mk if mk else gw.material("mueble"))
		mi.set_surface_override_material(0, tela)
	var otro := bulto.duplicate() as Node3D
	otro.scale.x = -1.0                # (el que sale a flote va del revés: para la gráfica es otra clase de malla)
	en.add_child(otro)
	GwFuego.hacer(en, en.global_position, true)["luz"].free()
	var polvo := CPUParticles3D.new()
	polvo.mesh = QuadMesh.new()
	(polvo.mesh as QuadMesh).material = GwFuego.mota(gw, Vector3.ZERO, Color.WHITE)
	polvo.emitting = false
	en.add_child(polvo)
	if gw.damian and gw.damian.model:
		en.add_child(gw.damian.model.hace_mascara())
	if gw.evan and gw.evan.mano and gw.evan.mano.ev:
		for k: String in gw.evan.mano.ev.datos.piezas:
			en.add_child(gw.evan.mano.ev.muestra(k))

# ================================================================================================== en la carga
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

static func haz(gw: Node3D) -> void:
	if not falta("carga") and not falta("partida"):
		return
	var l := _parejas(gw, _ya)          # (también si aquí no toca: `mas` tiene que saber qué había)
	if not _toca(gw, "carga"):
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
	carga = (t0 - gw._t_cero) / 1000
	var antes := _preparados()
	_dice("antes de empezar: %s" % [_clases()])
	_avisa = func(p: float, n: int):
		gw._carga_f = lerpf(gw._carga_parte, 0.98, p / 100.0)
		await gw._paso(TEXTO % int(p), 0.0, n)
	if gw._carga_archivo:      # grande y claro: es lo más largo que va a esperar, y si lo cierra a medias hay que volver a empezar
		gw._carga_txt.add_theme_font_size_override("font_size", 28)
		gw._carga_txt.add_theme_color_override("font_color", Color(0.82, 0.76, 0.65))
		gw._centrado(gw._carga_txt, -600, 282, 1200, 36)
		gw._carga_archivo.text = "Solo esta vez, tras la actualización: de uno a tres minutos. No lo cierres: así no se repite."
		gw._carga_archivo.add_theme_font_size_override("font_size", 22)
		gw._carga_archivo.add_theme_color_override("font_color", Color(0.64, 0.59, 0.5))
		gw._centrado(gw._carga_archivo, -700, 318, 1400, 30)
	var todo := true
	if not "muestrario" in OS.get_environment("GW_SIN").split(","):
		var hechas := await _muestrario(gw, t0, l, 88.0)
		todo = hechas >= PRIMERAS
		print("GREYWOOD sombreados: %d en el muestrario, %d ms" % [_preparados() - antes, Time.get_ticks_msec() - t0])
	# y un paseo por las salas con la linterna, por si algo no estaba
	pl.camera.make_current()
	var si := _sitios(gw) if todo else []
	var n := 0
	if todo:
		_abre()
	for s in si:
		pl.global_position = s[1]
		gw._t_sala = 0.0
		gw._t_bienvenida = 0.0            # que no crea que ha entrado
		for k in 4:
			pl.set_look(k * PI * 0.5 + 0.4, -0.12 if k % 2 == 0 else 0.1)
			gw.flash.visible = k != 3      # y una vuelta con la linterna apagada: son otros sombreados
			n += 1
			await _avisa.call(88.0 + 8.0 * n / (si.size() * 4), 4)
	_dice("tras el paseo: %s" % [_clases()])
	if todo:
		todo = await _espera(gw, Time.get_ticks_msec() + 45000 * (40 if OS.get_environment("GW_CALIENTA") == "largo" else 1), 96.0, 100.0, 6000.0)
		await arbol.create_timer(0.8, true, false, true).timeout      # (los últimos, que aún están en otros hilos)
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
		_apunta("carga", -1)      # (sin acabar, se queda como empezado: la próxima vez va corta, y lo que ya estaba lo tiene guardado el motor)

# ================================================================================================== al empezar la partida
## Con la pantalla en negro y las cosas de la historia ya puestas: lo que traen de nuevo. `dice`: donde se escribe por dónde va.
static func mas(gw: Node3D, dice: Label) -> void:
	if not _toca(gw, "partida"):
		return
	var l := _parejas(gw, _ya)
	var arbol := gw.get_tree()
	var t0 := Time.get_ticks_msec()
	var antes := _preparados()
	var cam := gw.get_viewport().get_camera_3d()
	var de := dice.text
	_avisa = func(p: float, n: int):
		dice.text = "%s %d %%" % [de, int(p)]
		for i in n:
			await arbol.process_frame
	var hechas := await _muestrario(gw, t0, l, 100.0, true)
	dice.text = de
	guarda()
	if cam and is_instance_valid(cam):
		cam.make_current()
	print("GREYWOOD sombreados de la historia: %d de %d parejas en %d ms" % [_preparados() - antes, l.size(), Time.get_ticks_msec() - t0])
	if hechas >= PRIMERAS:
		_apunta("partida", -1)
