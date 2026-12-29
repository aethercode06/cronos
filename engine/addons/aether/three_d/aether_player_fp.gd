@icon("res://addons/aether/icons/player.svg")
class_name AetherPlayerFP
extends CharacterBody3D
## Jugador en primera persona (terror, exploración). Mirar con el ratón o
## arrastrando en la mitad derecha de la pantalla (AetherTouchFP); moverse con
## WASD / flechas / joystick. Correr: Shift o empujar el joystick al máximo.
## Señal `step(noise)` en cada paso: el ruido sirve para que los enemigos oigan.

signal step(noise: float)

@export var walk_speed := 3.1
@export var run_speed := 5.4
@export var stamina_max := 6.0
@export var eye_height := 1.62
@export var mouse_sens := 0.0022
@export var touch_sens := 0.0042
@export var gravity := 22.0

var head: Node3D
var camera: Camera3D
var frozen := false
## Los pies no se mueven pero se puede mirar (un cepo en el pie, la cadena del tobillo).
var pies_quietos := false
var running := false
var stamina := 6.0
var move_override := Vector2.ZERO   # lo escribe AetherTouchFP
var run_override := false
var speed_mult := 1.0
var moving := 0.0                   # 0..1 cuánto se mueve (para el balanceo)
var _yaw := 0.0
var _pitch := 0.0
var _bob := 0.0
var _step_acc := 0.0
var _shake := 0.0
var _exhaust := false
## Agacharse: más lento, pasos casi sin ruido y la vista baja (la cabeza pasa por debajo de las cosas).
@export var crouch_speed := 1.45
@export var crouch_eye := 0.95
var crouching := false
## El juego fija la altura de la vista (escondida, debajo de la cama…): no la toca el agacharse.
var altura_fija := false
## Metros que baja la cabeza para llegar a algo con la mano (GwManos).
var inclina := 0.0
## Tropezar: metros que cae la cabeza y radianes que se va la vista hacia el suelo (los mueve el juego).
var caida := 0.0
var caida_giro := 0.0
var _shape: CollisionShape3D
var _roll := 0.0
var _yaw_prev := 0.0
var _t_resp := 0.0
var base_fov := 72.0
## Cuánto se mueve la vista al andar (1 = suave; con más, se notan el peso y los pasos).
var balanceo := 1.0
## Un cuerpo de verdad (0 = apagado): tarda en arrancar y en parar, la vista cabecea al frenar y al caer, da los pasos según lo que avanza y
## ninguno es igual al anterior; y al pasar pegado a un marco o a un mueble mete el hombro.
var peso := 0.0
signal roza(lado: float)           # -1 izquierda, 1 derecha: el hombro ha rozado algo
var _mu := Vector3.ZERO            # muelle de la cabeza: cabeceo, ladeo, altura
var _muv := Vector3.ZERO
var _v_antes := Vector3.ZERO
var _cae := 0.0
var _paso_k := 1.0
var _paso_l := 0.0
var _lado := 0.0
var _amp_k := 1.0
var _hombro := 0.0
var _t_hombro := 0.0
var _hombro_m := 0.0
var _t_roza := 0.0
## Multiplicador de sensibilidad elegido por el jugador (opciones).
var sens_mult := 1.0
var invertir_y := false
## Tuerce el rumbo al andar (radianes): el cuerpo no va a donde se le manda.
var input_giro := 0.0
## Adrenalina (segundos): al verte el enemigo corres más y sin cansarte un momento.
var adrenalina := 0.0
var _look_suave := Vector2.ZERO

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	_shape = cs
	head = Node3D.new()
	head.position.y = eye_height
	add_child(head)
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.05
	camera.far = 60.0 if OS.get_name() == "Android" else 80.0
	head.add_child(camera)
	camera.current = true
	_yaw = rotation.y
	stamina = stamina_max
	Aether.player = self

func set_look(yaw: float, pitch: float) -> void:
	_yaw = yaw
	_pitch = pitch
	rotation.y = _yaw
	head.rotation.x = _pitch

func shake(amount: float, _zoom := 0.0) -> void:
	_shake = maxf(_shake, amount * 0.02)

func forward() -> Vector3:
	return -global_transform.basis.z

func look_dir() -> Vector3:
	return -camera.global_transform.basis.z

func _unhandled_input(e: InputEvent) -> void:
	if frozen:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn(e.relative * mouse_sens * Vector2(1.0, -1.0 if invertir_y else 1.0))

func _turn(d: Vector2) -> void:
	_yaw -= d.x
	_pitch = clampf(_pitch - d.y, -1.35, 1.35)
	rotation.y = _yaw
	head.rotation.x = _pitch

## Altura máxima de un escalón que se sube andando (umbrales, tablones, bordillos, el borde de un puente).
@export var step_height := 0.36
## Masa máxima (kg) de los objetos sueltos que el jugador aparta al andar contra ellos (0 = no empuja).
@export var empujar_hasta := 50.0

## Aparta los objetos con física con los que choca al andar (una silla, un cubo): así un objeto suelto nunca
## deja al jugador atascado. Los ligeros salen despedidos; los pesados se arrastran despacio.
func _empujar(target: Vector3) -> void:
	if empujar_hasta <= 0.0:
		return
	var dir := Vector3(target.x, 0, target.z)
	if dir.length() < 0.3:
		return
	dir = dir.normalized()
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var rb := c.get_collider() as RigidBody3D
		if rb == null or rb.freeze or rb.mass > empujar_hasta:
			continue
		var n := -c.get_normal()
		n.y = 0
		if n.length() < 0.1 or n.normalized().dot(dir) < 0.2:
			continue
		# hacia delante y un poco hacia el lado en que está (se aparta del camino en vez de quedarse encajado)
		var rel := rb.global_position - global_position
		rel.y = 0
		var lado := rel - dir * rel.dot(dir)
		var hacia := dir
		if lado.length() > 0.02:
			hacia = (dir + lado.normalized() * 0.7).normalized()
		elif get_instance_id() % 2 == 0:
			hacia = (dir + dir.cross(Vector3.UP) * 0.5).normalized()
		# llevarlo hasta una velocidad de empuje (más lenta cuanto más pesa), venciendo el rozamiento
		var quiere := clampf(2.4 - rb.mass * 0.035, 0.7, 2.4)
		var va := rb.linear_velocity.dot(hacia)
		if va < quiere:
			rb.sleeping = false
			rb.apply_central_impulse(hacia * (quiere - va) * rb.mass * 0.5)

## Si al andar te para un borde bajo (más bajo que step_height), sube encima en vez de quedarte atascado.
func _subir_escalon(antes: Vector3, quiere: Vector3, delta: float) -> void:
	var hq := Vector3(quiere.x, 0, quiere.z)
	if hq.length() < 0.5 or not is_on_floor():
		return
	var avance := Vector3(global_position.x - antes.x, 0, global_position.z - antes.z).length()
	if avance > hq.length() * delta * 0.5:
		return  # avanza bien: no hay escalón
	var paso := hq.normalized() * maxf(0.12, hq.length() * delta)
	var t := global_transform
	# ¿hay sitio arriba y hacia delante?
	if test_move(t, Vector3(0, step_height, 0)):
		return
	var arriba := t.translated(Vector3(0, step_height, 0))
	if test_move(arriba, paso):
		return
	# baja hasta tocar el escalón
	var adelante := arriba.translated(paso)
	var col := KinematicCollision3D.new()
	if test_move(adelante, Vector3(0, -step_height - 0.05, 0), col):
		var subida: float = step_height + 0.05 - col.get_travel().length()
		if subida > 0.02 and col.get_normal().y > 0.7:
			global_position = adelante.origin + col.get_travel()

## Con `al_compas`, el cuerpo se mueve una vez por fotograma dibujado y no a los pasos de la física: si no van exactamente a la par (60 y pico de
## uno por cada 60 del otro), de vez en cuando toca un fotograma sin paso o con dos, y andar se ve a tirones aunque sobren fotogramas.
var al_compas := false:
	set(q):
		al_compas = q
		process_priority = -500 if q else 0      # antes que nadie: la linterna, las manos y la luz van detrás de los ojos

func _process(delta: float) -> void:
	if al_compas:
		_mueve(minf(delta, 0.05))

func _physics_process(delta: float) -> void:
	if not al_compas:
		_mueve(delta)

func _mueve(delta: float) -> void:
	# mirar con el dedo: suavizado de un par de fotogramas y un poco de aceleración (giros rápidos llegan lejos,
	# los pequeños son precisos); sin esto la cámara va a saltos en pantallas de 120 Hz
	var ld := Aether.look_delta
	Aether.look_delta = Vector2.ZERO
	var acel := 1.0 + clampf(ld.length() / maxf(delta, 0.001) / 2600.0, 0.0, 0.8)
	_look_suave = _look_suave.lerp(ld * acel, minf(1.0, delta * 30.0)) if ld != Vector2.ZERO else _look_suave * maxf(0.0, 1.0 - delta * 25.0)
	if _look_suave.length() > 0.01 and not frozen:
		_turn(_look_suave * touch_sens * sens_mult * Vector2(1.0, -1.0 if invertir_y else 1.0))
	var inp := move_override
	if inp == Vector2.ZERO:
		inp = Vector2(Input.get_axis("left", "right"), Input.get_axis("up", "down"))
	if frozen or pies_quietos:
		inp = Vector2.ZERO
	var want_run := (run_override or Input.is_action_pressed("dash")) and inp.length() > 0.3
	if stamina <= 0.05:
		_exhaust = true
	if _exhaust and stamina > stamina_max * 0.35:
		_exhaust = false
	running = want_run and not _exhaust
	if running:
		stamina = maxf(0.0, stamina - delta)
	else:
		stamina = minf(stamina_max, stamina + delta * (0.6 if inp.length() > 0.1 else 1.1))
	if crouching:
		running = false
	adrenalina = maxf(0.0, adrenalina - delta)
	if adrenalina > 0.0:
		stamina = maxf(stamina, stamina_max * 0.6)
	var spd := (crouch_speed if crouching else (run_speed if running else walk_speed)) * speed_mult * (1.18 if adrenalina > 0.0 else 1.0)
	if inp.length() > 1.0:
		inp = inp.normalized()
	if input_giro != 0.0:
		inp = inp.rotated(input_giro)
	var dir := (global_transform.basis * Vector3(inp.x, 0, inp.y))
	dir.y = 0.0
	var target := dir * spd
	var resp_v := 12.0 if peso <= 0.0 else lerpf(12.0, 7.5 if target.length() > Vector2(velocity.x, velocity.z).length() else 9.5, peso)
	velocity.x = lerpf(velocity.x, target.x, minf(1.0, delta * resp_v))
	velocity.z = lerpf(velocity.z, target.z, minf(1.0, delta * resp_v))
	if altura_fija:
		# escondida (armario, bajo la cama) o en el suelo tras el hachazo: el cuerpo no se mueve ni cae
		# (en el escondite la cápsula está desactivada; sin esto caería atravesando el suelo)
		velocity = Vector3.ZERO
	else:
		if not is_on_floor():
			velocity.y -= gravity * delta
		else:
			velocity.y = -0.5
		var antes := global_position
		move_and_slide()
		_empujar(target)
		_subir_escalon(antes, target, delta)
	var hv := Vector2(velocity.x, velocity.z).length()
	moving = clampf(hv / walk_speed, 0.0, 1.6)
	# Balanceo de cabeza y pasos.
	if hv > 0.4:
		var f := 1.9 if running else 1.35
		if peso > 0.0:      # la zancada crece con la velocidad: despacio, pasos cortos y lentos
			f = clampf(hv / (0.45 + 0.17 * hv) * 0.5, 0.5, 2.1)
		_bob += delta * TAU * f
		_step_acc += delta * f * 2.0
		if _step_acc >= 1.0:
			_step_acc -= 1.0
			_paso_k = randf_range(0.82, 1.18)
			_paso_l = randf_range(-1.0, 1.0)
			step.emit(12.0 if running else (0.9 if crouching else 3.5))
	else:
		_bob = lerpf(_bob, round(_bob / PI) * PI, delta * 4.0)
	var amp := (0.055 if running else (0.018 if crouching else 0.03)) * balanceo
	if peso > 0.0:
		_amp_k = lerpf(_amp_k, clampf(hv / walk_speed, 0.3, 1.0) * _paso_k, minf(1.0, delta * 6.0))
		amp *= lerpf(1.0, _amp_k, peso)
		_cuerpo_tick(delta, hv)
	# altura de los ojos y de la cápsula al agacharse (no mientras está escondido: lo controla el juego)
	# bajo un techo bajo (una gatera) no se puede poner de pie
	if not crouching and _shape and (_shape.shape as CapsuleShape3D).height < 1.6 and _techo_bajo():
		crouching = true
	if not frozen and not altura_fija:
		var ojo := (crouch_eye if crouching else eye_height) - inclina - caida
		head.position.y = lerpf(head.position.y, ojo, minf(1.0, delta * (9.0 if caida <= 0.0 else 16.0)))
		if _shape:
			var cap := _shape.shape as CapsuleShape3D
			var alto_obj := 1.15 if crouching else 1.75
			# solo tocar la forma mientras cambia (cambiarla en cada fotograma hace saltar al jugador)
			if absf(cap.height - alto_obj) > 0.002:
				cap.height = alto_obj if absf(cap.height - alto_obj) < 0.01 else lerpf(cap.height, alto_obj, minf(1.0, delta * 10.0))
				_shape.position.y = cap.height * 0.5
	# respiración en reposo (más fuerte y rápida si está agotada) e inclinación al girar y al ir de lado
	_t_resp += delta * (2.6 if _exhaust or stamina < stamina_max * 0.3 else 1.4)
	var resp := sin(_t_resp) * (0.014 if _exhaust else 0.005) * (1.0 - clampf(hv / walk_speed, 0.0, 1.0))
	var giro := wrapf(_yaw - _yaw_prev, -PI, PI) / maxf(delta, 0.001)
	_yaw_prev = _yaw
	_roll = lerpf(_roll, clampf(-giro * 0.012 - inp.x * 0.022, -0.06, 0.06), minf(1.0, delta * 6.0))
	if camera:
		camera.fov = lerpf(camera.fov, base_fov + (5.0 if running else 0.0) - (3.0 if crouching else 0.0), minf(1.0, delta * 4.0))
	var sh := Vector3.ZERO
	if _shake > 0.0:
		sh = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake
		_shake = maxf(0.0, _shake - delta * 0.12)
	camera.position = Vector3(cos(_bob * 0.5) * amp * 0.6, absf(sin(_bob)) * amp - amp * 0.5 + resp, 0) + sh
	camera.rotation.z = sin(_bob * 0.5) * (0.012 if running else 0.006) * balanceo + _roll
	if balanceo > 1.0:
		# la cabeza cae un poco con cada pie
		camera.rotation.x = -absf(cos(_bob)) * 0.0035 * balanceo * clampf(moving, 0.0, 1.0) - caida_giro
	if peso > 0.0:
		camera.rotation.x = (camera.rotation.x if balanceo > 1.0 else 0.0) + _mu.x
		camera.rotation.z += _mu.y - _hombro * 0.055 + _lado * 0.0035
		camera.position += Vector3(-_hombro * 0.055 + _lado * 0.008, _mu.z, 0)


func _cuerpo_tick(delta: float, hv: float) -> void:
	var d := minf(delta, 0.05)
	var b := global_transform.basis.inverse()
	var a := b * ((Vector3(velocity.x, 0, velocity.z) - _v_antes) / maxf(d, 0.001))
	_v_antes = Vector3(velocity.x, 0, velocity.z)
	# al caer, lo que llevaba de caída se lo comen las rodillas
	if is_on_floor():
		if _cae < -1.2:
			_muv.z += clampf(_cae * 0.11, -0.9, 0.0)
			_muv.x += clampf(_cae * 0.06, -0.5, 0.0)
		_cae = 0.0
	else:
		_cae = velocity.y
	# arrancar echa la cabeza atrás; frenar, adelante
	var m := Vector3(clampf(-a.z * 0.0024, -0.045, 0.03), clampf(-a.x * 0.0016, -0.02, 0.02), -absf(clampf(a.z, 0.0, 12.0)) * 0.0011) * peso
	var ac := (m - _mu) * 130.0 - _muv * 13.5
	_muv += ac * d
	_mu += _muv * d
	# el hombro: algo sólido a menos de 45 cm a un lado, andando
	_lado = lerpf(_lado, _paso_l * clampf(hv, 0.0, 1.0), minf(1.0, d * 3.5))
	_t_hombro -= d
	_t_roza -= d
	if _t_hombro <= 0.0:
		_t_hombro = 0.09
		_hombro_m = 0.0
		if hv > 0.7 and not crouching and not altura_fija:
			var sp := get_world_3d().direct_space_state
			var o := global_position + Vector3(0, 1.32, 0) + Vector3(velocity.x, 0, velocity.z).normalized() * 0.16
			for l in [-1.0, 1.0]:
				var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + global_transform.basis.x * l * 0.5, 1, [get_rid()]))
				if not r.is_empty():
					_hombro_m += l * clampf((0.5 - o.distance_to(r["position"])) / 0.18, 0.0, 1.0)
	_hombro = lerpf(_hombro, _hombro_m * peso, minf(1.0, d * 6.0))
	if absf(_hombro) > 0.6 and _t_roza <= 0.0:
		_t_roza = 2.5
		roza.emit(signf(_hombro))

## ¿Hay algo encima de la cabeza a menos de 1,8 m (no cabe de pie)?
func _techo_bajo() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.6, 0), global_position + Vector3(0, 1.85, 0), collision_mask)
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
