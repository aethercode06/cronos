class_name GwLecho
extends Node3D
## Un fondo de sonido que envuelve. Las grabaciones de fondo (bosque, viento, lluvia, la casa, el zumbido de la
## tensión) son mono: con un solo reproductor sonaban igual por los dos oídos, «dentro de la cabeza» (medido:
## correlación izquierda/derecha 0,95-1,00). Aquí la misma grabación suena a la vez desde dos puntos, a la izquierda
## y a la derecha de Evan, cada uno por un sitio distinto de la grabación: cada oído oye algo distinto y el sonido
## queda alrededor. Va con la cabeza (gira con la vista), como el aire de un sitio; lo que tiene un sitio
## concreto (una ventana, la chimenea) va aparte, quieto en su sitio.
## Se para solo cuando está en silencio (no gasta).

var volume_db := -60.0: set = _set_volume
var bus := "Master": set = _set_bus
var stream: AudioStream
var pitch_scale := 1.0: set = _set_pitch
var _ps: Array[AudioStreamPlayer3D] = []
var _empezado := false
var _alto := 0.0
var _ancho := 3.0

## Crea un fondo con el sonido `nombre` (de zarek/sonidos). `alto`: los de arriba (lluvia en el tejado) suenan un
## poco por encima.
static func crear(padre: Node, nombre: String, bus_: String, db := -60.0, alto := 0.0) -> GwLecho:
	var l := GwLecho.new()
	l.name = "Lecho_" + nombre
	l._alto = alto
	var st: AudioStream = ZarekSonido.uno(nombre)
	if st is AudioStreamOggVorbis:
		st = st.duplicate()
		(st as AudioStreamOggVorbis).loop = true
	l.stream = st
	for i in 2:
		var a := AudioStreamPlayer3D.new()
		a.name = "Lado%d" % i
		a.stream = st
		# sin caída con la distancia y sin el filtro de lejanía: el volumen es el que se pide
		a.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		a.max_distance = 0.0
		a.attenuation_filter_db = 0.0
		a.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		# con la fuerza normal (1) cada punto se oye solo 6 dB más por su lado: los dos oídos casi iguales (medido:
		# correlación 0,8); con 1,7, unos 16 dB (correlación ~0,3: alrededor, como de verdad). Ojo: en Godot 4.7 pasar
		# de 2 no separa más, vuelve a juntar (medido con tests/gw_panoramica.tscn: 2,6 da 10 dB y 4, cero)
		a.panning_strength = 1.7
		a.max_db = 6.0
		a.set_meta("seco", true)     # no pasa por el eco de sala (ya es el sonido del sitio)
		a.set_meta("lecho", true)    # ni por el oído (muros)
		l.add_child(a)
		l._ps.append(a)
	l.bus = bus_
	l.volume_db = db
	padre.add_child(l)
	return l

## Un sonido 3D reparte su energía entre los dos oídos (centrado, 3 dB menos por cada lado que uno normal); con
## los dos puntos, uno por lado, la energía total es la misma que la del reproductor de antes: no hace falta subirlo.
const COMPENSA := 0.0

func _set_volume(v: float) -> void:
	volume_db = v
	for a in _ps:
		a.volume_db = v + COMPENSA
	# en silencio no se decodifica (en el teléfono son muchos fondos)
	if _empezado:
		var pausa := v <= -59.0
		for a in _ps:
			if a.stream_paused != pausa:
				a.stream_paused = pausa

func _set_bus(b: String) -> void:
	bus = b
	for a in _ps:
		a.bus = b

func _set_pitch(p: float) -> void:
	pitch_scale = p
	for a in _ps:
		a.pitch_scale = p

## Empieza a sonar: los dos lados, cada uno por la mitad contraria de la grabación (así nunca coinciden).
func play(desde := -1.0) -> void:
	if stream == null:
		return
	var largo := maxf(0.5, stream.get_length() - 0.2)
	var t0 := desde if desde >= 0.0 else randf() * largo
	for i in _ps.size():
		var a := _ps[i]
		a.play(fmod(t0 + largo * float(i) / float(_ps.size()), largo))
		a.stream_paused = volume_db <= -59.0
	_empezado = true
	_seguir()

func stop() -> void:
	for a in _ps:
		a.stop()
	_empezado = false

var playing: bool:
	get:
		return _empezado

func _process(_delta: float) -> void:
	if _empezado:
		_seguir()

## Los dos puntos, a los lados de la cabeza (solo el giro a izquierda/derecha: mirar arriba no los mueve).
func _seguir() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var cam := vp.get_camera_3d()
	if cam == null:
		return
	var o := cam.global_position
	var dcha := cam.global_basis.x
	dcha.y = 0.0
	if dcha.length_squared() < 0.0001:
		dcha = Vector3.RIGHT
	dcha = dcha.normalized()
	_ps[0].global_position = o - dcha * _ancho + Vector3(0, _alto, 0)
	_ps[1].global_position = o + dcha * _ancho + Vector3(0, _alto, 0)
