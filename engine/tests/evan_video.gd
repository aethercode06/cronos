extends "res://tests/evan_fotos.gd"
## Las animaciones de Evan en vídeo, dentro de la casa y con el jugador andando de verdad:
## EV_TOMA=pasos godot … --write-movie x.avi --fixed-fps 30 res://tests/evan_video.tscn · imprime «CORTE a b» = primer y último fotograma útiles.
var guion: Array = []
var _t := 0.0
var _rueda := false
var _dir := Vector2.ZERO
var _mira := Vector2.ZERO
var hechos: Array = []                 # [[segundo, Callable]]: lo que hace en la toma
var _fija = null                       # [punto del suelo, segundo]: los últimos centímetros hasta el sitio justo
var _ojos := 0.0                       # altura de los ojos pedida (se inclina sobre lo que hace); 0 = la suya
var _puerta := {}
var _giro_puerta := []                 # [segundo en que empieza, dura, ángulo]
var _llama_luz: OmniLight3D
var _silla_n := {}

func _prepara_jugador(p: Vector3, hacia: Vector3) -> void:
	var pl: AetherPlayerFP = gw.player
	var d := hacia - p
	_mira = Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	pl.set_look(_mira.x, _mira.y)
	pl.global_position = Vector3(p.x, p.y - pl.eye_height, p.z)
	pl.velocity = Vector3.ZERO

func _process(delta: float) -> void:
	if ev == null:
		return
	var pl: AetherPlayerFP = gw.player
	if _rueda:
		_t += delta
		# [segundo, avance, correr, rumbo°, cabeceo°]: el rumbo y el cabeceo van suaves hacia lo pedido
		var g: Array = guion[0]
		for q in guion:
			if _t >= float(q[0]):
				g = q
		pl.move_override = Vector2(0, -float(g[1]))
		pl.run_override = bool(g[2])
		var m := Vector2(deg_to_rad(float(g[3])), deg_to_rad(float(g[4])))
		_mira.x = lerp_angle(_mira.x, m.x, 1.0 - exp(-delta * 3.2))
		_mira.y = lerpf(_mira.y, m.y, 1.0 - exp(-delta * 3.0))
		pl.set_look(_mira.x, _mira.y)
		while not hechos.is_empty() and _t >= float(hechos[0][0]):
			(hechos.pop_front()[1] as Callable).call()
		if _fija != null and _t >= float(_fija[1]):
			var f: Vector3 = _fija[0]
			var k := 1.0 - exp(-delta * 5.0)
			pl.global_position = Vector3(lerpf(pl.global_position.x, f.x, k), pl.global_position.y, lerpf(pl.global_position.z, f.z, k))
		if _ojos > 0.0:
			pl.eye_height = lerpf(pl.eye_height, _ojos, 1.0 - exp(-delta * 4.0))
			pl.head.position.y = pl.eye_height
		if not _giro_puerta.is_empty() and _t >= float(_giro_puerta[0]):
			var q := clampf((_t - float(_giro_puerta[0])) / float(_giro_puerta[1]), 0.0, 1.0)
			gw.puertas._poner(_puerta, float(_giro_puerta[2]) * (q * q * (3.0 - 2.0 * q)))
	_cada(delta)
	ev.exposicion = gw.env.tonemap_exposure
	ev.tick(delta, pl)
	gw._fps[0] = 0.0      # la calidad automática mide el reloj de los fotogramas y la bajaría sola
	gw._fps[1] = 0
	get_viewport().scaling_3d_scale = 1.0
	gw.evan.mano.raiz.visible = false
	var l := ev.luz_linterna()
	gw.evan.flash_node.global_transform = l

func _foto(_k: String) -> void:
	pass

func _tras() -> void:
	var pl: AetherPlayerFP = gw.player
	pl.frozen = false
	pl.set_physics_process(true)
	pl.set_process(true)
	for c in pl.get_children():
		if c is CollisionShape3D:
			c.disabled = false
	gw.partida.sin_linterna = false
	gw.flash.visible = true
	if OS.get_environment("EV_CAMINO") != "":
		for z in range(12, 58, 2):
			var x0 := 99.0
			var x1 := -99.0
			for i in range(-60, 61):
				if gw.en_camino(Vector3(i * 0.25, 0, z)):
					x0 = minf(x0, i * 0.25)
					x1 = maxf(x1, i * 0.25)
			print("CAMINO z %d: %.1f a %.1f" % [z, x0, x1])
	match OS.get_environment("EV_TOMA"):
		"puerta", "coger", "llave", "cerilla", "camara", "campanilla", "aceite", "cepo", "soga", "silla":
			var tm := OS.get_environment("EV_TOMA")
			await call("_puerta_toma" if tm == "puerta" else "_" + tm)
		"casa":
			await _toma(Vector3(-0.5, 2.45, 8.7), Vector3(-0.8, 2.25, 0.0), [[0.0, 0, false, 2, -5], [2.6, 0, false, 24, 3], [4.2, 0, false, -14, -8], [5.6, 0.9, false, 1, -5], [8.4, 0, false, -10, -3]], 11.0)
		"camino":
			await _toma(Vector3(-1.9, 1.65, 52.0), Vector3(-0.6, 1.6, 42.0), [[0.0, 0, false, -7, -3], [0.7, 0.9, false, -7, -4], [2.2, 1.0, true, -3, -3], [7.0, 0, false, -10, -4], [8.4, 0, false, 14, 3]], 10.0)
	print("EVAN VIDEO OK")
	get_tree().quit()

func _toma(p: Vector3, hacia: Vector3, g: Array, dura: float) -> void:
	RenderingServer.render_loop_enabled = false
	guion = g
	_prepara_jugador(p, hacia)
	for i in 80:
		gw.partida.sin_linterna = _apaga_linterna
		gw.flash.visible = not _apaga_linterna
		await get_tree().process_frame
	ev._lleva("Right", "")
	for n in {"llave_usa": "llave", "abre": "pomo", "coge": "llave", "coge_grande": "botella", "coloca": "cepo"}:
		var al: Array = ev.datos.animaciones[n].alcance
		var h := ev.mano_en(n, float(al[3]) + (0.14 if n == "llave_usa" else 0.0), {"llave_usa": "llave", "abre": "pomo", "coge": "llave", "coge_grande": "botella", "coloca": "cepo"}[n]).origin
		print("EVAN alcance ", n, " ", al, " hueco ", h)
	ev.gesto.clear()
	ev.postura = ""
	print("EVAN sitio ", gw.lbl_sala.text, " ", gw.player.global_position)
	# EV_PARTE="2/9" EV_VIDEO=carpeta: dibuja y guarda solo su trozo (en GitHub cada máquina hace uno)
	var n := int(round(dura * 30.0))
	var parte := OS.get_environment("EV_PARTE")
	var de := 0
	var hasta := n
	if parte != "":
		var i := int(parte.get_slice("/", 0))
		var k := int(parte.get_slice("/", 1))
		de = n * i / k
		hasta = n * (i + 1) / k
	var dir := OS.get_environment("EV_VIDEO")
	var paso := maxi(1, int(OS.get_environment("EV_PASO")))
	seed(7)
	var a := Engine.get_process_frames()
	_t = 0.0
	_rueda = true
	var t0 := Time.get_unix_time_from_system()
	for f in n:
		var toca := dir != "" and f >= de and f < hasta and f % paso == 0
		RenderingServer.render_loop_enabled = toca or (dir != "" and f >= de - 3 and f < hasta and paso == 1)
		await get_tree().process_frame
		if toca:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/f%05d.jpg" % [dir, f], 0.94)
		if f % 15 == 0:
			print("EVAN f %d · %s · %.0f s reales · v %.1f · %s" % [f, ev.postura, Time.get_unix_time_from_system() - t0, Vector2(gw.player.velocity.x, gw.player.velocity.z).length(), gw.player.global_position])
	_rueda = false
	RenderingServer.render_loop_enabled = false
	print("CORTE %d %d" % [a, Engine.get_process_frames()])

# ================================================================================================== las otras: cada una en su sitio de la casa
var _llamita: MeshInstance3D
var _t_llama := -1.0
var _chorro: MeshInstance3D
var _pide_chorro := 0.0
var _charcos: Array = []
var _fogonazo: SpotLight3D

func _suena(n: String, p: Vector3, db := -4.0, tono := 1.0) -> void:
	ZarekSonido.en(gw, n, p, db, 14.0, tono)

## La cámara tiene que estar aquí para que lo que toca (mundo) quede en (x, y, z) delante de los ojos.
func _ojos_para(mundo: Vector3, a: Vector3, yaw: float, pitch: float) -> Vector3:
	return mundo - Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0)) * a

func _alc(n: String) -> Vector3:
	var a: Array = ev.datos.animaciones[n].alcance
	return Vector3(a[0], a[1], a[2])

func _laton(c: Color, met: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = met
	m.roughness = 0.42
	return m

## El escudo con su pomo y su bocallave en la hoja de una puerta. Devuelve [pomo, bocallave] (nodos que giran con la hoja).
func _pomo(id: String, lado: float) -> Array:
	_puerta = gw.puertas.por_id(id)
	gw.puertas._poner(_puerta, 0.0)
	var h: Dictionary = _puerta["nodos"][0]
	var hoja: Node3D = (h["piv"] as Node3D).get_child(0)
	var e: Node3D = (load("res://zarek/kit/escudo_pomo.glb") as PackedScene).instantiate()
	hoja.add_child(e)
	e.scale = Vector3(1, 1, 0.80)
	e.position = Vector3(float(h["ancho"]) - 0.085, 1.07, 0)
	for m: MeshInstance3D in e.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var negro := m.mesh.surface_get_material(i) != null and m.mesh.surface_get_material(i).resource_name.contains("negro")
			m.set_surface_override_material(i, _laton(Color(0.01, 0.01, 0.01), 0.0) if negro else _laton(Color(0.24, 0.19, 0.115), 0.8))
	var r := []
	for q in [Vector3(0, -0.10, lado * 0.082), Vector3(0, 0.055, lado * 0.040)]:
		var n := Node3D.new()
		hoja.add_child(n)
		n.position = e.position + q
		r.append(n)
	return r

func _abre_puerta(ang: float, dura := 1.5) -> void:
	_giro_puerta = [_t, dura, ang]
	_suena("puerta_crujido", gw.puertas.centro(_puerta), -7.0)

func _abre_con(id: String, yaw: float, lado: float, ang: float, antes: Array) -> void:
	var n := _pomo(id, lado)
	await get_tree().process_frame
	var suelo: float = float(_puerta["y0"])
	var adel := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.FORWARD
	if antes.is_empty():      # llega andando, abre y pasa
		var o := _ojos_para(n[0].global_position, _alc("abre"), yaw, -40.0)
		var p := Vector3(o.x, suelo + 1.65, o.z) - adel * 1.55
		_fija = [o, 1.25]
		hechos = [[1.0, func(): _ojos = o.y - suelo], [1.45, func(): ev.haz("abre", 0.2, 1.0, n[0].global_position)], [1.92, func(): _suena("pomo_cerrado", n[0].global_position, -14.0, 1.2)], [2.17, func(): _abre_puerta(ang)], [2.7, func(): _ojos = 1.65; _fija = null]]
		await _toma(p, p + adel * 4.0 - Vector3(0, 0.5, 0), [[0.0, 0.62, false, yaw, -8], [0.9, 0.0, false, yaw, -40], [2.75, 0.55, false, yaw, -6], [3.3, 0.8, false, yaw, -5]], 5.2)
	else:
		var o := _ojos_para(n[1].global_position + Vector3(0, 0, 0), _alc("llave_usa") + Vector3(-0.10, 0.05, -1.0).normalized() * 0.056, yaw, -14.0)
		var o2 := _ojos_para(n[0].global_position, _alc("abre"), yaw, -40.0)
		var p := Vector3(o.x, suelo + 1.65, o.z) - adel * 0.05
		var ojal := Node3D.new()
		add_child(ojal)
		ojal.global_position = n[1].global_position - Basis.from_euler(Vector3(deg_to_rad(-14.0), deg_to_rad(yaw), 0)) * Vector3(-0.10, 0.05, -1.0).normalized() * 0.056
		_fija = [o, 0.0]
		_ojos = o.y - suelo
		hechos = [[0.35, func(): ev.haz("llave_usa", 0.3, 1.0, ojal)], [0.95, func(): _suena("gw_clac", n[1].global_position, -8.0, 1.0)], [2.1, func(): _fija = [o2, 0.0]; _ojos = o2.y - suelo], [2.55, func(): ev.haz("abre", 0.2, 1.0, n[0].global_position)], [3.27, func(): _abre_puerta(ang, 2.0)], [3.9, func(): _ojos = 1.65; _fija = null]]
		await _toma(p, p + adel * 4.0 - Vector3(0, 1.0, 0), [[0.0, 0.0, false, yaw, -14], [2.1, 0.0, false, yaw, -40], [3.9, 0.35, false, yaw, -7]], 5.2)

func _puerta_toma() -> void:
	await _abre_con("0:3:0.5", -90.0, 1.0, 1.45, [])

func _llave() -> void:
	await _abre_con("0:-10:2", 0.0, 1.0, 1.35, [1])

## Un sitio despejado encima de un mueble: barre con rayos y se queda con el hueco liso más alto y más cerca del borde.
func _tapa(c: Vector3, r: float, suelo: float, hacia: Vector3, libre := 4) -> Vector3:
	var sp := get_world_3d().direct_space_state
	var alto := {}
	for i in range(-12, 13):
		for j in range(-12, 13):
			var p := c + Vector3(i, 0, j) * r / 12.0
			var q := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, suelo + 1.7, p.z), Vector3(p.x, suelo + 0.4, p.z), 1))
			alto[Vector2i(i, j)] = float((q["position"] as Vector3).y) if not q.is_empty() else -9.0
	var mejor := Vector3.INF
	var mn := -99.0
	for k: Vector2i in alto:
		if alto[k] < suelo + 0.6:
			continue
		var ok := true
		for i in range(-libre, libre + 1):
			for j in range(-libre, libre + 1):
				if absf(float(alto.get(k + Vector2i(i, j), -9.0)) - alto[k]) > 0.006:
					ok = false
		var p := c + Vector3(k.x, 0, k.y) * r / 12.0
		var v := -p.dot(hacia)
		if ok and v > mn:
			mn = v
			mejor = Vector3(p.x, alto[k], p.z)
	return mejor

func _coger() -> void:
	var suelo := 0.8
	var m := OS.get_environment("EV_MUEBLE")
	var c := Vector3(12.73, 0.8, 5.5)
	var yaw := -90.0
	if m != "":
		c = Vector3(m.get_slice(",", 0).to_float(), 0.8, m.get_slice(",", 1).to_float())
		yaw = m.get_slice(",", 2).to_float()
	var adel := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3.FORWARD
	var der := adel.cross(Vector3.UP)
	var t := Vector3.INF
	for libre in [5, 4, 3, 2]:      # el hueco más despejado de las tres cómodas
		for dz in [0.0, -1.33, 1.33]:
			if t == Vector3.INF:
				t = _tapa(c + Vector3(0, 0, dz), 0.6, suelo, adel, libre)
	t += adel * -0.06
	print("EVAN tapa ", t)
	var cosas := []
	var ojos := []
	for q in [["coge", 0.54, "llave", -43.0, t + Vector3(0, 0.010, 0) + adel * 0.02], ["coge_grande", 0.57, "botella", -22.0, t + Vector3(0, 0.115, 0) + adel * 0.15 + der * 0.03]]:
		var b := ev.mano_en(q[0], q[1], q[2]).basis.orthonormalized()
		b = Basis.from_euler(Vector3(deg_to_rad(q[3]), deg_to_rad(yaw), 0)) * b
		var n := Node3D.new()
		add_child(n)
		n.add_child(ev.pieza(q[2]))
		if q[2] == "llave":      # tumbada: el eje a lo largo de la mesa y la cara hacia arriba
			var z := Vector3(b.z.x, 0, b.z.z).normalized()
			var y := Vector3.UP * signf(b.y.y)
			n.global_transform = Transform3D(Basis(y.cross(z), y, z), q[4])
		else:
			var z := Vector3.UP
			var x := (b.x - z * b.x.dot(z)).normalized()
			n.global_transform = Transform3D(Basis(x, z.cross(x), z), q[4])
		for g: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			g.layers = 1
		cosas.append(n)
		ojos.append(_ojos_para(q[4], _alc(q[0]), yaw, q[3]))
	ev.gesto.clear()
	ev.postura = ""
	var o: Vector3 = ojos[0]
	var o2: Vector3 = ojos[1]
	var p := Vector3(o.x, suelo + 1.65, o.z) - adel * 0.9
	_fija = [o, 0.9]
	hechos = [[0.6, func(): _ojos = o.y - suelo], [1.35, func(): ev.haz("coge", 0.2, 1.0, cosas[0].global_position, cosas[0])], [1.93, func(): _suena("llaves", t, -10.0)], [2.9, func(): _fija = [o2, 0.0]; _ojos = o2.y - suelo], [3.25, func(): ev.haz("coge_grande", 0.2, 1.0, cosas[1].global_position, cosas[1])], [3.86, func(): _suena("gw_loza", t, -10.0)], [4.5, func(): _ojos = 1.5]]
	await _toma(p, t, [[0.0, 0.5, false, yaw, -22], [0.55, 0.0, false, yaw, -43], [2.1, 0.0, false, yaw, -30], [2.9, 0.0, false, yaw, -22], [4.9, 0.0, false, yaw + 14, -10]], 5.8)

func _cerilla() -> void:
	_llama_luz = OmniLight3D.new()
	_llama_luz.light_color = Color(1.0, 0.62, 0.3)
	_llama_luz.omni_range = 6.5
	_llama_luz.light_energy = 0.0
	_llama_luz.shadow_enabled = true
	_llama_luz.light_cull_mask = 0xFFFFF & ~(1 << 19)      # a los brazos, a un palmo, los quemaría: llevan la suya
	add_child(_llama_luz)
	_llama_mano = OmniLight3D.new()
	_llama_mano.light_color = Color(1.0, 0.60, 0.30)
	_llama_mano.omni_range = 0.9
	_llama_mano.omni_attenuation = 0.7
	_llama_mano.light_cull_mask = 1 << 19
	_llama_mano.light_energy = 0.0
	add_child(_llama_mano)
	ev.esqueleto.skeleton_updated.connect(_pon_llama)
	_llamita = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.019, 0.039)
	_llamita.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = load("res://greywood/evan/llama_cerilla.png")
	m.albedo_color = Color(2.2, 2.2, 2.2)
	_llamita.material_override = m
	_llamita.visible = false
	add_child(_llamita)
	ev.evento.connect(func(n):
		if n == "raspa":
			_suena("cerilla", gw.player.camera.global_position, -6.0)
		if n == "prende":
			_t_llama = 0.0
		if n == "apaga":
			_t_llama = -2.0)
	gw.interior.corriente = false
	gw.interior.aplicar_estado()
	_apaga_linterna = true
	hechos = [[0.5, func(): ev.haz("cerilla", 0.25)], [6.3, func(): ev.haz("cerilla_apaga", 0.15)]]
	await _toma(Vector3(4.2, 2.45, 8.3), Vector3(8.0, 1.75, 5.2), [[0.0, 0, false, -51, -10], [3.0, 0.0, false, -66, -6], [3.8, 0.55, false, -58, -8], [5.6, 0.0, false, -44, -7]], 7.4)

var _apaga_linterna := false
var _llama_mano: OmniLight3D
var _llama_esc := 0.0

func _camara() -> void:
	_fogonazo = SpotLight3D.new()
	_fogonazo.spot_angle = 52.0
	_fogonazo.spot_range = 22.0
	_fogonazo.light_color = Color(0.92, 0.96, 1.0)
	_fogonazo.shadow_enabled = true
	_fogonazo.light_energy = 0.0
	_fogonazo.light_cull_mask = 0xFFFFF & ~(1 << 19)
	gw.player.camera.add_child(_fogonazo)
	ev.evento.connect(func(n):
		if n == "dispara":
			_fogonazo.light_energy = 26.0
			_suena("camara", gw.player.camera.global_position, -2.0))
	hechos = [[0.3, func(): ev.haz("camara", 0.2)]]
	await _toma(Vector3(-5.2, 2.45, 8.2), Vector3(-9.0, 1.8, 5.6), [[0.0, 0, false, 55, -7], [0.5, 0, false, 50, -4], [2.6, 0, false, 40, -6]], 3.7)

func _campanilla() -> void:
	ev.evento.connect(func(n):
		if n == "suena":
			_suena("gw_campanilla_sola", gw.player.camera.global_position + Vector3(0, -0.2, 0), -10.0, randf_range(0.97, 1.03)))
	hechos = [[0.25, func(): ev.haz("campanilla", 0.25)]]
	await _toma(Vector3(3.7, 6.0, 0.5), Vector3(11.0, 5.6, 0.5), [[0.0, 0, false, -90, -5], [1.6, 0, false, -76, -3]], 3.2)

func _aceite() -> void:
	var dm: GwDamian = gw.damian
	var t: Dictionary = dm.tramo(0)
	var s1 := float(t["l"]) - 0.5
	for i in 24:
		var q := s1 - i * 0.25
		if dm.normal(0, q).y < 0.98 and dm.normal(0, q - 0.3).y < 0.98:      # el primer escalón desde arriba
			s1 = q
			break
	print("EVAN escalera ", s1, " ", dm.punto(0, s1), " ", dm.normal(0, s1))
	var abajo := dm.punto(0, s1 - 0.6)
	var p := dm.punto(0, s1 + 0.62)
	var d := (abajo - p)
	d.y = 0
	d = d.normalized()
	var yaw := rad_to_deg(atan2(-d.x, -d.z))
	ev.evento.connect(func(n):
		if n == "vierte":
			_pide_chorro = 1.0
			_suena("goteo", abajo, -4.0, 0.8)
			for m in gw.partida.inventos._mojar(0, s1 - 1.0, s1 - 0.1, Color(0.05, 0.035, 0.012, 0.8), 0.04):
				_charcos.append([m, m.global_transform.basis, randf() * 0.35])
				m.visible = false
		if n == "cierra":
			_pide_chorro = 0.0)
	_chorro = MeshInstance3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.09, 0.06, 0.02)
	m.roughness = 0.06
	m.metallic_specular = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_chorro.material_override = m
	_chorro.layers = 1 | (1 << 19)
	add_child(_chorro)
	hechos = [[0.1, func(): _ojos = 1.42], [0.45, func(): ev.haz("vierte", 0.3)], [2.9, func(): _ojos = 1.6]]
	await _toma(p + Vector3(0, 1.65, 0), abajo + Vector3(0, 0.6, 0), [[0.0, 0, false, yaw, -36], [0.5, 0, false, yaw - 4, -40], [3.0, 0, false, yaw, -34]], 4.1)

func _cepo() -> void:
	var o := Vector3(0.9, 0.0, -2.2)
	var e := OS.get_environment("EV_MUEBLE")
	var yaw := 0.0
	if e != "":
		o = Vector3(e.get_slice(",", 0).to_float(), 0, e.get_slice(",", 1).to_float())
		yaw = e.get_slice(",", 2).to_float()
	var suelo := 0.8
	var a := _alc("coloca")
	var ojos := _ojos_para(Vector3(o.x, suelo + 0.06, o.z), a, yaw, -56.0)
	var real := Node3D.new()
	add_child(real)
	real.add_child(ev.pieza("cepo"))
	real.visible = false
	for g: MeshInstance3D in real.find_children("*", "MeshInstance3D", true, false):
		g.layers = 1
	ev.evento.connect(func(n):
		if n == "puesto":
			var h: Transform3D = ev._hueco["Right"].global_transform
			var z := Vector3.UP
			var x := (h.basis.x - z * h.basis.x.dot(z)).normalized()
			real.global_transform = Transform3D(Basis(x, z.cross(x), z), Vector3(h.origin.x, suelo - 0.013 + 0.015, h.origin.z))
			real.visible = true
			_suena("impacto_metal", o, -6.0))
	hechos = [[0.05, func(): _ojos = ojos.y - suelo], [0.35, func(): ev.haz("coloca", 0.25, 1.0, Vector3(o.x, suelo + 0.03, o.z))], [2.6, func(): _ojos = 1.0]]
	await _toma(Vector3(ojos.x, suelo + 1.65, ojos.z), Vector3(o.x, suelo, o.z), [[0.0, 0, false, yaw, -56], [2.3, 0, false, yaw, -57], [3.0, 0, false, yaw, -58]], 3.8)

func _soga() -> void:      # el cordel de las latas, atado al marco de una puerta
	var d: Dictionary = gw.puertas.por_id("0:3:0.5")
	gw.puertas._poner(d, 1.45)
	var u := Vector3(0, 0, 1)
	var suelo := 0.8
	gw.partida.trampas._colocar({"k": "latas", "p": Vector3(2.86, suelo + 0.02, 0.5), "u": u, "w": 1.16, "yaw": 0.0})
	var nudo := Vector3(2.84, suelo + 0.265, 1.02)
	var ojos := _ojos_para(nudo, Vector3(0.0, -0.128, -0.43), -90.0, -34.0)
	hechos = [[0.05, func(): _ojos = ojos.y - suelo], [0.4, func(): ev.haz("ata", 0.25)], [1.95, func(): _suena("gw_cuerda", nudo, -8.0, 1.3)], [2.7, func(): _ojos = 1.0], [3.0, func(): _suena("tintineo", nudo, -12.0)]]
	await _toma(Vector3(ojos.x, suelo + 1.65, ojos.z), nudo, [[0.0, 0, false, -90, -40], [0.4, 0, false, -90, -34], [2.7, 0, false, -62, -36]], 4.0)

func _silla() -> void:
	var yaw := rad_to_deg(0.5)
	var t := GwPartida.TALLER + Basis(Vector3.UP, 0.5) * Vector3(-0.05, 0, -0.5)
	var pl: AetherPlayerFP = gw.player
	var ojos := t + Vector3(0, 1.17, 0)
	var s: Node3D = (load("res://greywood/evan/silla_brazos.glb") as PackedScene).instantiate()
	add_child(s)
	s.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw) + PI), t)
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		var q := StandardMaterial3D.new()
		var ruta := "res://zarek/texturas/Wood094/" if m.name.contains("silla") else "res://zarek/texturas/Fabric028/"
		q.albedo_texture = load(ruta + "color.jpg")
		q.albedo_color = Color(0.24, 0.23, 0.23) if m.name.contains("silla") else Color(0.30, 0.36, 0.48)
		q.normal_enabled = true
		q.normal_texture = load(ruta + "normal.jpg")
		q.roughness_texture = load(ruta + "rough.jpg")
		q.roughness = 1.0
		q.metallic_specular = 0.2
		m.material_override = q
		m.layers = 1 << 19
	ev.ancla = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-40.0), deg_to_rad(yaw), 0)), ojos)
	ev.sosten = {"Left": "atado", "Right": "atado"}
	for l in ["Left", "Right"]:
		var a := ev.anim if l == "Left" else ev.anim_d
		a.play("atado", 0.0)
		a.advance(0.0)
		var h: Transform3D = (ev.ancla as Transform3D) * ev._base * (ev.global_transform.affine_inverse() * ev.esqueleto.global_transform) * ev.esqueleto.get_bone_global_pose(ev.esqueleto.find_bone("mixamorig_%sHand" % l))
		var c: Node3D = (load("res://greywood/evan/ligadura.glb") as PackedScene).instantiate()
		add_child(c)
		var esp := Vector3(-1, 1, 1) if l == "Right" else Vector3.ONE
		c.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw) + PI) * Basis.from_scale(esp), h.origin + Vector3(0, 0.0, 0) + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0, 0, 0.022))
		for m: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
			m.layers = 1 << 19
			var q := StandardMaterial3D.new()
			q.vertex_color_use_as_albedo = true
			q.roughness = 0.95
			q.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.material_override = q
		print("EVAN muñeca ", l, " ", h.origin - t)
		_silla_n[l] = {"n": c, "v": Vector3.ZERO, "cae": false, "p": c.global_position, "m": h.origin}
	ev.evento.connect(func(n):
		if n == "tiron":
			_suena("gw_cuerda", ojos, -8.0, 0.8)
		if n == "suelta_dcha":
			_silla_n["Right"].cae = true
		if n == "suelta_izq":
			_silla_n["Left"].cae = true)
	_apaga_linterna = true
	pl.set_physics_process(false)
	hechos = [[2.0, func(): ev.haz("tira", 0.1)], [2.9, func(): ev.haz("tira", 0.1)], [3.8, func(): ev.haz("se_suelta", 0.1)]]
	pl.eye_height = 1.17
	pl.head.position.y = 1.17
	await _toma(ojos, ojos + Vector3(-1, -0.5, -2), [[0.0, 0, false, yaw + 6, -14], [0.7, 0, false, yaw - 2, -36], [1.9, 0, false, yaw + 3, -38], [3.7, 0, false, yaw, -36], [6.9, 0, false, yaw + 4, -20]], 7.8)

## Lo que se mueve fotograma a fotograma: la llama, el fogonazo, el chorro, las cuerdas que caen.
func _cada(delta: float) -> void:
	var pl: AetherPlayerFP = gw.player
	if _apaga_linterna:
		gw.flash.visible = false
		gw.partida.sin_linterna = true
	elif ev._que.get("Left", "") != "linterna":      # guardada en el bolsillo no alumbra
		gw.flash.visible = false
		gw.partida.sin_linterna = true
	elif _rueda:
		gw.flash.visible = true
		gw.partida.sin_linterna = false
	if _llamita:
		if _t_llama >= 0.0:
			_t_llama += delta
		var k := clampf(_t_llama / 0.10, 0.0, 1.0) if _t_llama >= 0.0 else 0.0
		var pico := 1.0 + 1.6 * exp(-_t_llama * 5.0) if _t_llama >= 0.0 else 0.0      # al prender da un fogonazo y se calma
		var tiem := 1.0 + 0.10 * sin(_t_llama * 23.0) * sin(_t_llama * 7.3) + 0.05 * sin(_t_llama * 41.0)
		_llamita.visible = k > 0.0
		_llama_luz.light_energy = 1.15 * k * pico * tiem
		_llama_mano.light_energy = 0.30 * k * pico * tiem
		_llama_esc = k * (0.8 + 0.35 * pico * 0.5) * tiem
	if _fogonazo and _fogonazo.light_energy > 0.0:
		_fogonazo.light_energy = maxf(0.0, _fogonazo.light_energy * exp(-delta * 6.5) - delta * 2.0)
	for q in _charcos:
		q[2] -= delta
		var w := clampf(-q[2] / 1.1, 0.0, 1.0)
		(q[0] as Node3D).visible = w > 0.0
		(q[0] as Node3D).global_basis = (q[1] as Basis).scaled_local(Vector3(0.25 + 0.75 * w, 0.4 + 0.6 * w, 1.0))
	if _chorro:
		_dibuja_chorro(delta)
	for l in _silla_n:
		var q: Dictionary = _silla_n[l]
		if not q.cae and q.v == Vector3.ZERO:      # la cuerda cede lo que tira la muñeca
			var w: Vector3 = ev.esqueleto.global_transform * ev.esqueleto.get_bone_global_pose(ev.esqueleto.find_bone("mixamorig_%sHand" % l)).origin - q.m
			(q.n as Node3D).global_position = q.p + w.limit_length(0.022) * 0.9 + Vector3(0, 0.003, 0)
		if q.cae:
			q.v += Vector3(0, -9.8, 0) * delta
			var n: Node3D = q.n
			n.global_position += (q.v + n.global_basis.x.normalized() * 0.5) * delta
			n.rotate_object_local(Vector3.BACK, -3.0 * delta)
			if n.global_position.y < GwPartida.TALLER.y + 0.03:
				n.global_position.y = GwPartida.TALLER.y + 0.03
				q.cae = false

## La llama va en la punta de la cerilla en cuanto el esqueleto se coloca (si no, se quedaba un fotograma atrás al sacudirla).
func _pon_llama() -> void:
	var pl: AetherPlayerFP = gw.player
	var punta: Vector3 = ev._hueco["Right"].to_global(Vector3(0.0015, -0.001, 0.031))
	var arriba := (Vector3.UP - Vector3(pl.velocity.x, 0, pl.velocity.z) * 0.10).normalized()
	var x: Vector3 = pl.camera.global_basis.x
	_llamita.global_basis = Basis(x, arriba, x.cross(arriba)).orthonormalized().scaled(Vector3.ONE * maxf(0.01, _llama_esc))
	_llamita.global_position = punta + arriba * 0.0150 * _llama_esc
	_llama_luz.global_position = punta + Vector3(0, 0.04, 0) - pl.camera.global_basis.z * 0.05
	_llama_mano.global_position = punta + Vector3(0, 0.09, 0) - pl.camera.global_basis.z * 0.03

var _k_chorro := 0.0
var _caido := 0.0
func _dibuja_chorro(delta: float) -> void:
	_k_chorro = move_toward(_k_chorro, _pide_chorro, delta * 5.0)
	_caido = minf(1.0, _caido + delta * 3.0) if _pide_chorro > 0.0 else _caido
	_chorro.visible = _k_chorro > 0.02
	if not _chorro.visible or not ev._cosa.has("Right"):
		_chorro.visible = false
		return
	var c: Node3D = ev._cosa["Right"].get_child(0)
	var boca := c.to_global(Vector3(0.150, 0.432, -0.047))
	var eje := (c.global_basis * Vector3(0.75, 0.65, 0)).normalized()
	var v := Vector3(eje.x, minf(0.0, eje.y) - 0.1, eje.z) * 0.45
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var antes: Array = []
	var u: Vector3 = gw.player.camera.global_basis.x
	for i in 22:
		var t := i * 0.028 * _caido
		var p := boca + v * t + Vector3(0, -4.9 * t * t, 0) + u * sin(t * 40.0 - _t * 26.0) * 0.004 * t * 6.0
		var r := (0.010 / sqrt(1.0 + t * 7.0)) * _k_chorro * (1.0 + 0.25 * sin(t * 60.0 - _t * 40.0))
		var f: Array = []
		for j in 7:
			var a := TAU * j / 6.0
			var n := u * cos(a) + u.cross(Vector3.UP).normalized() * sin(a)
			f.append([p + n * r, n])
		if not antes.is_empty():
			for j in 6:
				for q: Array in [antes[j], f[j], f[j + 1], antes[j], f[j + 1], antes[j + 1]]:
					st.set_normal(q[1])
					st.add_vertex(q[0])
		antes = f
	_chorro.mesh = st.commit()
	_chorro.global_transform = Transform3D.IDENTITY
