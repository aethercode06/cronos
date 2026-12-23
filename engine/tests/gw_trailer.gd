extends Node3D
## El tráiler de GREYWOOD: cada toma se graba con la casa del juego de verdad, la madre y el Damian nuevo (que todavía no está en el juego).
## TR_SOLO="camino,casa" qué tomas · TR_VIDEO=carpeta un jpg por fotograma (<toma>/f00000.jpg, con --fixed-fps 30)
## TR_FOTOS=carpeta TR_T="camino:1.5,casa:2" fotos sueltas · TR_LISTA=1 imprime las tomas y lo que duran
## Montaje y sonido: tools/greywood/trailer.py. Para que las velas no parpadeen a saltos hay que cambiar antes en una copia
## Time.get_ticks_msec() por el reloj de los fotogramas (lo hace .github/workflows/greywood_trailer.yml).

const FPS := 30.0
## nombre: [segundos, linterna, campo de visión a lo ancho, [[segundo, cámara, hacia dónde mira], …], temblor de la mano]
var TOMAS := {
	"camino": [5.0, true, 78.0, [[0.0, Vector3(-9.0, 1.7, 55.5), Vector3(-3.0, 2.0, 40.0)], [5.0, Vector3(-3.6, 1.7, 47.6), Vector3(0.0, 5.0, 12.0)]], 1.0],
	"casa": [5.0, false, 62.0, [[0.0, Vector3(3.6, 1.1, 34.0), Vector3(0.0, 7.6, 8.0)], [5.0, Vector3(2.6, 1.5, 28.5), Vector3(-0.4, 7.4, 8.0)]], 0.15],
	"puerta": [4.6, true, 72.0, [[0.0, Vector3(-0.5, 2.45, 13.6), Vector3(-0.5, 2.2, 9.0)], [1.6, Vector3(-0.5, 2.45, 12.7), Vector3(-0.5, 2.2, 6.0)], [4.6, Vector3(-0.5, 2.45, 9.9), Vector3(-0.7, 2.4, 2.0)]], 0.7],
	"mesa": [4.6, false, 60.0, [[0.0, Vector3(4.2, 2.05, 8.3), Vector3(8.0, 1.5, 5.2)], [4.6, Vector3(5.0, 1.9, 7.9), Vector3(8.0, 1.45, 5.2)]], 0.12],
	"triciclo": [5.0, true, 62.0, [[0.0, Vector3(1.7, 5.25, 7.6), Vector3(2.1, 4.95, 0.0)], [5.0, Vector3(1.7, 5.2, 7.9), Vector3(2.15, 4.75, 3.5)]], 0.45],
	"munecas": [3.2, false, 50.0, [[0.0, Vector3(-5.6, 9.1, -2.9), Vector3(-9.0, 9.55, -5.4)], [3.2, Vector3(-6.0, 9.05, -3.3), Vector3(-9.0, 9.6, -5.0)]], 0.4],
	"silla": [4.6, false, 62.0, [[0.0, Vector3(-5.2, 2.1, 8.2), Vector3(-9.0, 1.7, 5.6)], [4.6, Vector3(-5.7, 2.2, 7.9), Vector3(-9.0, 2.1, 5.6)]], 0.2],
	"ella_lejos": [5.4, true, 64.0, [[0.0, Vector3(3.7, 6.0, 0.5), Vector3(11.0, 5.7, 0.5)], [5.4, Vector3(4.7, 6.0, 0.5), Vector3(11.0, 5.75, 0.5)]], 0.6],
	"ella_cabeza": [3.4, true, 40.0, [[0.0, Vector3(-0.6, 6.05, 3.6), Vector3(-0.6, 5.85, 1.5)], [3.4, Vector3(-0.6, 6.05, 3.25), Vector3(-0.6, 5.9, 1.5)]], 0.4],
	"ella_techo": [3.6, true, 70.0, [[0.0, Vector3(-0.4, 5.95, 8.0), Vector3(-0.5, 7.3, 4.0)], [3.6, Vector3(-0.4, 5.95, 8.4), Vector3(-0.5, 7.4, 5.2)]], 0.9],
	"ella_cama": [3.6, true, 70.0, [[0.0, Vector3(0, 0, 0), Vector3(0, 0, 1)], [3.6, Vector3(0, 0, 0), Vector3(0, 0, 1)]], 0.7],
	"ella_corre": [2.2, true, 74.0, [[0.0, Vector3(3.9, 6.0, 0.5), Vector3(11.0, 5.8, 0.5)], [2.2, Vector3(3.5, 6.0, 0.5), Vector3(11.0, 5.8, 0.5)]], 2.2],
	"ella_cara": [3.0, false, 62.0, [[0.0, Vector3(0, 0, 0), Vector3(0, 0, 1)], [3.0, Vector3(0, 0, 0), Vector3(0, 0, 1)]], 0.4],
	"el_pasillo": [4.4, false, 56.0, [[0.0, Vector3(1.0, 2.0, 0.4), Vector3(1.0, 1.95, -6.0)], [4.4, Vector3(1.0, 1.95, 0.9), Vector3(1.0, 1.95, -6.0)]], 0.25],
	"el_cara": [3.4, false, 40.0, [[0.0, Vector3(0, 0, 0), Vector3(0, 0, 1)], [3.4, Vector3(0, 0, 0), Vector3(0, 0, 1)]], 0.2],
	"el_armario": [4.6, false, 70.0, [[0.0, Vector3(0, 0, 0), Vector3(0, 0, 1)], [4.6, Vector3(0, 0, 0), Vector3(0, 0, 1)]], 0.5],
	"el_puerta": [2.6, true, 74.0, [[0.0, Vector3(6.6, 2.4, 0.6), Vector3(3.0, 2.1, 0.5)], [0.6, Vector3(6.7, 2.4, 0.6), Vector3(3.0, 2.1, 0.5)], [2.6, Vector3(8.0, 2.4, 0.7), Vector3(3.0, 2.0, 0.4)]], 1.2],
	"el_corre": [2.8, true, 76.0, [[0.0, Vector3(1.0, 2.4, 1.0), Vector3(1.0, 2.0, -6.0)], [2.8, Vector3(0.6, 2.4, 7.6), Vector3(1.0, 2.0, -3.0)]], 2.0],
	"el_cae": [2.8, false, 66.0, [[0.0, Vector3(3.6, 1.6, 0.0), Vector3(8.0, 1.6, 0.4)], [2.8, Vector3(3.6, 1.5, 0.1), Vector3(7.4, 1.3, 0.4)]], 0.8],
	"el_corriente": [2.0, false, 58.0, [[0.0, Vector3(3.9, 2.1, 1.1), Vector3(7.0, 1.9, 0.3)], [2.0, Vector3(4.1, 2.1, 1.1), Vector3(7.0, 1.9, 0.3)]], 0.8],
	"sello": [4.6, false, 66.0, [[0.0, Vector3(-0.5, -6.5, -27.2), Vector3(-0.5, -6.8, -36.0)], [4.6, Vector3(-0.5, -6.45, -29.8), Vector3(-0.5, -6.75, -36.0)]], 0.3],
	"sierra": [2.2, false, 52.0, [[0.0, Vector3(0, 0, 0), Vector3(0, 0, 1)], [2.2, Vector3(0, 0, 0), Vector3(0, 0, 1)]], 0.4],
}
var gw: Node3D
var el: GwDamianModelo
var ella: GwMadreModelo
var t := 0.0
var toma := ""
var _ruido := FastNoiseLite.new()
var _deco: Node3D
var _llaves: Array = []       # de las tomas que calculan su cámara
var _extra := {}

func _ready() -> void:
	if OS.get_environment("TR_LISTA") != "":
		for k in TOMAS:
			print("TOMA %s %.1f" % [k, TOMAS[k][0]])
		get_tree().quit()
		return
	seed(7)
	_ruido.frequency = 0.35
	gw = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null or gw.partida.menu == null and not gw.partida.jugando:
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
	_preparar()
	var pide := OS.get_environment("TR_SOLO")
	var lista: Array = Array(pide.split(",")) if pide != "" else TOMAS.keys()
	var fotos := {}
	for q in OS.get_environment("TR_T").split(",", false):
		if not fotos.has(q.get_slice(":", 0)):
			fotos[q.get_slice(":", 0)] = []
		fotos[q.get_slice(":", 0)].append(float(q.get_slice(":", 1)))
	if not fotos.is_empty():
		lista = fotos.keys()
	for k: String in lista:
		await _graba(k, fotos.get(k, []))
	print("TRAILER OK")
	get_tree().quit()

func _preparar() -> void:
	var pa: GwPartida = gw.partida
	pa.explorar = true
	pa._cerrar_menu()
	pa.jugando = true
	pa._negro.color.a = 0.0
	if pa._luz_menu:
		pa._luz_menu.queue_free()
		pa._luz_menu = null
	pa.set_process(false)
	# fuera todo lo escrito: solo queda el filtro de color (capa 40)
	for c: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if c.layer != 40:
			c.visible = false
	var pl: AetherPlayerFP = gw.player
	pl.frozen = true
	pl.set_physics_process(false)
	pl.set_process(false)
	pl.set_process_input(false)
	pl.set_process_unhandled_input(false)
	for c in pl.get_children():
		if c is CollisionShape3D:
			c.disabled = true
	for x in [gw.damian, gw.madre]:
		if x:
			x.visible = false
			x.set_process(false)
			x.set_physics_process(false)
	if gw.paranormal:
		gw.paranormal.set_process(false)
	gw.elec.corriente = true
	gw.interior.corriente = true
	gw._t_bienvenida = 0.0
	el = GwDamianModelo.new()
	add_child(el)
	el.visible = false
	ella = GwMadreModelo.new()
	add_child(ella)
	ella.visible = false
	get_viewport().msaa_3d = Viewport.MSAA_4X

func _graba(k: String, fotos: Array) -> void:
	var q: Array = TOMAS[k]
	toma = k
	RenderingServer.render_loop_enabled = false
	if _deco:
		_deco.queue_free()
	_deco = Node3D.new()
	add_child(_deco)
	_llaves = q[3]
	_extra = {}
	el.visible = false
	ella.visible = false
	ella.gesto("seria", 60)
	ella.apoyo.patas = false
	ella.apoyo.activo = false
	ella.transform = Transform3D.IDENTITY
	el.transform = Transform3D.IDENTITY
	gw._t_rayo = 9999.0
	gw._rayo = 0.0
	gw.flash.visible = q[1]
	gw.partida.sin_linterna = not q[1]
	gw.amarilla = 0.0
	gw.linterna_k = 1.0
	var cam: Camera3D = gw.player.camera
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = q[2]
	t = 0.0
	_monta(k)
	_mira(0.0, 0.0)
	# que se asienten las luces, la niebla, el bosque y el pelo
	for i in 70:
		await get_tree().process_frame
		t = 0.0
		cam.fov = q[2]
		_mueve(k, 0.0, 0.0)
		_mira(0.0, 0.0)
	var dir := OS.get_environment("TR_VIDEO")
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir.path_join(k))
		RenderingServer.render_loop_enabled = true
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	var n := int(round(float(q[0]) * FPS))
	var paso := maxi(1, int(OS.get_environment("TR_PASO")))
	if paso > 1:
		RenderingServer.render_loop_enabled = false
	var ini := Time.get_unix_time_from_system()
	for i in n:
		t = i / FPS
		_mueve(k, t, 1.0 / FPS)
		_mira(t, float(q[4]))
		if dir != "" and i % paso != 0:
			pass
		elif dir != "":
			if paso > 1:
				RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s/f%05d.jpg" % [dir, k, i], 0.94)
			if paso > 1:
				RenderingServer.render_loop_enabled = false
		elif fotos.any(func(f): return absf(float(f) - t) < 0.5 / FPS):
			RenderingServer.render_loop_enabled = true
			var t0 := Time.get_unix_time_from_system()
			for j in 2:
				get_tree().paused = true
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%04d.jpg" % [OS.get_environment("TR_FOTOS"), k, int(t * 100)], 0.92)
			get_tree().paused = false
			RenderingServer.render_loop_enabled = false
			print("TR foto %s %.2f · %.1f s · sala %s" % [k, t, (Time.get_unix_time_from_system() - t0) / 2.0, gw.lbl_sala.text])
		await get_tree().process_frame
	print("TR toma %s: %d fotogramas en %.0f s" % [k, n, Time.get_unix_time_from_system() - ini])

## La cámara por sus llaves (curva suave) con el pulso de una mano.
func _mira(s: float, temblor: float) -> void:
	var a: Array = _llaves[0]
	var b: Array = _llaves[_llaves.size() - 1]
	for i in _llaves.size() - 1:
		if s >= float(_llaves[i][0]):
			a = _llaves[i]
			b = _llaves[i + 1]
	var u := clampf((s - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0])), 0.0, 1.0)
	if _llaves.size() > 2:
		u = u * u * (3.0 - 2.0 * u)
	var p: Vector3 = (a[1] as Vector3).lerp(b[1], u)
	var m: Vector3 = (a[2] as Vector3).lerp(b[2], u)
	var paso := p.distance_to(a[1]) * 0.0
	var tb := Vector3(_ruido.get_noise_2d(s * 3.0, 1.0), _ruido.get_noise_2d(s * 3.0, 50.0) + paso, 0) * 0.045 * temblor
	p += tb
	m += Vector3(_ruido.get_noise_2d(s * 2.2, 90.0), _ruido.get_noise_2d(s * 2.2, 130.0), _ruido.get_noise_2d(s * 2.2, 170.0)) * 0.10 * temblor * minf(1.0, p.distance_to(m) * 0.25)
	if temblor > 0.45 and _llaves[0][1] != _llaves[_llaves.size() - 1][1]:      # los pasos
		var v := (b[1] as Vector3).distance_to(a[1]) / maxf(0.001, float(b[0]) - float(a[0]))
		p.y += absf(sin(s * PI * clampf(v * 1.05, 0.9, 2.9))) * 0.035 * clampf(v, 0.0, 1.6)
	var d := m - p
	var pl: AetherPlayerFP = gw.player
	pl.set_look(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	# los pies en el suelo de su planta: la casa decide por ellos qué planta se dibuja
	var suelo := 0.0
	for y in [-8.0, -2.6, 0.8, 4.4, 7.9]:
		if p.y - 0.15 >= y and (y != 0.8 or p.z < 12.0) and (y < 0.0 or y >= 0.8):
			suelo = y
	if p.y > 0.0 and suelo < 0.0:
		suelo = 0.0
	pl.head.position.y += p.y - pl.camera.global_position.y + (pl.global_position.y - suelo)
	pl.global_position.y = suelo
	pl.global_position += Vector3(p.x - pl.camera.global_position.x, 0, p.z - pl.camera.global_position.z)

func _luz(p: Vector3, c: Color, e: float, r: float, sombra := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	_deco.add_child(l)
	l.global_position = p
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.shadow_enabled = sombra
	return l

func _sala(n: String, si: bool) -> void:
	for id in gw.interior.circ_on.keys():
		if String(id).ends_with("|" + n):
			gw.interior.circ_on[id] = si
	gw.interior.aplicar_estado()

func _puerta(id: String, abierta: bool, quien := Vector3.INF) -> void:
	var d: Dictionary = gw.puertas.por_id(id)
	if d.is_empty() or bool(d["abierta"]) == abierta:
		return
	gw.puertas.abrir(d, abierta, quien)

func _pon(n: Node3D, p: Vector3, hacia: Vector3) -> void:
	n.visible = true
	n.global_position = p
	n.rotation = Vector3(0, atan2(hacia.x - p.x, hacia.z - p.z), 0)

func _charco(p: Vector3, lado: float, c: Color) -> void:
	var ch := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(lado, lado)
	ch.mesh = qm
	ch.rotation.x = -PI / 2
	_deco.add_child(ch)
	ch.global_position = p
	var m := StandardMaterial3D.new()
	m.albedo_texture = GwTrampas._charco_tex()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic_specular = 0.9
	ch.material_override = m

## Pone cada cosa en su sitio antes de empezar la toma.
func _monta(k: String) -> void:
	match k:
		"casa":
			gw._figura.visible = true
			gw._luz_figura.visible = true
			gw._t_rayo = 9999.0
		"puerta":
			_puerta("0:-0.5:9", false)
			_sala("Vestíbulo y escalera principal", true)
		"mesa":
			_sala("Comedor", true)
			gw.partida.silla.poner(Vector3(5.15, 0.8, 6.95), Vector3(8.0, 0.8, 5.5))
			gw.partida.silla.set_process(false)
		"triciclo":
			_sala("Pasillo de la segunda planta", true)
			var tr = gw.paranormal.triciclo
			var pts := PackedVector2Array()
			for i in 50:
				pts.append(Vector2(2.15 + 0.22 * sin(i * 0.16), -3.6 + i * 0.2))
			gw.paranormal._echar_a_andar(tr, "1", pts, false)
			tr.vmax = 2.4
		"munecas":
			_sala("Buhardilla", true)
		"silla":
			_sala("Salón", true)
			_llaves = TOMAS[k][3]
			gw.paranormal._vuela = {}
		"ella_lejos":
			_sala("Pasillo este", true)
			_pon(ella, Vector3(10.6, 4.4, 0.5), Vector3(0, 4.4, 0.5))
			ella.haz("quieta", 0.0)
		"ella_cabeza":
			_sala("Pasillo de la segunda planta", false)
			_pon(ella, Vector3(-0.6, 4.4, 1.7), Vector3(-0.6, 4.4, -9.0))
			ella.haz("gira_cabeza", 0.0)
			_luz(Vector3(1.6, 6.6, 0.2), Color(0.55, 0.68, 0.9), 1.6, 5.0)
		"ella_techo":
			_sala("Pasillo de la segunda planta", false)
			ella.visible = true
			ella.haz("techo", 0.0)
			ella.anim.speed_scale = 1.9
			ella.gesto("gruñe", 60)
		"ella_cama":
			var n: Node3D
			for par in gw.interior.piezas_nodos:
				if String(par[1].get("m", "")).ends_with("old_bed_frame") and String(par[1].get("sala", "")) == "Dormitorio":
					n = par[0]
			var c := n.global_position
			var x := n.global_basis.x.normalized()
			if absf(x.x) < 0.5 and x.z < 0.0 or x.x > 0.5:
				x = -x
			var p := Vector3(c.x, 0, c.z) + x * (0.45 * n.global_basis.x.length() + 0.02)
			p.y = 4.41
			_pon(ella, p, p + x)
			ella.haz("sale", 0.0)
			ella.anim.seek(2.7, true)
			ella.gesto("sonrisa", 60)
			_sala("Dormitorio", false)
			var l := x.cross(Vector3.UP)
			_llaves = [[0.0, p + x * 2.3 + l * 0.35 + Vector3(0, 0.55, 0), p + Vector3(0, 0.2, 0)], [3.6, p + x * 2.75 + l * 0.35 + Vector3(0, 0.75, 0), p + x * 0.5 + Vector3(0, 0.35, 0)]]
			print("TR cama ", c, " hacia ", x)
		"ella_corre":
			_sala("Pasillo este", false)
			_pon(ella, Vector3(10.8, 4.4, 0.5), Vector3(0, 4.4, 0.5))
			ella.haz("corre", 0.0)
			ella.gesto("grito", 60)
		"ella_cara":
			# a oscuras, la llama de una cerilla y ella detrás
			_sala("Pasillo de la segunda planta", false)
			var o := Vector3(-0.6, 4.4, 5.4)
			_pon(ella, o, o + Vector3(0, 0, 1))
			ella.haz("atrapa", 0.0)
			ella.gesto("sonrisa", 60)
			_llaves = [[0.0, o + Vector3(0.02, 1.55, 0.75), o + Vector3(0, 1.55, 0)], [3.0, o + Vector3(0.0, 1.56, 0.62), o + Vector3(0, 1.57, 0)]]
			_extra["l"] = _luz(o + Vector3(0.22, 1.36, 0.62), Color(1.0, 0.62, 0.28), 0.0, 2.6)
		"el_pasillo":
			_puerta("0:1:-5", true, Vector3(1, 0.8, 0))
			_sala("Pasillo trasero", true)
			_sala("Vestíbulo y escalera principal", false)
			el.toma("hacha")
			_pon(el, Vector3(1.0, 0.8, -8.2), Vector3(1.0, 0.8, 9.0))
			el.haz("anda", 0.0)
			_luz(Vector3(1.0, 3.2, -8.4), Color(1.0, 0.72, 0.42), 3.2, 7.0)
		"el_cara":
			_sala("Taller de Damian", true)
			el.toma("machete")
			var o := Vector3(9.3, -2.6, -2.4)
			_pon(el, o, o + Vector3(0.35, 0, 1))
			el.haz("busca", 0.0)
			_llaves = [[0.0, o + Vector3(0.75, 1.62, 1.55), o + Vector3(0.0, 1.62, 0)], [3.4, o + Vector3(0.5, 1.62, 1.25), o + Vector3(0, 1.66, 0)]]
			_luz(o + Vector3(-1.2, 2.2, 0.9), Color(1.0, 0.7, 0.42), 1.5, 5.0)
		"el_armario":
			var e := {}
			for x in gw.historia.escondites:
				if String(x["t"]) == "Guardarropa":
					e = x
			var o: Vector3 = e["pos"]
			var h := Vector3(-5.5, 0.8, 0.9)
			var d := Vector3(h.x - o.x, 0, h.z - o.z).normalized()
			el.toma("hacha")
			_pon(el, Vector3(o.x, 0.8, o.z) + d * 1.25, o)
			el.haz("escucha", 0.0)
			_sala("Guardarropa", true)
			var c := Vector3(o.x, 0.8 + 1.5, o.z)
			_llaves = [[0.0, c, c + d + Vector3(0, 0.02, 0)], [4.6, c - d * 0.06, c + d + Vector3(0, 0.0, 0)]]
			_luz(Vector3(o.x, 2.9, o.z) + d * 1.6 + d.cross(Vector3.UP) * 0.9, Color(1.0, 0.74, 0.46), 1.6, 4.5)
			gw.historia.capa.visible = true
			for x in gw.historia.capa.get_children():
				if x is CanvasItem:
					x.visible = x == gw.historia._rendija
			gw.historia._rendija.set_meta("tipo", "armario")
			gw.historia._rendija.queue_redraw()
			print("TR armario ", o, " hacia ", d)
		"el_puerta":
			_puerta("0:3:0.5", false)
			_sala("Antecocina", false)
			_sala("Vestíbulo y escalera principal", true)
			el.toma("hacha")
			_pon(el, Vector3(1.88, 0.8, 0.45), Vector3(9.0, 0.8, 0.45))
			el.haz("patada", 0.0)
			_luz(Vector3(1.2, 3.1, 0.4), Color(1.0, 0.75, 0.45), 2.6, 6.0)
		"el_corre":
			_puerta("0:1:-5", true, Vector3(1, 0.8, 0))
			_sala("Pasillo trasero", true)
			el.toma("motosierra")
			_pon(el, Vector3(1.0, 0.8, -7.4), Vector3(1.0, 0.8, 9.0))
			el.haz("corre", 0.0, 4.4)
		"el_cae", "el_corriente":
			_sala("Antecocina", true)
			el.toma("machete" if k == "el_cae" else "hacha")
			if k == "el_cae":
				_charco(Vector3(7.7, 0.815, 0.4), 2.2, Color(0.10, 0.075, 0.03, 0.9))
				_pon(el, Vector3(11.4, 0.8, 0.45), Vector3(0, 0.8, 0.4))
				el.haz("corre", 0.0)
			else:
				_charco(Vector3(6.8, 0.815, 0.3), 2.6, Color(0.05, 0.06, 0.065, 0.8))
				_pon(el, Vector3(6.8, 0.8, 0.3), Vector3(3.8, 0.8, 1.2))
				el.haz("chispa", 0.0)
				_extra["l"] = _luz(Vector3(6.2, 1.1, 0.5), Color(0.55, 0.75, 1.0), 2.4, 4.0)
		"sello":
			_puerta("-2:-0.5:-30", true, Vector3(0, -8, -20))
			_pon(ella, Vector3(-0.5, -8.0, -36.6), Vector3(-0.5, -8.0, 0))
			ella.haz("quieta", 0.0)
		"sierra":
			_sala("Taller de Damian", false)
			el.toma("motosierra")
			var o := Vector3(9.3, -2.6, -3.2)
			_pon(el, o, o + Vector3(0.0, 0, 1))
			el.haz("quieto", 0.0)
			_llaves = [[0.0, o + Vector3(-0.5, 1.35, 2.7), o + Vector3(0, 1.3, 0)], [2.2, o + Vector3(-0.35, 1.4, 2.1), o + Vector3(0, 1.38, 0)]]
			_luz(o + Vector3(1.1, 2.2, -1.1), Color(1.0, 0.32, 0.2), 3.4, 5.0)
			_luz(o + Vector3(-1.4, 1.7, 1.4), Color(1.0, 0.7, 0.45), 0.7, 4.5)

func _mueve(k: String, s: float, d: float) -> void:
	gw._t_sala = 0.0
	if gw.paranormal:
		if d > 0.0:
			gw.paranormal.avanzar(d)
	var rayo := {"camino": [], "casa": [2.4], "puerta": [], "el_corre": []}
	for r in rayo.get(k, []):
		if absf(s - float(r)) < 0.01 and d > 0.0:
			gw._rayo = 0.27       # un solo resplandor, sin el doble fogonazo
	match k:
		"puerta":
			if s >= 0.9:
				_puerta("0:-0.5:9", true, Vector3(-0.5, 0.8, 13))
		"mesa":
			# la silla vacía se aparta sola
			var u := smoothstep(1.7, 3.1, s)
			gw.partida.silla.n.global_position = Vector3(5.75, 0.8, 5.95).lerp(Vector3(5.25, 0.8, 6.9), u)
			gw.partida.silla.n.rotation.y = lerpf(1.7, 2.25, u)
		"silla":
			if s >= 0.0 and d == 0.0 and gw.paranormal._vuela.is_empty():
				gw.paranormal._silla()
				if not gw.paranormal._vuela.is_empty():
					var c: Vector3 = gw.paranormal._vuela["c"]
					var o: Vector3 = _llaves[0][1]
					_llaves = [[0.0, o, c + Vector3(0, 0.15, 0)], [4.6, o.lerp(c, 0.12), c + Vector3(0, 0.55, 0)]]
					print("TR silla ", c)
			if not gw.paranormal._vuela.is_empty() and d == 0.0:
				gw.paranormal._vuela["t"] = 1.2
		"ella_lejos":
			# la luz falla, y cada vez que vuelve está más cerca
			var on := s < 1.5 or s > 2.1 and s < 3.0 or s > 3.6
			gw.interior.atenua = 1.0
			gw.linterna_k = 1.0 if on else 0.02
			if d > 0.0 and absf(s - 1.5) < 0.02 or absf(s - 3.0) < 0.02:
				_sala("Pasillo este", false)
			if d > 0.0 and absf(s - 1.8) < 0.02:
				ella.global_position.x = 8.3
			if d > 0.0 and absf(s - 3.3) < 0.02:
				ella.global_position.x = 6.55
				ella.haz("quieta2", 0.0)
				ella.gesto("sonrisa", 60)
		"ella_cabeza":
			if d == 0.0:
				ella.anim.seek(0.0, true)
		"ella_techo":
			var z := 1.7 + 0.59 * 1.9 * s
			var f := Vector3(0, 0, 1)
			ella.global_transform = Transform3D(GwMadre._b_techo(f), Vector3(-0.9, 7.98, z))
		"ella_corre":
			ella.global_position.x = 10.8 - 3.0 * s
			if d == 0.0:
				ella.anim.seek(0.0, true)
		"ella_cama", "ella_cara":
			if d == 0.0:
				ella.anim.seek(2.7 if k == "ella_cama" else 0.0, true)
			if k == "ella_cara":
				(_extra["l"] as OmniLight3D).light_energy = (1.5 + 0.22 * sin(s * 9.0) + 0.12 * sin(s * 17.0)) * smoothstep(0.25, 0.6, s)
		"el_pasillo":
			el.global_position.z = -8.2 + 0.98 * s
			if d == 0.0:
				el.anim.seek(0.4, true)
		"el_corre":
			el.global_position.z = -7.4 + 4.4 * s
		"el_puerta":
			if d == 0.0:
				el.anim.seek(0.0, true)
			if s >= 0.46:
				var h: Dictionary = gw.puertas.por_id("0:3:0.5")
				if not h["abierta"]:
					gw.puertas.abrir(h, true, Vector3(1.8, 0.8, 0.5))
			if s > 1.25 and el.anim.current_animation == "patada":
				el.haz("anda", 0.35)
			if s > 1.35:
				el.global_position.x += 1.1 * d
		"el_armario":
			if d == 0.0:
				el.anim.seek(0.3, true)
		"el_cae":
			if d == 0.0:
				el.anim.seek(0.0, true)
			var ca := 1.0
			if s < ca:
				el.global_position.x = 11.4 - 3.23 * s
			else:
				if el.anim.current_animation != "cae" and el.anim.assigned_animation != "cae":
					el.haz("cae", 0.08)
				el.global_position.x = 11.4 - 3.23 * ca - 0.55 * (1.0 - exp(-(s - ca) * 4.0))
		"el_corriente":
			(_extra["l"] as OmniLight3D).light_energy = 2.4 + 0.9 * sin(s * 6.0) + 0.3 * sin(s * 11.0)
