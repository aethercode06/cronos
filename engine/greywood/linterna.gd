class_name GwLinterna
extends Node3D
## La linterna es una cosa, no una luz pegada a los ojos: se guarda (LUZ), se deja encendida en el suelo (mantener LUZ), y se cae cuando a Evan
## le dan un golpe, le cuelga un lazo o se lleva un susto de los grandes. En el suelo rueda, alumbra desde ahí y hay que ir a por ella.
## Damian ve la luz y se acerca a mirar: sirve de cebo, y la apaga de una patada.

const MANTENER := 0.42
var juego: Node3D
var partida: GwPartida
var cuerpo: RigidBody3D          # la del suelo (null = la lleva encima o la tiene Damian)
var luz: SpotLight3D
var halo: OmniLight3D
var encendida := true
var _apretado := -1.0
var _t_cebo := 0.0
var _vista := false              # Damian ya ha venido a mirarla
var _viene := false
var _quieta := 0.0
var _t := 0.0
var _t_golpe := 0.0
var _lejos := 0.0

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p

func en_suelo() -> bool:
	return cuerpo != null and is_instance_valid(cuerpo)

func estado() -> Dictionary:
	if not en_suelo():
		return {}
	var q := cuerpo.global_position
	return {"p": [q.x, q.y, q.z], "g": cuerpo.rotation.y, "on": encendida}

func aplicar(s: Dictionary) -> void:
	quita()
	if s.is_empty():
		return
	_crea(Vector3(s["p"][0], float(s["p"][1]) + 0.02, s["p"][2]), Basis(Vector3.UP, float(s["g"])), Vector3.ZERO, bool(s["on"]))

func quita() -> void:
	if en_suelo():
		cuerpo.queue_free()
	cuerpo = null
	_viene = false

## Se le va de la mano, hacia `v`. Devuelve false si no la llevaba.
func cae(v: Vector3, txt := "") -> bool:
	if en_suelo() or partida.sin_linterna or partida.preso or juego.evan == null or juego.autotest and not juego.evan.mano.en_prueba:
		return false
	var cam: Camera3D = juego.player.camera
	var on: bool = juego.flash.visible
	var b := Basis.looking_at((-cam.global_basis.z).slide(Vector3.UP).normalized() + Vector3(randf_range(-0.3, 0.3), 0.15, 0), Vector3.UP)
	_crea(_libre(cam.global_position + cam.global_basis * Vector3(-0.16, -0.22, -0.34)), b, v + juego.player.velocity * 0.6, on)
	cuerpo.angular_velocity = Vector3(randf_range(-7, -3), randf_range(-3, 3), randf_range(-5, 5))
	_suelta_mano()
	if txt != "":
		juego.aviso(txt)
	partida.consejo("linterna_cae", "Se te ha caído la linterna. Búscala por su luz y cógela. Mientras, las cerillas alumbran algo.")
	return true

## Dejarla en el suelo encendida, apuntando adonde mira.
func deja() -> void:
	if en_suelo() or partida.sin_linterna or not juego.flash.visible:
		return
	var pl: AetherPlayerFP = juego.player
	var f := (-pl.camera.global_basis.z).slide(Vector3.UP).normalized()
	var p := pl.global_position + f * 0.55 + Vector3(0, 0.5, 0)
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 1.6, 0), 1, [pl.get_rid()]))
	if r.is_empty():
		return
	p = _libre((r["position"] as Vector3) + Vector3(0, 0.05, 0))
	_crea(p, Basis.looking_at(f, Vector3.UP), Vector3.ZERO, true)
	ZarekSonido.en(juego, "gw_clic", p, -8.0, 8.0, 0.7)
	_suelta_mano()
	partida.consejo("linterna_cebo", "Si Damian ve la luz, irá a mirar. Aprovecha para pasar por otro lado, y vuelve a por ella.")

## Dejarla en un sitio, mirando a algo (la cizalla pide las dos manos), y volver a cogerla al acabar.
func posa(p: Vector3, mira_a: Vector3) -> void:
	if en_suelo():
		return
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p - Vector3(0, 0.8, 0), 1, [juego.player.get_rid()]))
	if not r.is_empty():
		p = (r["position"] as Vector3) + Vector3(0, 0.10, 0)
	_crea(p, Basis.looking_at((mira_a - p).normalized(), Vector3.UP), Vector3.ZERO, true)
	cuerpo.freeze = true
	_suelta_mano()
	_vista = true             # con Evan al lado, no es un cebo

func recoge() -> void:
	quita()
	partida.sin_linterna = false
	juego.flash.visible = true

func _libre(p: Vector3) -> Vector3:
	var o: Vector3 = juego.player.camera.global_position
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, p, 1, [juego.player.get_rid()]))
	return p if r.is_empty() else (r["position"] as Vector3) + (o - p).normalized() * 0.12

func _suelta_mano() -> void:
	partida.sin_linterna = true
	juego.flash.visible = false
	_vista = false
	_t_cebo = 1.5

func _crea(p: Vector3, b: Basis, v: Vector3, on: bool) -> void:
	quita()
	encendida = on
	cuerpo = RigidBody3D.new()
	cuerpo.name = "LinternaSuelo"
	cuerpo.mass = 0.45
	cuerpo.collision_layer = 8
	cuerpo.collision_mask = 1 | 8
	cuerpo.continuous_cd = true
	cuerpo.angular_damp = 1.6
	cuerpo.linear_damp = 0.25
	cuerpo.contact_monitor = true
	cuerpo.max_contacts_reported = 2
	var fm := PhysicsMaterial.new()
	fm.friction = 0.7
	fm.bounce = 0.18
	cuerpo.physics_material_override = fm
	var cs := CollisionShape3D.new()
	var ci := CylinderShape3D.new()
	ci.radius = 0.026
	ci.height = 0.21
	cs.shape = ci
	cs.rotation.x = PI / 2
	cuerpo.add_child(cs)
	var n: Node3D = juego.evan.mano.ev.pieza("linterna")      # la misma que lleva en la mano: su eje va a lo largo de +Z
	cuerpo.add_child(n)
	n.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * (n.get_meta("sitio") as Transform3D)
	luz = SpotLight3D.new()
	luz.light_color = Color(1.0, 0.95, 0.86)
	luz.light_energy = 6.5
	luz.spot_range = 22.0
	luz.spot_angle = 30.0
	luz.spot_attenuation = 0.9
	luz.shadow_enabled = true
	luz.light_cull_mask = 0xFFFFF & ~(1 << 19)
	luz.position = Vector3(0, 0.012, -0.13)
	cuerpo.add_child(luz)
	halo = OmniLight3D.new()
	halo.light_color = luz.light_color
	halo.light_energy = 0.55
	halo.omni_range = 2.6
	halo.position = Vector3(0, 0.12, -0.25)
	halo.light_cull_mask = luz.light_cull_mask
	cuerpo.add_child(halo)
	luz.visible = on
	halo.visible = on
	juego.add_child(cuerpo)
	cuerpo.global_transform = Transform3D(b.orthonormalized(), p)
	cuerpo.linear_velocity = v
	cuerpo.body_entered.connect(func(_c):
		if _t_golpe <= 0.0 and cuerpo and cuerpo.linear_velocity.length() > 0.5:
			_t_golpe = 0.12
			var f := clampf(cuerpo.linear_velocity.length() / 4.0, 0.0, 1.0)
			ZarekSonido.en(juego, "impacto_metal", cuerpo.global_position, lerpf(-18.0, -5.0, f), 14.0, 1.7)
			if f > 0.45:
				juego.damian.oir(cuerpo.global_position, 6.0))

func punto() -> Dictionary:
	return {"k": "linterna_suelo", "p": cuerpo.global_position + Vector3(0, 0.05, 0), "txt": "COGER LA LINTERNA", "r": 2.2, "peso": 0.5}

func coge() -> void:
	if not en_suelo():
		return
	var p := cuerpo.global_position
	if juego.evan:
		juego.evan.mano.toca(p, 1.8)
	quita()
	partida.sin_linterna = false
	juego.flash.visible = true
	ZarekSonido.en(juego, "interruptor", p, -8.0, 6.0)

## LUZ: un toque la enciende o la guarda; mantenido, la deja en el suelo. (greywood.gd ya no lo mira: lo hace esto.)
func _boton(delta: float) -> void:
	if not partida.jugando or partida.preso or partida.sin_linterna or not juego.historia.escondido.is_empty() and _apretado < 0.0:
		_apretado = -1.0
		if Input.is_action_just_pressed("linterna") and partida.jugando and not partida.sin_linterna and not partida.preso:
			_toggle()
		return
	if Input.is_action_just_pressed("linterna"):
		_apretado = 0.0
	elif _apretado >= 0.0:
		_apretado += delta
		if not Input.is_action_pressed("linterna"):
			_apretado = -1.0
			_toggle()
		elif _apretado > MANTENER and juego.flash.visible and juego.player.is_on_floor() and not juego.player.frozen:
			_apretado = -1.0
			deja()

func _toggle() -> void:
	juego.flash.visible = not juego.flash.visible
	ZarekSonido.en(juego, "interruptor", juego.player.camera.global_position, -14.0, 4.0, 1.6)

func tick(delta: float) -> void:
	_t += delta
	_t_golpe -= delta
	_boton(delta)
	if not en_suelo():
		return
	if partida.preso:                # se la ha quedado él (partida.gd la pone en su mesa)
		quita()
		return
	var p := cuerpo.global_position
	# si se cuela por donde no debe, vuelve al lado de Evan
	var pl: AetherPlayerFP = juego.player
	if p.y < pl.global_position.y - 6.0 and p.y < -12.0 or p.y < -30.0:
		cuerpo.global_position = pl.global_position + Vector3(0, 0.4, 0)
		cuerpo.linear_velocity = Vector3.ZERO
	var ener: float = partida.relato.luz_pilas() if partida.relato.activa else 1.0
	luz.visible = encendida and pl.global_position.distance_to(p) < 34.0
	halo.visible = luz.visible
	luz.light_energy = 6.5 * ener * (1.0 if _t_golpe <= 0.0 else 0.25)
	_cebo(delta, p)

## Damian y la luz del suelo: la ve desde lejos, va, la mira y la apaga de una patada.
func _cebo(delta: float, p: Vector3) -> void:
	var dm: GwDamian = juego.damian
	if dm == null or not dm.visible or dm.escena or not encendida:
		return
	if _viene:
		if dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]:
			_viene = false
		elif Vector2(dm.global_position.x - p.x, dm.global_position.z - p.z).length() < 1.3 and absf(dm.global_position.y - p.y) < 1.2:
			_viene = false
			_vista = true
			var d := (p - dm.global_position).slide(Vector3.UP).normalized()
			get_tree().create_timer(1.1, false).timeout.connect(func():
				if en_suelo() and encendida:
					cuerpo.apply_central_impulse((d * 1.5 + Vector3(0, 0.5, 0)) * cuerpo.mass)
					ZarekSonido.en(juego, "impacto_metal", p, -2.0, 20.0, 1.4)
					ZarekSonido.en(juego, "damian_gruñe", dm.global_position + Vector3(0, 1.5, 0), -4.0, 18.0)
					encendida = false)
		return
	if _vista:
		return
	_t_cebo -= delta
	if _t_cebo > 0.0:
		return
	_t_cebo = 0.7
	if not dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE, GwDamian.S.INVESTIGA] or absf(dm.global_position.y - p.y) > 2.4:
		return
	var o := dm.global_position + Vector3(0, 1.6, 0)
	if o.distance_to(p) > 15.0:
		return
	var sp := get_world_3d().direct_space_state
	var ve := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, p + Vector3(0, 0.12, 0), 1, [dm.get_rid(), juego.player.get_rid()])).is_empty()
	if not ve:                       # o ve el charco de luz en la pared
		var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(luz.global_position, luz.global_position - luz.global_basis.z * 12.0, 1, [juego.player.get_rid()]))
		if not r.is_empty():
			var q := (r["position"] as Vector3) + (r["normal"] as Vector3) * 0.15
			ve = o.distance_to(q) < 13.0 and sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, q, 1, [dm.get_rid(), juego.player.get_rid()])).is_empty()
	if ve:
		_viene = true
		dm.oir(p, 40.0)
