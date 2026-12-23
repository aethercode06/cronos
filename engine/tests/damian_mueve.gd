extends Node3D
## Las animaciones de Damian, una detrás de otra, con cada arma.
## DM_FOTOS=carpeta DM_T="toma:segundo,…" fotos sueltas · DM_VIDEO=carpeta un jpg por fotograma (con --fixed-fps 30) · DM_CLARO=1 más luz
# título, animación, arma, segundos, cámara [ángulo, distancia, altura, fov], veces
## DM_SOLO=anda solo el caminar, desde cuatro sitios · DM_SOLO=arreglos de cerca, por donde se metían los brazos
var TOMAS_ANDA := [
	["DE FRENTE", "anda", "machete", 5.0, [0.0, 3.6, 1.2, 40.0]],
	["DE LADO", "anda", "machete", 6.0, [1.5, 3.4, 1.05, 42.0]],
	["POR DETRAS", "anda", "machete", 4.0, [3.05, 3.5, 1.35, 40.0]],
	["EN DIAGONAL", "anda", "hacha", 5.0, [0.65, 3.5, 1.2, 42.0]],
	["CON LA MOTOSIERRA", "anda", "motosierra", 4.0, [-0.5, 3.5, 1.2, 42.0]],
]
var TOMAS_ARREGLOS := [
	["MOTOSIERRA, DE CERCA", "quieto", "motosierra", 4.0, [-0.5, 2.0, 1.25, 42.0]],
	["CAMINA CON LA MOTOSIERRA", "anda", "motosierra", 4.0, [-0.5, 3.0, 1.15, 42.0]],
	["POR SU BRAZO IZQUIERDO", "anda", "motosierra", 4.0, [0.8, 2.7, 1.2, 42.0]],
	["POR SU BRAZO DERECHO", "anda", "motosierra", 3.2, [-1.4, 2.7, 1.2, 42.0]],
	["CORRE CON LA MOTOSIERRA", "corre", "motosierra", 2.8, [0.4, 3.4, 1.1, 42.0]],
	["CORTE CON LA MOTOSIERRA", "golpe", "motosierra", 4.4, [0.35, 3.6, 1.2, 42.0]],
	["GOLPE A DOS MANOS", "golpe_2", "hacha", 2.6, [-0.6, 4.2, 1.3, 42.0]],
	["GOLPE A DOS MANOS, DE LADO", "golpe_2", "hacha", 2.6, [0.9, 4.2, 1.25, 42.0]],
	["GOLPE CON UNA MANO", "golpe", "machete", 3.0, [0.6, 4.2, 1.2, 42.0]],
	["CAMINA", "anda", "machete", 4.0, [0.35, 2.9, 1.2, 42.0]],
	["BUSCA", "busca", "hacha", 6.0, [-0.35, 3.0, 1.25, 42.0]],
	["CORRE", "corre", "hacha", 2.6, [0.6, 3.5, 1.1, 42.0]],
	["LE DAN", "dolor", "hacha", 2.2, [0.6, 3.4, 1.2, 42.0]],
]
var TOMAS := [
	["QUIETO", "quieto", "machete", 5.4, [0.35, 3.4, 1.35, 40.0]],
	["CAMINA", "anda", "machete", 4.0, [0.3, 3.3, 1.15, 42.0]],
	["CAMINA, DE LADO", "anda", "machete", 4.4, [1.5, 3.3, 1.05, 42.0]],
	["CAMINA, POR DETRAS", "anda", "machete", 3.0, [2.7, 3.3, 1.3, 42.0]],
	["BUSCA", "busca", "hacha", 6.0, [-0.35, 3.3, 1.3, 42.0]],
	["CORRE", "corre", "hacha", 2.6, [0.45, 3.7, 1.1, 42.0]],
	["CORRE, DE LADO", "corre", "hacha", 2.6, [1.5, 3.5, 1.05, 42.0]],
	["GOLPE CON UNA MANO", "golpe", "machete", 3.0, [0.6, 4.3, 1.25, 42.0]],
	["GOLPE A DOS MANOS", "golpe_2", "hacha", 2.6, [-0.55, 4.9, 1.3, 42.0]],
	["MOTOSIERRA", "quieto", "motosierra", 3.6, [-0.4, 3.0, 1.3, 42.0]],
	["CAMINA CON LA MOTOSIERRA", "anda", "motosierra", 3.6, [-0.35, 3.4, 1.15, 42.0]],
	["CORTE CON LA MOTOSIERRA", "golpe", "motosierra", 4.4, [0.5, 3.8, 1.25, 42.0]],
	["CORRE CON LA MOTOSIERRA", "corre", "motosierra", 2.8, [0.4, 3.6, 1.1, 42.0]],
	["LE DAN", "dolor", "hacha", 2.2, [0.6, 3.5, 1.2, 42.0]],
]
var d: GwDamianModelo
var cam: Camera3D
var foco: SpotLight3D
var lbl: Label
var toma := -1
var t := 0.0
var nf := 0
var fotos: Array = []
var ocupado := false

func _mat(ruta: String, k: float, c: Color) -> StandardMaterial3D:
	var x := StandardMaterial3D.new()
	for f in DirAccess.get_files_at(ruta) if DirAccess.dir_exists_absolute(ruta) else PackedStringArray():
		if f.to_lower().contains("color") and not f.ends_with(".import"):
			x.albedo_texture = load(ruta + "/" + f)
		elif f.to_lower().contains("normal") and not f.ends_with(".import"):
			x.normal_enabled = true
			x.normal_texture = load(ruta + "/" + f)
	x.uv1_triplanar = true
	x.uv1_scale = Vector3.ONE * k
	x.albedo_color = c
	return x

func _caja(tam: Vector3, p: Vector3, mt: Material) -> void:
	var b := MeshInstance3D.new()
	b.mesh = BoxMesh.new()
	(b.mesh as BoxMesh).size = tam
	b.material_override = mt
	b.position = p
	add_child(b)

func _ready() -> void:
	if OS.get_environment("DM_SOLO") == "anda":
		TOMAS = TOMAS_ANDA
	if OS.get_environment("DM_SOLO") == "arreglos":
		TOMAS = TOMAS_ARREGLOS
	var claro := OS.get_environment("DM_CLARO") != ""
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.012, 0.014)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.56, 0.64)
	e.ambient_light_energy = 1.0 if claro else 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.25
	we.environment = e
	add_child(we)
	var pared := _mat("res://greywood/texturas/pbr/PaintedPlaster006", 0.4, Color(0.4, 0.4, 0.37))
	var piso := _mat("res://greywood/texturas/pbr/Concrete047A", 0.4, Color(0.34, 0.3, 0.26))
	_caja(Vector3(9, 0.2, 60), Vector3(0, -0.1, 10), piso)
	for x in [-1.0, 1.0]:
		_caja(Vector3(0.2, 4, 60), Vector3(x * 4.0, 2, 10), pared)
	_caja(Vector3(9, 4, 0.2), Vector3(0, 2, -5), pared)
	d = GwDamianModelo.new()
	add_child(d)
	cam = Camera3D.new()
	add_child(cam)
	foco = SpotLight3D.new()
	foco.spot_angle = 38
	foco.spot_range = 14
	foco.light_energy = 4.6
	foco.light_color = Color(1, 0.94, 0.86)
	foco.shadow_enabled = true
	foco.shadow_bias = 0.1
	foco.shadow_normal_bias = 3.0
	get_viewport().msaa_3d = Viewport.MSAA_4X
	add_child(foco)
	for x in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(x * 1.8, 2.9, -2.4)
		d.add_child(l)
		l.look_at_from_position(l.position, Vector3(0, 1.1, 0))
		l.light_color = Color(0.6, 0.74, 1)
		l.light_energy = 4.0
		l.spot_angle = 42
		l.spot_range = 8
	var cl := CanvasLayer.new()
	add_child(cl)
	lbl = Label.new()
	lbl.add_theme_font_size_override("font_size", 34)
	lbl.add_theme_constant_override("outline_size", 8)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	lbl.offset_top = -90
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.add_child(lbl)
	for q in OS.get_environment("DM_T").split(",", false):
		fotos.append([int(q.get_slice(":", 0)), float(q.get_slice(":", 1))])
	if OS.get_environment("DM_FOTOS") != "":
		RenderingServer.render_loop_enabled = false
	_pasa()

func _pasa() -> void:
	toma += 1
	t = 0.0
	if toma >= TOMAS.size():
		print("DAMIAN MUEVE OK ", nf)
		get_tree().quit()
		return
	var q: Array = TOMAS[toma]
	lbl.text = q[0]
	d.toma(q[2])
	d.position = Vector3.ZERO
	d.muelles.reset()
	d.anim.stop()
	d.haz(q[1], 0.0)

func _process(dt: float) -> void:
	if ocupado or toma >= TOMAS.size():
		return
	var q: Array = TOMAS[toma]
	t += dt
	if t > float(q[3]):
		if OS.get_environment("DM_FOTOS") != "" and not fotos.any(func(f: Array) -> bool: return f[0] > toma):
			get_tree().quit()
			return
		_pasa()
		return
	var n := d.anim.current_animation
	if n == "":      # las que no son bucle: otra vez
		d.anim.play(d.anim.assigned_animation)
		n = d.anim.assigned_animation
	d.position.z += float(GwDamianModelo.PASO.get(n, 0.0)) * dt
	var c: Array = q[4]
	var a := float(c[0]) + 0.10 * sin(t * 0.5)
	cam.fov = c[3]
	cam.position = d.position + Vector3(sin(a) * c[1], c[2], cos(a) * c[1])
	cam.look_at(d.position + Vector3(0, 1.0, 0))
	foco.position = cam.position + Vector3(0.5, 0.55, 0)
	foco.look_at(d.position + Vector3(0, 1.05, 0))
	var v := OS.get_environment("DM_VIDEO")
	if v != "":      # sin parar el árbol: parado, la animación no avanza
		ocupado = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/f%05d.jpg" % [v, nf], 0.93)
		nf += 1
		ocupado = false
	for f: Array in fotos:
		if f[0] == toma and absf(f[1] - t) < dt * 0.51:
			ocupado = true
			get_tree().paused = true
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/t%02d_%04d.jpg" % [OS.get_environment("DM_FOTOS"), toma, int(f[1] * 100)], 0.93)
			RenderingServer.render_loop_enabled = false
			get_tree().paused = false
			ocupado = false
