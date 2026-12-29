class_name GwPortada
extends Node3D
## La primera pantalla: el comedor donde cenaron, visto desde la cabecera de la mesa. Está vivo:
## - cinco velas, una por cada uno de los que vinieron. Se apagan según a quién ha encontrado ya Evan (`muertos`): al final queda la suya;
## - Damian cruza el vestíbulo con el hacha; la segunda vez se para y mira hacia la mesa;
## - si nadie toca nada, las velas se van apagando desde el fondo y, a cada relámpago, ella está más cerca. Hasta la última vela;
## - al empezar, todas se apagan de un soplo (`sale`) y de ahí, sin cortes, a la partida.
## Los dos son figuras de esta pantalla: los del juego ni se enteran.
const OJO := Vector3(11.75, 2.12, 6.45)
const PIES := Vector3(11.6, 0.8, 6.3)
const MIRA := Vector3(3.0, 1.62, 7.35)        # la puerta del vestíbulo queda a la derecha de las letras
const MIRA_ELLA := Vector3(5.8, 1.78, 3.5)
# [dónde, alto]: la segunda es la de Evan y no se apaga nunca sola
const VELAS := [[Vector3(10.05, 1.573, 5.78), 1.0], [Vector3(9.0, 1.573, 5.22), 0.86], [Vector3(8.55, 1.573, 5.8), 1.06], [Vector3(7.3, 1.573, 5.24), 0.78], [Vector3(6.15, 1.573, 5.74), 0.95]]
const DE_QUIEN := [4, 3, 2, 0]                 # Tomás, Nora, Abel, Inés
const EVAN := 1
const ELLA := [Vector3(2.5, 0.8, 5.45), Vector3(4.35, 0.8, 5.15), Vector3(5.25, 0.8, 7.3), Vector3(8.25, 0.8, 4.1)]

var juego: Node3D
var partida: GwPartida
var cam: Camera3D
var velas: Array = []           # {nodo, llama, luz, halo, k, on, humo}
var damian: GwDamianModelo
var madre: GwMadreModelo
var _pal: OmniLight3D
var _antes := Callable()
var _circ := {}
var _t := 0.0
var _quieto := 0.0              # segundos sin que nadie toque nada
var _t_dam := 7.0
var _pases := 0
var _da := {}                   # el paso de Damian: {t, para}
var _guion := false             # ella
var _yendo := false
var _mira := MIRA
var _punt := Vector2.ZERO
var _listo := false
var _calla := false
var foto := ""                  # pruebas: "damian" o "ella3" lo dejan puesto

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	process_mode = Node.PROCESS_MODE_ALWAYS
	var pl: AetherPlayerFP = juego.player
	pl.global_position = PIES
	pl.set_look(atan2(PIES.x - MIRA.x, PIES.z - MIRA.z), 0.0)

## Con la casa ya cargada (la luz calculada se monta después de la portada).
func _monta() -> void:
	_listo = true
	print("GREYWOOD portada puesta")      # lo busca tests/bajada/apk_real.py
	var pc: Camera3D = juego.player.camera
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 64.0
	cam.near = 0.05
	cam.far = pc.far
	cam.attributes = pc.attributes
	cam.cull_mask = pc.cull_mask & ~(1 << 19)
	add_child(cam)
	cam.make_current()
	_camara(0.0)
	# las luces: el vestíbulo encendido al fondo; en el comedor, solo las velas
	for c in juego.elec.circuitos:
		_circ[c] = bool(juego.elec.circuitos[c]["on"])
		var si: bool = c == "0|Vestíbulo y escalera principal"
		juego.elec.circuitos[c]["on"] = si
		juego.interior.circ_on[c] = si
	juego.interior.aplicar_estado()
	_antes = juego.interior.atenua
	juego.interior.atenua = _atenua
	_del_centro(false)
	juego.env.tonemap_exposure = juego.EXP_DENTRO * 1.25
	var hay := _vivas()
	for i in VELAS.size():
		velas.append(_vela(VELAS[i][0], float(VELAS[i][1]), i in hay))
	# la sombra de contacto de lo que hay sobre el mantel (las velas no dan sombra: sin esto, la calavera parecía flotar)
	for q in [[8.62, 5.42, 0.44], [6.6, 5.5, 0.34], [9.4, 5.5, 0.34], [8.0, 5.5, 0.72], [7.45, 5.55, 0.5]] + VELAS.map(func(x): return [x[0].x, x[0].z, 0.27]):
		_sombra(Vector3(q[0], 1.5752, q[1]), q[2])
	_pal = OmniLight3D.new()
	_pal.light_color = Color(0.66, 0.78, 0.92)
	_pal.omni_range = 2.6
	_pal.light_cull_mask = 1 << 14
	_pal.light_energy = 0.0
	add_child(_pal)
	# los dos, ya hechos y escondidos mientras está negro (al crearlos a mitad se notaba un tirón)
	_haz_damian()
	_haz_madre()
	damian.visible = false
	madre.visible = false
	if foto != "":
		_posa()
	# y la mesa sale de lo negro, y con ella lo escrito
	if partida.prueba:
		partida._negro.color.a = 0.0
		partida.portada()
	else:
		var w := create_tween()
		w.tween_interval(0.9)
		w.tween_callback(partida.portada)
		w.tween_property(partida._negro, "color:a", 0.0, 2.8)

## Qué velas siguen encendidas en la partida guardada.
func _vivas() -> Array:
	var h: Dictionary = ((Aether.save.get_value(GwPartida.CLAVE, {}) as Dictionary).get("relato", {}) as Dictionary)
	var f := int(h.get("fase", 0))
	var r := [0, 1, 2, 3, 4]
	var n := 0
	for x in [GwRelato.F.CORTAR, GwRelato.F.VUELTA, GwRelato.F.LUZ, GwRelato.F.PREPARA]:
		if f >= int(x):
			r.erase(DE_QUIEN[n])
		n += 1
	return r

func _pieza(m: String, p: Vector3, s := Vector3.ONE) -> Node3D:
	var n: Node3D = (load("res://zarek/kit/%s.glb" % m) as PackedScene).instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if GwLlama.es(mi.mesh):
			mi.mesh = GwLlama.malla(mi.mesh)
			continue
		for i in mi.mesh.get_surface_count():
			var mm := mi.mesh.surface_get_material(i)
			var k: Material = juego.interior._mat_kit(mm.resource_name if mm else "")
			if k:
				mi.set_surface_override_material(i, k)
	add_child(n)
	n.global_position = p
	n.scale = s
	return n

func _sombra(p: Vector3, tam: float) -> void:
	var h := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	q.orientation = PlaneMesh.FACE_Y
	h.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	m.albedo_texture = juego.interior._halo_tex()
	m.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	h.material_override = m
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(h)
	h.global_position = p

func _vela(p: Vector3, alto: float, on: bool) -> Dictionary:
	var c := _pieza("cirio", p + Vector3(0, 0.004, 0), Vector3(1.0, alto, 1.0))
	if juego.luz and juego.luz.hay:
		juego.luz.pasa(c)
	# cada una con su cera: se enciende por dentro solo mientras arde
	var ce: Material = null
	for mi: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mt := mi.get_active_material(i)
			if _es_cera(mt):
				ce = mt.duplicate()
				mi.set_surface_override_material(i, ce)
	var top := p + Vector3(0, 0.004 + 0.226 * alto, 0)
	var ll := _pieza("llama", top)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.29)
	l.omni_range = 4.4
	l.omni_attenuation = 1.3
	l.light_specular = 0.25
	l.shadow_enabled = false
	add_child(l)
	l.global_position = top + Vector3(0, 0.09, 0)
	var h := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.8)
	h.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_fog = true
	m.albedo_texture = juego.interior._halo_tex()
	m.albedo_color = Color(1.0, 0.5, 0.2, 0.0)
	h.material_override = m
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(h)
	h.global_position = top + Vector3(0, 0.03, 0)
	return {"cera": ce, "llama": ll, "luz": l, "halo": m, "k": 1.0 if on else 0.0, "on": on, "siempre": on, "p": top, "f": randf() * 9.0, "incl": 0.0}

func _es_cera(m: Material) -> bool:
	var c: Material = juego.interior._mat_kit("cera")
	return m != null and (m == c or juego.luz != null and juego.luz._mats.get(c) == m)

## Lo que brilla la cera por dentro (interior.gd, «cera»).
func _brasa(m: Material, k: float) -> void:
	if m is ShaderMaterial:
		(m as ShaderMaterial).set_shader_parameter("emision", Color(0.85, 0.42, 0.16) * 0.35 * k)
	elif m is StandardMaterial3D:
		(m as StandardMaterial3D).emission_energy_multiplier = 0.35 * k

## Las tres velas de la bandeja del centro no arden en esta pantalla: aquí mandan las cinco.
func _del_centro(si: bool) -> void:
	for g in juego.interior.find_children("Grupo_cirio*", "MultiMeshInstance3D", true, false):
		var gm: Material = g.material_override if g.material_override else g.multimesh.mesh.surface_get_material(0)
		if _es_cera(gm):
			_brasa(gm, 1.0 if si else 0.0)
	for g in juego.interior._llamas_mm:
		for k in (g["base"] as Array).size():
			var t: Transform3D = g["base"][k]
			if Vector2(t.origin.x - 8.0, t.origin.z - 5.5).length() < 0.3 and absf(t.origin.y - (1.8 if not si else -48.2)) < 1.0:
				t.origin.y += 50.0 if si else -50.0
				g["base"][k] = t
	for e in juego.interior.luces:
		var o: Vector3 = (e["luz"] as Node3D).global_position
		if e.has("halo") and Vector2(o.x - 8.0, o.z - 5.5).length() < 0.6 and not e["elec"]:
			(e["halo"] as Node3D).position.y += 50.0 if si else -50.0

## La luz calculada de esas velas (el rebote en las paredes) sigue a las que arden.
func _atenua(q: Vector3, electrica: bool) -> float:
	var r := 1.0
	if Vector2(q.x - 8.0, q.z - 5.5).length() < 0.6 and not electrica:
		r = 0.0
		for v in velas:
			r += float(v["k"]) * 0.3
	elif _calla:
		r = 0.0
	return r

func _camara(delta: float) -> void:
	if delta > 0.0 and foto == "":
		_t += delta
	var vp := get_viewport().get_visible_rect().size
	var m := (get_viewport().get_mouse_position() / vp - Vector2(0.5, 0.5)).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	_punt = _punt.lerp(m, minf(1.0, delta * 1.6))
	_mira = _mira.lerp(MIRA_ELLA if _guion and _da.has("cerca") else MIRA, minf(1.0, delta * 0.4))
	# se acerca muy despacio por encima de la mesa y vuelve; y respira, como alguien sentado
	var k := 0.5 - 0.5 * cos(_t * TAU / 74.0)
	var p := OJO + Vector3(-1.15 * k, -0.14 * k, -0.28 * k)
	p += Vector3(0.0, 0.011 * sin(_t * 1.35), 0.02 * sin(_t * 0.31))
	p += Vector3(0, -_punt.y * 0.10, -_punt.x * 0.22)
	cam.global_position = p
	cam.look_at(_mira + Vector3(0, -_punt.y * 0.35 + 0.025 * sin(_t * 0.7), -_punt.x * 0.9))
	cam.rotate_object_local(Vector3.BACK, 0.006 * sin(_t * 0.43))

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventMouseButton or e is InputEventKey:
		_quieto = 0.0

func _process(delta: float) -> void:
	if not _listo:
		if juego._carga == null or not is_instance_valid(juego._carga):
			_monta()
		return
	_camara(delta)
	_llamas(delta)
	if _yendo or foto != "":
		return
	_quieto += delta
	_damian_tick(delta)
	if not _guion and _quieto > 34.0 and _da.is_empty():
		_ella()

func _llamas(delta: float) -> void:
	for v in velas:
		v["k"] = move_toward(float(v["k"]), 1.0 if v["on"] else 0.0, delta * (3.0 if v["on"] else 7.0))
		var k: float = v["k"]
		var t: float = _t + float(v["f"])
		var ll: Node3D = v["llama"]
		ll.visible = k > 0.03
		(v["luz"] as OmniLight3D).visible = k > 0.03
		if v["cera"] and not is_equal_approx(float(v.get("ck", -1.0)), k):
			v["ck"] = k
			_brasa(v["cera"], k)
		if k <= 0.03:
			(v["halo"] as StandardMaterial3D).albedo_color.a = 0.0
			continue
		var tiembla := 0.88 + 0.07 * sin(t * 7.3) + 0.05 * sin(t * 12.7 + 1.0) + 0.04 * sin(t * 23.0)
		var inc: float = v["incl"]
		ll.scale = Vector3(1.55 + 0.1 * sin(t * 9.0), 1.7 * (0.9 + 0.16 * sin(t * 6.1) * sin(t * 2.3)) * k * (1.0 - 0.35 * absf(inc)), 1.55)
		ll.rotation = Vector3(0.05 * sin(t * 4.0), 0, 0.06 * sin(t * 3.1) + inc)
		(v["luz"] as OmniLight3D).light_energy = 2.3 * tiembla * k
		(v["halo"] as StandardMaterial3D).albedo_color.a = 0.26 * tiembla * k

func apaga(i: int) -> void:
	if i >= velas.size() or not velas[i]["on"]:
		return
	velas[i]["on"] = false
	_humo(velas[i]["p"])
	ZarekSonido.en(self, "aliento", velas[i]["p"], -16.0, 9.0, randf_range(1.5, 1.8))

func _humo(p: Vector3) -> void:
	var gp := GPUParticles3D.new()
	gp.amount = 12
	gp.lifetime = 2.6
	gp.one_shot = true
	gp.explosiveness = 0.25
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.12, 1, 0)
	pm.spread = 7.0
	pm.initial_velocity_min = 0.10
	pm.initial_velocity_max = 0.2
	pm.gravity = Vector3(0.02, 0.03, 0)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 0.0))
	gr.set_color(1, Color(1, 1, 1, 0.0))
	gr.add_point(0.12, Color(1, 1, 1, 1.0))
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	pm.color_ramp = gt
	gp.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.11, 0.16)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = juego.interior._halo_tex()
	m.albedo_color = Color(0.5, 0.5, 0.52, 0.16)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	gp.draw_pass_1 = q
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gp)
	gp.global_position = p
	gp.emitting = true
	gp.finished.connect(gp.queue_free)

# ================================================================================================== Damian, al fondo
const PASA_X := 1.35
func _haz_damian() -> void:
	if damian == null:
		damian = GwDamianModelo.new()
		add_child(damian)
		damian.toma("hacha")
		_luz_en(damian)

func _luz_en(n: Node3D) -> void:
	if juego.luz and juego.luz.hay:
		juego.luz.pasa(n)

func _damian_tick(delta: float) -> void:
	if _da.is_empty():
		if _guion:
			return
		_t_dam -= delta
		if _t_dam > 0.0:
			return
		_haz_damian()
		_pases += 1
		_da = {"t": 0.0, "z": 8.6, "para": -1.0 if _pases % 2 == 1 else 0.0, "paso": 0.0}
		damian.visible = true
		damian.rotation.y = PI
		damian.haz("pasea" if _pases % 2 == 1 else "arrastra", 0.0, 0.98)
		return
	if not _da.has("z"):
		return
	_da["t"] += delta
	var z: float = _da["z"]
	if float(_da["para"]) >= 0.0 and z < 5.75 and float(_da["para"]) < 3.4:
		if float(_da["para"]) == 0.0:
			damian.haz("quieto", 0.45)
			damian.mira.mira(cam.global_position)
		_da["para"] = float(_da["para"]) + delta
		if float(_da["para"]) >= 3.4:
			damian.mira.deja()
			damian.haz("arrastra", 0.4, 0.98)
	else:
		z -= 0.98 * delta
		_da["paso"] = float(_da["paso"]) - delta
		if float(_da["paso"]) <= 0.0:
			_da["paso"] = 0.62
			ZarekSonido.en(self, "damian_paso", Vector3(PASA_X, 0.9, z), -9.0, 24.0, randf_range(0.92, 1.02))
	_da["z"] = z
	damian.global_position = Vector3(PASA_X, 0.8, z)
	if z < 2.2:
		damian.visible = false
		_da = {}
		_t_dam = randf_range(24.0, 34.0)

# ================================================================================================== ella
func _haz_madre() -> void:
	if madre == null:
		madre = GwMadreModelo.new()
		add_child(madre)
		for mi: MeshInstance3D in madre.find_children("*", "MeshInstance3D", true, false):
			mi.layers |= 1 << 14
		_luz_en(madre)

func _espera(s: float) -> bool:
	await get_tree().create_timer(s, true).timeout
	return is_inside_tree() and not _yendo

func _pon_ella(i: int) -> void:
	_haz_madre()
	madre.visible = true
	madre.global_position = ELLA[i]
	var d := cam.global_position - madre.global_position
	madre.rotation.y = atan2(d.x, d.z)
	madre.haz("quieta", 0.0)

func _relampago() -> void:
	juego._t_rayo = 0.0

func _ella() -> void:
	_guion = true
	_da = {}
	if juego.ambiente:
		juego.ambiente.callar(22.0)
	# primero se inclinan todas las llamas: hacia ella
	for v in velas:
		var w := create_tween()
		w.tween_method(func(a: float): v["incl"] = a, 0.0, 0.5, 1.6).set_trans(Tween.TRANS_SINE)
	if not await _espera(1.8):
		return
	_pon_ella(0)
	var orden := [4, 3, 2, 0]
	for n in 4:
		apaga(orden[n])
		if n == 1:
			_calla = true       # y la luz del vestíbulo
		if not await _espera(1.5):
			return
		if n < 3:
			_pon_ella(n)
			_relampago()
			if not await _espera(1.5):
				return
			madre.visible = n == 0
	# queda la de Evan. Está al otro lado de la mesa
	_da["cerca"] = true
	if not await _espera(2.2):
		return
	_pon_ella(3)
	madre.mira.mira(ELLA[3] + Vector3(0.4, 0.4, 1.6))
	madre.gesto("seria", 60)
	_pal.global_position = VELAS[EVAN][0] + Vector3(-0.25, 0.42, -0.5)
	create_tween().tween_property(_pal, "light_energy", 1.5, 1.2)
	if not await _espera(2.6):
		return
	madre.mira.mira(cam.global_position)
	madre.gesto("sonrisa", 1.2)
	ZarekSonido.en(self, "madre_gime", madre.global_position + Vector3(0, 1.5, 0), -14.0, 14.0, 0.8)
	if not await _espera(2.6):
		return
	apaga(EVAN)
	_pal.light_energy = 0.0
	if not await _espera(0.35):
		return
	madre.visible = false
	if not await _espera(2.6):
		return
	# y vuelve a empezar: las velas prenden otra vez, una a una
	_calla = false
	_da = {}
	for i in [1, 0, 2, 3, 4]:
		velas[i]["incl"] = 0.0
		if velas[i]["siempre"]:
			velas[i]["on"] = true
			if not await _espera(0.35):
				return
	_guion = false
	_quieto = -40.0
	_t_dam = 12.0

# ================================================================================================== salir hacia la partida
## Un soplo que viene del fondo: las velas se apagan una tras otra hasta aquí y queda negro.
func sale(negro: ColorRect) -> void:
	if _yendo or not _listo:
		return
	_yendo = true
	_calla = true
	ZarekSonido.en(self, "aliento", cam.global_position + Vector3(-3, 0, 0), 2.0, 30.0, 0.6)
	for i in [4, 3, 2, 1, 0]:
		if velas[i]["on"]:
			velas[i]["incl"] = -0.7
			apaga(i)
			await get_tree().create_timer(0.14, true).timeout
	var w := create_tween()
	w.tween_property(negro, "color:a", 1.0, 0.55)
	await w.finished

## Todo como estaba.
func deja() -> void:
	set_process(false)
	_yendo = true
	if _listo:
		juego.interior.atenua = _antes
		_del_centro(true)
		for c in _circ:
			juego.elec.circuitos[c]["on"] = _circ[c]
			juego.interior.circ_on[c] = _circ[c]
		juego.interior.aplicar_estado()
		juego.player.camera.make_current()
	queue_free()

## Para las fotos.
func _posa() -> void:
	if foto == "damian":
		_haz_damian()
		damian.visible = true
		damian.rotation.y = PI
		damian.global_position = Vector3(PASA_X, 0.8, 5.6)
		damian.haz("quieto", 0.0)
		damian.mira.mira(cam.global_position)
	elif foto.begins_with("ella"):
		var n := int(foto.substr(4))
		for i in [4, 3, 2, 0].slice(0, n + 1):
			velas[i]["on"] = false
			velas[i]["k"] = 0.0
		_calla = n > 0
		_pon_ella(n)
		if n == 3:
			_guion = true
			_mira = MIRA_ELLA
			_da["cerca"] = true
			_pal.global_position = VELAS[EVAN][0] + Vector3(-0.25, 0.42, -0.5)
			_pal.light_energy = 1.5
			madre.mira.mira(cam.global_position)
			madre.gesto("sonrisa", 60)
		else:
			juego._rayo_fijo = true
