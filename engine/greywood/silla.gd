extends Node3D
class_name GwSilla
## La silla vacía. En la mesa de los Greywood hay una silla a la que Damian sirve la cena y en la que no se sienta nadie.
## Donde está la silla, está ella: cuando la presencia de la casa se queda en una sala, la silla aparece allí, mirándote,
## siempre en un sitio que no estabas viendo. Si dejas de mirarla un momento, vuelve al comedor. En una foto
## (foto.gd) se ve quién la ocupa.

const MODELO := "res://zarek/muebles/dining_chair_02.glb"
const MESA := Vector3(10.9321, 0.7983, 5.5)

var juego: Node3D
var partida: GwPartida
var n: Node3D
var _casa: Transform3D
var _choque: CollisionShape3D
var _mirada := 0.0
var _sin_mirar := 0.0
var _vista := false
var fija := false            # la noche de Tomás la mueve a mano
var veces := 0
var _t := 0.0
var _rng := RandomNumberGenerator.new()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	if not GwPartida.VIEJA:
		return
	_rng.randomize()
	# la de la cabecera de la mesa, la de verdad
	var md := 0.6
	for par in juego.interior.piezas_nodos:
		var q: Node3D = par[0]
		if is_instance_valid(q) and String(par[1]["m"]).ends_with("dining_chair_02") and q.global_position.distance_to(MESA) < md:
			md = q.global_position.distance_to(MESA)
			n = q
	if n == null:
		n = (load(MODELO) as PackedScene).instantiate()
		add_child(n)
		n.global_position = MESA
		n.rotation.y = -PI / 2
	_casa = n.global_transform
	for c in juego.find_children("*", "CollisionShape3D", true, false):
		var cs := c as CollisionShape3D
		if cs.shape is BoxShape3D and cs.global_position.distance_to(MESA + Vector3(0, 0.45, 0)) < 0.42 and (cs.shape as BoxShape3D).size.x < 1.0 and (cs.shape as BoxShape3D).size.z < 1.0:
			_choque = cs
			break

func fuera() -> bool:
	return n != null and n.global_position.distance_to(_casa.origin) > 0.8

func sitio() -> Vector3:
	return n.global_position

## Justo detrás de la silla (de pie, con las manos en el respaldo).
func detras() -> Vector3:
	return n.global_position - n.global_transform.basis.z.normalized() * 0.42

func se_ve(p: Vector3) -> bool:
	var cam: Camera3D = juego.player.camera
	if not cam.is_position_in_frustum(p + Vector3(0, 0.5, 0)) and not cam.is_position_in_frustum(p + Vector3(0, 1.0, 0)):
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p + Vector3(0, 0.75, 0), GwOido.CAPA)
	return juego.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func poner(p: Vector3, mira: Vector3) -> void:
	n.global_position = p
	n.global_rotation = Vector3(0, atan2(mira.x - p.x, mira.z - p.z), 0)
	if _choque:
		_choque.disabled = fuera()
	_mirada = 0.0
	_sin_mirar = 0.0
	_vista = false
	_t = 0.0
	veces += 1

func volver() -> void:
	n.global_transform = _casa
	if _choque:
		_choque.disabled = false

## Un hueco en el suelo a 3-7 m, que no se vea, con sitio para una silla.
func hueco(dmin := 3.0, dmax := 7.0) -> Vector3:
	var pj: Vector3 = juego.player.global_position
	var sp := juego.get_world_3d().direct_space_state
	for i in 24:
		var a := _rng.randf() * TAU
		var p := pj + Vector3(sin(a), 0, cos(a)) * _rng.randf_range(dmin, dmax)
		var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.9, 0), p - Vector3(0, 0.5, 0), 1))
		if r.is_empty() or absf(float(r["position"].y) - pj.y) > 0.15 or GwEscaleras.reservado(r["position"]):
			continue
		p = r["position"]
		if se_ve(p):
			continue
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.6, 0.9, 0.6)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = bx
		q.transform = Transform3D(Basis(), p + Vector3(0, 0.55, 0))
		q.collision_mask = 1 | 8
		if not sp.intersect_shape(q, 1).is_empty():
			continue
		return p
	return Vector3.INF

func tick(delta: float) -> void:
	if n == null or not is_instance_valid(n):
		return
	_t += delta
	var ve: bool = se_ve(n.global_position) and juego.player.global_position.distance_to(n.global_position) < 14.0
	if fuera():
		if ve:
			_sin_mirar = 0.0
			_mirada += delta
			if not _vista and _mirada > 0.25:
				_vista = true
				if juego.evan:
					juego.evan.asustar(0.5)
				partida.consejo("silla", "La silla vacía del comedor. Donde está, está ella. No te quedes a oscuras con ella.")
		elif _vista:
			_sin_mirar += delta
		if fija:
			return
		# la has visto y has dejado de mirar: ya no está. Si no la has visto, al irse ella vuelve sola
		var en: GwEntidad = juego.entidad
		if (_vista and _sin_mirar > 2.5) or (not ve and _t > 40.0) or (not ve and en and en.estado == GwEntidad.E.LEJOS and _t > 12.0):
			volver()
		return
	if fija:
		return
	var en2: GwEntidad = juego.entidad
	if en2 and en2.estado == GwEntidad.E.AQUI and _t > 150.0 and not ve and juego._dentro and not GwLugares.es(juego.lbl_sala.text.get_slice(" · ", 0)):
		var p := hueco()
		if p != Vector3.INF:
			poner(p, juego.player.global_position)
