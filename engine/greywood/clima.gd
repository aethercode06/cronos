extends Node3D
class_name GwClima
## La noche que se oye y se mueve: lluvia fina fuera (gotas alrededor de Evan, el ruido de la lluvia en el bosque y,
## dentro, contra el tejado y las ventanas), corrientes de aire que mecen las puertas entornadas con un crujido, y
## las tablas de la casa que se asientan solas.

var juego: Node
var lluvia: GPUParticles3D
var _snd_fuera: GwLecho
var _snd_dentro: GwLecho
var _t_corriente := 18.0
var _rng := RandomNumberGenerator.new()

func construir(j: Node) -> void:
	juego = j
	_rng.randomize()
	# las gotas: rayitas que caen en una caja de 24 × 24 m que sigue a Evan (solo fuera)
	lluvia = GPUParticles3D.new()
	lluvia.amount = 1400 if ZarekJuego.movil() else 2600
	lluvia.lifetime = 1.1
	lluvia.visibility_aabb = AABB(Vector3(-14, -12, -14), Vector3(28, 24, 28))
	lluvia.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(12, 0.5, 12)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 13.0
	pm.initial_velocity_max = 16.0
	pm.gravity = Vector3(0, -6, 0)
	pm.collision_mode = ParticleProcessMaterial.COLLISION_DISABLED
	lluvia.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.007, 0.34)
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_color = Color(0.62, 0.68, 0.74, 0.22)
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mt.no_depth_test = false
	# las gotas pegadas a los ojos eran barras blancas
	mt.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mt.distance_fade_min_distance = 1.2
	mt.distance_fade_max_distance = 4.0
	qm.material = mt
	lluvia.draw_pass_1 = qm
	lluvia.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lluvia)
	# la lluvia de fuera (la grabación vieja, «lluvia», casi no se oía: 34 dB por debajo de las demás) y la de dentro,
	# las dos alrededor de Evan (GwLecho) y no en medio de la cabeza
	_snd_fuera = GwLecho.crear(self, "gw_lluvia_fina" if ZarekSonido.hay("gw_lluvia_fina") else "lluvia", "Master", FUERA_DB)
	_snd_dentro = GwLecho.crear(self, "lluvia_dentro", "Master", -60.0, 1.6)
	_snd_fuera.play()
	_snd_dentro.play()

const FUERA_DB := -11.0

## Lo llama greywood cada fotograma.
var para := false
var fuerza := 0.0            # la tormenta crece con la noche (rutina.gd)
func tick(delta: float, dentro: bool, pos: Vector3) -> void:
	lluvia.global_position = pos + Vector3(0, 10.0, 0)
	lluvia.emitting = not dentro and pos.y > -1.0 and not para
	if para:
		_snd_fuera.volume_db = move_toward(_snd_fuera.volume_db, -60.0, delta * 4.0)
		_snd_dentro.volume_db = move_toward(_snd_dentro.volume_db, -60.0, delta * 4.0)
		return
	# con el ambiente, la lluvia de fuera sigue sonando dentro, apagada por los muros (su bus lleva filtro)
	var fuera_db := FUERA_DB + fuerza * 5.0
	if dentro:
		fuera_db = FUERA_DB - 5.0 + fuerza * 5.0 if juego.get("ambiente") and pos.y > -1.0 else -60.0
	elif pos.y < -1.0:
		fuera_db = -60.0
	_snd_fuera.volume_db = move_toward(_snd_fuera.volume_db, fuera_db, delta * 25.0)
	# dentro: la lluvia en el tejado, más fuerte arriba (la de los cristales suena en cada ventana, con su sitio);
	# bajo tierra no se oye
	var dentro_db := -60.0
	if dentro and pos.y > -1.0:
		dentro_db = (-22.0 if pos.y > 7.0 else (-27.0 if pos.y > 3.5 else -31.0)) + fuerza * 6.0
	_snd_dentro.volume_db = move_toward(_snd_dentro.volume_db, dentro_db, delta * 25.0)
	if not dentro:
		return
	# corrientes de aire: una puerta entornada o abierta cerca se mece sola y cruje
	_t_corriente -= delta
	if _t_corriente <= 0.0:
		_t_corriente = _rng.randf_range(16.0, 34.0) * (1.0 - 0.4 * fuerza)
		_corriente(pos)

func _corriente(pos: Vector3) -> void:
	var pu = juego.get("puertas")
	if pu == null:
		return
	var cand: Array = []
	for d in pu.puertas:
		if String(d["k"]) in ["secreta", "blindada", "principal"]:
			continue
		var c: Vector3 = pu.centro(d)
		if absf(c.y - pos.y - 1.0) > 2.0 or c.distance_to(pos) > 11.0 or c.distance_to(pos) < 2.5:
			continue
		var h: Dictionary = d["nodos"][0]
		# no la que se está abriendo o cerrando
		if h.has("tw") and (h["tw"] as Tween).is_valid() and (h["tw"] as Tween).is_running():
			continue
		if absf(float(h["ang"])) > 0.15:
			cand.append(d)
	if cand.is_empty():
		return
	var d: Dictionary = cand[_rng.randi() % cand.size()]
	var h: Dictionary = d["nodos"][0]
	var piv: Node3D = h["piv"]
	var base: Basis = h["base"]
	var a0 := float(h["ang"])
	var amp := _rng.randf_range(0.12, 0.3) * signf(a0) * (-1.0 if absf(a0) > 1.2 else 1.0)
	ZarekSonido.en(juego, "puerta_crujido", pu.centro(d), -10.0, 14.0, _rng.randf_range(0.7, 0.9))
	var tw := create_tween()
	h["tw"] = tw
	tw.tween_method(func(a: float): piv.basis = Basis(Vector3.UP, a) * base, a0, a0 + amp, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(a: float): piv.basis = Basis(Vector3.UP, a) * base, a0 + amp, a0, 2.2).set_trans(Tween.TRANS_SINE)
