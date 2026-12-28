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
	["MOTOSIERRA, DE CERCA", "quieto", "motosierra", 4.0, [-0.35, 2.4, 1.2, 42.0]],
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
## Las de cazar: [título, animación, arma, segundos, cámara, escenario]. Cámara: [ángulo, distancia, alto, fov] o "pov" (los ojos de Evan)
var TOMAS_CAZA := [
	["TE DESCUBRE", "descubre", "hacha", 2.9, [0.25, 2.9, 1.45, 42.0], ""],
	["ESCUCHA EN TU ESCONDITE", "escucha", "hacha", 5.9, [-1.8, 2.7, 1.5, 42.0, 0.3], "armario"],
	["TE SACA (LO QUE VES TU)", "saca", "machete", 2.2, "pov", "armario"],
	["TE SACA", "saca", "machete", 2.2, [-2.2, 3.4, 1.7, 44.0, 0.35], "armario"],
	["MIRA DEBAJO DE LA CAMA", "agacha", "machete", 6.2, [-2.0, 3.5, 1.15, 44.0, 0.4], "cama"],
	["MIRA DEBAJO DE LA CAMA (LO QUE VES TU)", "agacha", "machete", 5.0, "pov", "cama"],
	["ABRE UNA PUERTA", "abre", "machete", 2.4, [-2.2, 3.5, 1.6, 44.0, 0.45], "puerta"],
	["TIRA LA PUERTA: HOMBRO", "hombro", "hacha", 2.2, [-1.95, 3.6, 1.45, 44.0, 0.5], "puerta"],
	["TIRA LA PUERTA: PATADA", "patada", "hacha", 2.2, [-1.95, 3.8, 1.4, 44.0, 0.6], "puerta"],
	["TIRA LA PUERTA (LO QUE VES TU)", "patada", "hacha", 2.2, "pov", "puerta"],
	["SUBE LA ESCALERA", "sube", "machete", 4.4, [-1.35, 3.6, 1.1, 42.0], "escalera"],
	["SUBE CORRIENDO", "sube_corre", "hacha", 2.4, [-1.75, 4.0, 1.8, 42.0], "escalera"],
	["BAJA LA ESCALERA", "baja", "machete", 4.4, [0.75, 3.7, 0.7, 42.0], "escalera"],
	["TE ATRAPA", "atrapa", "machete", 3.4, [-0.6, 2.7, 1.5, 42.0], ""],
	["TE ATRAPA (LO QUE VES TU)", "atrapa", "hacha", 3.6, "pov", ""],
]
## Las de las trampas (DM_SOLO=trampas)
var TOMAS_TRAMPAS := [
	["RESBALA Y SE LEVANTA", "cae", "hacha", 6.6, [-1.30, 3.75, 1.35, 54.0, 0.12], "aceite"],
	["RESBALA (DE FRENTE)", "cae", "machete", 6.6, [0.5, 4.6, 1.7, 42.0, 0.1], "aceite"],
	["EN EL CEPO", "cepo", "machete", 5.2, [0.75, 3.2, 1.2, 42.0], "cepo"],
	["EN EL CEPO (LO QUE VES TU)", "cepo", "hacha", 5.2, [0.12, 2.3, 1.55, 48.0], "cepo"],
	["LA CORRIENTE", "chispa", "hacha", 4.0, [0.55, 3.3, 1.2, 42.0], "agua"],
	["EL FLASH EN LOS OJOS", "ciego", "machete", 5.6, [-0.35, 3.2, 1.45, 42.0], "flash"],
	["EL FLASH, DE LADO", "ciego", "hacha", 4.4, [1.2, 3.4, 1.25, 42.0], "flash"],
	["COJEA", "cojo", "machete", 6.0, [0.55, 3.2, 1.15, 42.0], "sangre"],
	["COJEA, DE LADO", "cojo", "hacha", 6.0, [-1.45, 3.3, 1.05, 42.0], "sangre"],
]
## Las de que no parezca una máquina (DM_SOLO=nuevas)
var TOMAS_NUEVAS := [
	["SE VUELVE CON PASOS", "quieto", "hacha", 4.4, [0.5, 3.3, 1.25, 42.0], "gira"],
	["SIN ALIENTO DESPUES DE PERSEGUIRTE", "jadea", "hacha", 5.4, [0.6, 3.0, 1.2, 42.0], "una"],
	["ANDA CANSADO", "anda_2", "hacha", 4.2, [0.55, 3.2, 1.15, 42.0]],
	["ANDA CON CUIDADO: SOSPECHA", "anda_3", "machete", 4.4, [-0.6, 3.2, 1.15, 42.0]],
	["MIRA POR ENCIMA DEL HOMBRO", "espera_2", "hacha", 4.8, [2.6, 3.0, 1.45, 42.0], "una"],
	["ASOMA LA CABEZA ANTES DE ENTRAR", "asoma_d", "machete", 3.5, [0.7, 2.8, 1.35, 42.0], "una"],
	["RECORRE LA SALA CON LA VISTA", "espera_3", "hacha", 4.9, [0.2, 2.9, 1.4, 42.0], "una"],
	["SE RIE: TE HA PERDIDO DE CERCA", "rie", "machete", 4.4, [0.35, 2.4, 1.5, 42.0], "una"],
	["SACUDE LA SANGRE DEL HACHA", "sacude", "hacha", 2.0, [-0.7, 3.2, 1.2, 42.0], "una"],
	["LA LIMPIA EN EL DELANTAL", "limpia_arma", "hacha", 4.9, [-0.25, 2.7, 1.3, 42.0], "una"],
	["SE SECA LA CARA", "seca_cara", "machete", 4.1, [0.6, 2.7, 1.4, 42.0], "una"],
	["SE TRUENA LOS NUDILLOS", "truena", "machete", 3.6, [0.3, 2.6, 1.35, 42.0], "una"],
	["CAMBIA DE PIERNA, CUELLO", "espera_1", "hacha", 5.2, [-0.4, 2.9, 1.35, 42.0], "una"],
	["SU MADRE ANDA CERCA: ESCALOFRIO", "escalofrio", "hacha", 3.9, [0.3, 2.7, 1.45, 42.0], "una"],
]
## Al acabar una, sigue con otra
const SIGUE := {"cae": "levanta"}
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
	if OS.get_environment("DM_SOLO") == "caza":
		TOMAS = TOMAS_CAZA
	if OS.get_environment("DM_SOLO") == "trampas":
		TOMAS = TOMAS_TRAMPAS
	if OS.get_environment("DM_SOLO") == "nuevas":
		TOMAS = TOMAS_NUEVAS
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
		_caja(Vector3(0.2, 9, 60), Vector3(x * 4.0, 4.5, 10), pared)
	_caja(Vector3(9, 9, 0.2), Vector3(0, 4.5, -5), pared)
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
	toma = int(OS.get_environment("DM_DESDE")) - 1      # DM_DESDE=n empieza en esa toma
	_pasa()

func _pasa() -> void:
	toma += 1
	t = 0.0
	if toma >= TOMAS.size() or (OS.get_environment("DM_HASTA") != "" and toma > int(OS.get_environment("DM_HASTA"))):      # DM_HASTA=n acaba tras esa toma
		toma = TOMAS.size()
		print("DAMIAN MUEVE OK ", nf)
		get_tree().quit()
		return
	var q: Array = TOMAS[toma]
	lbl.text = q[0]
	d.toma(q[2])
	d.position = Vector3.ZERO
	d.rotation.y = 0.0
	_monta(q[5] if q.size() > 5 else "", q[1])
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
		if q.size() > 5:
			n = SIGUE.get(d.anim.assigned_animation, "quieto")
			d.haz(n, 0.0 if n != "quieto" else 0.5)
		else:
			d.anim.play(d.anim.assigned_animation)
			n = d.anim.assigned_animation
	d.position.z += float(GwDamianModelo.PASO.get(n, 0.0)) * dt
	if q.size() > 5 and q[5] == "gira":
		d.rotation.y += dt * (1.35 * smoothstep(0.3, 0.7, t) * (1.0 - smoothstep(1.7, 2.1, t)) - 1.35 * smoothstep(2.5, 2.9, t) * (1.0 - smoothstep(3.8, 4.2, t)))
	if GwDamianModelo.ESCALONES.has(n):
		var e: Array = GwDamianModelo.ESCALONES[n]
		d.position.z += e[0] * dt
		d.position.y += e[1] * dt
	if q.size() > 5:
		_mueve_escenario(q)
	var c: Array = q[4] if q[4] is Array else [0.0, 3.0, 1.3, 42.0]
	var a := float(c[0]) + 0.10 * sin(t * 0.5)
	cam.fov = c[3]
	cam.position = d.position + Vector3(sin(a) * c[1], c[2], cos(a) * c[1])
	var mz := float(c[4]) if c.size() > 4 else 0.0
	cam.position.z += mz
	cam.look_at(d.position + Vector3(0, 1.0, mz))
	foco.light_energy = 4.6
	foco.position = cam.position + Vector3(0.5, 0.55, 0)
	foco.look_at(d.position + Vector3(0, 1.05, 0))
	if not q[4] is Array:
		_pov(q[1])
	if q.size() > 5 and q[5] == "agua":      # despacio: nada de destellos seguidos
		_luz.light_energy = 2.4 + 0.9 * sin(t * 6.0) + 0.3 * sin(t * 11.0)
	if q.size() > 5 and q[5] == "sangre":
		for g: Node3D in _deco.get_children():
			g.visible = d.position.z > g.position.z + 0.05
	if q.size() > 5 and q[5] == "flash":      # un solo destello, el de la cámara
		foco.light_energy = 4.6 + 26.0 * exp(-maxf(t - 0.10, 0.0) * 5.0) * float(t > 0.10)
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

# ------------------------------------------------------------------------- escenario de las de cazar
var _deco: Node3D
var _hoja: Node3D
var _negro: ColorRect
var _peld := 0.0
var _luz: OmniLight3D
const d_pie := 0.14

func _charco(p: Vector3, lado: float, c: Color) -> void:
	var ch := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(lado, lado)
	ch.mesh = qm
	ch.rotation.x = -PI / 2
	ch.position = p
	var m := StandardMaterial3D.new()
	m.albedo_texture = GwTrampas._charco_tex()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic_specular = 0.9
	ch.material_override = m
	_deco.add_child(ch)

func _pieza(ruta: String, pos: Vector3, giro := 0.0) -> Node3D:
	var n: Node3D = (load(ruta) as PackedScene).instantiate()
	_deco.add_child(n)
	n.position = pos
	n.rotation.y = giro
	return n

func _bloque(tam: Vector3, p: Vector3, mt: Material) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = tam
	m.mesh = b
	m.material_override = mt
	m.position = p
	_deco.add_child(m)

func _monta(que: String, an: String) -> void:
	if _deco:
		_deco.queue_free()
	_deco = Node3D.new()
	add_child(_deco)
	_hoja = null
	if _negro == null:
		_negro = ColorRect.new()
		_negro.color = Color.BLACK
		_negro.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.get_parent().add_child(_negro)
		lbl.get_parent().move_child(_negro, 0)
	_negro.visible = false
	var pared := _mat("res://greywood/texturas/pbr/PaintedPlaster006", 0.4, Color(0.4, 0.4, 0.37))
	var mad := _mat("res://zarek/texturas/Wood066", 1.6, Color(0.24, 0.2, 0.17))
	match que:
		"armario":
			_hoja = _pieza("res://zarek/kit/armario_escondite.glb", Vector3(0, 0, 1.125), PI)
			for m: MeshInstance3D in _hoja.find_children("*", "MeshInstance3D", true, false):
				m.material_override = mad
		"cama":
			_pieza("res://zarek/muebles/old_bed_frame.glb", Vector3(0, 0, 1.24), PI / 2)
			_bloque(Vector3(1.86, 0.16, 0.86), Vector3(0, 0.50, 1.24), _mat("res://greywood/texturas/pbr/Carpet014", 0.5, Color(0.5, 0.46, 0.4)))
		"puerta":
			var z := {"abre": 0.60, "patada": 1.12, "hombro": 0.80}[an] as float
			_hoja = _pieza("res://zarek/objetos/p_cuarterones.glb", Vector3(-0.80, 0, z + 0.09))
			_bloque(Vector3(3.2, 4, 0.16), Vector3(-2.42, 2, z + 0.05), pared)
			_bloque(Vector3(3.7, 4, 0.16), Vector3(2.13, 2, z + 0.05), pared)
			_bloque(Vector3(1.12, 1.9, 0.16), Vector3(-0.27, 3.06, z + 0.05), pared)
			for x in [-0.86, 0.32]:
				_bloque(Vector3(0.12, 2.16, 0.22), Vector3(x, 1.08, z + 0.05), mad)
			_bloque(Vector3(1.30, 0.12, 0.22), Vector3(-0.27, 2.17, z + 0.05), mad)
		"aceite":
			_charco(Vector3(0, 0.006, 0.25), 2.1, Color(0.10, 0.075, 0.03, 0.85))
		"agua":
			_charco(Vector3(0, 0.006, 0.1), 2.7, Color(0.05, 0.06, 0.065, 0.75))
			_luz = OmniLight3D.new()
			_deco.add_child(_luz)
			_luz.position = Vector3(0.35, 0.25, 0.75)
			_luz.light_color = Color(0.55, 0.75, 1.0)
			_luz.omni_range = 4.0
		"cepo":
			var n := _pieza("res://zarek/objetos/s_cepo.glb", Vector3(d_pie, 0.0, 0.24))
			for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				m.material_override = _mat("res://greywood/texturas/pbr/Rust009", 2.0, Color(0.2, 0.18, 0.17))
		"flash":
			pass
		"sangre":
			for j in 18:
				_charco(Vector3(0.16 + 0.07 * sin(j * 2.3), 0.005 + j * 0.0002, -0.5 + j * 0.19 + 0.07 * sin(j * 5.1)), 0.045 + 0.05 * absf(sin(j * 1.7)), Color(0.16, 0.012, 0.008, 0.95))
		"escalera":
			var e: Array = GwDamianModelo.ESCALONES[an]
			d.position.y = 1.75 if an != "baja" else 3.0
			for j in range(-7, 18):
				var y := d.position.y + float(e[3]) + signf(float(e[1])) * 0.18 * j
				if y < 0.02 or y > 5.2:
					continue
				var zz := -float(e[2]) + 0.28 * j
				_bloque(Vector3(1.9, y, 0.28), Vector3(0, y / 2, zz + 0.14), mad)
				_bloque(Vector3(1.9, 0.035, 0.30), Vector3(0, y - 0.0175, zz + 0.13), mad)
				_bloque(Vector3(0.9, 0.004, 0.27), Vector3(0, y + 0.002, zz + 0.145), _mat("res://greywood/texturas/pbr/Carpet014", 0.5, Color(0.34, 0.12, 0.1)))

func _mueve_escenario(q: Array) -> void:
	if _hoja == null:
		return
	var a := 0.0
	match q[1]:
		"abre":
			a = 15.0 * smoothstep(0.5, 0.98, t) + 62.0 * (1.0 - exp(-maxf(t - 0.95, 0.0) * 3.0))
		"patada":
			a = 88.0 * (1.0 - exp(-maxf(t - 0.50, 0.0) * 14.0)) - 7.0 * sin(clampf((t - 0.68) / 0.5, 0, 1) * PI)
		"hombro":
			var u := maxf(t - 0.56, 0.0)
			a = 5.0 * exp(-u * 9.0) * absf(cos(u * 38.0)) if u > 0.0 else 0.0
		"saca":
			a = 16.0 * smoothstep(0.44, 0.56, t) + 92.0 * (1.0 - exp(-maxf(t - 0.55, 0.0) * 11.0))
			(_hoja.find_child("puerta_izq", true, false) as Node3D).rotation.y = -deg_to_rad(a)
			return
		"escucha":
			return
	_hoja.rotation.y = -deg_to_rad(a)

func _pov(an: String) -> void:
	var tb := Vector3(sin(t * 7.1), sin(t * 9.3 + 1.0), 0) * 0.004
	cam.fov = 62.0
	match an:
		"saca":
			cam.position = Vector3(0.05, 1.46, 1.26) + tb
			cam.look_at(Vector3(0.0, 1.50, 0.0))
		"agacha":
			cam.position = Vector3(0.10, 0.20, 1.38) + tb
			cam.look_at(Vector3(-0.02, 0.33, 0.5))
		"patada":
			cam.position = Vector3(0.1, 1.55, 3.3) + tb + Vector3(0, 0, 0.5 * smoothstep(0.5, 1.4, t))
			cam.look_at(Vector3(-0.2, 1.25, 0.0))
		"atrapa":
			var k := smoothstep(0.42, 1.2, t)
			var g := smoothstep(2.66, 2.76, t)
			var susto := exp(-maxf(t - 0.27, 0.0) * 9.0) * float(t > 0.27)
			var cz := d.esqueleto.to_global(d.esqueleto.get_bone_global_pose(d.esqueleto.find_bone("mixamorig_Head") if d.esqueleto.find_bone("mixamorig_Head") >= 0 else d.esqueleto.find_bone("mixamorig:Head")).origin)
			cam.position = Vector3(0, lerpf(1.58, 1.66, k), lerpf(1.18, 0.98, k)) + tb * (1.0 + 3.0 * k) + Vector3(0.10 * g, -0.16 * g, 0.14 * g + 0.05 * susto)
			cam.look_at(Vector3(cz.x * 0.6, cz.y + lerpf(-0.02, 0.0, k), cz.z))
			cam.rotate_object_local(Vector3.FORWARD, 0.5 * g + 0.05 * susto)
			cam.fov = 66.0
			_negro.visible = t > 2.80
	foco.light_energy = 2.6
	foco.position = cam.position + Vector3(0.16, 0.18, 0.05)
	foco.look_at(d.position + Vector3(0, 0.4 if an == "agacha" else 1.45, 0))
