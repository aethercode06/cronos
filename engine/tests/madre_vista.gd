extends Node3D
## Vídeo y fotos de la madre: MV="<gesto>@<segundo>;…" (gesto! = de golpe) MV_ANIM=presenta MV_CAM="x,y,z,mx,my,mz,fov"
## MV_FOTO=carpeta MV_T="1,2.5"   o   MV_VIDEO=carpeta MV_FIN=9.9 (un jpg por fotograma: --write-movie saca los colores mal)
var m: GwMadreModelo
var t := 0.0
var cam: Camera3D
var pasos: Array = []
var fotos: Array = []
var _haciendo := false
var _nf := 0
var _giro := Node3D.new()      # cámara, luces y pared giran juntas alrededor de ella
var _giros: Array = []
var _mira := 1.45

func _luz(p: Vector3, c: Color, e: float, ang: float, som := false) -> void:
	var l := SpotLight3D.new()
	_giro.add_child(l)
	l.position = p
	l.look_at(Vector3(0, _mira, 0))
	l.light_color = c
	l.light_energy = e
	l.spot_angle = ang
	l.spot_range = 9.0
	l.shadow_enabled = som

func _ready() -> void:
	add_child(_giro)
	if OS.get_environment("MV_ENTERA") != "":
		_mira = 0.95
	_giros = _nums("MV_GIROS", "0")      # grados por foto
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.02, 0.021, 0.023)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.45, 0.5, 0.58)
	we.environment.ambient_light_energy = 0.14
	we.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(we)
	m = GwMadreModelo.new()
	add_child(m)
	_luz(Vector3(0.35, 2.15, 2.5) * (1.0 if _mira > 1.0 else 1.25), Color(1, 0.93, 0.86), 3.6 if _mira > 1.0 else 6.5, 32.0, true)
	_luz(Vector3(-1.6, 2.4, -1.3), Color(0.6, 0.74, 1), 0.9, 40.0)
	_luz(Vector3(1.8, 1.5, -1.0), Color(0.6, 0.74, 1), 0.6, 40.0)
	var pared := MeshInstance3D.new()
	pared.mesh = QuadMesh.new()
	(pared.mesh as QuadMesh).size = Vector2(9, 6)
	pared.position = Vector3(0, 2, -1.7)
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.09, 0.085, 0.075)
	pared.material_override = pm
	_giro.add_child(pared)
	var piso := MeshInstance3D.new()
	piso.mesh = PlaneMesh.new()
	(piso.mesh as PlaneMesh).size = Vector2(12, 12)
	piso.material_override = pm
	add_child(piso)
	cam = Camera3D.new()
	_giro.add_child(cam)
	var c := _nums("MV_CAM", "0,1.45,0.95,0,1.46,0,44")
	cam.position = Vector3(c[0], c[1], c[2])
	cam.look_at(Vector3(c[3], c[4], c[5]))
	cam.fov = c[6]
	for q in OS.get_environment("MV").split(";", false):
		pasos.append([float(q.get_slice("@", 1)), q.get_slice("@", 0)])
	var an := OS.get_environment("MV_ANIM")
	if an != "" and m.anim:
		m.anim.play(an)
	if OS.get_environment("MV_FOTO") != "":
		fotos = Array(OS.get_environment("MV_T").split(",")).map(func(x: String) -> float: return float(x))

func _nums(k: String, d: String) -> Array:
	var s := OS.get_environment(k)
	return Array((s if s != "" else d).split(",")).map(func(x: String) -> float: return float(x))

func _process(d: float) -> void:
	t += d
	if OS.get_environment("MV_FOTO") != "" and t > 0.3:      # solo dibuja cuando toca foto
		RenderingServer.render_loop_enabled = _haciendo or (fotos.size() > 0 and t >= float(fotos[0]) - 0.07)
	while pasos.size() > 0 and t >= pasos[0][0]:
		var g: String = pasos.pop_front()[1]
		m.gesto(g.trim_suffix("!"), 14.0 if g.ends_with("!") else 3.0)
	if OS.get_environment("MV_VIDEO") != "" and t >= 0.5:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/f_%04d.jpg" % [OS.get_environment("MV_VIDEO"), _nf], 0.95)
		_nf += 1
	if fotos.size() > 0 and _giros.size() > 0 and not _haciendo and t >= float(fotos[0]) - 0.1:
		_giro.rotation_degrees.y = _giros[0]
	if fotos.size() > 0 and t >= fotos[0]:
		var k: float = fotos.pop_front()
		_haciendo = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/m_%.1f.jpg" % [OS.get_environment("MV_FOTO"), k], 0.93)
		_haciendo = false
		if _giros.size() > 1:
			_giros.pop_front()
		if fotos.is_empty():
			get_tree().quit()
	var fin := OS.get_environment("MV_FIN")
	if fin != "" and t > float(fin):
		get_tree().quit()
