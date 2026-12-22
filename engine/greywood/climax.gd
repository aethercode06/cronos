extends Node3D
class_name GwClimax
## Las dos noches dentro de la noche:
## - EL ENCIERRO (capítulo 6): al leer el procedimiento del sello la casa se cierra. Hay que aguantar de las tres a las
##   cuatro con Damian fuera de sí y la madre suelta: bloquear puertas, trampas, esconderse. El tiempo lo dan las
##   campanas del reloj del vestíbulo.
## - LA HUIDA (capítulo 9), después del sello: Damian ve lo que queda de su madre. Persecución desde las cámaras, la
##   caldera del sótano reventando con él al lado y la casa ardiendo; se sale por la trampilla del almacén.

const CALDERA := Vector3(-11.2, -1.5, 6.8)
const SALIDA := Vector2(-16.6, -6.0)
const DURA := [140.0, 180.0, 215.0, 240.0]
enum F { NADA, LUTO, HUYE, PRESION, ARDE, FUERA }

var juego: Node3D
var partida: GwPartida
# el encierro
var encierro := false
var t := 0.0
var _cuarto := 0
var _t_ruido := 0.0
var _t_llama := 0.0
# la huida
var fase: int = F.NADA
var en_prueba := false
var tf := 0.0
var _t_temblor := 0.0
var _t_planta := 0.0
var _luz: OmniLight3D
var _vapor: CPUParticles3D
var _silbido: AudioStreamPlayer3D
var _fuegos: Array = []          # {n, p, luz}
var _tos := 0.0
var _blanco: ColorRect
var _rng := RandomNumberGenerator.new()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_rng.randomize()
	var capa := CanvasLayer.new()
	capa.layer = 64
	add_child(capa)
	_blanco = ColorRect.new()
	_blanco.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blanco.color = Color(1.0, 0.86, 0.66, 0.0)
	_blanco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_blanco)

func paso() -> String:
	if encierro:
		return "encierro"
	return {F.LUTO: "luto", F.HUYE: "caldera", F.PRESION: "presion", F.ARDE: "arde", F.FUERA: "arde"}.get(fase, "")

func _damian() -> GwDamian:
	return juego.damian

# ================================================================================================== el encierro
func toca_encierro() -> bool:
	var h: GwHistoria = juego.historia
	if partida.prueba and not en_prueba:
		return false
	return partida.maya_libre and h.marcado("registros") and not h.marcas.get("encierro", false) and not encierro and fase == F.NADA \
		and not h.panel.visible and not partida.preso and partida.acertijos.activo == "" and juego.player.global_position.y > 0.5

func empezar_encierro() -> void:
	encierro = true
	t = 0.0
	_cuarto = 0
	_t_ruido = 4.0
	_t_llama = 14.0
	partida.trampas.llevo["cepo"] = mini(2, int(partida.trampas.llevo["cepo"]) + 1)
	partida.inventos.llevo["cuerda"] = mini(2, int(partida.inventos.llevo["cuerda"]) + 1)
	partida.inventos.llevo["alcohol"] = mini(2, int(partida.inventos.llevo["alcohol"]) + 1)
	partida.inventos.llevo["cerillas"] = mini(6, int(partida.inventos.llevo["cerillas"]) + 2)
	partida.vendas += 1
	for d in juego.puertas.puertas:
		if d.get("exterior", false) and not String(d["k"]) in ["secreta", "cerrada"]:
			if d["abierta"]:
				juego.puertas.abrir(d, false)
			d["atrancada"] = true
	if juego.elec.corriente:
		juego.elec.pulsar_general()
	var pj: Vector3 = juego.player.global_position
	for i in 3:
		get_tree().create_timer(0.6 + i * 1.7, false).timeout.connect(func(): ZarekSonido.en(juego, "campana", Vector3(2.6, 2.0, 2.6), 8.0, 80.0, 0.62))
	ZarekSonido.en(juego, "portazo", pj + Vector3(0, -3.0, 0), 4.0, 50.0, 0.6)
	juego.player.shake(2.5)
	partida.vibrar(400, 0.9)
	if juego.evan:
		juego.evan.asustar(1.0)
	juego.aviso("Las tres. Se va la luz y todas las puertas de fuera se cierran a la vez. En el cajón había también una cuerda, alcohol, cerillas, una venda y un cepo.")
	partida.consejo("encierro", "Aguanta hasta que den las cuatro. Bloquea las puertas con muebles, pon trampas, escóndete, cambia de sitio.")
	var dm := _damian()
	if dm:
		dm.furia = true
		dm.descansar(16.0)
	if juego.madre:
		juego.madre.calmar(50.0)

func _encierro_tick(delta: float) -> void:
	if partida.preso:
		return
	t += delta
	var dura: float = DURA[partida.dif]
	var dm := _damian()
	var pj: Vector3 = juego.player.global_position
	if dm:
		if dm.estado == GwDamian.S.DORMIDO and dm._t_descanso > 17.0:
			dm._t_descanso = 17.0
		_t_llama -= delta
		if _t_llama <= 0.0 and dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE]:
			_t_llama = _rng.randf_range(11.0, 18.0)
			# huele a Evan: va hacia donde está, más o menos
			var des := Vector3(_rng.randf_range(-2.5, 2.5), 0, _rng.randf_range(-2.5, 2.5))
			dm.atraer(pj + (Vector3.ZERO if juego.historia.escondido.is_empty() else des))
	_t_ruido -= delta
	if _t_ruido <= 0.0:
		_t_ruido = _rng.randf_range(7.0, 13.0)
		var a := _rng.randf() * TAU
		var p := pj + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(4.0, 8.0) + Vector3(0, 1.2, 0)
		ZarekSonido.en(juego, ["golpes", "gw_arrastre", "gw_rascar", "portazo", "madre_gime", "gw_traqueteo"][_rng.randi() % 6], p, 0.0, 26.0, _rng.randf_range(0.75, 1.0))
		if juego.interior and _rng.randf() < 0.4:
			juego.player.shake(0.8)
	var c := int(t / dura * 4.0)
	if c > _cuarto and c < 4:
		_cuarto = c
		ZarekSonido.en(juego, "campana", Vector3(2.6, 2.0, 2.6), 6.0, 80.0, 0.8)
		juego.aviso(["", "Una campanada. Las tres y cuarto.", "Dos campanadas. Las tres y media.", "Tres campanadas. Menos cuarto. Ya casi."][c])
	if t >= dura:
		acabar_encierro()

func acabar_encierro() -> void:
	encierro = false
	juego.historia.marcas["encierro"] = true
	for i in 4:
		get_tree().create_timer(i * 1.5, false).timeout.connect(func(): ZarekSonido.en(juego, "campana", Vector3(2.6, 2.0, 2.6), 8.0, 80.0, 0.62))
	_soltar_puertas()
	var dm := _damian()
	if dm:
		dm.furia = false
		dm.descansar(75.0)
	if juego.madre:
		juego.madre.calmar(75.0)
	if not juego.elec.corriente:
		juego.elec.pulsar_general()
	juego.aviso("Las cuatro en punto. Todo se para a la vez: los golpes, los pasos, el viento. Las puertas vuelven a ceder.")
	partida.vibrar(200, 0.5)
	partida.guardar()

func _soltar_puertas() -> void:
	for d in juego.puertas.puertas:
		d.erase("atrancada")

# ================================================================================================== la huida
func empezar_final() -> void:
	partida.ritual.estado = 10
	juego.historia.marcas["sellado"] = true
	partida.capitulo(9)
	_madre_fuera()
	var pu: Dictionary = juego.puertas.por_id(GwRitual.PUERTA)
	pu.erase("sellada")
	pu["libre"] = true
	if not pu["abierta"]:
		juego.puertas.abrir(pu, true, juego.player.global_position)
	# lo que haya que cruzar para salir, libre
	for id in ["-1:-0.5:-9", "-1:-4:5", "-1:-4:-4", "-1:-8.5:1", "-1:-13:-6"]:
		var d: Dictionary = juego.puertas.por_id(id)
		if d.is_empty():
			continue
		if d.has("bloqueo"):
			partida.bloqueos.quitar(d, false)
		# el temblor del sello las ha dejado abiertas de par en par (la trampilla no: esa la abre Evan)
		if id != "-1:-13:-6":
			d["libre"] = true
			if not d["abierta"]:
				juego.puertas.abrir(d, true, Vector3(-0.5, -2.6, -7.0))
	var dm := _damian()
	if dm:
		dm.descansar(9999.0)
	fase = F.NADA
	partida.guardar()
	fase = F.LUTO
	tf = 0.0
	if dm:
		dm.set_physics_process(false)
		dm.planta = "-2"
		dm.visible = true
		dm.global_position = Vector3(-0.5, -7.98, -26.5)
		dm.model.rotation.x = 0.0
		dm.model.position = Vector3.ZERO
		dm.rotation.y = 0.0
		dm.estado = GwDamian.S.PATRULLA
		dm._cur = ""
		dm._animar("walk", 1.0)
	juego.aviso("El suelo deja de respirar. Donde estaba ella solo queda un vestido.")

func _madre_fuera() -> void:
	if juego.madre:
		juego.madre.final_ = false
		juego.madre.suelta = false
		juego.madre.visible = false
		juego.madre.set_meta("foto", true)

func _luto_tick(delta: float) -> void:
	var dm := _damian()
	var pj: Vector3 = juego.player.global_position
	if dm == null:
		_furia()
		return
	var meta := GwRitual.CENTRO + Vector3(0, 0, -1.5)     # al otro lado del sello: la salida queda libre
	var v := Vector3(meta.x - dm.global_position.x, 0, meta.z - dm.global_position.z)
	if v.length() > 0.15 and tf < 16.0 and not has_meta("luto2"):
		dm.global_position += v.normalized() * minf(v.length(), delta * 1.5)
		dm.global_position.y = lerpf(dm.global_position.y, -7.98, delta * 6.0)
		dm.rotation.y = lerp_angle(dm.rotation.y, atan2(v.x, v.z) + PI, minf(1.0, delta * 5.0))
		dm._t_descanso = 0.0
		if v.length() < 3.4 and not has_meta("luto1"):
			set_meta("luto1", true)
			juego.aviso("Damian no te mira. Mira el suelo del sello. Se le cae el hacha de una mano.")
		if v.length() < 0.2:
			tf = 16.0
			set_meta("luto2", true)
			dm._cur = ""
			dm._animar("dolor", 0.35)
			ZarekSonido.en(dm, "damian_resp", dm.global_position + Vector3(0, 1.4, 0), 4.0, 24.0, 0.8)
	elif tf > 16.0 + 3.4 or (pj - dm.global_position).length() < 1.3:
		_furia()
		return
	# si Evan ya se ha ido corriendo, él también
	if tf > 5.0 and pj.z > -27.5 or pj.distance_to(dm.global_position) < 1.1:
		_furia()

func _furia() -> void:
	fase = F.HUYE
	tf = 0.0
	_t_temblor = 1.0
	var dm := _damian()
	if dm:
		dm.furia = true
		dm.prisa = 1.09
		dm.set_physics_process(true)
		dm.heridas = 0.0
		dm.visto = juego.player.global_position
		dm.t_sin_ver = 0.0
		dm._poner(GwDamian.S.PERSIGUE)
		ZarekSonido.en(dm, "damian_rugido", dm.global_position + Vector3(0, 1.6, 0), 10.0, 70.0, 0.8)
	juego.player.shake(4.0)
	juego.player.stamina = 9.0
	partida.vibrar(600, 1.0)
	juego.aviso("Nada va a pararle ya. Ni las trampas, ni la luz. ¡Corre! Algo más grande… la caldera.")

func _temblor(delta: float) -> void:
	_t_temblor -= delta
	if _t_temblor > 0.0:
		return
	_t_temblor = _rng.randf_range(2.6, 5.5)
	juego.player.shake(_rng.randf_range(1.2, 3.0))
	partida.vibrar(180, 0.6)
	var pj: Vector3 = juego.player.global_position
	var p := pj + Vector3(_rng.randf_range(-2.5, 2.5), 2.6, _rng.randf_range(-2.5, 2.5))
	ZarekSonido.en(juego, ["gw_trueno_cerca", "impacto_mueble", "rotura_ceramica"][_rng.randi() % 3], p, 0.0, 30.0, 0.55)
	_polvo(p)

func _polvo(p: Vector3) -> void:
	var c := CPUParticles3D.new()
	c.amount = 22
	c.lifetime = 1.6
	c.one_shot = true
	c.explosiveness = 0.75
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.6, 0.05, 0.6)
	c.direction = Vector3.DOWN
	c.initial_velocity_min = 0.6
	c.initial_velocity_max = 1.8
	c.gravity = Vector3(0, -3.5, 0)
	c.scale_amount_min = 0.25
	c.scale_amount_max = 0.8
	c.mesh = _cuadro(_mat_humo(Color(0.42, 0.38, 0.33, 0.28)))
	add_child(c)
	c.global_position = p
	c.emitting = true
	get_tree().create_timer(2.6, false).timeout.connect(c.queue_free)

static var _tex: ImageTexture
static func _bola() -> ImageTexture:
	if _tex:
		return _tex
	var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 31.5
			im.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - r, 0.0, 1.0), 1.7)))
	_tex = ImageTexture.create_from_image(im)
	return _tex

func _mat_humo(col: Color, suma := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _bola()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	if suma:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

func _cuadro(m: Material) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.6)
	q.material = m
	return q

func puntos() -> Array:
	if fase == F.HUYE:
		return [{"k": "valvula", "p": CALDERA, "txt": "CERRAR LA VÁLVULA", "r": 3.0, "peso": 0.3}]
	return []

func valvula() -> void:
	fase = F.PRESION
	tf = 0.0
	ZarekSonido.en(juego, "gw_clac", CALDERA, 6.0, 20.0, 0.5)
	juego.aviso("La aguja sube sola. Va a reventar. Que él se quede cerca. Y tú, lejos.")
	partida.vibrar(120, 0.8)
	_luz = OmniLight3D.new()
	_luz.light_color = Color(1.0, 0.3, 0.1)
	_luz.omni_range = 9.0
	_luz.light_energy = 0.0
	_luz.shadow_enabled = false
	add_child(_luz)
	_luz.global_position = CALDERA + Vector3(1.1, 0.2, 0)
	_vapor = CPUParticles3D.new()
	_vapor.amount = 36
	_vapor.lifetime = 1.5
	_vapor.direction = Vector3(1, 0.7, 0)
	_vapor.spread = 24.0
	_vapor.initial_velocity_min = 1.6
	_vapor.initial_velocity_max = 3.4
	_vapor.gravity = Vector3(0, 1.4, 0)
	_vapor.scale_amount_min = 0.4
	_vapor.scale_amount_max = 1.5
	_vapor.mesh = _cuadro(_mat_humo(Color(0.75, 0.75, 0.75, 0.16)))
	add_child(_vapor)
	_vapor.global_position = CALDERA + Vector3(0.7, 0.5, 0)
	_silbido = ZarekSonido.en(juego, "gw_tetera" if ZarekSonido.hay("gw_tetera") else "estatica", CALDERA, 2.0, 40.0, 0.6)

const CARGA := 11.0
func _presion_tick(_delta: float) -> void:
	var k := clampf(tf / CARGA, 0.0, 1.0)
	_luz.light_energy = k * (1.8 + 1.4 * sin(tf * (4.0 + k * 14.0)))
	if is_instance_valid(_silbido):
		_silbido.pitch_scale = 0.6 + k * 0.9
	var dm := _damian()
	var pj: Vector3 = juego.player.global_position
	var dd := 99.0
	if dm and dm.visible:
		dd = Vector2(dm.global_position.x - CALDERA.x, dm.global_position.z - CALDERA.z).length() if absf(dm.global_position.y + 2.6) < 1.5 else 99.0
		# el silbido le trae si no tiene a Evan delante
		if not dm.le_ve and dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE, GwDamian.S.INVESTIGA, GwDamian.S.PERSIGUE]:
			if dm.planta == "-1":
				dm.visto = Vector3(CALDERA.x + 1.9, -2.55, CALDERA.z - 0.8)
				dm.objetivo = dm.visto
				dm.t_sin_ver = 0.0
	if tf > CARGA and not has_meta("lista"):
		set_meta("lista", true)
		juego.aviso("¡La caldera está a punto!" if dd < 4.0 else "La caldera está a punto. Atráele hasta aquí y apártate.")
	if tf > CARGA and (dd < 4.2 or tf > CARGA + 45.0):
		_revienta(dd)

func _revienta(dd: float) -> void:
	fase = F.ARDE
	tf = 0.0
	remove_meta("lista")
	var dm := _damian()
	var pj: Vector3 = juego.player.global_position
	_blanco.color.a = 1.0
	create_tween().tween_property(_blanco, "color:a", 0.0, 1.6)
	ZarekSonido.en(juego, "gw_trueno_cerca", CALDERA, 14.0, 90.0, 0.7)
	ZarekSonido.en(juego, "rotura_vidrio", CALDERA, 6.0, 60.0, 0.5)
	juego.player.shake(8.0)
	partida.vibrar(1000, 1.0)
	_vapor.emitting = false
	if is_instance_valid(_silbido):
		_silbido.stop()
	if dm:
		if dd > 5.0:
			dm.aparecer("-1")
			dm.global_position = Vector3(CALDERA.x + 2.0, -2.55, CALDERA.z - 1.0)
		dm.inmune = 0.0
		dm.estado = GwDamian.S.PATRULLA
		dm.herir("caido", 99999.0, 0.0)
		ZarekSonido.en(dm, "damian_rugido", dm.global_position + Vector3(0, 0.6, 0), 8.0, 50.0, 0.65)
	if pj.y < -1.0 and Vector2(pj.x - CALDERA.x, pj.z - CALDERA.z).length() < 4.2:
		partida._inv = 0.0
		partida.danar(26.0, "fuego")
	# el fuego corta el pasillo hacia la escalera de la casa: queda el almacén y su trampilla
	for q in [Vector3(-11.0, -2.6, 5.2), Vector3(-9.6, -2.6, 7.6), Vector3(-12.3, -2.6, 4.0), Vector3(-6.2, -2.6, 7.4), Vector3(-5.0, -2.6, 5.0), Vector3(-2.6, -2.6, 5.2), Vector3(0.6, -2.6, 2.4),
			Vector3(2.2, -2.6, -3.0), Vector3(4.5, -2.6, -6.6), Vector3(-11.6, -2.6, -1.2), Vector3(-6.0, -2.6, -7.6)]:
		_fuego(q)
	juego.aviso("La caldera se lo lleva por delante. Y el fuego sube. ¡La trampilla del almacén da fuera!")

func _fuego(p: Vector3) -> void:
	_fuegos.append(fabricar_fuego(self, p))

## Un fuego de leña de casa (llamas, humo, brasas y su luz); también lo usa inventos.gd.
func fabricar_fuego(padre: Node3D, p: Vector3, con_lena := true) -> Dictionary:
	var n := Node3D.new()
	padre.add_child(n)
	n.global_position = p
	for x in [[Color(1.5, 1.4, 1.2, 1.0), 14, 0.85, 0.9, true, 2.3], [Color(0.07, 0.06, 0.055, 0.42), 12, 2.4, 1.4, false, 3.0]]:
		var c := CPUParticles3D.new()
		c.amount = x[1]
		c.lifetime = x[2]
		c.preprocess = 1.0
		c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		c.emission_box_extents = Vector3(0.55, 0.05, 0.55)
		c.direction = Vector3.UP
		c.spread = 12.0
		c.initial_velocity_min = float(x[3]) * 0.6
		c.initial_velocity_max = x[3]
		c.gravity = Vector3(0, 0.8, 0)
		c.scale_amount_min = float(x[5]) * 0.5
		c.scale_amount_max = x[5]
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.0))
		g.set_color(1, Color(0.8, 0.25, 0.1, 0.0))
		g.add_point(0.18, Color(1, 1, 0.8, 1.0))
		g.add_point(0.6, Color(1, 0.6, 0.4, 0.7))
		c.color_ramp = g
		if x[4]:
			# llamas dibujadas (4 formas), más altas que anchas y cada una distinta
			var mf := _mat_humo(x[0])
			mf.albedo_texture = load("res://greywood/texturas/llama_hoja.png")
			mf.particles_anim_h_frames = 4
			mf.particles_anim_v_frames = 1
			c.anim_offset_max = 1.0
			var q := QuadMesh.new()
			q.size = Vector2(0.52, 0.8)
			q.material = mf
			c.mesh = q
			g.set_color(1, Color(1.0, 0.5, 0.3, 0.0))
			c.position.y = 0.45
			c.angle_min = -9.0
			c.angle_max = 9.0
		else:
			c.mesh = _cuadro(_mat_humo(x[0]))
		c.visibility_range_end = 22.0
		n.add_child(c)
		if not x[4]:
			c.position.y = 1.1
	if not con_lena:
		return {"n": n, "p": p, "luz": _luz_fuego(n)}
	var le: Node3D = (load("res://zarek/kit/monton_carbon.glb") as PackedScene).instantiate()
	n.add_child(le)
	var cl := GwPuertas._caja(le)
	le.scale = Vector3.ONE * (1.15 / maxf(0.1, maxf(cl.size.x, cl.size.z)))
	le.position = -cl.get_center() * le.scale.x
	le.position.y = -0.04
	var brasa := StandardMaterial3D.new()
	brasa.albedo_color = Color(0.035, 0.03, 0.028)
	brasa.roughness = 1.0
	brasa.emission_enabled = true
	brasa.emission = Color(0.9, 0.2, 0.03)
	brasa.emission_energy_multiplier = 0.12
	for mi in le.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = brasa
	return {"n": n, "p": p, "luz": _luz_fuego(n)}

func _luz_fuego(n: Node3D) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.45, 0.16)
	l.omni_range = 6.5
	l.light_energy = 2.4
	l.shadow_enabled = false
	l.position.y = 0.8
	n.add_child(l)
	return l

func _arde_tick(delta: float) -> void:
	var pj: Vector3 = juego.player.global_position
	var orden := _fuegos.duplicate()
	orden.sort_custom(func(a, b): return (a["p"] as Vector3).distance_squared_to(pj) < (b["p"] as Vector3).distance_squared_to(pj))
	for i in orden.size():
		var l: OmniLight3D = orden[i]["luz"]
		l.visible = i < 3      # las más cercanas: no pasar de las luces que aguanta el teléfono
		l.light_energy = 2.4 + sin(tf * 13.0 + i * 2.1) * 0.5 + sin(tf * 7.3 + i) * 0.4
	for f in _fuegos:
		if pj.distance_to(f["p"]) < 0.95:
			partida.danar(13.0, "fuego")
	# el humo: cada vez más cerca
	var limite: float = [110.0, 85.0, 70.0, 60.0][partida.dif]
	_tos -= delta
	if _tos <= 0.0 and pj.y < 1.0:
		_tos = lerpf(9.0, 3.0, clampf(tf / limite, 0.0, 1.0))
		ZarekSonido.en(juego, "gw_fuego" if ZarekSonido.hay("gw_fuego") else "estatica", pj + Vector3(1.5, 0.5, 0), -2.0, 14.0, 0.9)
		if tf > limite * 0.5:
			partida._rojo = maxf(partida._rojo, 0.35)
	if tf > limite and pj.y < 4.0:
		partida._inv = 0.0
		partida.danar(200.0, "fuego")
		return
	# fuera, por la trampilla (o por donde sea: lo importante es salir)
	var fuera: bool = pj.y > -0.9 and (pj.x < SALIDA.x + 0.3 and absf(pj.z - SALIDA.y) < 3.0 or not juego._dentro and pj.y > -0.5 and (pj.x < -16.6 or pj.x > 17.0 or pj.z > 13.5 or pj.z < -17.0))
	if fuera:
		fase = F.FUERA
		juego.player.shake(5.0)
		ZarekSonido.en(juego, "gw_trueno_cerca", Vector3(0, 4, 0), 10.0, 120.0, 0.5)
		partida.final("sello")

## Damian en otra planta: sale detrás de Evan por la escalera antigua.
func _planta_tick(delta: float) -> void:
	var dm := _damian()
	if dm == null or not fase in [F.HUYE, F.PRESION]:
		return
	juego.player.stamina = maxf(juego.player.stamina, 2.5)
	var pj: Vector3 = juego.player.global_position
	var lv: String = dm._planta_de(pj.y)
	if dm.estado == GwDamian.S.DORMIDO:
		dm.aparecer(lv if dm.rutas.has(lv) else "-1")
		dm.visto = pj
		dm._poner(GwDamian.S.PERSIGUE)
	if lv == "-1" and dm.planta != "-1":
		_t_planta += delta
		if _t_planta > 1.6 and pj.distance_to(Vector3(-0.5, -2.6, -9.4)) > 3.5:
			_t_planta = 0.0
			dm.aparecer("-1")
			dm.global_position = Vector3(-0.5, -2.55, -9.6)
			dm.visto = pj
			dm._poner(GwDamian.S.PERSIGUE)
			ZarekSonido.en(dm, "portazo", dm.global_position + Vector3(0, 1, 0), 6.0, 40.0, 0.7)
	else:
		_t_planta = 0.0
	if dm.estado in [GwDamian.S.VUELVE, GwDamian.S.PATRULLA] and fase == F.HUYE:
		dm.visto = pj
		dm._poner(GwDamian.S.PERSIGUE)

# ================================================================================================== cada fotograma
func _physics_process(delta: float) -> void:
	if partida == null or not partida.jugando or partida.explorar or partida.fin != "":
		return
	if toca_encierro():
		empezar_encierro()
	if encierro:
		_encierro_tick(delta)
	if fase == F.NADA:
		return
	tf += delta
	match fase:
		F.LUTO:
			_luto_tick(delta)
		F.HUYE:
			_temblor(delta)
		F.PRESION:
			_presion_tick(delta)
		F.ARDE:
			_temblor(delta)
			_arde_tick(delta)
	_planta_tick(delta)

## Tras una derrota: vuelve a como estaba en el último punto (si ya se cerró el sello, a empezar la huida).
func reiniciar() -> void:
	var era := fase != F.NADA
	if encierro:
		encierro = false
		_soltar_puertas()
	fase = F.NADA
	for k in ["luto1", "luto2", "lista"]:
		if has_meta(k):
			remove_meta(k)
	for f in _fuegos:
		(f["n"] as Node3D).queue_free()
	_fuegos.clear()
	for n in [_luz, _vapor]:
		if n and is_instance_valid(n):
			n.queue_free()
	_luz = null
	_vapor = null
	if is_instance_valid(_silbido):
		_silbido.stop()
	var dm := _damian()
	if dm:
		dm.furia = false
		dm.prisa = 1.0
		dm.model.rotation.x = 0.0
		dm.model.position = Vector3.ZERO
		dm.set_physics_process(true)
	if era or juego.historia.marcas.get("sellado", false):
		empezar_final()
