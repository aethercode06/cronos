extends Node
## Fotos del kit modelado en la casa: KIT_FOTOS="puerta:N,arco:N,armario:N,armario_abierto:N,esquina:N" (N = cuál de
## la lista). Salida en /tmp/pf/kit_*.png. Con xvfb + opengl3; de 4 en 4 por proceso (memoria).
var g: ZarekJuego
var cam: Camera3D
var luz: OmniLight3D

func _foto(nombre: String) -> void:
	RenderingServer.render_loop_enabled = true
	for f in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/pf/kit_%s.png" % nombre)
	RenderingServer.render_loop_enabled = false
	print("FOTO ", nombre)

func _mirar(desde: Vector3, hacia: Vector3) -> void:
	cam.global_position = desde
	cam.look_at(hacia, Vector3.UP)
	cam.make_current()
	luz.global_position = desde + Vector3(0, 0.3, 0)

func _libre(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return g.mansion.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _ready() -> void:
	g = load("res://zarek/zarek.tscn").instantiate()
	g.set_meta("diag", true)
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 400000:
		await get_tree().process_frame
	while g.elena == null or g.player == null:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	g._explorar()
	for i in 30:
		await get_tree().physics_frame
	for l in g.find_children("*", "Light3D", true, false):
		(l as Light3D).shadow_enabled = false
	get_viewport().positional_shadow_atlas_size = 1024
	for cl in g.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	cam = Camera3D.new()
	cam.fov = 70
	cam.far = 14.0
	g.mansion.add_child(cam)
	luz = OmniLight3D.new()
	luz.omni_range = 9.0
	luz.light_energy = 2.2
	g.mansion.add_child(luz)
	DirAccess.make_dir_recursive_absolute("/tmp/pf")
	var m := g.mansion
	var puertas: Array = []
	var arcos: Array = []
	for d in m.doors:
		if d.has("pivot2") or int(d.get("level", 0)) > 1:
			continue
		(arcos if d.get("arco", false) else puertas).append(d)
	var armarios: Array = []
	for w in m.wardrobes:
		if not w.has("tipo") and m.inside_house(w.pos):
			armarios.append(w)
	for pedido in OS.get_environment("KIT_FOTOS").split(",", false):
		var tipo := pedido.get_slice(":", 0)
		var k := int(pedido.get_slice(":", 1))
		match tipo:
			"puerta", "arco":
				var lista: Array = puertas if tipo == "puerta" else arcos
				if k >= lista.size():
					continue
				var d: Dictionary = lista[k]
				var c: Vector3 = d.pos
				var nrm := Vector3(0, 0, 1) if d.horiz else Vector3(1, 0, 0)
				var along := Vector3(1, 0, 0) if d.horiz else Vector3(0, 0, 1)
				for lado: float in [1.0, -1.0]:
					var desde := c + nrm * lado * 2.4 + along * 0.7 + Vector3(0, 1.55, 0)
					if m.room_at(desde) >= 0 and _libre(desde, c + Vector3(0, 1.3, 0) + nrm * lado * 0.3):
						_mirar(desde, c + Vector3(0, 1.25, 0))
						break
				await _foto("%s_%d" % [tipo, k])
			"armario", "armario_abierto":
				if k >= armarios.size():
					continue
				var w: Dictionary = armarios[k]
				var fr: Vector3 = ((w.pos as Vector3) - (w.inside as Vector3)).normalized()
				var lado := fr.cross(Vector3.UP)
				if tipo == "armario_abierto":
					g._puertas_armario(w, true, 30.0)
					for i in 30:
						await get_tree().physics_frame
				_mirar((w.pos as Vector3) + fr * 0.9 + lado * 0.7 + Vector3(0, 1.5, 0), (w.inside as Vector3) + Vector3(0, 1.25, 0))
				await _foto("%s_%d" % [tipo, k])
			"ventana", "fachada":
				var vs: Array = []
				for v in m.ventanas_info:
					if (v.inward as Vector3) != Vector3.ZERO and m.level_of((v.c as Vector3).y + 0.3) in [0, 1]:
						vs.append(v)
				if k >= vs.size():
					continue
				var v: Dictionary = vs[k]
				var cv: Vector3 = v.c
				var iw: Vector3 = v.inward
				var lado := iw.cross(Vector3.UP)
				if tipo == "ventana":
					_mirar(cv + iw * 2.6 + lado * 0.6 + Vector3(0, 1.6, 0), cv + Vector3(0, 1.8, 0))
				else:
					_mirar(cv - iw * 4.5 + lado * 1.2 + Vector3(0, 1.9, 0), cv + Vector3(0, 2.0, 0))
				await _foto("%s_%d" % [tipo, k])
			"esquina":
				# desde el centro de una sala hacia una esquina
				var salas: Array = []
				for r in m.rooms:
					if int(r.level) in [0, 1] and String(r.type) in ["sala", "dormitorio"] and (r.rect as Rect2).size.x > 3.5 and (r.rect as Rect2).size.y > 3.5:
						salas.append(r)
				if k >= salas.size():
					continue
				var r: Dictionary = salas[k]
				var rc: Rect2 = r.rect
				var y := float(r.y)
				_mirar(Vector3(rc.get_center().x, y + 1.6, rc.get_center().y), Vector3(rc.position.x + 0.2, y + 1.2, rc.position.y + 0.2))
				await _foto("esquina_%d" % k)
	print("FOTOS OK")
	get_tree().quit()
