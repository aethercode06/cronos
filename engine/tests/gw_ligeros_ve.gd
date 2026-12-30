extends Node3D
## Las copias ligeras al lado de los modelos del importador, a la distancia y con los puntos con que se ven en el teléfono (1700 de ancho por dentro).
## LV=trozo,del,nombre (o LV_N=20: las que más ahorran) LV_D=1,2.5,5 LV_FOTOS=carpeta. xvfb + opengl3 --resolution 1700x800
func _ready() -> void:
	var de := OS.get_environment("LV_FOTOS")
	DirAccess.make_dir_recursive_absolute(de)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.09, 0.09, 0.1)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.55, 0.6)
	env.environment.ambient_light_energy = 0.5
	add_child(env)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 84.0
	cam.near = 0.05
	add_child(cam)
	cam.make_current()
	var so := DirectionalLight3D.new()
	so.rotation_degrees = Vector3(-35, 40, 0)
	so.light_energy = 1.1
	so.shadow_enabled = true
	add_child(so)
	get_viewport().mesh_lod_threshold = 2.5 * get_viewport().size.x / 3088.0
	get_viewport().msaa_3d = Viewport.MSAA_2X
	var li: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://greywood/ligeros/lista.json"))
	var van: Array = JSON.parse_string(FileAccess.get_file_as_string("/tmp/lig/van.json"))
	var quiero := OS.get_environment("LV").split(",", false)
	var n := 0
	var tope := int(OS.get_environment("LV_N")) if OS.get_environment("LV_N") != "" else 999
	for d: Dictionary in van:
		var ruta := String(d["malla"]).get_slice("::", 0)
		if not quiero.is_empty() and not Array(quiero).any(func(x): return x in ruta): continue
		if n >= tope: break
		n += 1
		var ps: Node3D = (load(ruta) as PackedScene).instantiate()
		var mi: MeshInstance3D = null
		for g in [ps] + ps.find_children("*", "MeshInstance3D", true, false):
			if g is MeshInstance3D and (g as MeshInstance3D).mesh and (g as MeshInstance3D).mesh.resource_path == String(d["malla"]): mi = g
		if mi == null: continue
		var m: ArrayMesh = mi.mesh
		var cl := GwLigero.clave(m)
		if not li.has(cl):
			print("LV sin copia: ", cl)
			continue
		var nu: ArrayMesh = load("res://greywood/ligeros/" + String(li[cl]))
		for i in nu.get_surface_count(): nu.surface_set_material(i, m.surface_get_material(i))
		var e := float(d["escala"])
		var c := MeshInstance3D.new()
		add_child(c)
		c.scale = Vector3.ONE * e
		var ab := m.get_aabb()
		var ims := []
		for dist in OS.get_environment("LV_D").split(",", false):
			for q in [m, nu]:
				c.mesh = q
				c.rotation.y = 0.6
				var r := ab.size.length() * 0.5 * e
				c.position = -(c.transform.basis * ab.get_center())
				cam.position = Vector3(0, r * 0.35, float(dist) + r)
				cam.look_at(Vector3.ZERO)
				for k in 3: await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var im := get_viewport().get_texture().get_image()
				# lo que ocupa, recortado y ampliado a 420 de alto
				var px := int(clampf(r * 2.2 / ((float(dist) + r) * 2.0 * tan(deg_to_rad(42.0))) * im.get_width(), 60, 800))
				var cen := cam.unproject_position(Vector3.ZERO)
				var rc := Rect2i(int(cen.x) - px / 2, int(cen.y) - px / 2, px, px).intersection(Rect2i(0, 0, im.get_width(), im.get_height()))
				var t := im.get_region(rc)
				t.resize(420, 420, Image.INTERPOLATE_NEAREST if px < 300 else Image.INTERPOLATE_BILINEAR)
				t.convert(Image.FORMAT_RGB8)
				ims.append(t)
		var h := Image.create(420 * ims.size() + 6 * ims.size(), 420, false, Image.FORMAT_RGB8)
		for k in ims.size(): h.blit_rect(ims[k], Rect2i(0, 0, 420, 420), Vector2i(k * 426, 0))
		h.save_jpg("%s/%03d_%s_%s.jpg" % [de, n, ruta.get_file().get_basename(), String(d["f"])], 0.9)
		print("LV ", n, " ", ruta.get_file(), " ", d["f"])
		c.queue_free()
		ps.free()
	get_tree().quit()
