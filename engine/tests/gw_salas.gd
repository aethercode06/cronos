extends "res://tests/gw_quien.gd"
## ¿GwSalas quita algo que se ve? Cientos de puntos de vista al azar (de pie, agachado, junto a las puertas, fuera), con las puertas abiertas o
## cerradas a suerte. Cada cosa se pinta de un color y se compara la imagen con todo puesto y con lo de las otras salas quitado.
## SA_N=puntos SA_SEMILLA=n SA_FOTOS=carpeta (las que fallan) SA_SITIO="x,y,z,giro,cabeceo" (uno). Con xvfb, --resolution 320x148.
## → «SALAS OK» y cuánto se quita de media.
var _rng := RandomNumberGenerator.new()

func _punto(sa: GwSalas) -> Vector3:
	var m := _rng.randf()
	if m < 0.10:                                     # fuera, cerca de la casa
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(12.0, 30.0)
		return Vector3(cos(a) * r * 1.2, 1.65, sin(a) * r)
	if m < 0.30:                                     # en una puerta o junto a ella
		var x: Array = sa.pasos[_rng.randi() % sa.pasos.size()]
		if not x[2] is Rect2 and not x[6]:
			var c: Vector2 = ((x[2] as Vector2) + (x[3] as Vector2)) * 0.5
			var i: int = x[0] if x[0] != GwSalas.FUERA else x[1]
			var q := c + (x[5] as Vector2) * _rng.randf_range(-1.2, 1.2)
			return Vector3(q.x, float(sa.salas[i][3]) + _rng.randf_range(0.6, 1.65), q.y)
	for k in 200:
		var s: Array = sa.salas[_rng.randi() % sa.salas.size()]
		var ca: Rect2 = (s[5] as Rect2).grow(-0.25)
		var p := ca.position + Vector2(_rng.randf(), _rng.randf()) * ca.size
		if Geometry2D.is_point_in_polygon(p, s[2]):
			return Vector3(p.x, float(s[3]) + (1.62 if _rng.randf() < 0.7 else _rng.randf_range(0.4, 1.2)), p.y)
	return Vector3(0, 2.4, 0)

func _parte1() -> void:
	await _prepara()
	RenderingServer.render_loop_enabled = false
	gw.cal.midiendo = true
	_rng.seed = int(OS.get_environment("SA_SEMILLA")) if OS.get_environment("SA_SEMILLA") != "" else 7
	var vp := get_viewport()
	carga(SITIOS["vestibulo"][0], {"nora": true, "hoja": true, "abel": true})
	re.recolocar()
	for i in 120:
		await get_tree().physics_frame
	Engine.time_scale = 0.0
	gw.process_mode = Node.PROCESS_MODE_DISABLED
	var sa: GwSalas = gw.salas
	sa.process_mode = Node.PROCESS_MODE_DISABLED
	sa.fija = true
	vp.scaling_3d_scale = 1.0
	vp.msaa_3d = Viewport.MSAA_DISABLED
	for x: Light3D in gw.find_children("*", "Light3D", true, false): x.visible = false
	for k in gw.interior.plantas: (gw.interior.plantas[k] as Node3D).visible = true
	gw.alcance.todo()
	for n in ["Evan", "Damian", "Madre", "BosqueReal", "Niebla", "Clima", "terreno", "veg"]:
		var x := gw.get_node_or_null(n)
		if x is Node3D: (x as Node3D).visible = false
	gw.player.visible = false
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 78.0
	cam.near = 0.05
	cam.far = 90.0
	cam.make_current()
	var ids := []
	for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or g.layers == 0 or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		if g is GPUParticles3D or g is CPUParticles3D or g is Label3D:
			g.visible = false
			continue
		if g is MeshInstance3D and (g as MeshInstance3D).skin != null: continue
		if _claro(g):                                # cristales y visillos: dejan ver lo de detrás
			g.visible = false
			continue
		var k := ids.size() + 1
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.disable_fog = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color((k & 15) / 15.0, ((k >> 4) & 15) / 15.0, ((k >> 8) & 15) / 15.0)
		g.material_override = m
		ids.append(g)
	var e: Environment = gw.env
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = 1.0
	e.glow_enabled = false
	e.adjustment_enabled = false
	e.fog_enabled = false
	for x in gw.find_children("*", "CanvasLayer", true, false): x.visible = false
	printerr("SA %d cosas pintadas · %d en salas" % [ids.size(), sa._nodo.size()])
	RenderingServer.render_loop_enabled = true
	if OS.get_environment("SA_ANDA") != "":
		await _anda(sa, cam, vp, ids)
		get_tree().quit()
		return
	var malos := {}
	var n := int(OS.get_environment("SA_N")) if OS.get_environment("SA_N") != "" else 200
	var su := [0, 0, 0, 0]
	var fallan := 0
	var t0 := Time.get_ticks_msec()
	for j in n:
		for d in gw.puertas.puertas:
			gw.puertas._poner(d, 0.0 if _rng.randf() < 0.45 else _rng.randf_range(0.1, 1.7) * (1.0 if _rng.randf() < 0.5 else -1.0))
		var p := _punto(sa)
		var giro := _rng.randf() * TAU
		var cab := _rng.randf_range(-0.55, 0.55)
		if OS.get_environment("SA_SITIO") != "":
			var q := OS.get_environment("SA_SITIO").split_floats(",")
			p = Vector3(q[0], q[1], q[2])
			giro = deg_to_rad(q[3])
			cab = deg_to_rad(q[4])
		cam.global_position = p
		cam.rotation = Vector3(cab, giro, 0)
		sa.todo()
		var a := await _foto(vp)
		var ca := RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var ta := RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		var v := sa.solo(p)
		var b := await _foto(vp)
		var cb := RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var tb := RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		su[0] += ca; su[1] += ta; su[2] += cb; su[3] += tb
		var da := a.get_data()
		var db := b.get_data()
		if da != db:
			var falta := {}
			for i in range(0, da.size(), 3):
				if da[i] != db[i] or da[i + 1] != db[i + 1] or da[i + 2] != db[i + 2]:
					var k := int(round(da[i] / 17.0)) | int(round(da[i + 1] / 17.0)) << 4 | int(round(da[i + 2] / 17.0)) << 8
					falta[k] = falta.get(k, 0) + 1
			var t := 0
			var l := PackedStringArray()
			for k in falta:
				t += falta[k]
				if k >= 1 and k <= ids.size():
					var g: GeometryInstance3D = ids[k - 1]
					var c := sa._nodo.find(g)
					l.append("%s ×%d [%s]" % [String(gw.get_path_to(g)).right(46), falta[k], sa.nombres(sa._ma[c]) if c >= 0 else "?"])
			if t >= 3:
				fallan += 1
				printerr("SA MAL %d · %.2f,%.2f,%.2f,%.0f,%.0f · en %s · %d puntos · ve: %s" % [j, p.x, p.y, p.z, rad_to_deg(giro), rad_to_deg(cab), sa.nombres(1 << maxi(sa.sala_en(p.x, p.z, p.y), 0)) if sa.sala_en(p.x, p.z, p.y) >= 0 else "fuera", t, sa.nombres(v)])
				for x in l.slice(0, 4): printerr("SA      ", x)
				if OS.get_environment("SA_FOTOS") != "":
					a.save_png("%s/%03d_a.png" % [OS.get_environment("SA_FOTOS"), j])
					b.save_png("%s/%03d_b.png" % [OS.get_environment("SA_FOTOS"), j])
		if OS.get_environment("SA_SITIO") != "": break
	printerr("SA media: %d → %d llamadas · %dk → %dk triángulos · %.1f s" % [su[0] / n, su[2] / n, su[1] / n / 1000, su[3] / n / 1000, (Time.get_ticks_msec() - t0) / 1000.0])
	printerr("SALAS OK · %d puntos" % n if fallan == 0 else "SALAS MAL · %d de %d" % [fallan, n])
	get_tree().quit()

func _foto(vp: Viewport) -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	return im

func _claro(g: GeometryInstance3D) -> bool:
	var l := [g.material_override]
	if g is MeshInstance3D and (g as MeshInstance3D).mesh:
		for i in (g as MeshInstance3D).mesh.get_surface_count(): l.append((g as MeshInstance3D).get_active_material(i))
	for m in l:
		if m is BaseMaterial3D and (m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA: return true
		if m is ShaderMaterial and (m as ShaderMaterial).shader and ("blend_" in (m as ShaderMaterial).shader.code or "depth_draw_never" in (m as ShaderMaterial).shader.code): return true
	return "cortina" in String(g.name) or "vidrio" in String(g.name)

## Corriendo por la casa con todo en marcha (lo que se pone y se quita mientras se anda): cada pocos fotogramas se compara con todo puesto.
func _anda(sa: GwSalas, cam: Camera3D, vp: Viewport, ids: Array) -> void:
	sa.process_mode = Node.PROCESS_MODE_ALWAYS
	sa.fija = false
	for d in gw.puertas.puertas:
		gw.puertas._poner(d, 0.0)
	var en := sa._por_nombre("Vestíbulo y escalera principal", "0")
	var p := Vector3(-0.5, 2.4, 6.0)
	var giro := 0.0
	var fallan := 0
	var miradas := 0
	var n := int(OS.get_environment("SA_ANDA"))
	var f := 0
	var su := 0
	var sm := 0
	var giros := {}
	var t_us := 0
	while f < n:
		var ops: Array = sa._de[en].filter(func(x): return not x[6] and (x[0] if x[1] == en else x[1]) != GwSalas.FUERA)
		if ops.is_empty(): break
		var x: Array = ops[_rng.randi() % ops.size()]
		var otra: int = x[0] if x[1] == en else x[1]
		var so: Array = sa.salas[otra]
		var c2: Vector2 = (x[2] as Rect2).get_center() if x[2] is Rect2 else ((x[2] as Vector2) + (x[3] as Vector2)) * 0.5
		var ruta := [Vector3(c2.x, p.y, c2.y)]
		if x[2] is Rect2: ruta.append(Vector3(c2.x, float(so[3]) + 1.6, c2.y))
		for k in 50:
			var ca: Rect2 = (so[5] as Rect2).grow(-0.4)
			var q := ca.position + Vector2(_rng.randf(), _rng.randf()) * ca.size
			if Geometry2D.is_point_in_polygon(q, so[2]):
				ruta.append(Vector3(q.x, float(so[3]) + (1.6 if _rng.randf() < 0.8 else 0.9), q.y))
				break
		var v := 4.9 if _rng.randf() < 0.6 else 2.2
		for m: Vector3 in ruta:
			while p.distance_to(m) > 0.1 and f < n:
				p = p.move_toward(m, v / 60.0 * 2.0)
				if x[4] >= 0 and Vector2(p.x - c2.x, p.z - c2.y).length() < 1.6:      # la puerta se abre al llegar
					giros[x[4]] = [giros.get(x[4], [0.0])[0], 1.55, 0]
				for d in giros.keys():
					var gi: Array = giros[d]
					gi[0] = move_toward(gi[0], gi[1], 0.16)
					gi[2] += 1
					if gi[2] > 40 and gi[1] > 0.0: gi[1] = 0.0                       # y se cierra sola al rato
					gw.puertas._poner(gw.puertas.puertas[d], gi[0])
					if gi[1] == 0.0 and gi[0] == 0.0: giros.erase(d)
				var yo := atan2(-(m.x - p.x), -(m.z - p.z)) if Vector2(m.x - p.x, m.z - p.z).length() > 0.05 else giro
				giro = lerp_angle(giro, yo + sin(f * 0.13) * 0.9, 0.2)
				cam.global_position = p
				cam.rotation = Vector3(sin(f * 0.07) * 0.35, giro, 0)
				f += 1
				var us := Time.get_ticks_usec()
				if f % 5 != 0:
					await get_tree().process_frame
					continue
				var a := await _foto(vp)
				sa.fija = true
				su += sa.n_ocultas
				sm += 1
				for k in sa._nodo.size():
					if sa._oculta[k] and is_instance_valid(sa._nodo[k]) and (sa._nodo[k] as Node3D).is_visible_in_tree(): RenderingServer.instance_set_visible(sa._rid[k], true)
				var b := await _foto(vp)
				for k in sa._nodo.size():
					if sa._oculta[k] and is_instance_valid(sa._nodo[k]): RenderingServer.instance_set_visible(sa._rid[k], false)
				sa.fija = false
				miradas += 1
				var da := a.get_data()
				var db := b.get_data()
				if da == db: continue
				var falta := {}
				for i in range(0, da.size(), 3):
					if da[i] != db[i] or da[i + 1] != db[i + 1] or da[i + 2] != db[i + 2]:
						var k := int(round(db[i] / 17.0)) | int(round(db[i + 1] / 17.0)) << 4 | int(round(db[i + 2] / 17.0)) << 8
						falta[k] = falta.get(k, 0) + 1
				var t := 0
				for k in falta: t += falta[k]
				if t < 25: continue
				fallan += 1
				printerr("SA MAL fotograma %d · %s giro %.0f · de %s a %s · %d puntos" % [f, p, rad_to_deg(giro), sa.salas[en][0], so[0], t])
				for k in falta:
					if falta[k] > 8 and k >= 1 and k <= ids.size():
						var g: GeometryInstance3D = ids[k - 1]
						var c := sa._nodo.find(g)
						printerr("SA      %s ×%d [%s]" % [String(gw.get_path_to(g)).right(46), falta[k], sa.nombres(sa._ma[c]) if c >= 0 else "?"])
				if OS.get_environment("SA_FOTOS") != "":
					a.save_png("%s/%05d_b.png" % [OS.get_environment("SA_FOTOS"), f])
					b.save_png("%s/%05d_a.png" % [OS.get_environment("SA_FOTOS"), f])
		en = otra
	printerr("SA andando: %d fotogramas, %d miradas, de media %d cosas quitadas de %d" % [f, miradas, su / maxi(1, sm), sa._nodo.size()])
	printerr("SALAS ANDANDO OK" if fallan == 0 else "SALAS ANDANDO MAL · %d" % fallan)
