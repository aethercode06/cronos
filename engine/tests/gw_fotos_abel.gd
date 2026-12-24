extends "res://tests/gw_relato.gd"
## Las fotos del carrete de Abel, hechas dentro de la casa de verdad con los cinco vivos (tools/amigos/vivos.py → /tmp/am/vivos).
## RE_FOTOS=<carpeta> [FA=1,3] con xvfb + opengl3; después tools/greywood/fotos_abel.py las pasa a papel.
const V := "/tmp/am/vivos/%s.glb"
var cam: Camera3D
var luz: SpotLight3D

func _ver(_q: String) -> void:
	pass

func persona(n: String, p: Vector3, yaw: float) -> Node3D:
	var g := GLTFDocument.new()
	var s := GLTFState.new()
	g.append_from_file(V % n, s)
	var o: Node3D = g.generate_scene(s)
	add_child(o)
	for mi in o.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.ignore_occlusion_culling = true
		for i in m.mesh.get_surface_count():
			var mt := m.get_active_material(i) as BaseMaterial3D
			if mt:
				mt.metallic = 0.0
				mt.albedo_color = Color(0.4, 0.4, 0.4)
				mt.roughness = maxf(mt.roughness, 0.7)
				if mt.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					mt.alpha_scissor_threshold = 0.4
					mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	o.global_position = p
	o.rotation.y = yaw
	return o

func damian(p: Vector3, yaw: float, anim: String, t: float, arma := "") -> void:
	var dm: GwDamian = gw.damian
	dm.set_physics_process(false)
	dm.set_process(false)
	dm.escena = true
	dm.global_position = p
	dm.rotation.y = yaw + PI
	dm.model.toma(arma)
	dm.model.haz(anim, 0.0)
	dm.model.anim.seek(t, true)
	dm.model.anim.speed_scale = 0.0

func saca(n: int, o: Vector3, m: Vector3, fov: float, e := 7.0, rueda := 0.0) -> void:
	cam.global_position = o
	cam.look_at(m)
	cam.rotate_object_local(Vector3.BACK, rueda)
	cam.fov = fov
	cam.current = true
	luz.global_transform = cam.global_transform
	luz.global_position += cam.global_basis * Vector3(-0.09, 0.12, 0.02)
	luz.light_energy = e
	pl.global_position = Vector3(o.x, o.y - 1.6, o.z)
	for i in 40:
		pl.velocity = Vector3.ZERO
		await get_tree().process_frame
	gw.ui.visible = false
	gw.touch.visible = false
	pa.capa.visible = false
	pa.diario.visible = false
	if gw.evan:
		gw.evan.mano.raiz.visible = false
	cam.current = true
	await foto("f%d" % n)

func _parte1() -> void:
	var cuales := OS.get_environment("FA")
	await _prepara()
	re.aplicar({"fase": 22, "radio": true, "bateria": 100.0, "hechos": {"olla": true, "mesa": true, "tomas": true, "ojos": true, "titulo1": true}})
	gw.flash.visible = false
	pl.frozen = true
	pl._shape.disabled = true
	pl.altura_fija = true
	cam = Camera3D.new()
	add_child(cam)
	cam.near = 0.05
	cam.far = 90
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	luz = SpotLight3D.new()
	add_child(luz)
	luz.spot_angle = 62
	luz.spot_range = 16
	luz.spot_attenuation = 0.8
	luz.shadow_enabled = true
	var si := func(k): return cuales == "" or str(k) in cuales.split(",")
	if si.call(1):
		var y := 0.0
		persona("tomas_pie2", Vector3(-1.75, y, 16.4), 0.15)
		persona("nora_pie", Vector3(-1.05, y, 16.1), 0.05)
		persona("evan_pie", Vector3(-0.3, y, 16.35), 0.0)
		persona("ines_pie2", Vector3(0.4, y, 16.1), -0.12)
		persona("abel_pie", Vector3(1.15, y, 16.5), -0.2)
		await saca(1, Vector3(-0.3, 1.5, 19.9), Vector3(-0.3, 1.62, 16.0), 44, 8.0)
	if si.call(2):
		await _cena()
	if si.call(3):
		damian(Vector3(7.95, 0.82, -8.05), atan2(-0.95, -0.3), "abre", 0.6)
		re._pon("greywood/hogar/pastillas", GwRelato.OLLA + Vector3(0.33, 0.0, 0.18), 0.4)
		await saca(3, Vector3(6.25, 2.2, -7.1), GwRelato.OLLA + Vector3(0.22, 0.28, 0.1), 46, 3.0, 0.05)
	if si.call(4):
		damian(Vector3(0, -30, 0), 0, "quieto", 0)
		persona("ines_armario", Vector3(-1.85, 0.82, -3.55), -0.95)
		await saca(4, Vector3(0.35, 2.12, -1.75), Vector3(-1.95, 1.8, -3.45), 46, 4.0, -0.04)
	if si.call(5):
		var d: Dictionary = gw.puertas.por_id("0:4.5:-1")
		gw.puertas.abrir(d, true, Vector3(4.5, 0.8, 0.6))
		await espera(func(): return false, 1.6)
		var n := persona("ines_baja", Vector3(4.5, 0.0, -2.35), PI)
		var r: Node3D = re._pon("greywood/hogar/radio_mano", Vector3.ZERO, 0.0)
		r.reparent(n)
		r.transform = Transform3D(Basis(), Vector3(-0.053, 1.13, 0.363))
		await saca(5, Vector3(4.62, 2.35, -0.55), Vector3(4.45, 0.75, -2.7), 58, 4.0, 0.06)
	if si.call(6):
		damian(Vector3(-9.6, 7.92, 5.0), 0.0, "quieto", 0.4)
		await saca(6, Vector3(-9.42, 9.42, 5.62), Vector3(-9.62, 9.62, 5.0), 62, 1.6, 0.16)

func _cena() -> void:
	persona("ines_mesa", Vector3(6.0, 0.8, 4.2), 0.25)
	persona("tomas_mesa2", Vector3(7.5, 0.8, 4.2), 0.1)
	persona("nora_mesa", Vector3(9.0, 0.8, 4.2), -0.15)
	persona("evan_mesa", Vector3(10.0, 0.8, 4.25), -0.3)
	var d: Dictionary = gw.puertas.por_id("0:8:2")
	if not d["abierta"]:
		gw.puertas._poner(d, 1.9)
		d["abierta"] = true
	for q in gw.find_children("*", "Node3D", true, false):
		var p: Vector3 = (q as Node3D).global_position
		if p.y > 1.5 and p.y < 1.75 and p.x > 5.0 and p.x < 11.3 and p.z > 4.2 and p.z < 6.7 and ["candel", "skull", "jamon", "huesos"].any(func(k): return k in String(q.name).to_lower() or k in String((q as Node).scene_file_path)):
			(q as Node3D).visible = false
	damian(Vector3(8.25, 0.82, 1.0), 0.0, "quieto", 0.3)
	await saca(2, Vector3(8.05, 2.3, 7.7), Vector3(8.0, 1.75, 4.2), 50, 5.0, 0.03)

func _parte2() -> void:
	pass
func _parte3() -> void:
	pass
func _parte4() -> void:
	pass
