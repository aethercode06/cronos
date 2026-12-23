extends Node3D
## Las animaciones de la madre, una detrás de otra, en un pasillo a oscuras.
## MM_FOTOS=carpeta [MM_T="1.5,4,…"] fotos en esos segundos · MM_VIDEO=carpeta [MM_DE=0 MM_A=60] un jpg por fotograma · MM_SOLO=n (una toma)
const ANCHO := 3.0
const ALTO := 2.9
var m: GwMadreModelo
var cam: Camera3D
var foco: SpotLight3D
var fuego: OmniLight3D
var t := 0.0
var toma := -1
var t0 := 0.0
var _nf := 0
var _ocupado := false
var _fotos: Array = []
var _hecho := {}
# nombre, segundos
var TOMAS := [["quieta", 5.0], ["anda", 5.5], ["cabeza", 8.5], ["techo", 5.0], ["luz", 4.6], ["mano", 4.6], ["corre", 2.4], ["fuego", 8.2], ["mece", 4.6], ["calma", 3.6]]

func _mat(carpeta: String, k: float, c: Color) -> StandardMaterial3D:
	var x := StandardMaterial3D.new()
	var d := "res://greywood/texturas/pbr/" + carpeta
	for f in DirAccess.get_files_at(d) if DirAccess.dir_exists_absolute(d) else []:
		if f.to_lower().contains("color") and not f.ends_with(".import"):
			x.albedo_texture = load(d + "/" + f)
		elif f.to_lower().contains("normal") and not f.ends_with(".import"):
			x.normal_enabled = true
			x.normal_texture = load(d + "/" + f)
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
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.004, 0.005, 0.006)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.42, 0.5, 0.6)
	e.ambient_light_energy = 0.24
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.fog_enabled = true
	e.fog_light_color = Color(0.01, 0.012, 0.014)
	e.fog_density = 0.09
	we.environment = e
	add_child(we)
	var pared := _mat("PaintedPlaster006", 0.45, Color(0.42, 0.42, 0.38))
	var piso := _mat("Concrete047A", 0.5, Color(0.3, 0.26, 0.22))
	_caja(Vector3(0.2, ALTO, 16), Vector3(-ANCHO / 2 - 0.1, ALTO / 2, -3), pared)
	_caja(Vector3(0.2, ALTO, 16), Vector3(ANCHO / 2 + 0.1, ALTO / 2, -3), pared)
	_caja(Vector3(ANCHO, 0.2, 16), Vector3(0, -0.1, -3), piso)
	_caja(Vector3(ANCHO, 0.2, 16), Vector3(0, ALTO + 0.1, -3), pared)
	_caja(Vector3(ANCHO, ALTO, 0.2), Vector3(0, ALTO / 2, -9), pared)
	m = GwMadreModelo.new()
	add_child(m)
	cam = Camera3D.new()
	cam.fov = 46
	add_child(cam)
	foco = SpotLight3D.new()
	foco.spot_angle = 34
	foco.spot_range = 12
	foco.light_color = Color(1, 0.95, 0.88)
	foco.shadow_enabled = true
	add_child(foco)
	fuego = OmniLight3D.new()
	fuego.light_color = Color(1, 0.45, 0.13)
	fuego.omni_range = 6
	fuego.light_energy = 0
	add_child(fuego)
	for x in [-1.0, 1.0]:      # contraluz frío
		var l := SpotLight3D.new()
		l.position = Vector3(x * 1.2, 2.6, -3.2)
		add_child(l)
		l.look_at(Vector3(0, 1.0, 0))
		l.light_color = Color(0.55, 0.7, 1)
		l.light_energy = 1.1
		l.spot_angle = 40
		l.spot_range = 7
	var s := OS.get_environment("MM_T")
	_fotos = Array(s.split(",")).map(func(q: String) -> float: return float(q)) if s != "" else []
	var solo := OS.get_environment("MM_SOLO")
	if solo != "":
		for q in int(solo) - 1:
			t += float(TOMAS[q][1])
		toma = int(solo) - 2
		t0 = t - (float(TOMAS[toma][1]) if toma >= 0 else 0.0)
	for f in 3:
		await get_tree().process_frame

func _una(k: String) -> bool:      # una vez por toma
	if _hecho.has(k):
		return false
	_hecho[k] = true
	return true

func _mira(p: Vector3, a: Vector3, fov := 46.0) -> void:
	cam.position = p + Vector3(sin(t * 0.9) * 0.012, sin(t * 1.3) * 0.010, 0)
	cam.look_at(a)
	cam.fov = fov
	foco.position = cam.position + Vector3(0.35, 0.3, 0)
	foco.look_at(a + Vector3(0, -0.1, 0))

func _process(d: float) -> void:
	if _ocupado:
		return
	t += d
	var i := maxi(toma, 0)
	if toma < 0 or t >= t0 + float(TOMAS[toma][1]):
		if toma >= 0:
			t0 += float(TOMAS[toma][1])
		toma += 1
		if toma >= TOMAS.size():
			get_tree().quit()
			return
		_hecho.clear()
		m.anim.stop()
		m.position = Vector3.ZERO
		m.rotation = Vector3.ZERO
		foco.light_energy = 5.0
		fuego.light_energy = 0
		i = toma
	var u := t - t0
	var n: String = TOMAS[i][0]
	match n:
		"quieta":
			if _una("a"):
				m.haz("quieta", 0)
				m.gesto("seria", 60)
			if u > 2.3 and _una("b"):
				m.gesto("tic", 16)
			if u > 3.2 and _una("c"):
				m.gesto("sonrisa", 2.0)
			_mira(Vector3(0.75 - u * 0.05, 1.25, 2.9 - u * 0.14), Vector3(0, 1.0, 0))
		"anda":
			if _una("a"):
				m.haz("anda", 0)
				m.gesto("sonrisa", 60)
			m.position = Vector3(0, 0, -4.2 + 0.8 * u)
			_mira(Vector3(0.95, 1.15, 2.6), Vector3(0, 0.98, m.position.z), 44 + u * 0.8)
		"cabeza":
			if _una("a"):
				m.haz("gira_cabeza", 0)
				m.gesto("seria", 60)
			if u > 3.95 and _una("b"):
				m.gesto("sonrisa", 1.6)
			m.rotation.y = PI
			_mira(Vector3(-0.35 + u * 0.03, 1.35, 2.7 - u * 0.10), Vector3(0, 1.15, 0), 42)
		"techo":
			if _una("a"):
				m.haz("techo", 0, 0.95)
				m.gesto("gruñe", 60)
			if u > 2.6 and _una("b"):
				m.gesto("grito", 5)
			m.position = Vector3(0.1, ALTO, -4.6 + 0.95 * u)
			m.rotation.z = PI
			_mira(Vector3(-0.35, 1.5, 1.7), Vector3(0, 2.25, m.position.z + 0.4), 50)
			foco.light_energy = 6.0
		"luz":
			if _una("a"):
				m.haz("quieta", 0)
				m.gesto("sonrisa", 60)
			foco.light_energy = 0.25 if u < 0.7 else 7.5
			if u > 0.75 and _una("b"):
				m.haz("se_tapa", 0.08)
				m.gesto("dolor", 16)
			if u > 1.9 and _una("c"):
				m.haz("tapada", 0.12)
			_mira(Vector3(0.35, 1.45, 2.5), Vector3(0, 1.05, 0))
		"mano":
			if _una("a"):
				m.haz("alcanza", 0)
				m.gesto("sonrisa", 60)
			_mira(Vector3(0.02, 1.53, 1.36), Vector3(0, 1.42, 0), 58)
			foco.light_energy = 1.9
		"corre":
			if _una("a"):
				m.haz("corre", 0, 2.6)
				m.gesto("gruñe", 60)
			m.position = Vector3(0, 0, minf(-4.6 + 2.6 * u, 0.05))
			if u > 1.55 and _una("b"):
				m.haz("ataca", 0.12)
				m.anim.seek(0.16)
				m.gesto("grito", 20)
			_mira(Vector3(0.05, 1.5, 1.25), Vector3(0, 1.3, m.position.z), 60)
			foco.light_energy = 2.6
		"fuego":
			if _una("a"):
				m.haz("arde", 0)
				m.gesto("grito", 60)
			if u > 5.2 and _una("b"):
				m.haz("cae", 0.35)
				m.gesto("pena", 1.2)
			foco.light_energy = 0.7
			fuego.position = Vector3(0.2, 0.7, 0.9)
			fuego.light_energy = (2.2 + sin(t * 23) * 0.35 + sin(t * 37) * 0.3) * (1.0 if u < 5.4 else maxf(0.25, 1.0 - (u - 5.4) * 0.6))
			_mira(Vector3(0.5, 1.2, 3.5 - u * 0.05), Vector3(0, 1.0 - clampf((u - 5.3) * 0.4, 0, 0.3), 0), 46)
		"mece":
			if _una("a"):
				m.haz("mece", 0)
				m.gesto("pena", 60)
			_mira(Vector3(0.75, 1.3, 2.1), Vector3(0, 1.15, 0), 44)
			foco.light_energy = 2.6
		"calma":
			if _una("a"):
				m.haz("calma", 0)
				m.gesto({"neutra": 0.75, "pena": 0.25}, 60)
			_mira(Vector3(0.25, 1.4, 2.3 - u * 0.1), Vector3(0, 1.2, 0), 42)
			foco.light_color = Color(1, 0.86, 0.68)
	var car := OS.get_environment("MM_VIDEO")
	if car != "":
		var de := float(OS.get_environment("MM_DE")) if OS.get_environment("MM_DE") != "" else 0.0
		var a := float(OS.get_environment("MM_A")) if OS.get_environment("MM_A") != "" else 999.0
		if t > a:
			get_tree().quit()
			return
		RenderingServer.render_loop_enabled = t >= de
		if t >= de:
			_ocupado = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [car, int(round(t * 30))], 0.95)
			_nf += 1
			_ocupado = false
	elif OS.get_environment("MM_FOTOS") != "":
		var toca: bool = _fotos.size() > 0 and t >= float(_fotos[0])
		RenderingServer.render_loop_enabled = toca
		if toca:
			_ocupado = true
			_fotos.pop_front()
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%05.2f_%s.jpg" % [OS.get_environment("MM_FOTOS"), t, n], 0.93)
			_ocupado = false
			if _fotos.is_empty():
				get_tree().quit()
