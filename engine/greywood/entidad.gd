extends Node3D
class_name GwEntidad
## Lo que hay en la casa. No se le ve: se le nota. Es una presencia con un sitio de verdad que recorre la casa todo el
## tiempo, atraviesa las paredes y viene a donde está Evan, se queda un rato y se va. Según lo cerca que esté:
## - las luces se apagan un poco a su paso, una detrás de otra, y vuelven cuando se aleja; la linterna flojea;
## - las lámparas y lo que cuelga se mecen, los visillos se levantan;
## - el suelo cruje con sus pasos, sin nadie encima; la casa entera respira, despacio;
## - en la pared junto a la que se para crecen venas negras que laten, y se quedan ahí;
## y mientras está contigo hace una o dos cosas: levanta los objetos del suelo, da la vuelta a las cruces, aparta las
## sillas de golpe, deja huellas de manos por el techo que vienen hacia ti, hace pasar una sombra sin cuerpo por
## delante de tu linterna, prueba el pomo de una puerta o te mira con dos ojos desde lo oscuro.
## Las fases del miedo (GwTerror) solo cambian cada cuánto viene y cuánto se atreve.
## GW_SIN=entidad lo quita; GW_ENTIDAD=<acto> fuerza que venga y haga ese acto (fotos y pruebas).

enum E { LEJOS, VIENE, AQUI, SE_VA }
const ACTOS := ["levitar", "cruces", "sillas", "manos", "sombra", "pomo", "puerta", "ojos", "cucarachas"]
const MAX_FOCOS := 6

var juego: Node3D
var estado := E.LEJOS
var p := Vector3(0, -50, 0)     # dónde está (a la altura de los pies)
var fuerza := 0.0               # 0-1 cuánto se nota
var cerca := 0.0                # 0-1 lo encima que está de Evan (para el sonido y el posprocesado)
var visitas := 0
var hechos: Array = []
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _t_est := 0.0
var _dur := 18.0
var _desde := Vector3.ZERO
var _hasta := Vector3.ZERO
var _ang := 0.0
var _lado := 1.0
var _t_acto := 0.0
var _actos_quedan := 0
var _ultimo := {}
var _t_paso := 0.0
var _t_resp := 5.0
var _t_dentro := 0.0
var _focos: Array = []          # {p, r, r_max}
var _foco_i := 0
var _lev: Array = []
var _t_lev := 0.0
var _manos: Array = []          # {p, n, giro, t, nodo}
var _mat_mano: StandardMaterial3D
var _sombra: Node3D
var _sombra_t := -1.0
var _sombra_a := Vector3.ZERO
var _sombra_b := Vector3.ZERO
var _ojos: Node3D
var _t_ojos := 0.0
var _forzado := ""

func construir(j: Node3D) -> void:
	juego = j
	_rng.randomize()
	_forzado = OS.get_environment("GW_ENTIDAD")
	juego.interior.atenua = _atenua
	_ojos = Node3D.new()
	_ojos.visible = false
	add_child(_ojos)
	for s in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.085, 0.06)
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.disable_fog = true
		m.albedo_texture = juego.interior._halo_tex()
		m.albedo_color = Color(1.0, 0.86, 0.62, 0.9)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(s * 0.055, 0, 0)
		_ojos.add_child(mi)
	print("GREYWOOD entidad: en la casa")

# ================================================================== lo que hace con la luz
## Lo llama GwInterior por cada luz encendida: cuánto queda de ella.
func _atenua(q: Vector3, electrica: bool) -> float:
	if fuerza <= 0.01 or absf(q.y - p.y - 2.0) > 2.6:
		return 1.0
	var d := Vector2(q.x - p.x, q.z - p.z).length()
	var k := (1.0 - smoothstep(1.5, 7.5, d)) * fuerza
	if k <= 0.01:
		return 1.0
	# no es un parpadeo de bombilla floja: se hunde, tiembla abajo y vuelve
	var tiembla := 0.5 + 0.5 * sin(_t * 13.0 + q.x * 3.0) * sin(_t * 7.3 + q.z)
	var hondo := 0.86 if electrica else 0.6
	return 1.0 - k * hondo * (0.82 + 0.18 * tiembla)

# ================================================================== cada fotograma
func tick(delta: float, dentro: bool, sala: String) -> void:
	_t += delta
	var pl: AetherPlayerFP = juego.player
	var cam := pl.camera
	var pj := pl.global_position
	if not dentro or sala.begins_with("Porche") or sala.begins_with("Balcón"):
		fuerza = move_toward(fuerza, 0.0, delta * 0.5)
		cerca = move_toward(cerca, 0.0, delta * 0.5)
		if estado != E.LEJOS:
			_ir_a(E.LEJOS)
		_efectos(delta, cam, pj, false)
		return
	_t_dentro += delta
	_t_est += delta
	var fase: int = juego.terror.fase if juego.terror else 1
	match estado:
		E.LEJOS:
			fuerza = move_toward(fuerza, 0.0, delta * 0.3)
			if _t_est > _dur or (_forzado != "" and _t_est > 1.0):
				_viene(cam, pj)
		E.VIENE:
			fuerza = move_toward(fuerza, 1.0, delta * 0.4)
			var k := clampf(_t_est / _dur, 0.0, 1.0)
			# hacia donde esté Evan ahora
			_hasta = _hasta.lerp(_detras_de(cam, pj, 2.6), minf(1.0, delta * 0.8))
			p = _desde.lerp(_hasta, k * k * (3.0 - 2.0 * k))
			p.y = pj.y
			_pasos(delta, 0.95)
			if k >= 1.0:
				_ir_a(E.AQUI)
		E.AQUI:
			fuerza = move_toward(fuerza, 1.0, delta * 0.5)
			# da vueltas a su alrededor, casi siempre fuera de la vista
			_ang += delta * 0.32 * _lado
			var obj := pj + Vector3(sin(_ang), 0, cos(_ang)) * (2.4 + 0.5 * sin(_t * 0.6))
			p = p.lerp(obj, minf(1.0, delta * 0.7))
			p.y = pj.y
			_pasos(delta, 1.7)
			_t_acto -= delta
			if _t_acto <= 0.0 and _actos_quedan > 0:
				_actos_quedan -= 1
				_t_acto = _rng.randf_range(6.0, 9.0)
				_actuar(cam, sala, fase)
			if _t_est > _dur:
				_ir_a(E.SE_VA)
		E.SE_VA:
			fuerza = move_toward(fuerza, 0.0, delta / 6.0)
			p = p.lerp(_hasta, minf(1.0, delta * 0.35))
			_pasos(delta, 1.1)
			if _t_est > 7.0:
				_ir_a(E.LEJOS)
	var d := Vector2(p.x - pj.x, p.z - pj.z).length()
	cerca = move_toward(cerca, fuerza * (1.0 - smoothstep(2.0, 9.0, d)), delta * 0.6)
	_efectos(delta, cam, pj, true)

func _ir_a(e: E) -> void:
	estado = e
	_t_est = 0.0
	var fase: int = juego.terror.fase if juego.terror else 1
	match e:
		E.LEJOS:
			# cuanto más miedo, menos tarda en volver
			_dur = [_rng.randf_range(34.0, 52.0), _rng.randf_range(24.0, 40.0), _rng.randf_range(16.0, 28.0), 14.0][clampi(fase, 0, 3)]
			if visitas == 0:
				_dur = 20.0
		E.AQUI:
			_dur = _rng.randf_range(13.0, 19.0)
			visitas += 1
			_actos_quedan = 2 if fase >= 1 or _forzado != "" else 1
			_t_acto = _rng.randf_range(1.5, 3.5)
			_lado = 1.0 if _rng.randf() < 0.5 else -1.0
			_foco_en_pared()
			if juego.terror:
				juego.terror.subir(7.0)
			# la respiración, en la nuca
			var cam: Camera3D = juego.player.camera
			ZarekSonido.en(self, "aliento", cam.global_position + cam.global_basis.z * 0.8 + cam.global_basis.x * 0.4 * _lado, -9.0, 5.0, 0.55)
		E.SE_VA:
			var a := _rng.randf() * TAU
			_hasta = p + Vector3(sin(a), 0, cos(a)) * 12.0

func _detras_de(cam: Camera3D, pj: Vector3, d: float) -> Vector3:
	var b := cam.global_basis.z
	b.y = 0.0
	b = b.normalized() if b.length() > 0.1 else Vector3.BACK
	return pj + b.rotated(Vector3.UP, 0.7 * _lado) * d

func _viene(cam: Camera3D, pj: Vector3) -> void:
	# empieza lejos, delante de donde mira Evan (así se ven caer las luces una a una) la mitad de las veces
	var f := -cam.global_basis.z
	f.y = 0.0
	f = f.normalized() if f.length() > 0.1 else Vector3.FORWARD
	if _rng.randf() < 0.45:
		f = -f
	_desde = pj + f.rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * 13.0
	p = _desde
	_hasta = _detras_de(cam, pj, 2.6)
	_ir_a(E.VIENE)
	_dur = _rng.randf_range(9.0, 13.0)
	_t_paso = 0.0
	ZarekSonido.en(self, "gw_tension", _desde + Vector3(0, 1.5, 0), -12.0, 30.0, 0.6)
	if _rng.randf() < 0.5 or _forzado == "ojos":
		_abrir_ojos(cam)

# ------------------------------------------------------------------ pasos de nadie
func _pasos(delta: float, cada: float) -> void:
	_t_paso -= delta
	if _t_paso > 0.0:
		return
	_t_paso = cada * _rng.randf_range(0.85, 1.25)
	ZarekSonido.en(self, "paso_madera", p + Vector3(0, 0.05, 0), -9.0, 16.0, 0.58)
	if _rng.randf() < 0.45:
		ZarekSonido.en(self, "crujido", p + Vector3(0, 0.05, 0), -9.0, 14.0, 0.75)

func _efectos(delta: float, cam: Camera3D, pj: Vector3, dentro: bool) -> void:
	# la linterna flojea cuando la tienes encima
	juego.linterna_k = 1.0 - cerca * (0.38 + 0.12 * sin(_t * 11.0) * sin(_t * 3.7))
	if dentro and fuerza > 0.2:
		juego.interior.mecer_cerca(p + Vector3(0, 2.2, 0), 6.0, 0.10 * fuerza)
		if juego.rastros:
			juego.rastros.empujar(p, 3.5, delta * 0.9 * fuerza)
		if juego.vida:
			juego.vida._racha = maxf(juego.vida._racha, fuerza * 0.9)
	if dentro:
		_respirar(delta, cam)
	_focos_tick(delta)
	_lev_tick(delta)
	_manos_tick(delta, cam)
	_sombra_tick(delta)
	_ojos_tick(delta, cam)

## La casa respira: un aliento enorme y lentísimo que sale de las paredes.
func _respirar(delta: float, cam: Camera3D) -> void:
	_t_resp -= delta
	if _t_resp > 0.0:
		return
	var m: float = (juego.terror.miedo if juego.terror else 30.0) / 100.0
	_t_resp = lerpf(11.0, 6.0, maxf(m, cerca)) * _rng.randf_range(0.85, 1.15)
	var a := _rng.randf() * TAU
	ZarekSonido.en(self, "aliento", cam.global_position + Vector3(sin(a) * 3.0, 0.8, cos(a) * 3.0), lerpf(-19.0, -7.0, maxf(m * 0.6, cerca)), 14.0, 0.33)

# ================================================================== venas negras en la pared
func _foco_en_pared() -> void:
	var o := p + Vector3(0, 1.5, 0)
	var mejor := {}
	var bd := 99.0
	for k in 10:
		var d := Vector3(sin(k * TAU / 10.0), 0, cos(k * TAU / 10.0))
		var r := _rayo(o, o + d * 5.0)
		if not r.is_empty():
			var dd := o.distance_to(r["position"])
			if dd < bd and dd > 0.2:
				bd = dd
				mejor = r
	if mejor.is_empty():
		return
	poner_foco((mejor["position"] as Vector3) + Vector3(0, _rng.randf_range(-0.5, 0.7), 0), _rng.randf_range(1.3, 2.3))

func poner_foco(q: Vector3, r: float) -> void:
	for f in _focos:
		if (f["p"] as Vector3).distance_to(q) < 1.6:
			f["r_max"] = minf(3.2, float(f["r_max"]) + 0.5)
			return
	var nuevo := {"p": q, "r": 0.05, "r_max": r}
	if _focos.size() < MAX_FOCOS:
		_focos.append(nuevo)
	else:
		_focos[_foco_i] = nuevo
		_foco_i = (_foco_i + 1) % MAX_FOCOS

func _focos_tick(delta: float) -> void:
	var m: ShaderMaterial = juego._mat_paredes
	if m == null or _focos.is_empty():
		return
	var cambia := false
	for f in _focos:
		if float(f["r"]) < float(f["r_max"]):
			f["r"] = minf(float(f["r_max"]), float(f["r"]) + delta * 0.16)
			cambia = true
	if cambia:
		var a: Array = []
		for i in 8:
			if i < _focos.size():
				var q: Vector3 = _focos[i]["p"]
				a.append(Vector4(q.x, q.y, q.z, float(_focos[i]["r"])))
			else:
				a.append(Vector4(0, 0, 0, 0))
		m.set_shader_parameter("focos", a)
		m.set_shader_parameter("n_focos", _focos.size())
		m.set_shader_parameter("podredumbre", 1.0)
	# un latido: dos golpes y una pausa
	var c := fmod(_t, 1.5)
	var lat := exp(-pow((c - 0.15) * 9.0, 2.0)) + 0.6 * exp(-pow((c - 0.45) * 9.0, 2.0))
	m.set_shader_parameter("pulso", lat * (0.35 + 0.65 * cerca))

# ================================================================== los actos
func _actuar(cam: Camera3D, sala: String, fase: int) -> void:
	if _forzado != "":
		print("GW entidad forzada: %s %s" % [_forzado, hacer(_forzado, cam, sala)])
		return
	var l := ACTOS.duplicate()
	if fase == 0:
		# al principio, lo que se puede dudar si pasó
		l = ["pomo", "puerta", "cruces", "ojos", "cucarachas", "sombra"]
	l.shuffle()
	for a in l:
		if _t - float(_ultimo.get(a, -999.0)) < 75.0:
			continue
		if hacer(a, cam, sala):
			return

func hacer(a: String, cam: Camera3D, sala: String) -> bool:
	var ok := false
	match a:
		"levitar": ok = _levitar(cam)
		"cruces": ok = _cruces()
		"sillas": ok = _sillas(sala)
		"manos": ok = _manos_vienen(cam)
		"sombra": ok = _sombra_pasa(cam)
		"pomo": ok = _pomo(cam)
		"puerta": ok = _puerta(cam)
		"ojos": ok = _abrir_ojos(cam)
		"cucarachas": ok = juego.rastros != null and juego.rastros.soltar_cucarachas(cam, 24)
	if ok:
		_ultimo[a] = _t
		hechos.append(a)
		print("GW entidad: %s (%s)" % [a, sala])
	return ok

func _susto(k: float) -> void:
	if juego.terror:
		juego.terror._susto(k)
	elif juego.evan:
		juego.evan.asustar(k)

func _rayo(a: Vector3, b: Vector3, capa := GwOido.CAPA) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, capa)
	return get_world_3d().direct_space_state.intersect_ray(q)

# ---------------------------------------------------------------- lo suelto se levanta del suelo
func _levitar(cam: Camera3D) -> bool:
	if juego.fisica == null or not _lev.is_empty():
		return false
	var o := cam.global_position
	var f := -cam.global_basis.z
	var c: Array = []
	for rb in juego.fisica.cuerpos:
		if not is_instance_valid(rb) or rb == juego.fisica.llevado or not (rb as Node3D).is_visible_in_tree():
			continue
		var q: Vector3 = (rb as Node3D).global_position
		var d := q.distance_to(o)
		if d < 1.0 or d > 7.0 or absf(q.y - o.y + 1.0) > 1.6 or (rb as RigidBody3D).mass > 10.0:
			continue
		if not _rayo(o, q + Vector3(0, 0.15, 0)).is_empty():
			continue
		# lo que está a la vista, antes
		c.append([d - 5.0 * maxf(0.0, f.dot((q - o).normalized())), rb])
	if c.size() < 2:
		return false
	c.sort_custom(func(x, y): return x[0] < y[0])
	for i in mini(7, c.size()):
		var rb: RigidBody3D = c[i][1]
		rb.freeze = true
		_lev.append({"rb": rb, "p": rb.global_position, "b": rb.global_basis, "alto": _rng.randf_range(0.3, 0.85), "f": _rng.randf() * TAU,
			"eje": Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-1, 1)).normalized(), "esp": i * 0.12})
	_t_lev = 0.0
	ZarekSonido.en(self, "gw_tension", o + f * 2.0, -5.0, 14.0, 0.7)
	_susto(0.8)
	return true

const LEV_DUR := 5.2
func _lev_tick(delta: float) -> void:
	if _lev.is_empty():
		return
	_t_lev += delta
	for l in _lev:
		var rb: RigidBody3D = l["rb"]
		if not is_instance_valid(rb):
			continue
		var t := maxf(0.0, _t_lev - float(l["esp"]))
		var k := smoothstep(0.0, 1.8, t)
		var tiembla := smoothstep(3.2, 5.0, t) * 0.012
		var q: Vector3 = (l["p"] as Vector3) + Vector3(sin(t * 0.9 + float(l["f"])) * 0.03, float(l["alto"]) * k + sin(t * 1.7 + float(l["f"])) * 0.03 * k, cos(t * 0.8 + float(l["f"])) * 0.03)
		q += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * tiembla
		rb.global_transform = Transform3D(Basis(l["eje"], sin(t * 0.55) * 0.9 * k) * (l["b"] as Basis), q)
	if _t_lev > LEV_DUR:
		# todo cae a la vez
		for l in _lev:
			var rb: RigidBody3D = l["rb"]
			if is_instance_valid(rb):
				rb.freeze = false
				rb.sleeping = false
				rb.linear_velocity = Vector3(0, -3.0, 0)
		_lev.clear()
		_susto(1.0)

# ---------------------------------------------------------------- las cruces se dan la vuelta
func _cruces() -> bool:
	if juego.rastros == null:
		return false
	var pj: Vector3 = juego.player.global_position
	var c: Array = []
	for n in juego.rastros.cruces:
		var d: float = (n as Node3D).global_position.distance_to(pj)
		if d < 9.0 and not n.has_meta("vuelta") and absf((n as Node3D).global_position.y - pj.y - 2.0) < 1.6:
			c.append([d, n])
	if c.is_empty():
		return false
	c.sort_custom(func(x, y): return x[0] < y[0])
	for i in c.size():
		var n: Node3D = c[i][1]
		n.set_meta("vuelta", true)
		var base: Basis = n.get_meta("base")
		var tw := create_tween()
		tw.tween_interval(0.6 * i)
		tw.tween_callback(func(): ZarekSonido.en(self, "gw_rascar", n.global_position, -4.0, 14.0, 0.7))
		tw.tween_method(func(a: float): n.basis = base * Basis(Vector3(0, 0, 1), a), 0.0, PI, 3.2).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func(): ZarekSonido.en(self, "golpe_madera", n.global_position, -8.0, 12.0, 1.3))
	_susto(0.6)
	return true

# ---------------------------------------------------------------- las sillas se apartan de golpe
func _sillas(sala: String) -> bool:
	var c: Array = []
	var centro := Vector3.ZERO
	for par in juego.interior.piezas_nodos:
		var n: Node3D = par[0]
		var m := String(par[1]["m"]).get_file().to_lower()
		if String(par[1].get("sala", "")) == sala and "dining_chair" in m and is_instance_valid(n) and not n.has_meta("apartada"):
			c.append(n)
			centro += n.global_position
	if c.size() < 3:
		return false
	centro /= c.size()
	for n in c:
		var d: Vector3 = (n as Node3D).global_position - centro
		# hacia fuera de la mesa, por el lado en que está
		d = Vector3(signf(d.x), 0, 0) if absf(d.x) > absf(d.z) * 2.4 else Vector3(0, 0, signf(d.z))
		n.set_meta("apartada", true)
		var tw := create_tween()
		tw.tween_property(n, "global_position", (n as Node3D).global_position + d * 0.42, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(n, "rotation:y", (n as Node3D).rotation.y + _rng.randf_range(-0.25, 0.25), 0.16)
	for k in 3:
		ZarekSonido.en(self, ["gw_arrastre", "impacto_mueble", "golpe_madera"][k], centro + Vector3(_rng.randf_range(-2, 2), 0.3, 0), 0.0, 24.0)
	_susto(1.3)
	return true

# ---------------------------------------------------------------- manos por el techo
func _manos_vienen(cam: Camera3D) -> bool:
	if not _manos.is_empty() and float(_manos.back()["t"]) > -40.0:
		return false
	for m in _manos:
		if m.has("nodo"):
			(m["nodo"] as Node3D).queue_free()
	_manos.clear()
	var o := cam.global_position
	var f := -cam.global_basis.z
	f.y = 0.0
	if f.length() < 0.2:
		return false
	f = f.normalized()
	var r0 := _rayo(o, o + f * 7.0)
	var largo := 6.5 if r0.is_empty() else o.distance_to(r0["position"]) - 0.4
	if largo < 3.0:
		return false
	var lado := f.cross(Vector3.UP)
	var n := int(largo / 0.5)
	for i in n:
		var q := o + f * (largo - i * 0.5) + lado * (0.2 if i % 2 == 0 else -0.2)
		var r := _rayo(q, q + Vector3(0, 3.0, 0))
		if r.is_empty() or (r["position"] as Vector3).y - o.y > 2.6:
			continue
		_manos.append({"p": (r["position"] as Vector3) - Vector3(0, 0.014 + i * 0.0006, 0), "f": f, "t": 0.8 + i * 0.42, "i": i})
	if _manos.size() < 4:
		_manos.clear()
		return false
	return true

func _manos_tick(delta: float, cam: Camera3D) -> void:
	if _manos.is_empty():
		return
	for m in _manos:
		m["t"] = float(m["t"]) - delta
		if float(m["t"]) <= 0.0 and not m.has("nodo"):
			if _mat_mano == null:
				_mat_mano = StandardMaterial3D.new()
				_mat_mano.albedo_texture = load("res://zarek/terror/mano_nina.png")
				_mat_mano.albedo_color = Color(0.09, 0.06, 0.06)
				_mat_mano.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				_mat_mano.roughness = 0.25
				_mat_mano.cull_mode = BaseMaterial3D.CULL_DISABLED
			var mi := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(0.95, 0.95)
			mi.mesh = q
			mi.material_override = _mat_mano
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.ignore_occlusion_culling = true
			add_child(mi)
			var f: Vector3 = m["f"]
			mi.global_basis = Basis(-f.cross(Vector3.DOWN), -f, Vector3.DOWN).rotated(Vector3.UP, _rng.randf_range(-0.25, 0.25))
			mi.global_position = m["p"]
			m["nodo"] = mi
			ZarekSonido.en(self, "carne", m["p"], -5.0, 14.0, 0.85)
			if is_same(m, _manos.back()):
				# justo encima
				_susto(1.1)
				ZarekSonido.en(self, "aliento", cam.global_position + Vector3(0, 0.6, 0), 0.0, 5.0, 0.5)

# ---------------------------------------------------------------- una sombra sin cuerpo delante de la linterna
func _sombra_pasa(cam: Camera3D) -> bool:
	if not juego.flash.visible or _sombra_t >= 0.0:
		return false
	var o := cam.global_position
	var f := -cam.global_basis.z
	f.y = 0.0
	if f.length() < 0.3:
		return false
	f = f.normalized()
	var r := _rayo(o, o + f * 9.0)
	if r.is_empty():
		return false
	var d := o.distance_to(r["position"])
	if d < 2.4 or d > 8.0:
		return false
	if _sombra == null:
		_sombra = (load("res://zarek/modelos/elena.glb") as PackedScene).instantiate()
		add_child(_sombra)
		for mi in _sombra.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		for ap in _sombra.find_children("*", "AnimationPlayer", true, false):
			for nm in ["walk", "idle"]:
				if (ap as AnimationPlayer).has_animation(nm):
					(ap as AnimationPlayer).get_animation(nm).loop_mode = Animation.LOOP_LINEAR
					(ap as AnimationPlayer).play(nm, -1, 0.7)
					break
	var lado := f.cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
	# a mitad de camino de la pared: su sombra sale más alta que una persona
	var c: Vector3 = juego.player.global_position + f * d * 0.55
	_sombra_a = c - lado * d * 0.5
	_sombra_b = c + lado * d * 0.5
	_sombra.visible = true
	_sombra_t = 0.0
	_sombra_tick(0.0)
	ZarekSonido.en(self, "gw_sabana", c + Vector3(0, 1, 0), -10.0, 10.0, 0.7)
	return true

const SOMBRA_DUR := 4.2
func _sombra_tick(delta: float) -> void:
	if _sombra_t < 0.0:
		return
	_sombra_t += delta
	var k := _sombra_t / SOMBRA_DUR
	if k >= 1.0:
		_sombra.visible = false
		_sombra_t = -1.0
		_susto(0.7)
		return
	# a la mitad se para un momento
	var e := k * 1.25 if k < 0.4 else (0.5 if k < 0.6 else 0.5 + (k - 0.6) * 1.25)
	_sombra.global_position = _sombra_a.lerp(_sombra_b, e)
	var d := _sombra_b - _sombra_a
	_sombra.rotation.y = atan2(d.x, d.z)

# ---------------------------------------------------------------- puertas
func _puerta_cerca(cam: Camera3D, abierta: bool) -> Dictionary:
	if juego.puertas == null:
		return {}
	var o := cam.global_position
	var mejor := {}
	var bd := 7.5
	for d in juego.puertas.puertas:
		if bool(d.get("abierta", false)) != abierta or String(d["k"]) == "secreta":
			continue
		var c: Vector3 = juego.puertas.centro(d)
		var dd := c.distance_to(o)
		if dd < bd and dd > 1.6 and absf(c.y - o.y) < 1.4:
			bd = dd
			mejor = d
	return mejor

## Alguien prueba el pomo desde el otro lado; luego, tres golpes que mueven la puerta.
func _pomo(cam: Camera3D) -> bool:
	var d := _puerta_cerca(cam, false)
	if d.is_empty():
		return false
	var c: Vector3 = juego.puertas.centro(d)
	var tw := create_tween()
	for i in 3:
		tw.tween_callback(func(): ZarekSonido.en(self, "pomo_cerrado" if i > 0 else "pomo", c, -1.0, 16.0))
		tw.tween_interval(_rng.randf_range(0.5, 0.9))
	tw.tween_interval(1.1)
	for i in 3:
		tw.tween_callback(func():
			ZarekSonido.en(self, "golpes" if i == 0 else "impacto_mueble", c, 1.0 + i, 24.0, 0.8)
			_temblar_puerta(d)
			if i == 2:
				_susto(0.9))
		tw.tween_interval(0.62)
	return true

func _temblar_puerta(d: Dictionary) -> void:
	for h in d["nodos"]:
		var piv: Node3D = h["piv"]
		var base := piv.basis
		if h.has("tw") and (h["tw"] as Tween).is_valid():
			return
		var tw := create_tween()
		for a in [0.035, -0.02, 0.012, 0.0]:
			tw.tween_method(func(x: float): piv.basis = Basis(Vector3.UP, x) * base, float(a), float(a) * 0.4, 0.05)
		tw.tween_callback(func(): piv.basis = base)

## Una puerta sin llave se abre sola, muy despacio.
func _puerta(cam: Camera3D) -> bool:
	var d := _puerta_cerca(cam, false)
	if d.is_empty() or not (d["cerrojo"] as Dictionary).is_empty() or d.get("exterior", false) or String(d["k"]) != "puerta":
		return false
	var c: Vector3 = juego.puertas.centro(d)
	ZarekSonido.en(self, "pomo", c, -2.0, 14.0, 0.9)
	get_tree().create_timer(1.2).timeout.connect(func():
		if not bool(d["abierta"]):
			juego.puertas.abrir(d, true, cam.global_position)
			ZarekSonido.en(self, "puerta_crujido", c, 1.0, 20.0, 0.62)
			_susto(0.5))
	return true

# ---------------------------------------------------------------- dos ojos en lo oscuro
func _abrir_ojos(cam: Camera3D) -> bool:
	if _t_ojos > 0.0:
		return false
	var o := cam.global_position
	var f := -cam.global_basis.z
	f.y = 0.0
	if f.length() < 0.2:
		return false
	f = f.normalized()
	for k in 14:
		var a := _rng.randf_range(-0.55, 0.55)
		# fuera del centro del haz si la linterna está dada
		if juego.flash.visible and absf(a) < 0.3:
			a = 0.36 * signf(a + 0.001)
		var d := _rng.randf_range(5.5, 11.0)
		var q := o + f.rotated(Vector3.UP, a) * d
		var suelo := _rayo(q, q - Vector3(0, 3.0, 0))
		if suelo.is_empty():
			continue
		q.y = (suelo["position"] as Vector3).y + 2.15      # demasiado alto para ser una persona
		if not _rayo(o, q).is_empty():
			continue
		# que esté oscuro de verdad
		var luz := false
		for e in juego.interior.luces:
			if e["on"] and (e["luz"] as OmniLight3D).visible and (e["luz"] as OmniLight3D).global_position.distance_to(q) < 4.5:
				luz = true
				break
		if luz:
			continue
		_ojos.global_position = q
		_ojos.look_at(o, Vector3.UP)
		_ojos.visible = true
		_t_ojos = 5.5
		return true
	return false

func _ojos_tick(delta: float, cam: Camera3D) -> void:
	if _t_ojos <= 0.0:
		return
	_t_ojos -= delta
	var v := _ojos.global_position - cam.global_position
	var de_frente := (-cam.global_basis.z).dot(v.normalized())
	# al alumbrarlos o acercarte, se cierran
	if (de_frente > 0.955 and juego.flash.visible and _t_ojos < 4.6) or v.length() < 3.5:
		_t_ojos = 0.0
		_susto(0.7)
		ZarekSonido.en(self, "aliento", _ojos.global_position, -2.0, 14.0, 0.5)
	# parpadean una vez
	_ojos.visible = _t_ojos > 0.0 and not (_t_ojos > 2.7 and _t_ojos < 2.85)
