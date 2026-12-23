extends Node3D
class_name GwClimax
## - EL ENCIERRO (capítulo 7): al leer cómo se cierra, la casa se cierra también. Hay que aguantar de las tres a las cuatro
##   con Damian fuera de sí y la madre suelta: bloquear puertas, trampas, esconderse. El tiempo lo dan las campanas del
##   reloj del vestíbulo.
## - EL FINAL (capítulo 9), jugando, sin quitar el control. Ella arde sobre el sello y sale según cómo se haya jugado:
##   · con las cinco ataduras rotas y sin haber cenado, Azmoreth sale de Adela. Damian entra, podría irse, se quita la
##     hacha, entra en el fuego y la abraza. Luego amanece y se sale andando de una casa vacía («El descanso»).
##   · si falta una atadura o Evan comió, el fuego se apaga hacia él. Damian se arrodilla. En el comedor está puesta la
##     mesa y falta tocar la campanilla («El cambio»).

const DURA := [140.0, 180.0, 215.0, 240.0]
enum F { NADA, ARDE, ENTRA, ABRAZO, AMANECE, VACIO, MESA, FUERA }

var juego: Node3D
var partida: GwPartida
# el encierro
var encierro := false
var t := 0.0
var _cuarto := 0
var _t_ruido := 0.0
var _t_llama := 0.0
# el final
var fase: int = F.NADA
var en_prueba := false
var tf := 0.0
var verdadero := false
var _fuegos: Array = []          # {n, p, luz}
var _rng := RandomNumberGenerator.new()
var _hito := 0

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_rng.randomize()

func paso() -> String:
	if encierro:
		return "encierro"
	return {F.AMANECE: "amanece", F.MESA: "campanilla"}.get(fase, "")

func _damian() -> GwDamian:
	return juego.damian

# ================================================================================================== el encierro
func toca_encierro() -> bool:
	var h: GwHistoria = juego.historia
	if partida.prueba and not en_prueba:
		return false
	return partida.recuerda and h.marcado("registros") and not h.marcas.get("encierro", false) and not encierro and fase == F.NADA \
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

# ================================================================================================== el final
func empezar_final() -> void:
	partida.ritual.estado = 10
	juego.historia.marcas["sellado"] = true
	partida.capitulo(9)
	verdadero = partida.ataduras() >= 5 and partida.hambre.perdonado()
	var pu: Dictionary = juego.puertas.por_id(GwRitual.PUERTA)
	pu.erase("sellada")
	pu["libre"] = true
	if not pu["abierta"]:
		juego.puertas.abrir(pu, true, juego.player.global_position)
	var dm := _damian()
	if dm:
		dm.descansar(9999.0)
	_coge_hacha()
	partida.guardar()
	fase = F.ARDE
	tf = 0.0
	_hito = 0
	var c := GwRitual.CENTRO
	for q in [Vector3.ZERO, Vector3(0.7, 0, 0.3), Vector3(-0.6, 0, -0.4)]:
		_fuegos.append(fabricar_fuego(self, c + q, false))
	if juego.madre:
		juego.madre.clavar(9999.0)
		juego.madre.global_position = c
		juego.madre.visible = true
		juego.madre.arder()
	ZarekSonido.en(juego, "grito", c + Vector3(0, 1.4, 0), 6.0, 60.0, 0.7)
	ZarekSonido.en(juego, "gw_fuego", c, 6.0, 40.0)
	partida.vibrar(900, 1.0)
	juego.player.shake(4.0)

func _madre_fuera() -> void:
	if juego.madre:
		juego.madre.clavada = 0.0
		juego.madre.final_ = false
		juego.madre._poner(GwMadre.C.FUERA)
		juego.madre.suelta = false
		juego.madre.set_meta("foto", true)

func _pon_damian(p: Vector3, yaw: float, n: String) -> void:
	var dm := _damian()
	if dm == null:
		return
	dm.set_physics_process(false)
	dm.set_meta("foto", true)
	dm.planta = "-2"
	dm.visible = true
	dm.global_position = p
	dm.model.rotation.x = 0.0
	dm.model.position = Vector3.ZERO
	dm.rotation.y = yaw
	dm._cur = ""
	dm._animar(n, 1.0)
	dm._musica_obj = -60.0

## Anda despacio hasta p; true al llegar.
func _anda(p: Vector3, v: float, delta: float) -> bool:
	var dm := _damian()
	if dm == null:
		return true
	var d := Vector3(p.x - dm.global_position.x, 0, p.z - dm.global_position.z)
	if d.length() < 0.12:
		dm._animar("idle", 0.7)
		return true
	dm.global_position += d.normalized() * minf(d.length(), delta * v)
	dm.rotation.y = lerp_angle(dm.rotation.y, atan2(d.x, d.z) + PI, minf(1.0, delta * 4.0))
	dm._andar(v)
	dm.t_paso -= delta * v
	if dm.t_paso <= 0.0:
		dm.t_paso = 0.9
		ZarekSonido.en(dm, "damian_paso", dm.global_position, -6.0, 24.0, 0.85)
	return false

func _final_tick(delta: float) -> void:
	var c := GwRitual.CENTRO
	var dm := _damian()
	var pl: AetherPlayerFP = juego.player
	for i in _fuegos.size():
		var l: OmniLight3D = _fuegos[i]["luz"]
		l.visible = i == 0
		l.light_energy = (4.2 + sin(tf * 13.0) * 0.6 + sin(tf * 7.3) * 0.5) * float(_fuegos[i].get("k", 1.0))
	match fase:
		F.ARDE:
			if _hito == 0 and tf > 3.5:
				_hito = 1
				ZarekSonido.en(juego, "grito", c + Vector3(0, 1.4, 0), 2.0, 60.0, 0.55)
				juego.aviso("Arde. Lo que grita no es una mujer. Debajo, muy bajito, hay otra voz." if verdadero else "Arde. Grita. Y mientras grita, te mira.")
			if _hito == 1 and tf > 5.6:
				# Azmoreth sale de ella: hacia arriba, o hacia Evan
				_hito = 2
				if juego.madre:
					juego.madre.vaciarse(Vector3.INF if verdadero else pl.camera.global_position)
					if verdadero:      # de cara a la puerta, por donde entra su hijo
						create_tween().tween_property(juego.madre, "rotation:y", juego.madre.rotation.y + wrapf(-juego.madre.rotation.y, -PI, PI), 1.6).set_trans(Tween.TRANS_SINE)
				ZarekSonido.en(juego, "gw_tension", c + Vector3(0, 1.6, 0), 4.0, 40.0, 0.55)
				partida.vibrar(500, 0.8)
			if tf > 9.0:
				tf = 0.0
				_hito = 0
				if verdadero:
					fase = F.ENTRA
					if juego.ambiente:
						juego.ambiente.callar(30.0)
					_pon_damian(Vector3(-0.5, -7.98, -27.2), 0.0, "walk")
					ZarekSonido.en(juego, "gw_trueno_lejos", c + Vector3(0, 6, 0), 2.0, 80.0, 0.6)
					partida.vibrar(400, 0.9)
					juego.aviso("Algo sale de ella. No se ve: se nota, como cuando se va alguien de una habitación. En el fuego queda Adela.")
				else:
					fase = F.VACIO
					_apagar_fuegos()
					_madre_fuera()
					if juego.ambiente:
						juego.ambiente.callar(20.0)
					partida.vibrar(700, 1.0)
					pl.shake(5.0)
					juego.flash.visible = false
					juego.aviso("El fuego se apaga de golpe, hacia dentro. Hacia ti.")
		F.ENTRA:
			if _hito == 0:
				# al borde del fuego, del lado de la puerta
				if _anda(c + Vector3(0.0, 0.02, 2.3), 1.05, delta):
					_hito = 1
					tf = 0.0
					juego.aviso("Damian se para delante del fuego. La puerta está abierta detrás de él. Podría irse.")
			elif _hito == 1 and tf > 5.0:
				_hito = 2
				tf = 0.0
				_deja_hacha(c + Vector3(0.62, 0.03, 2.75))
				if juego.madre:
					juego.madre.levantarse()
				ZarekSonido.en(juego, "impacto_madera", c + Vector3(0.62, 0.1, 2.7), -4.0, 20.0, 0.7)
				juego.aviso("Deja el hacha en el suelo, con cuidado, como quien se quita los zapatos en la entrada.")
			elif _hito == 2 and tf > 4.0:
				if _anda(c + Vector3(0, 0.02, 0.6), 0.75, delta):
					_hito = 0
					tf = 0.0
					fase = F.ABRAZO
					dm._animar("dolor", 0.12)
					ZarekSonido.en(juego, "damian_resp", c + Vector3(0, 1.4, 0), 0.0, 20.0, 0.8)
					juego.aviso("La abraza. Ella le pone la mano en la nuca.")
		F.ABRAZO:
			var k := clampf((tf - 5.0) / 7.0, 0.0, 1.0)
			for f in _fuegos:
				f["k"] = 1.0 + 0.8 * minf(1.0, tf / 4.0) - 1.8 * smoothstep(0.75, 1.0, k)
			if dm:
				dm.model.position.y = -1.25 * k * k
			if juego.madre:
				juego.madre.model.position.y = -1.25 * k * k
			for i in 4:
				if _hito == i and tf > 6.0 + i * 1.9:
					_hito = i + 1
					ZarekSonido.en(juego, "campana", c + Vector3(0, 7.0, 6.0), 2.0, 90.0, 0.62)
			if tf > 15.5:
				_apagar_fuegos()
				_madre_fuera()
				if dm:
					dm.visible = false
				amanecer()
		F.VACIO:
			if _hito == 0 and tf > 5.0:
				_hito = 1
				_pon_damian(Vector3(-0.5, -7.98, -29.0), 0.0, "walk")
				juego.aviso("Pasos. Damian entra. No mira lo que queda en el suelo. Te mira a ti.")
			elif _hito == 1:
				if dm == null or _anda(pl.global_position + (dm.global_position - pl.global_position).normalized() * 1.7, 1.0, delta) or tf > 22.0:
					_hito = 2
					tf = 0.0
					if dm:
						dm._animar("rodillas")
					ZarekSonido.en(juego, "damian_resp", c + Vector3(0, 1.0, 0), 0.0, 20.0, 0.8)
					juego.aviso("Se arrodilla. Apoya la frente en tus manos. Las tuyas le acarician el saco. Tú no se lo has pedido.")
			elif _hito == 2 and tf > 6.5:
				_hito = 3
				var tw := create_tween()
				tw.tween_property(partida._negro, "color:a", 1.0, 1.4)
				tw.tween_interval(1.0)
				tw.tween_callback(_a_la_mesa)
				tw.tween_property(partida._negro, "color:a", 0.0, 2.2)
		F.AMANECE:
			var p := pl.global_position
			if p.y > -0.5 and (not juego._dentro or juego.lbl_sala.text.begins_with("Porche")) and p.z > 9.6:
				fase = F.FUERA
				ZarekSonido.en(juego, "gw_campanilla_sola", Vector3(10.1, 1.6, 5.9), -10.0, 60.0)
				partida.final("descanso")

func _apagar_fuegos() -> void:
	for f in _fuegos:
		(f["n"] as Node3D).queue_free()
	_fuegos.clear()

func amanecer() -> void:
	fase = F.AMANECE
	tf = 0.0
	juego.amanece = true
	# la casa, abierta: las puertas de par en par hasta la calle, y la mesa recogida en silencio
	for id in ["-1:-0.5:-9", "0:4.5:-1", "0:3:0.5", "0:-0.5:9"]:
		var d: Dictionary = juego.puertas.por_id(id)
		if d.is_empty():
			continue
		if d.has("bloqueo"):
			partida.bloqueos.quitar(d, false)
		d["libre"] = true
		d.erase("atrancada")
		if not d["abierta"]:
			juego.puertas.abrir(d, true, Vector3(0, 0, 0))
	if not juego.elec.corriente:
		juego.elec.pulsar_general()
	partida.hambre.h = 0.0
	partida.hambre.quitar_mesa()
	juego.aviso("Se apaga solo. No queda nada, ni ceniza. No tienes hambre. Hacía semanas que no notabas que no tenías hambre.")

## Evan, de pie en la cabecera. Damian, sentado, contento.
func _a_la_mesa() -> void:
	fase = F.MESA
	tf = 0.0
	var pl: AetherPlayerFP = juego.player
	pl.global_position = Vector3(11.75, 0.85, 5.5)
	pl.velocity = Vector3.ZERO
	pl.set_look(PI / 2, -0.3)
	pl.pies_quietos = true
	if not juego.elec.corriente:
		juego.elec.pulsar_general()
	partida.hambre.poner_mesa()
	partida.campanilla.poner_en_mesa()
	partida.silla.volver()
	_pon_damian(Vector3(5.12, 0.8, 5.5), -PI / 2 + PI, "idle")
	var dm := _damian()
	if dm:
		dm.model.position.y = -0.47
		dm.con_hacha(false)
	juego.aviso("La mesa está puesta. La has puesto tú. Damian espera, muy derecho, con la servilleta en el cuello.")

func puntos() -> Array:
	if fase == F.MESA:
		return [{"k": "ultima_campanilla", "p": GwCampanilla.MESA + Vector3(0, 0.07, 0), "txt": "TOCAR LA CAMPANILLA", "r": 3.2, "peso": 0.2}]
	return []

func ultima() -> void:
	if fase != F.MESA:
		return
	fase = F.FUERA
	ZarekSonido.en(juego, "gw_campanilla_sola", GwCampanilla.MESA, 4.0, 40.0)
	juego.player.pies_quietos = false
	partida.final("cambio")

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

func reiniciar() -> void:
	if encierro:
		encierro = false
		_soltar_puertas()
		var dm := _damian()
		if dm:
			dm.furia = false

# ================================================================================================== cada fotograma
func _physics_process(delta: float) -> void:
	if partida == null or not partida.jugando or partida.explorar or partida.fin != "" or partida.noche.activa:
		return
	if toca_encierro():
		empezar_encierro()
	if encierro:
		_encierro_tick(delta)
	if fase == F.NADA or fase == F.FUERA:
		return
	tf += delta
	_final_tick(delta)

## El hacha de la mano al suelo (y de vuelta a la mano si la escena vuelve a empezar).
var _hacha_suelo: Node3D
func _deja_hacha(p: Vector3) -> void:
	if juego.damian:
		juego.damian.con_hacha(false)
	_hacha_suelo = Node3D.new()
	juego.add_child(_hacha_suelo)
	_hacha_suelo.add_child((load("res://greywood/damian/arma_hacha.glb") as PackedScene).instantiate())
	_hacha_suelo.global_position = p + Vector3(0, 0.02, 0)
	_hacha_suelo.rotation = Vector3(-PI / 2, 0.5, 0)

func _coge_hacha() -> void:
	if juego.damian:
		juego.damian.con_hacha(true)
	if is_instance_valid(_hacha_suelo):
		_hacha_suelo.queue_free()
	_hacha_suelo = null
