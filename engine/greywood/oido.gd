class_name GwOido
extends Node
## El oído de Evan. Todo lo que suena en un punto de la casa (Damian, la madre, los pasos de arriba, un reloj, una
## gotera, la radio, una ventana con lluvia…) se oye según lo que hay entre medias:
## - tras un muro, una puerta cerrada o el suelo de otra planta: más bajo y sin agudos, como de verdad (dos muros,
##   casi solo el retumbe); al abrir la puerta vuelve poco a poco;
## - a la espalda: un poco más sordo que delante (lo que hace la cabeza), así se sabe si viene de delante o de detrás;
## - y un poco más a un lado o al otro que antes.
## Los rayos solo ven una capa propia (muros, suelos, el terreno y las hojas de las puertas): los muebles, los
## árboles y las barandillas no tapan el sonido. Lo de fuera (bus GwFuera) ya va apagado por el filtro de la zona.
## GW_SIN=oido lo quita.

const CAPA := 1 << 17
const ALCANCE := 42.0
const POR_FOTOGRAMA := 10      # fuentes con rayos por fotograma (el resto, en los siguientes)

var juego: Node
var _lista: Array = []
var _i := 0
var _t := 0.0

func construir(j: Node) -> void:
	juego = j
	juego.get_tree().node_added.connect(_nuevo)
	for n in juego.find_children("*", "AudioStreamPlayer3D", true, false):
		_nuevo(n)

func _exit_tree() -> void:
	if juego and juego.get_tree() and juego.get_tree().node_added.is_connected(_nuevo):
		juego.get_tree().node_added.disconnect(_nuevo)

func _nuevo(n: Node) -> void:
	if n is AudioStreamPlayer3D and not n.has_meta("lecho") and not n.has_meta("sin_oido"):
		# más a un lado o al otro: con 1 solo había 6 dB entre un oído y otro para algo justo al lado; con 1,6, unos
		# 14 dB al lado, 7 a 45° y 4 a 30° (como con la cabeza de verdad). Más de 2 vuelve a juntar (Godot 4.7).
		(n as AudioStreamPlayer3D).panning_strength = 1.6
		_lista.append(n)
		# un golpe corto se oye sobre todo al empezar: se mira ya (cuando ya tiene su sitio), no en su turno
		_primera.call_deferred(n)

func _primera(n) -> void:
	if not is_instance_valid(n) or not (n as Node).is_inside_tree() or juego == null or juego.player == null:
		return
	var a := n as AudioStreamPlayer3D
	if a.bus == GwAmbiente.BUS_FUERA:
		return
	var cam: Camera3D = juego.player.camera
	_oir(a, cam.global_position, cam.global_basis.inverse(), juego.get_world_3d().direct_space_state)

## Lo llama greywood cada fotograma.
func tick(delta: float) -> void:
	_t += delta
	var pl = juego.player
	if pl == null or _lista.is_empty():
		return
	var cam: Camera3D = pl.camera
	var o := cam.global_position
	var inv := cam.global_basis.inverse()
	var w: PhysicsDirectSpaceState3D = juego.get_world_3d().direct_space_state
	var hechos := 0
	var vistos := 0
	while hechos < POR_FOTOGRAMA and vistos < 80 and not _lista.is_empty():
		vistos += 1
		if _i >= _lista.size():
			_i = 0
		var n = _lista[_i]
		if not is_instance_valid(n):
			_lista.remove_at(_i)
			continue
		_i += 1
		var a := n as AudioStreamPlayer3D
		if not a.playing or a.bus == GwAmbiente.BUS_FUERA:
			continue
		if a.global_position.distance_to(o) > ALCANCE:
			continue
		hechos += 1
		_oir(a, o, inv, w)

## Cuántos muros hay entre los ojos de Evan y el sonido (0, 1 o 2): un rayo; si choca, otro desde el otro lado.
## Lo que toca justo donde está el sonido (la puerta que cruje, el suelo donde cae algo) no cuenta.
func muros_entre(o: Vector3, p: Vector3, w: PhysicsDirectSpaceState3D) -> int:
	if o.distance_to(p) < 0.4:
		return 0
	var q := PhysicsRayQueryParameters3D.create(o, p, CAPA)
	q.hit_back_faces = false
	var h := w.intersect_ray(q)
	if h.is_empty() or (h.position as Vector3).distance_to(p) < 0.3:
		return 0
	var dir := (p - o).normalized()
	var q2 := PhysicsRayQueryParameters3D.create((h.position as Vector3) + dir * 0.06, p, CAPA)
	q2.hit_back_faces = false
	var h2 := w.intersect_ray(q2)
	if h2.is_empty() or (h2.position as Vector3).distance_to(p) < 0.3:
		return 1
	return 2

func _oir(a: AudioStreamPlayer3D, o: Vector3, inv: Basis, w: PhysicsDirectSpaceState3D) -> void:
	var p := a.global_position
	var d := o.distance_to(p)
	if not a.has_meta("oido_base"):
		a.set_meta("oido_base", PackedFloat32Array([a.unit_size, a.attenuation_filter_cutoff_hz, a.max_db]))
		# el ángulo de emisión no se usa como tal: con 0,1° siempre se está «fuera» y su atenuación sirve para
		# quitar agudos a mano (no depende de la distancia como el filtro de lejanía)
		a.emission_angle_enabled = true
		a.emission_angle_degrees = 0.1
		a.emission_angle_filter_attenuation_db = 0.0
		a.set_meta("oido_t", _t)
	var dt := clampf(_t - float(a.get_meta("oido_t", _t)), 0.0, 0.5)
	a.set_meta("oido_t", _t)
	var muros := muros_entre(o, p, w)
	var occ: float = a.get_meta("oido_occ", -1.0)
	occ = float(muros) if occ < 0.0 else move_toward(occ, float(muros), dt * 3.5)
	a.set_meta("oido_occ", occ)
	var detras := 0.0
	var hor := 1.0
	if d > 0.3:
		var loc := inv * (p - o)
		detras = clampf(loc.z / d, 0.0, 1.0)
		hor = Vector2(loc.x, loc.z).length() / d
	# Godot coloca a izquierda/derecha sin mirar la altura (algo casi encima, con un palmo a un lado, sonaba solo por
	# un oído): cuanto más arriba o abajo, menos a un lado
	a.panning_strength = 1.6 * pow(hor, 0.8)
	var base: PackedFloat32Array = a.get_meta("oido_base")
	var o1 := minf(occ, 1.0)
	var o2 := clampf(occ - 1.0, 0.0, 1.0)
	var corte := lerpf(base[1], 2800.0, detras * 0.85)
	corte = lerpf(corte, 650.0, o1)
	corte = lerpf(corte, 380.0, o2)
	a.attenuation_filter_cutoff_hz = corte
	a.emission_angle_filter_attenuation_db = clampf(-4.5 * detras * (1.0 - o1) - 20.0 * o1 - 9.0 * o2, -60.0, 0.0)
	# más bajo tras un muro: la unidad de distancia encoge (con el modelo inverso, −6 dB por muro y −5 el segundo)
	var baja := 6.0 * o1 + 5.0 * o2
	var k := 1.0
	match a.attenuation_model:
		AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE:
			k = pow(10.0, -baja / 20.0)
		AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE:
			k = pow(10.0, -baja / 40.0)
		AudioStreamPlayer3D.ATTENUATION_LOGARITHMIC:
			k = exp(-baja / 20.0)
	a.unit_size = maxf(0.05, base[0] * k)
	a.max_db = minf(base[2], 3.0 - baja)
