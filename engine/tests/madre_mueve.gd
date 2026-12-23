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
var TOMAS := [["quieta", 5.0], ["anda", 6.4], ["corre", 6.6], ["cabeza", 8.0], ["trepa", 11.0], ["asoma", 5.4], ["luz", 7.0], ["flash", 1.6], ["busca", 6.8], ["escalera", 4.4], ["clavada", 4.5]]
# MM_LISTA=2: la tercera tanda
var TOMAS2 := [["baja", 7.4], ["voltea", 6.4], ["sale", 9.4], ["quieta2", 7.4], ["derriba", 5.7]]
var TOMAS3 := [["retro", 4.4], ["retro2", 3.6]]      # MM_LISTA=3
var grupos := {}
var _grupo := ""
var _techo_caja: Node3D
var _peor := {}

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
	var padre: Node = self
	if _grupo != "":
		if not grupos.has(_grupo):
			grupos[_grupo] = Node3D.new()
			add_child(grupos[_grupo])
		padre = grupos[_grupo]
	padre.add_child(b)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = tam
	sb.add_child(cs)
	b.add_child(sb)

func _ready() -> void:
	if OS.get_environment("MM_LISTA") == "2":
		TOMAS = TOMAS2
	elif OS.get_environment("MM_LISTA") == "3":
		TOMAS = TOMAS3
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
	_caja(Vector3(0.2, ALTO, 24), Vector3(-ANCHO / 2 - 0.1, ALTO / 2, -7), pared)
	_caja(Vector3(0.2, ALTO, 24), Vector3(ANCHO / 2 + 0.1, ALTO / 2, -7), pared)
	_caja(Vector3(ANCHO, 0.2, 24), Vector3(0, -0.1, -7), piso)
	_caja(Vector3(ANCHO, 0.2, 24), Vector3(0, ALTO + 0.1, -7), pared)
	_techo_caja = get_child(get_child_count() - 1)
	_caja(Vector3(ANCHO, ALTO, 0.2), Vector3(0, ALTO / 2, -19), pared)
	var mad := _mat("nada", 0.8, Color(0.13, 0.085, 0.055))
	var mt := "res://zarek/texturas/Planks037A"
	for f in DirAccess.get_files_at(mt) if DirAccess.dir_exists_absolute(mt) else []:
		if f.to_lower().contains("color") and not f.ends_with(".import"):
			mad.albedo_texture = load(mt + "/" + f)
			mad.albedo_color = Color(0.4, 0.32, 0.26)
	_grupo = "asoma"      # un tabique con hueco: el canto en x = +0,26
	_caja(Vector3(1.76, ALTO, 0.14), Vector3(-0.62, ALTO / 2, 0.17), pared)
	_caja(Vector3(0.36, ALTO, 0.14), Vector3(1.32, ALTO / 2, 0.17), pared)
	_grupo = "busca"      # las puertas de un armario, con su rendija
	_caja(Vector3(0.545, 1.95, 0.03), Vector3(-0.29, 0.975, 0.495), mad)
	_caja(Vector3(0.545, 1.95, 0.03), Vector3(0.29, 0.975, 0.495), mad)
	_caja(Vector3(0.03, 1.95, 0.6), Vector3(-0.57, 0.975, 0.80), mad)
	_caja(Vector3(0.03, 1.95, 0.6), Vector3(0.57, 0.975, 0.80), mad)
	_caja(Vector3(1.17, 0.03, 0.62), Vector3(0, 1.96, 0.79), mad)
	_grupo = "escalera"
	for k in 12:
		var nz := 0.217 + 0.30 * k
		_caja(Vector3(1.7, 0.175 * (k + 1) , 0.30), Vector3(0, 0.5833 * nz - 0.175 * (k + 1) / 2.0, -4.2 + nz + 0.15), mad)
	_grupo = "baja"      # diez peldaños de 28 × 17 cm que bajan hacia la cámara
	_caja(Vector3(1.9, 0.2, 3.0), Vector3(0, 1.6, -5.36), mad)
	for k in range(1, 10):
		_caja(Vector3(1.7, 1.7 - 0.17 * k, 0.28), Vector3(0, (1.7 - 0.17 * k) / 2.0, -4.0 + 0.28 * k), mad)
	_grupo = "sale"      # una cama de la casa, el canto en z = 0
	var colchon := StandardMaterial3D.new()
	colchon.albedo_color = Color(0.16, 0.145, 0.12)
	_caja(Vector3(1.94, 0.12, 0.86), Vector3(0, 0.485, -0.46), colchon)
	var cama: Node3D = (load("res://zarek/muebles/old_bed_frame.glb") as PackedScene).instantiate()
	cama.rotation.y = PI / 2
	cama.position.z = -0.46
	(grupos["sale"] as Node3D).add_child(cama)
	_grupo = ""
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
	foco.shadow_bias = 0.06
	foco.shadow_normal_bias = 2.0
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

func C5(q: Array, x: float) -> float:      # curva suave por puntos (segundo, valor)
	for i in range(1, q.size()):
		if x <= float(q[i][0]):
			return lerpf(q[i - 1][1], q[i][1], smoothstep(q[i - 1][0], q[i][0], x))
	return q[-1][1]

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
			if _peor.has(TOMAS[toma][0]):
				print("DEDOS ", TOMAS[toma][0], " entran como mucho ", snappedf(_peor[TOMAS[toma][0]] * -1000.0, 0.1), " mm")
			t0 += float(TOMAS[toma][1])
		toma += 1
		if toma >= TOMAS.size():
			print("DEDOS lo más hondo que entran (m): ", _peor)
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
	for g: String in grupos:
		var si: bool = g == n
		if (grupos[g] as Node3D).visible != si or _una("g" + g):
			(grupos[g] as Node3D).visible = si
			for q: CollisionShape3D in grupos[g].find_children("*", "CollisionShape3D", true, false):
				q.disabled = not si
	_techo_caja.visible = n != "escalera" and n != "baja"
	foco.shadow_enabled = true
	cam.near = 0.05
	match n:
		"quieta":
			if _una("a"):
				m.haz("quieta", 0)
				m.gesto("seria", 60)
			if u > 2.3 and _una("b"):
				m.gesto("tic", 16)
			if u > 3.2 and _una("c"):
				m.gesto("sonrisa", 2.0)
			_mira(Vector3(0.6 - u * 0.05, 1.3, 3.0 - u * 0.14), Vector3(0, 1.0, 0))
		"anda":
			if _una("a"):
				m.haz("anda", 0)
				m.gesto("seria", 60)
			if u > 3.0 and _una("b"):
				m.gesto("sonrisa", 0.8)
			m.position = Vector3(0, 0, -3.6 + 0.60 * u)
			_mira(Vector3(0.85, 1.2, 2.5), Vector3(0, 1.0, m.position.z), 44 + u * 0.6)
			foco.light_energy = 7.0
		"corre":
			# viene despacio, de pronto corre, y te agarra la cara
			if _una("a"):
				m.haz("viene", 0, 1.5)
				m.gesto("sonrisa", 60)
			var z := -9.0 + 1.5 * minf(u, 2.0)
			if u > 2.0:
				if _una("b"):
					m.haz("corre", 0.22, 3.6)
				z = -6.0 + 3.6 * minf(u - 2.0, 1.62)
			var c := Vector3(0.0, 1.55, 0.62)
			if u > 3.45:
				if _una("c"):
					m.haz("atrapa", 0.12)
					m.gesto("gruñe", 16)
				var k := smoothstep(0.42, 1.5, u - 3.45)
				c.z = lerpf(0.62, 0.47, k) + sin(t * 41) * 0.003
				c.y = lerpf(1.55, 1.575, k)
				c.x = sin(t * 47) * 0.003
			if u > 4.9 and _una("d"):
				m.gesto("grito", 5)
			m.position = Vector3(0, 0, z)
			_mira(c, Vector3(0, lerpf(1.35, 1.6, clampf(u - 2.6, 0, 1)), m.position.z), 62)
			foco.light_energy = 6.0 if u < 3.4 else 2.0
		"cabeza":
			if _una("a"):
				m.haz("gira_cabeza", 0)
				m.gesto("seria", 60)
			if u > 3.95 and _una("b"):
				m.gesto("sonrisa", 1.6)
			m.rotation.y = PI
			_mira(Vector3(-0.35 + u * 0.03, 1.4, 2.7 - u * 0.10), Vector3(0, 1.2, 0), 42)
		"trepa":
			_trepa(u)
		"asoma":
			if _una("a"):
				m.haz("asoma", 0)
				m.gesto("sonrisa", 60)
			m.position = Vector3(0, 0, 0)
			_mira(Vector3(0.62 - u * 0.02, 1.45, 1.75 - u * 0.05), Vector3(0.26, 1.42, 0.1), 40)
			foco.light_energy = 3.0
		"luz":
			if _una("a"):
				m.haz("borde_luz", 0)
				m.gesto("seria", 60)
			if u > 2.7 and _una("b"):
				m.gesto("dolor", 16)
			if u > 5.0 and _una("c"):
				m.gesto("gruñe", 1.5)
			foco.light_energy = 1.4
			fuego.position = Vector3(-0.15, 2.3, 1.25)
			fuego.light_color = Color(1, 0.82, 0.55)
			fuego.omni_range = 2.1
			fuego.light_energy = 5.0
			_mira(Vector3(0.85, 1.35, 2.6), Vector3(-0.05, 1.12, 0.1), 42)
			foco.light_energy = 1.4
		"flash":
			if _una("a"):
				m.haz("quieta", 0)
				m.gesto("sonrisa", 60)
			foco.light_energy = 2.0
			if u > 0.3:
				if _una("b"):
					m.haz("golpe", 0.05)
					m.gesto("dolor", 20)
				foco.light_energy = 2.0 + 14.0 * exp(-(u - 0.3) * 7.0)
			_mira(Vector3(0.25, 1.45, 2.4), Vector3(0, 1.1, 0), 48)
		"busca":
			if _una("a"):
				m.haz("busca", 0)
				m.gesto("seria", 60)
			if u > 2.9 and _una("b"):
				m.gesto({"ojos_abiertos": 0.6, "neutra": 0.3}, 3)
			if u < 2.5:
				_mira(Vector3(-1.05, 1.5, -0.75), Vector3(0.05, 1.2, 0.35), 60)
				foco.light_energy = 2.2
			else:      # desde dentro del armario
				_mira(Vector3(0.0, 1.47, 0.63), Vector3(0.0, 1.49, 0.3), 62)
				cam.near = 0.02
				foco.position = Vector3(0.9, 2.0, 0.44)
				foco.shadow_enabled = false
				foco.look_at(Vector3(0, 1.5, 0.2))
				foco.light_energy = 2.4
		"escalera":
			if _una("a"):
				m.haz("sube", 0, 0.70)
				m.gesto("sonrisa", 60)
			var v := 0.70 * u / sqrt(1.0 + 0.5833 * 0.5833)
			m.position = Vector3(0, 0.5833 * v, -4.2 + v)
			_mira(m.position + Vector3(1.28, 1.15, 1.5), m.position + Vector3(0, 0.78, 0), 66)
			foco.light_energy = 6.5
		"baja":
			# se asoma arriba, baja a tirones, llega al suelo y sigue a gatas hasta ti
			var av := C5([[0.0, 0.0], [0.7, 0.0], [1.5, 0.84], [2.3, 0.84], [2.75, 1.40], [3.1, 1.40], [3.9, 2.55], [4.3, 2.8]], u)
			var s := maxf(0.0, u - 4.3)
			var z := -4.0 + av + C5([[0.0, 0.0], [1.0, 0.95], [1.5, 0.95], [2.0, 1.35], [9.0, 1.35]], s)
			m.position = Vector3(0, maxf(0.0, 1.7 - 0.17 * av / 0.28), z)
			if u < 4.0:
				if _una("a"):
					m.gesto("sonrisa", 60)
				m.baja(av, 0.28, 0.0)
			elif s < 2.0:
				if _una("b"):
					m.haz("techo", 0.35)
					m.gesto("gruñe", 3)
				m.anim.speed_scale = (1.6 if s < 1.0 else (0.0 if s < 1.5 else 1.35))
			else:
				if _una("c"):
					m.gesto("grito", 5)
				m.anim.speed_scale = 0.0
			var a := smoothstep(3.0, 5.4, u)
			_mira(Vector3(0.18, lerpf(1.5, 0.95, a), 1.25), Vector3(0, lerpf(1.35, 0.42, smoothstep(0.7, 4.6, u)), lerpf(-3.6, m.position.z + 0.55, smoothstep(0.7, 2.6, u))), lerpf(40, 52, a))
			foco.light_energy = lerpf(8.0, 4.5, a)
		"voltea":
			if _una("a"):
				m.haz("quieta", 0)
				m.gesto("seria", 60)
				m.rotation.y = PI
			if u > 1.9 and _una("b"):
				m.voltea()
			if u > 2.92 and _una("c"):
				m.gesto("sonrisa", 14)
			if u > 1.9 + m.anim.get_animation("voltea").length - 0.02 and _una("d"):
				m.voltea_fin()
			var a := minf(u, 2.9)
			_mira(Vector3(-0.25 + a * 0.05, 1.5, 3.1 - a * 0.42), Vector3(0, 1.28, 0), 46)
			foco.light_energy = 5.0
		"sale":
			if _una("a"):
				m.haz("sale", 0)
				m.gesto("seria", 60)
			if u > 2.9 and _una("b"):
				m.gesto("sonrisa", 9)
			if u > 6.38 and _una("c"):
				m.sale_fin()
			if u > 8.0:
				m.apoyo.patas = false
			var a := smoothstep(2.6, 5.4, u)
			var b := smoothstep(6.6, 8.4, u)
			_mira(Vector3(0.5, lerpf(0.75, 1.35, a), lerpf(1.35, 2.75, a)), Vector3(-0.05, lerpf(lerpf(0.12, 0.38, a), 1.15, b), lerpf(0.05, 0.75, a)), 48)
			foco.light_energy = 3.4
		"quieta2":
			if _una("a"):
				m.haz("quieta2", 0)
				m.anim.seek(1.6, true)
				m.gesto({"neutra": 1.0, "boca_abierta": 0.9, "ojos_abiertos": 0.6}, 60)
			if u > 3.36 and _una("b"):
				m.gesto("sonrisa", 30)
			if u > 5.6 and _una("c"):
				m.gesto({"neutra": 1.0, "boca_abierta": 0.9, "ojos_abiertos": 0.6}, 1.2)
			_mira(Vector3(0.45 - u * 0.05, 1.35, 2.7 - minf(u, 3.3) * 0.22), Vector3(0, 1.22, 0), 46)
		"derriba":
			# corre, te tira de espaldas y se te sube encima
			var z := -6.2 + 3.9 * minf(u, 1.42)
			if u < 1.42:
				if _una("a"):
					m.haz("corre", 0, 3.9)
					m.gesto("gruñe", 60)
			elif _una("b"):
				m.haz("derriba", 0.08)
				m.gesto("grito", 12)
			var w := maxf(0.0, u - 1.42)
			if w > 1.0 and _una("c"):
				m.gesto("sonrisa", 2.0)
			if w > 2.3 and _una("d"):
				m.gesto("gruñe", 2.0)
			m.position = Vector3(0, 0, z)
			var k := clampf((w - 0.10) / 0.42, 0.0, 1.0)
			var golpe := exp(-maxf(0.0, w - 0.52) * 7.0) * (1.0 if w > 0.52 else 0.0)
			var c := Vector3(0, lerpf(1.55, 0.10, k * k) + golpe * 0.05 * absf(sin(w * 38.0)), z + lerpf(0.66, 1.31, sin(k * PI / 2)) if w > 0.0 else 0.0)
			var q := (m.esqueleto.global_transform * m.esqueleto.get_bone_global_pose(m._hueso("mixamorig:Head"))) * Vector3(0, 0.07, 0.0)
			if OS.get_environment("MM_LEE") != "":
				var hh := (m.esqueleto.global_transform * m.esqueleto.get_bone_global_pose(m._hueso("mixamorig:RightHand"))).origin
				print("LEE w=%.2f cabeza %s camara %s dist %.2f mano %s" % [w, q - m.position, c - m.position, q.distance_to(c), hh - m.position])
			cam.position = c
			var r := golpe * 0.05 + (0.004 if w > 0.7 else 0.0)
			var a := q + Vector3(sin(t * 41) * r, sin(t * 53) * r, sin(t * 47) * r)
			cam.look_at(a, Vector3(0, 1, 0).lerp(Vector3(0, 0.02, 1), k).normalized())
			cam.fov = 66
			cam.near = 0.02
			foco.shadow_enabled = false
			foco.position = c + Vector3(0.22, 0.12 if w < 0.3 else 0.0, 0.16)
			foco.look_at(q)
			foco.light_energy = 6.0 if w <= 0.0 else lerpf(6.0, 1.1, k)
		"retro", "retro2":
			# al fondo, a oscuras; la alumbras y se va hacia atrás
			var lado := n == "retro2"
			var de := 0.3 if lado else 1.1
			if _una("a"):
				m.visible = true
				m.haz("quieta", 0)
				m.gesto("seria", 60)
			var w := u - de
			if w > 0.0 and _una("b"):
				m.haz("retrocede", 0.15)
			if w > 1.75 and _una("c"):
				m.gesto("sonrisa", 6)
			if w > 2.05 and _una("d"):
				m.gesto("grito", 16)
			var z0 := -1.6
			m.position = Vector3(0, 0, z0 - GwMadreModelo.retro(maxf(0.0, w), 5.5))
			m.visible = w < 2.74
			if lado:
				_mira(Vector3(1.2, 1.25, 1.2), Vector3(0, 0.95, lerpf(z0, minf(m.position.z, z0), 0.75)), 52)
				foco.light_energy = 13.0
			else:
				_mira(Vector3(0.25, 1.55, 1.7), Vector3(0, 1.2, -1.8), 50)
				foco.light_energy = 12.0 * smoothstep(0.55, 0.75, u) * (1.0 - 0.8 * smoothstep(2.35, 2.72, w))
		"clavada":
			if _una("a"):
				m.haz("clavada", 0)
				m.gesto("grito", 60)
			foco.light_energy = 1.2
			fuego.position = Vector3(0, 0.25, 0.7)
			fuego.light_color = Color(0.8, 0.9, 1.0)
			fuego.omni_range = 4.0
			fuego.light_energy = 2.4
			_mira(Vector3(-0.5, 1.2, 3.1), Vector3(0, 1.05, 0), 48)
			foco.light_energy = 1.2
	var lupa := OS.get_environment("MM_LUPA")      # de cerca: "LeftHand,dx,dy,dz"
	if lupa != "":
		var v := lupa.split(",")
		var q := (m.esqueleto.global_transform * m.esqueleto.get_bone_global_pose(m._hueso("mixamorig:" + v[0]))).origin
		_mira(q + Vector3(float(v[1]), float(v[2]), float(v[3])), q, 40)
		foco.light_energy = 0.5
		foco.position += Vector3(0.25, 0.1, 0)
	for k: String in m.apoyo.medida:
		if OS.get_environment("MM_DEDOS") != "" and float(m.apoyo.medida[k]) < -0.004:
			print("dedo %s t=%.2f %.1f mm" % [k, u, float(m.apoyo.medida[k]) * -1000.0])
		_peor[n] = minf(float(_peor.get(n, 0.0)), float(m.apoyo.medida[k]))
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

## Sube por la pared, pasa al techo, viene, se queda colgada mirando y cae
func _trepa(u: float) -> void:
	var pared := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
	var tec := Basis(Vector3(-1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1))
	var tec0 := Basis(Vector3(0, 0, 1), Vector3(0, -1, 0), Vector3(1, 0, 0))
	var x0 := -ANCHO / 2
	foco.light_energy = 7.0
	if u < 1.7:
		if _una("a"):
			m.haz("trepa", 0, 0.95)
			m.gesto("sonrisa", 60)
		m.transform = Transform3D(pared, Vector3(x0, 0.55 + 0.95 * u, -1.7))
	elif u < 2.7:
		if _una("b"):
			m.haz("techo", 0.5, 0.9)
		var k := smoothstep(0.0, 1.0, u - 1.7)
		var b := Basis(pared.get_rotation_quaternion().slerp(tec0.get_rotation_quaternion(), k))
		var a := k * PI / 2
		m.transform = Transform3D(b, Vector3(x0 + 0.72 * (1.0 - cos(a)), 2.165 + 0.735 * sin(a), -1.7))
	elif u < 5.0:
		var k := smoothstep(0.0, 1.0, (u - 2.7) / 1.0)
		var b := Basis(tec0.get_rotation_quaternion().slerp(tec.get_rotation_quaternion(), k))
		var w := u - 2.7
		m.transform = Transform3D(b, Vector3(x0 + 0.72 + 0.72 * sin(minf(w, 1.0) * PI / 2), ALTO, -1.7 + maxf(0.0, w - 0.35) * 0.75))
	elif u < 7.0:
		if _una("c"):
			m.haz("techo_quieta", 0.35)
			m.gesto("gruñe", 2)
	else:
		if _una("d"):
			m.haz("techo", 0.1)
			m.anim.speed_scale = 0.0
			m.gesto("grito", 8)
			m.set_meta("z", m.position.z)
		var k := clampf((u - 7.0) / 0.42, 0.0, 1.0)
		m.transform = Transform3D(tec.rotated(Vector3(0, 0, 1), PI * smoothstep(0.0, 0.8, k)), Vector3(m.position.x, ALTO * (1.0 - k * k), float(m.get_meta("z"))))
		if k >= 1.0 and _una("e"):
			m.transform = Transform3D(Basis.IDENTITY, Vector3(m.position.x, 0, float(m.get_meta("z"))))
			m.haz("aterriza", 0.06)
			m.apoyo.patas = true
		elif k >= 1.0:
			m.transform = Transform3D(Basis.IDENTITY, Vector3(m.position.x, 0, float(m.get_meta("z"))))
		if u > 8.4:
			m.apoyo.patas = false
	var alto := clampf(m.position.y, 0.0, 2.5)
	_mira(Vector3(0.45, 1.45, 2.35), Vector3(clampf(m.position.x, -0.9, 0.2), lerpf(0.75, 2.1, alto / 2.5), m.position.z + 0.2), 54)
