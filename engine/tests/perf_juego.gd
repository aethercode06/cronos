extends Node
## Rendimiento de una partida de verdad (procesador): tiempo de scripts y de física por fotograma, con Damián
## rondando, y quién gasta más (nodos con _process / _physics_process por script, cuerpos con física despiertos).
## godot --headless --path . --fixed-fps 60 res://tests/perf_juego.tscn   (PERF_S = segundos de medida, 40)
## Con pantalla (xvfb + opengl3) y PERF_DIB=1 mide también las llamadas de dibujo en varias salas.
var g: ZarekJuego

func _ready() -> void:
	g = load("res://zarek/zarek.tscn").instantiate()
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 300000:
		await get_tree().process_frame
	while g.elena == null or g.player == null:
		await get_tree().process_frame
	if OS.get_environment("PERF_CAPAS") != "":
		# ¿cada pieza fusionada de la casa lleva la capa de su planta? (la altura de su caja debe caer en esa planta)
		var mal := 0
		var bien := 0
		for gi in g.mansion.find_children("*", "MeshInstance3D", true, false):
			var mi := gi as MeshInstance3D
			var capas := mi.layers
			var pl := -9
			var pl0 := 9
			for k in 4:
				if capas & (1 << (ZarekMansion.CAPA_ESTRUCTURA + k)) or capas & (1 << (ZarekMansion.CAPA_MUEBLES + k)):
					pl = k - 1
					pl0 = mini(pl0, k - 1)
			if pl == -9:
				continue
			var ab := mi.global_transform * mi.get_aabb()
			var y0 := pl0 * ZarekMansion.LEVEL_H - 0.4
			var y1 := (pl + 1) * ZarekMansion.LEVEL_H + 0.4
			if ab.position.y < y0 - 0.3 or ab.end.y > y1 + 0.3:
				mal += 1
				if mal <= 25:
					print("PERF CAPAS fuera de su planta %d: %s y %.2f..%.2f %s %s" % [pl, mi.name, ab.position.y, ab.end.y, str(ab.get_center().snapped(Vector3.ONE * 0.1)), mi.mesh.resource_name if mi.mesh else ""])
			else:
				bien += 1
		print("PERF CAPAS bien %d  fuera %d" % [bien, mal])
		get_tree().quit()
		return
	var dib := OS.get_environment("PERF_DIB") != ""
	if dib:
		RenderingServer.render_loop_enabled = false
	g._jugar(1)
	while g.state == "intro":
		g._saltar_intro = true
		await get_tree().physics_frame
	for i in 120:
		await get_tree().physics_frame
	var m: ZarekMansion = g.mansion
	# fuera de la celda, en el pasillo del primer piso, con Damián despierto
	var p0 := Vector3(100.0, 4.2, 82.8)
	if g.huida:
		g.huida.set("encadenada", false)
	g.player.global_position = NavigationServer3D.map_get_closest_point(m.get_world_3d().navigation_map, p0)
	var segs := float(OS.get_environment("PERF_S")) if OS.get_environment("PERF_S") != "" else 40.0
	var proc := 0.0
	var fis := 0.0
	var n := 0
	var peor := 0.0
	var t_fin := Time.get_ticks_msec() + int(segs * 1000.0)
	while Time.get_ticks_msec() < t_fin:
		await get_tree().physics_frame
		var a := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		var b := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		proc += a
		fis += b
		peor = maxf(peor, a + b)
		n += 1
	print("PERF procesos %.2f ms  física %.2f ms  peor %.1f ms  (%d fotogramas)" % [proc / n, fis / n, peor, n])
	if g.has_method("perf_volcar"):
		g.perf_volcar(n)
	# quién procesa cada fotograma
	var por := {}
	var pila: Array = [get_tree().root]
	var cuerpos := 0
	var dormidos := 0
	while not pila.is_empty():
		var nd: Node = pila.pop_back()
		pila.append_array(nd.get_children())
		if nd is RigidBody3D:
			cuerpos += 1
			if (nd as RigidBody3D).sleeping or (nd as RigidBody3D).freeze:
				dormidos += 1
		if nd.is_processing_internal() or nd.is_physics_processing_internal():
			var ki := "interno " + nd.get_class() + (" P" if nd.is_processing_internal() else "") + (" F" if nd.is_physics_processing_internal() else "")
			por[ki] = int(por.get(ki, 0)) + 1
		if nd.is_processing() or nd.is_physics_processing():
			var k := String(nd.get_script().resource_path.get_file()) if nd.get_script() else nd.get_class()
			k += (" P" if nd.is_processing() else "") + (" F" if nd.is_physics_processing() else "")
			por[k] = int(por.get(k, 0)) + 1
	var claves := por.keys()
	claves.sort_custom(func(x, y): return por[x] > por[y])
	for k in claves.slice(0, 25):
		print("PERF procesa %4d  %s" % [por[k], k])
	print("PERF cuerpos con física %d (dormidos o congelados %d)" % [cuerpos, dormidos])
	var cuenta := {}
	for nd6 in get_tree().root.find_children("*", "", true, false):
		var c6 := ""
		if nd6 is Area3D and ((nd6 as Area3D).monitoring or (nd6 as Area3D).monitorable):
			c6 = "Area3D vigilando" if (nd6 as Area3D).monitoring else "Area3D vigilable"
		elif nd6 is RayCast3D and (nd6 as RayCast3D).enabled:
			c6 = "RayCast3D"
		elif nd6 is ShapeCast3D and (nd6 as ShapeCast3D).enabled:
			c6 = "ShapeCast3D"
		elif nd6 is CharacterBody3D or nd6 is NavigationAgent3D or nd6 is VisibleOnScreenNotifier3D or nd6 is StaticBody3D or nd6 is AnimatableBody3D or nd6 is CollisionShape3D or nd6 is Light3D or nd6 is OccluderInstance3D:
			c6 = nd6.get_class()
		if c6 != "":
			cuenta[c6] = int(cuenta.get(c6, 0)) + 1
	print("PERF censo física ", cuenta)
	if g.cercania:
		print("PERF cercania particulas activas %d de %d, sonidos bucle %d activos %d de %d" % [g.cercania.part_activas, g.cercania._part.size(), g.cercania.sonidos_bucle, g.cercania.sonidos_activos, g.cercania._sonidos.size()])
	print("PERF física: activos %d  pares %d  islas %d" % [Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)])
	if OS.get_environment("PERF_CENSO") != "":
		var por_mm := {}
		var por_padre := {}
		for gi in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
			var pa := (gi as Node).get_parent()
			var kp := "%s/%s" % [pa.get_parent().name if pa.get_parent() else "", pa.name]
			if pa.get_script():
				kp += " (" + pa.get_script().resource_path.get_file() + ")"
			por_padre[kp] = int(por_padre.get(kp, 0)) + 1
			if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
				var mmr := (gi as MultiMeshInstance3D).multimesh
				var km := "%s [%d inst]" % [mmr.mesh.resource_name if mmr.mesh else "?", 0]
				km = mmr.mesh.resource_name if mmr.mesh and mmr.mesh.resource_name != "" else str(mmr.mesh)
				var a2: Array = por_mm.get(km, [0, 0])
				a2[0] += 1
				a2[1] += mmr.instance_count
				por_mm[km] = a2
		var kk := por_padre.keys()
		kk.sort_custom(func(x, y): return por_padre[x] > por_padre[y])
		for k in kk.slice(0, 15):
			print("PERF CENSO padre %6d  %s" % [por_padre[k], k])
		var km2 := por_mm.keys()
		km2.sort_custom(func(x, y): return por_mm[x][0] > por_mm[y][0])
		for k in km2.slice(0, 15):
			print("PERF CENSO mm %6d nodos %7d instancias  %s" % [por_mm[k][0], por_mm[k][1], k])
	print("PERF nodos %d  objetos %d" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT)])
	# cuánto cuesta el _process / _physics_process de cada script: se apaga 4 s y se mide la diferencia
	if OS.get_environment("PERF_CADA") != "":
		if OS.get_environment("PERF_SIN_DAMIAN") != "":
			for e5 in [g.elena]:
				e5.set_process(false)
				e5.set_physics_process(false)
		var base := await _medir(4.0)
		print("PERF base %.2f ms" % base)
		var vistos := {}
		var pila2: Array = [get_tree().root]
		var nodos_por: Dictionary = {}
		while not pila2.is_empty():
			var nd2: Node = pila2.pop_back()
			pila2.append_array(nd2.get_children())
			if (nd2.is_processing() or nd2.is_physics_processing()) and nd2.get_script() and nd2 != self:
				var k2 := String(nd2.get_script().resource_path.get_file())
				if not nodos_por.has(k2):
					nodos_por[k2] = []
				(nodos_por[k2] as Array).append(nd2)
		for k2 in nodos_por:
			var estado: Array = []
			for nd3 in nodos_por[k2]:
				estado.append([nd3, nd3.is_processing(), nd3.is_physics_processing()])
				nd3.set_process(false)
				nd3.set_physics_process(false)
			var sin := await _medir(3.0)
			for e3 in estado:
				(e3[0] as Node).set_process(e3[1])
				(e3[0] as Node).set_physics_process(e3[2])
			var con := await _medir(3.0)
			print("PERF CADA %-28s %6.2f ms  (con %.2f, sin %.2f; %d nodos)" % [k2, con - sin, con, sin, (nodos_por[k2] as Array).size()])
		# y lo que procesa el motor por dentro (sonidos 3D, partículas, esqueletos, animaciones)
		var internos := {}
		for nd4 in get_tree().root.find_children("*", "", true, false):
			if nd4.is_processing_internal() or nd4.is_physics_processing_internal():
				var k4 := nd4.get_class()
				if not internos.has(k4):
					internos[k4] = []
				(internos[k4] as Array).append(nd4)
		for k4 in internos:
			var est4: Array = []
			for nd5 in internos[k4]:
				est4.append([nd5, nd5.is_processing_internal(), nd5.is_physics_processing_internal()])
				nd5.set_process_internal(false)
				nd5.set_physics_process_internal(false)
			var sin4 := await _medir(3.0)
			for e4 in est4:
				(e4[0] as Node).set_process_internal(e4[1])
				(e4[0] as Node).set_physics_process_internal(e4[2])
			var con4 := await _medir(3.0)
			print("PERF CADA interno %-20s %6.2f ms  (con %.2f, sin %.2f; %d nodos)" % [k4, con4 - sin4, con4, sin4, (internos[k4] as Array).size()])
	if OS.get_environment("PERF_PUNTO") != "":
		# en un punto: llamadas de dibujo con todo y escondiendo cada grupo (fuera de la casa, sótano, plantas de
		# arriba, planta baja, cuerpos con física, modelos importados, piezas hechas por código)
		var pv := OS.get_environment("PERF_PUNTO").split(",")
		g.player.global_position = Vector3(float(pv[0]), float(pv[1]), float(pv[2]))
		g.player.rotation.y = float(pv[3])
		var casa := Rect2()
		var primero := true
		for sala in m.rooms:
			if String(sala.type) == "jardin" or int(sala.level) < 0:
				continue
			casa = (sala.rect as Rect2) if primero else casa.merge(sala.rect)
			primero = false
		var todos: Array = []
		for gi in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
			if (gi as GeometryInstance3D).is_visible_in_tree():
				todos.append(gi)
		var centro := func(gi: GeometryInstance3D) -> Vector3: return gi.global_transform * gi.get_aabb().get_center()
		var grupos := {
			"fuera": func(gi: GeometryInstance3D) -> bool: var c: Vector3 = centro.call(gi); return not casa.grow(0.5).has_point(Vector2(c.x, c.z)),
			"capa4": func(gi: GeometryInstance3D) -> bool: return gi.layers == 4,
			"sotano": func(gi: GeometryInstance3D) -> bool: return gi.global_position.y < -0.5,
			"arriba": func(gi: GeometryInstance3D) -> bool: return gi.global_position.y > 3.7,
			"baja": func(gi: GeometryInstance3D) -> bool: return gi.global_position.y > -0.5 and gi.global_position.y <= 3.7 and casa.grow(0.5).has_point(Vector2(gi.global_position.x, gi.global_position.z)),
			"multimesh": func(gi: GeometryInstance3D) -> bool: return gi is MultiMeshInstance3D,
			"modelos": func(gi: GeometryInstance3D) -> bool: return gi.owner != null and gi.owner.scene_file_path != "",
			"fusionado": func(gi: GeometryInstance3D) -> bool: return gi.owner == null and gi is MeshInstance3D,
		}
		var base := await _dib_ahora()
		print("PERF PUNTO todo %s" % base)
		var fl: SpotLight3D = g.flash_foco
		g.set_process(false)
		var mask0 := fl.shadow_caster_mask
		fl.shadow_caster_mask = 1
		print("PERF PUNTO linterna solo capa 1 %s" % await _dib_ahora())
		# prueba: cada cosa de dentro de la casa con un bit de su planta; la linterna solo con los de la suya
		var antes := {}
		var nivel_j := m.level_of(g.player.global_position.y + 0.3)
		for gi in todos:
			var gg := gi as GeometryInstance3D
			if gg.layers in [1, 2]:
				var c: Vector3 = centro.call(gg)
				if casa.grow(0.5).has_point(Vector2(c.x, c.z)):
					antes[gg] = gg.layers
					gg.layers = 1 << (10 + clampi(m.level_of(c.y + 0.3) + 1, 0, 3))
		fl.shadow_caster_mask = (1 << (10 + nivel_j + 1)) | 1
		print("PERF PUNTO linterna solo su planta %s (%d separados)" % [await _dib_ahora(), antes.size()])
		for gg in antes:
			gg.layers = antes[gg]
		fl.shadow_caster_mask = mask0
		g.set_process(true)
		var al0: float = g._alcance_linterna
		for alc in [24.0, 18.0, 14.0]:
			g._alcance_linterna = alc
			print("PERF PUNTO linterna %.0f m %s" % [alc, await _dib_ahora()])
		g._alcance_linterna = al0
		var con_sombra: Array = []
		for l in get_tree().root.find_children("*", "Light3D", true, false):
			if (l as Light3D).shadow_enabled and (l as Light3D).is_visible_in_tree():
				con_sombra.append(l)
				(l as Light3D).shadow_enabled = false
		print("PERF PUNTO sin sombras %s  (%d luces con sombra: %s)" % [await _dib_ahora(), con_sombra.size(), ", ".join(con_sombra.map(func(l): return "%s %s alcance %.1f" % [l.get_class(), str((l as Node3D).global_position.snapped(Vector3.ONE * 0.1)), float(l.get("omni_range") if l is OmniLight3D else l.get("spot_range") if l is SpotLight3D else 0.0)]))])
		for l in con_sombra:
			(l as Light3D).shadow_enabled = true
			for l2 in con_sombra:
				if l2 != l:
					(l2 as Light3D).shadow_enabled = false
			print("PERF PUNTO solo sombra de %s %s: %s (mascara %x, capas %x)" % [l.get_class(), str((l as Node3D).global_position.snapped(Vector3.ONE * 0.1)), await _dib_ahora(), (l as Light3D).shadow_caster_mask, (l as Light3D).layers])
			for l2 in con_sombra:
				(l2 as Light3D).shadow_enabled = true
		for nombre in grupos:
			var ocultos: Array = []
			for gi in todos:
				if (grupos[nombre] as Callable).call(gi):
					(gi as GeometryInstance3D).visible = false
					ocultos.append(gi)
			var sin := await _dib_ahora()
			for gi in ocultos:
				(gi as GeometryInstance3D).visible = true
			print("PERF PUNTO sin %-10s %s  (%d ocultos)" % [nombre, sin, ocultos.size()])
	if dib:
		if OS.get_environment("PERF_SIN") == "mm":
			for mm in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
				(mm as Node3D).visible = false
		elif OS.get_environment("PERF_SIN") == "luces":
			for l in get_tree().root.find_children("*", "Light3D", true, false):
				(l as Light3D).shadow_enabled = false
		var hechas := 0
		var maximo := int(OS.get_environment("PERF_DIB_MAX")) if OS.get_environment("PERF_DIB_MAX") != "" else 99
		var salto := int(OS.get_environment("PERF_DIB_DESDE")) if OS.get_environment("PERF_DIB_DESDE") != "" else 0
		var idx := -1
		for sala in m.rooms:
			if String(sala.type) in ["jardin", "tunel"] or int(sala.level) < 0:
				continue
			idx += 1
			if idx < salto:
				continue
			hechas += 1
			if hechas > maximo:
				break
			var rc: Rect2 = sala.rect
			g.player.global_position = Vector3(rc.position.x + 0.8, float(sala.y), rc.position.y + 0.8)
			g.player.rotation.y = atan2(-(rc.size.x - 1.6), -(rc.size.y - 1.6)) + PI
			RenderingServer.render_loop_enabled = true
			for f in 3:
				await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			print("PERF DIB %5d dib %6d objetos %8d prims  %s %s" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), sala.name, str(g.player.global_position.snapped(Vector3.ONE * 0.1))])
	get_tree().quit()

func _medir(segs: float) -> float:
	var total := 0.0
	var n := 0
	var t_fin := Time.get_ticks_msec() + int(segs * 1000.0)
	while Time.get_ticks_msec() < t_fin:
		await get_tree().physics_frame
		total += (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
		n += 1
	return total / maxf(1.0, n)

func _dib_ahora() -> String:
	RenderingServer.render_loop_enabled = true
	for f in 3:
		await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	return "%5d dib %6d obj %8d prims" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)]
