class_name ZarekEnMano
extends Node
## Lo que Sofía lleva en las manos, sin manos (como Granny): la linterna abajo a la izquierda y el arma abajo a la
## derecha, delante de los ojos, con balanceo al andar, respiración, golpe, retroceso de la escopeta y recogida al
## pegarse a una pared. Sustituye a los brazos (ZarekBrazosH) con la misma forma de usarse desde juego.gd y
## defensa.gd. CON_MANOS=1 vuelve a los brazos.

# dónde va cada cosa, en la cámara (metros): el punto de agarre y hacia dónde apunta
var LINTERNA_P := Vector3(-0.23, -0.2, -0.42)
var LINTERNA_EJE := Vector3(0.38, 0.16, -1.0)   # (algo hacia el centro: se ve el cuerpo, no solo el culo del cabezal)
var ARMA_P := Vector3(0.26, -0.31, -0.5)
var ARMA_EJE := Vector3(-0.12, 0.85, -0.42)
var ESC_P := Vector3(0.2, -0.235, -0.36)
var ESC_EJE := Vector3(-0.09, 0.07, -1.0)
const ESC_EMPU := Vector3(0.235, 0.135, 0.022)   # garganta de la culata de la Remington (fracción, altura)

var j: Node
var raiz: Node3D
var ik = null              # sin brazos: juego.gd usa el gesto de siempre para coger (el objeto vuela a la mano)
var pegada := false
var _escopeta_t := 0.0
var _dos := ""

var linterna: Node3D
var _mg_l: ZarekMango
var _mg_a: ZarekMango
var _arma_tipo := ""
var _mg_e: ZarekMango
var _lente := Vector3(-0.2, -0.18, -0.65)

var _t := 0.0
var _golpe := -1.0          # 0..1 mientras golpea
var _golpe_vel := 1.0
var _retro := 0.0
var _sacudida := 0.0
var _coger := 0.0
var _rk := 0.0              # recogida (pegada a una pared)
var _bob := Vector3.ZERO
var _sacar := 0.0           # 1 = el arma aún abajo (acaba de cogerla), baja a 0 al subirla
var _rebote := 0.0          # el golpe ha dado en algo: el arma rebota
var _esc_t := 0.0           # tiempo desde que se sacó la escopeta
var _esc_dur := 0.0
var _bombear := false
var _bombeo := -1.0         # 0..1 mientras corre la corredera
var _casquillo_ok := false
var _fogonazo: OmniLight3D
var _destello: MeshInstance3D
var _destello_t := 0.0

static func crear(juego: Node, _padre: Node3D) -> ZarekEnMano:
	var b := ZarekEnMano.new()
	b.j = juego
	juego.add_child(b)
	b._montar(juego.player.camera)
	return b

func _montar(cam: Camera3D) -> void:
	raiz = Node3D.new()
	cam.add_child(raiz)
	var lin: Node3D = (load("res://zarek/objetos/linterna_retro.glb") as PackedScene).instantiate()
	_mg_l = ZarekMango.crear(lin, 0.3, false, 0.24)
	raiz.add_child(_mg_l.nodo)
	_capa(_mg_l.nodo)
	linterna = _mg_l.nodo

func _capa(n: Node) -> void:
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).layers = 1 << 19
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(g as GeometryInstance3D).extra_cull_margin = 16384.0

## dónde está el cristal de la linterna respecto a los ojos (para poner ahí la luz)
func lente() -> Vector3:
	return _lente

func ocupada() -> bool:
	return _golpe >= 0.0

func accion(nombre: String, velocidad := 1.0) -> void:
	if nombre == "escopeta_disparo":
		_disparo()
	elif nombre.begins_with("golpe"):
		if _arma_tipo != "" and _golpe < 0.0:
			_golpe = 0.0
			_golpe_vel = velocidad
	elif nombre in ["coger", "cajon", "empujar"]:
		_coger = 1.0

func golpeada() -> void:
	_sacudida = 1.0

## el golpe ha dado: el arma rebota hacia atrás (se nota el choque)
func impacto() -> void:
	_rebote = 1.0

## `bombear`: tras el disparo corre la corredera y salta el cartucho vacío (si quedan cartuchos)
func preparar_bombeo(si: bool) -> void:
	_bombear = si

func sacar_escopeta(seg: float) -> void:
	if _escopeta_t <= 0.0:
		_esc_t = 0.0
		_bombeo = -1.0
	_escopeta_t = maxf(_escopeta_t, seg)
	_esc_dur = _escopeta_t
	if _mg_e == null:
		var df := ZarekDefensa.new()
		var mod := df._modelo_arma("escopeta")
		df.free()
		_mg_e = ZarekMango.crear(mod, ESC_EMPU.x, false, 0.0, false)
		raiz.add_child(_mg_e.nodo)
		_capa(_mg_e.nodo)
	_mg_e.nodo.visible = true

func poner_arma(tipo: String, mod: Node3D) -> void:
	if _mg_a and is_instance_valid(_mg_a.nodo):
		_mg_a.nodo.queue_free()
	_mg_a = null
	_arma_tipo = tipo
	if tipo == "" or mod == null:
		return
	var ag: Dictionary = ZarekBrazosH.AGARRE.get(tipo, {"agarre": 0.15})
	_mg_a = ZarekMango.crear(mod, float(ag.agarre), bool(ag.get("invertir", false)), 0.0, tipo == "hacha")
	raiz.add_child(_mg_a.nodo)
	_capa(_mg_a.nodo)
	# la sube desde abajo, como quien la empuña
	_sacar = 1.0

## Punta del cañón y ventana de expulsión de la escopeta, en el espacio de `raiz`.
func _punta() -> Vector3:
	return _mg_e.nodo.transform * Vector3(_mg_e.x0 + _mg_e.largo, ESC_EMPU.y + 0.035, 0)

func _ventana() -> Vector3:
	return _mg_e.nodo.transform * Vector3(_mg_e.x0 + _mg_e.largo * 0.5, ESC_EMPU.y + 0.02, 0.03)

func _disparo() -> void:
	_retro = 1.0
	_bombeo = -1.0
	_casquillo_ok = false
	if _mg_e == null:
		return
	if _fogonazo == null:
		_fogonazo = OmniLight3D.new()
		_fogonazo.light_color = Color(1.0, 0.72, 0.38)
		_fogonazo.omni_range = 9.0
		_fogonazo.omni_attenuation = 1.2
		_fogonazo.shadow_enabled = false
		raiz.add_child(_fogonazo)
		_destello = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.34, 0.34)
		_destello.mesh = q
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mt.albedo_texture = _textura_fogonazo()
		mt.albedo_color = Color(1.0, 0.8, 0.5)
		mt.no_depth_test = true
		_destello.material_override = mt
		_destello.layers = 1 << 19
		_destello.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		raiz.add_child(_destello)
	_destello_t = 0.09
	_destello.rotation.z = randf() * TAU
	_destello.scale = Vector3.ONE * randf_range(0.85, 1.25)
	# humo que sale del cañón y se queda flotando en la sala
	var mundo: Node3D = j.mansion if j.get("mansion") else j
	var punta_g: Vector3 = raiz.global_transform * _punta()
	var dir: Vector3 = -(raiz.global_transform.basis.z).normalized()
	for k in 6:
		_humo(mundo, punta_g + dir * (0.05 + k * 0.06), dir * randf_range(0.3, 0.9) + Vector3(0, randf_range(0.15, 0.35), 0), 0.12 + k * 0.03)

static var _tex_fog: Texture2D
static var _tex_humo: Texture2D
static func _textura_fogonazo() -> Texture2D:
	if _tex_fog:
		return _tex_fog
	# estrella de cinco puntas con el centro blanco (el fogonazo visto de frente)
	var n := 64
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
			var r := d.length()
			var a := atan2(d.y, d.x)
			var picos := 0.45 + 0.55 * pow(absf(cos(a * 2.5)), 6.0)
			var v := clampf(1.0 - r / picos, 0.0, 1.0)
			v = pow(v, 1.6) + clampf(1.0 - r * 3.0, 0.0, 1.0)
			im.set_pixel(x, y, Color(1.0, 0.85 + 0.15 * v, 0.6 + 0.4 * v, clampf(v, 0.0, 1.0)))
	_tex_fog = ImageTexture.create_from_image(im)
	return _tex_fog

static func _textura_humo() -> Texture2D:
	if _tex_humo:
		return _tex_humo
	var n := 48
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var ruido := FastNoiseLite.new()
	ruido.frequency = 0.09
	for y in n:
		for x in n:
			var r := Vector2(x - n * 0.5, y - n * 0.5).length() / (n * 0.5)
			var v := clampf(1.0 - r, 0.0, 1.0) * (0.6 + 0.4 * ruido.get_noise_2d(x, y))
			im.set_pixel(x, y, Color(0.78, 0.76, 0.74, clampf(v * v, 0.0, 1.0)))
	_tex_humo = ImageTexture.create_from_image(im)
	return _tex_humo

func _humo(mundo: Node3D, pos: Vector3, vel: Vector3, tam: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	mi.mesh = q
	var mt := StandardMaterial3D.new()
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.albedo_texture = _textura_humo()
	mt.albedo_color = Color(0.7, 0.68, 0.66, 0.55)
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mundo.add_child(mi)
	mi.global_position = pos
	var vida := randf_range(1.4, 2.2)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "global_position", pos + vel * vida * 0.6, vida).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(mi, "scale", Vector3.ONE * 4.0, vida)
	tw.tween_property(mt, "albedo_color:a", 0.0, vida).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)

## el cartucho vacío salta a la derecha, gira, cae al suelo y rebota con su tintineo
func _casquillo() -> void:
	var mundo: Node3D = j.mansion if j.get("mansion") else j
	var c := Node3D.new()
	var cuerpo := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.011
	cm.bottom_radius = 0.011
	cm.height = 0.065
	cuerpo.mesh = cm
	var rojo := StandardMaterial3D.new()
	rojo.albedo_color = Color(0.55, 0.06, 0.05)
	rojo.roughness = 0.5
	cuerpo.material_override = rojo
	c.add_child(cuerpo)
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.0115
	bm.bottom_radius = 0.0125
	bm.height = 0.016
	base.mesh = bm
	var laton := StandardMaterial3D.new()
	laton.albedo_color = Color(0.8, 0.62, 0.3)
	laton.metallic = 0.9
	laton.roughness = 0.3
	base.material_override = laton
	base.position.y = -0.03
	c.add_child(base)
	mundo.add_child(c)
	var p0: Vector3 = raiz.global_transform * _ventana()
	c.global_position = p0
	var B: Basis = raiz.global_transform.basis
	var v: Vector3 = B.x * randf_range(1.4, 2.0) + Vector3(0, randf_range(1.6, 2.2), 0) - B.z * 0.2
	var giro := Vector3(randf_range(8, 14), randf_range(-6, 6), randf_range(8, 14))
	# vuelo con gravedad hasta el suelo (rayo hacia abajo), un rebote y quieto
	var q := PhysicsRayQueryParameters3D.create(p0, p0 + Vector3(0, -3, 0))
	q.collision_mask = 1
	var hit: Dictionary = j.get_world_3d().direct_space_state.intersect_ray(q)
	var suelo: float = (hit.position as Vector3).y + 0.012 if not hit.is_empty() else p0.y - 1.4
	var t := 0.0
	var rebotes := 0
	while is_instance_valid(c) and rebotes < 2 and t < 3.0:
		var dt := c.get_process_delta_time() if c.is_inside_tree() else 0.016
		await j.get_tree().process_frame
		if not is_instance_valid(c):
			return
		t += dt
		v.y -= 9.8 * dt
		c.global_position += v * dt
		c.rotation += giro * dt
		if c.global_position.y <= suelo and v.y < 0.0:
			c.global_position.y = suelo
			v = Vector3(v.x * 0.35, -v.y * 0.3, v.z * 0.35)
			giro *= 0.4
			rebotes += 1
			if rebotes == 1:
				j.sound_at("tintineo", c.global_position, -10.0)
	if is_instance_valid(c):
		c.rotation = Vector3(PI * 0.5, c.rotation.y, 0)
		c.global_position.y = suelo
		get_tree().create_timer(40.0).timeout.connect(c.queue_free)

# coloca un objeto con su punto de agarre en p y su eje (+X del mango) hacia `eje`, todo en la cámara; `giro`
# lo hace rodar sobre su eje
func _colocar(mg: ZarekMango, p: Vector3, eje: Vector3, giro: float, extra: Basis) -> void:
	var x := (extra * eje).normalized()
	var up := extra * Vector3(0, 0, 1)   # el lado ancho del arma mirando a la cámara
	up = (up - x * up.dot(x)).normalized()
	if up.length() < 0.5:
		up = Vector3.UP
	var B := Basis(x, up, x.cross(up)).orthonormalized()
	B = Basis(x, giro) * B
	mg.nodo.transform = Transform3D(B, p - B * mg.punto)

func tick(delta: float) -> void:
	_t += delta
	var p: CharacterBody3D = j.player
	var v: float = Vector2(p.velocity.x, p.velocity.z).length()
	var corre := clampf(v / 3.0, 0.0, 1.6)
	# balanceo al andar (en ocho, como al caminar de verdad) y respiración en reposo
	var paso := _t * (7.0 + corre * 2.0)
	var bob := Vector3(sin(paso) * 0.012, -absf(cos(paso)) * 0.016, 0) * corre + Vector3(0, sin(_t * 1.5) * 0.003, 0)
	_bob = _bob.lerp(bob, minf(1.0, delta * 10.0))
	_rk = move_toward(_rk, 1.0 if pegada else 0.0, delta * 4.0)
	_retro = move_toward(_retro, 0.0, delta * 3.2)
	_sacudida = move_toward(_sacudida, 0.0, delta * 2.5)
	_coger = move_toward(_coger, 0.0, delta * 2.2)
	_sacar = move_toward(_sacar, 0.0, delta * 3.0)
	_rebote = move_toward(_rebote, 0.0, delta * 4.5)
	if _destello_t > 0.0:
		_destello_t -= delta
	if _fogonazo:
		_fogonazo.light_energy = clampf(_destello_t / 0.09, 0.0, 1.0) * 9.0
		_fogonazo.visible = _destello_t > 0.0
		_destello.visible = _destello_t > 0.0
	var sac := Vector3(sin(_t * 41.0), cos(_t * 37.0), 0) * 0.02 * _sacudida
	var abajo := Vector3(0.04, -0.28, 0.06) * _rk + Vector3(0, -0.12, 0.04) * sin(_coger * PI)
	var con_esc := _escopeta_t > 0.0
	if con_esc:
		_escopeta_t -= delta
	# la linterna (se guarda mientras se dispara)
	linterna.visible = not con_esc
	var lp := LINTERNA_P + _bob * Vector3(-1, 1, 1) + abajo + sac
	_colocar(_mg_l, lp, LINTERNA_EJE, 0.0, Basis())
	_lente = linterna.transform * _mg_l.lente
	_lente = raiz.transform * _lente
	# el arma
	if _mg_a and is_instance_valid(_mg_a.nodo):
		_mg_a.nodo.visible = not con_esc
		var sube := ease(_sacar, 1.8)
		var ap := ARMA_P + _bob + abajo + sac + Vector3(0.06, -0.32, 0.12) * sube + Vector3(0, 0, 0.07) * _rebote
		var rot := Basis(Vector3(1, 0, 0), -0.9 * sube + 0.35 * _rebote)
		if _golpe >= 0.0:
			_golpe += delta * 2.2 * _golpe_vel
			var g := _golpe
			# amago (atrás y arriba), golpe en diagonal hacia el centro y abajo, y vuelta
			var a := 0.0
			var lado := 0.0
			if g < 0.3:
				a = lerpf(0.0, 0.7, ease(g / 0.3, 0.5))
			elif g < 0.55:
				var k := (g - 0.3) / 0.25
				a = lerpf(0.7, -1.25, ease(k, 2.2))
				lado = k
			else:
				var k := clampf((g - 0.55) / 0.45, 0.0, 1.0)
				a = lerpf(-1.25, 0.0, ease(k, 0.6))
				lado = 1.0 - k
			if _arma_tipo == "cuchillo":
				# el cuchillo no se balancea: se clava hacia delante (encoge y estocada al centro)
				var e2 := 0.0
				if g < 0.3:
					e2 = -ease(g / 0.3, 0.5) * 0.5
				elif g < 0.5:
					e2 = lerpf(-0.5, 1.0, ease((g - 0.3) / 0.2, 2.0))
				else:
					e2 = lerpf(1.0, 0.0, ease(clampf((g - 0.5) / 0.5, 0.0, 1.0), 0.6))
				ap += Vector3(-0.12, 0.1, -0.32) * e2 * (1.0 if e2 > 0.0 else 0.0) + Vector3(0.02, -0.03, 0.12) * minf(e2, 0.0) * -1.0
				rot = rot * Basis(Vector3(1, 0, 0), -1.1 * clampf(e2, 0.0, 1.0))
			else:
				rot = rot * Basis(Vector3(1, 0, 0.35).normalized(), a)
				ap += Vector3(-0.14, -0.04, -0.06) * lado
			# el giro de la muñeca también inclina un poco la vista (peso del golpe)
			raiz.rotation.z = -0.035 * sin(clampf(g, 0.0, 1.0) * PI)
			if _golpe >= 1.0:
				_golpe = -1.0
				raiz.rotation.z = 0.0
		_colocar(_mg_a, ap, ARMA_EJE, 0.0, rot)
	# la escopeta, con las dos manos imaginarias: sube desde abajo, dispara (retroceso y fogonazo), corre la
	# corredera (atrás y adelante, salta el cartucho) y se baja al guardarla
	if _mg_e:
		_mg_e.nodo.visible = con_esc
		if con_esc:
			_esc_t += delta
			var sube := 1.0 - ease(clampf(_esc_t / 0.28, 0.0, 1.0), 0.4)
			var baja := 1.0 - ease(clampf(_escopeta_t / 0.3, 0.0, 1.0), 0.4)
			var fuera := maxf(sube, baja)
			if _bombear and _bombeo < 0.0 and _retro < 0.35 and _retro > 0.0:
				_bombeo = 0.0
			var corre_e := 0.0
			if _bombeo >= 0.0 and _bombeo < 1.0:
				_bombeo += delta / 0.55
				corre_e = sin(clampf(_bombeo, 0.0, 1.0) * PI)
				if _bombeo > 0.08 and not _casquillo_ok:
					_casquillo_ok = true
					j.sound_at("impacto_metal", j.player.global_position + Vector3(0, 1.4, 0), -12.0)
					_casquillo()
				if _bombeo >= 0.55 and _bombeo - delta / 0.55 < 0.55:
					j.sound_at("pomo", j.player.global_position + Vector3(0, 1.4, 0), -8.0)
			var gx := 0.32 * _retro + 0.9 * fuera
			var ep := ESC_P + _bob * 0.6 + abajo * 0.5 + Vector3(0, 0.03, 0.09) * _retro + sac \
				+ Vector3(0.05, -0.3, 0.1) * fuera + Vector3(-0.02, -0.025, 0.05) * corre_e
			# (la escopeta de lado: lo de arriba del cañón hacia arriba)
			var x := (Basis(Vector3(1, 0, 0), gx) * ESC_EJE).normalized()
			x = (Basis(Vector3(0, 0, 1), 0.22 * corre_e) * x).normalized()
			var B := Basis(x, Vector3.UP, x.cross(Vector3.UP)).orthonormalized()
			var upp := (B.y - x * B.y.dot(x)).normalized()
			B = Basis(x, upp, x.cross(upp))
			B = Basis(x, -0.35 * corre_e) * B
			_mg_e.nodo.transform = Transform3D(B, ep - B * Vector3(_mg_e.x0 + _mg_e.largo * ESC_EMPU.x, ESC_EMPU.y, 0))
			if _fogonazo:
				var pt := _punta()
				_fogonazo.position = pt
				_destello.position = pt + (_mg_e.nodo.transform.basis * Vector3(0.12, 0, 0))
