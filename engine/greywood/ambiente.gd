class_name GwAmbiente
extends Node
## El sonido de Greywood como en una casa de verdad (grabaciones reales, zarek/sonidos/gw_*.ogg):
## - fondos que envuelven (GwLecho): cada fondo mono suena desde dos puntos a los lados de Evan, por sitios
##   distintos de la grabación (antes sonaban igual por los dos oídos, «dentro de la cabeza»);
## - eco de sala: el tamaño del sitio se mide con rayos cada medio segundo; las paredes devuelven el sonido a los
##   pocos milisegundos (una reflexión por cada lado) y luego la reverberación (cuarto pequeño seco, vestíbulo amplio,
##   sótano y cámaras de piedra con mucho eco y un rebote entre paredes, fuera casi nada);
## - lo de fuera (bosque, viento, lluvia, truenos) va por un bus con filtro: dentro se oye apagado, a través
##   de los muros, y en el sótano casi nada;
## - sonidos con sitio: la lluvia y las gotas en las ventanas más cercanas, el viento que se cuela por algunas, el fuego
##   y el tiro de la chimenea del salón, las calderas, la tetera de la cocina;
## - cosas que se mueven alrededor: ráfagas que cruzan de un lado a otro con las hojas detrás (al ritmo de los árboles)
##   y, dentro, las ventanas que golpean una tras otra; cuervos que pasan por encima; ratones que corren por dentro de
##   las paredes; algo que se arrastra en la planta de arriba; ramas que caen en el tejado; moscas que dan vueltas
##   alrededor de la cabeza en los sitios de Damian;
## - truenos que llegan desde un lado del cielo y ruedan hacia el otro;
## - un zumbido grave que sube cuando Damian está cerca o la madre aparece.
## GW_SIN=ambiente lo quita.

const BUS_FUERA := "GwFuera"
const BUS_SALA := "GwSala"
const D := "res://greywood/"

var juego: Node3D
var _lp: AudioEffectLowPassFilter
var _lp_sala: AudioEffectLowPassFilter
var _rev: AudioEffectReverb
var _bucles := {}          # nombre → grabación en bucle (para las ventanas, sin duplicarla cada vez)
var _er: AudioEffectDelay
var _capas := {}          # nombre → GwLecho (o AudioStreamPlayer si la grabación ya es estéreo)
var _obj := {}            # nombre → volumen objetivo (dB)
var _t_medir := 0.0
var _t_fuera := 4.0
var _t_dentro := 3.0
var _t_perro := 60.0
var _t_trueno := 25.0
var _t_er := 0.0
var _t_racha := 6.0
var _racha_antes := 0.0
var _t_cuervos := 40.0
var _t_paredes := 30.0
var _t_arriba := 45.0
var _t_tejado := 12.0
var _t_mosca := 6.0
var _t_vent := 0.0
var _t_fuentes := 0.0
var _rng := RandomNumberGenerator.new()
var _tam := 0.0           # tamaño medio del sitio (m)
var _techo := 3.0
var zona := "fuera"
var tension := 0.0        # 0..1 (lo sube Damian cerca o la madre)
var _ventanas: Array = []     # de ventanas.json
var _v_huecos: Array = []     # [{a: AudioStreamPlayer3D, v: índice de ventana o -1, db: volumen de su sonido}]
var _fuentes: Array = []      # [{a, d (alcance)}]
var _mosca: AudioStreamPlayer3D = null
var _mosca_t := 0.0
var _mosca_fase := 0.0
var _mosca_giro := 2.0

const CAPAS := {
	# nombre: [sonido, bus]
	"bosque": ["gw_bosque", BUS_FUERA],
	"aullido": ["gw_aullido", BUS_FUERA],
	"hojas": ["gw_hojas", BUS_FUERA],
	"goteo_alero": ["gw_goteo_alero", BUS_FUERA],
	"tono_casa": ["gw_tono_casa", "Master"],
	"viento_casa": ["gw_viento_casa", "Master"],
	"viento_ventana": ["gw_viento_ventana", "Master"],
	"lluvia_tejado": ["gw_lluvia_tejado", "Master"],
	"crujidos_viento": ["gw_crujidos_viento", "Master"],
	"hueco": ["gw_hueco", "Master"],
	"sotano": ["amb_sotano", "Master"],
	"tunel": ["amb_tunel", "Master"],
	"dron": ["gw_dron", "Master"],
}
## Estas grabaciones ya son estéreo de verdad: suenan tal cual (amb_sotano y amb_tunel son estéreo pero casi iguales
## por los dos lados, correlación 0,94 y 0,88: van alrededor como las mono).
const ESTEREO: Array[String] = []
## Los de arriba (la lluvia en el tejado, el viento en las vigas) suenan un poco por encima.
const ALTO := {"lluvia_tejado": 1.8, "crujidos_viento": 1.2}

# volumen de cada capa por zona (lo que no sale, en silencio)
const MEZCLA := {
	"fuera": {"bosque": 0.0, "aullido": -10.0, "hojas": -6.0, "dron": -31.0},
	"porche": {"bosque": -3.0, "aullido": -12.0, "hojas": -11.0, "goteo_alero": -5.0, "dron": -29.0},
	"baja": {"bosque": -6.0, "aullido": -11.0, "tono_casa": -6.0, "viento_casa": -10.0, "viento_ventana": -21.0, "dron": -27.0},
	"alta": {"bosque": -8.0, "aullido": -10.0, "tono_casa": -7.0, "viento_casa": -9.0, "lluvia_tejado": -12.0, "viento_ventana": -20.0, "dron": -27.0},
	"atico": {"bosque": -9.0, "aullido": -8.0, "tono_casa": -9.0, "lluvia_tejado": -5.0, "crujidos_viento": -6.0, "dron": -25.0},
	"sotano": {"bosque": -21.0, "aullido": -19.0, "hueco": -12.0, "sotano": -6.0, "dron": -23.0},
	"camaras": {"hueco": -7.0, "tunel": -6.0, "dron": -17.0},
}

# filtro de lo de fuera (Hz) y reverberación (tamaño, amortiguación, mezcla) por zona
const FILTRO := {"fuera": 20000.0, "porche": 9000.0, "baja": 900.0, "alta": 1000.0, "atico": 1400.0, "sotano": 320.0, "camaras": 200.0}

## Las salas con moscas (carne, sangre, encierro).
const SALAS_MOSCA := ["Taller de Damian", "Zona de contención", "Cámara de las ofrendas", "Despensa", "Habitación cerrada"]
## Las salas con papeles que se mueven con la corriente de una ventana.
const SALAS_PAPELES := ["Biblioteca", "Oficina del padre", "Archivo"]

func construir(j: Node3D) -> void:
	juego = j
	_rng.randomize()
	_buses()
	for c in CAPAS:
		var nombre: String = CAPAS[c][0]
		if nombre in ESTEREO:
			var a := AudioStreamPlayer.new()
			a.name = "Capa_" + c
			var st: AudioStream = ZarekSonido.uno(nombre)
			if st is AudioStreamOggVorbis:
				st = st.duplicate()
				(st as AudioStreamOggVorbis).loop = true
			a.stream = st
			a.bus = CAPAS[c][1]
			a.volume_db = -60.0
			add_child(a)
			_capas[c] = a
		else:
			_capas[c] = GwLecho.crear(self, nombre, CAPAS[c][1], -60.0, float(ALTO.get(c, 0.0)))
		_obj[c] = -60.0
	# todo lo que suena en un punto de la casa pasa por la sala (con su eco)
	juego.get_tree().node_added.connect(_nuevo)
	for n in juego.find_children("*", "AudioStreamPlayer3D", true, false):
		_nuevo(n)
	_preparar_ventanas()
	_preparar_fuentes()

func empezar() -> void:
	for c in _capas:
		var a = _capas[c]
		if a is GwLecho:
			(a as GwLecho).play()
		else:
			var p := a as AudioStreamPlayer
			p.play(_rng.randf() * maxf(0.1, p.stream.get_length() - 1.0) if p.stream else 0.0)

func _buses() -> void:
	for nombre in [BUS_FUERA, BUS_SALA]:
		if AudioServer.get_bus_index(nombre) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, nombre)
			AudioServer.set_bus_send(i, "Master")
	var bf := AudioServer.get_bus_index(BUS_FUERA)
	while AudioServer.get_bus_effect_count(bf) > 0:
		AudioServer.remove_bus_effect(bf, 0)
	_lp = AudioEffectLowPassFilter.new()
	_lp.cutoff_hz = 20000.0
	_lp.resonance = 0.5
	AudioServer.add_bus_effect(bf, _lp)
	var bs := AudioServer.get_bus_index(BUS_SALA)
	while AudioServer.get_bus_effect_count(bs) > 0:
		AudioServer.remove_bus_effect(bs, 0)
	# escondido en un armario, lo de la casa llega amortiguado (este filtro solo baja al esconderse)
	_lp_sala = AudioEffectLowPassFilter.new()
	_lp_sala.cutoff_hz = 20000.0
	_lp_sala.resonance = 0.5
	AudioServer.add_bus_effect(bs, _lp_sala)
	# primeras reflexiones: dos rebotes, uno por cada lado (lo que hace que se note la sala alrededor)
	_er = AudioEffectDelay.new()
	_er.dry = 1.0
	_er.tap1_active = true
	_er.tap1_delay_ms = 11.0
	_er.tap1_level_db = -60.0
	_er.tap1_pan = -0.75
	_er.tap2_active = true
	_er.tap2_delay_ms = 17.0
	_er.tap2_level_db = -60.0
	_er.tap2_pan = 0.75
	_er.feedback_active = false
	_er.feedback_delay_ms = 40.0
	_er.feedback_level_db = -16.0
	_er.feedback_lowpass = 2600.0
	AudioServer.add_bus_effect(bs, _er)
	_rev = AudioEffectReverb.new()
	_rev.room_size = 0.3
	_rev.damping = 0.5
	_rev.wet = 0.1
	_rev.dry = 1.0
	_rev.hipass = 0.2
	_rev.predelay_msec = 25.0
	_rev.spread = 1.0
	AudioServer.add_bus_effect(bs, _rev)

func _exit_tree() -> void:
	# fuera de Greywood los buses no hacen falta (Zarek no los usa)
	for nombre in [BUS_SALA, BUS_FUERA]:
		var i := AudioServer.get_bus_index(nombre)
		if i > 0:
			AudioServer.remove_bus(i)

func _nuevo(n: Node) -> void:
	if n is AudioStreamPlayer3D and (n as AudioStreamPlayer3D).bus == "Master" and not n.has_meta("seco"):
		(n as AudioStreamPlayer3D).bus = BUS_SALA

## La zona donde está Evan, por la altura y si está dentro.
func _zona(p: Vector3, dentro: bool, sala: String) -> String:
	if p.y < -5.0:
		return "camaras"
	if p.y < -0.5:
		return "sotano"
	if not dentro:
		return "fuera"
	if sala.begins_with("Porche"):
		return "porche"
	if p.y > 7.0:
		return "atico"
	if p.y > 3.5:
		return "alta"
	return "baja"

## La casa se calla: se van la lluvia, el viento, la madera y hasta el tictac. Vuelve despacio.
var _callado := 0.0
var _k_callado := 0.0
func callar(t: float) -> void:
	_callado = maxf(_callado, t)
func calla() -> bool:
	return _callado > 0.0

func _callar_tick(delta: float) -> void:
	_callado = maxf(0.0, _callado - delta)
	_k_callado = move_toward(_k_callado, 1.0 if _callado > 0.0 else 0.0, delta * (1.1 if _callado > 0.0 else 0.25))
	for b in [BUS_FUERA, BUS_SALA]:
		var i := AudioServer.get_bus_index(b)
		if i < 0:
			continue
		if not _bus_db.has(b):
			_bus_db[b] = AudioServer.get_bus_volume_db(i)
		# lo de fuera desaparece; lo de dentro (pasos, puertas, lo que se te acerca) se queda
		AudioServer.set_bus_volume_db(i, float(_bus_db[b]) - (48.0 if b == BUS_FUERA else 0.0) * _k_callado)
var _bus_db := {}

func tick(delta: float) -> void:
	var pl = juego.player
	if pl == null:
		return
	_callar_tick(delta)
	var cam: Camera3D = pl.camera
	var p: Vector3 = cam.global_position
	var sala := String(juego.lbl_sala.text).get_slice(" · ", 0) if juego.lbl_sala else ""
	zona = _zona(p, juego._dentro, sala)
	# tensión: Damian cerca o persiguiendo, la madre a la vista
	var obj_t := 0.0
	var dm = juego.damian
	if dm and dm.visible:
		var d: float = dm.global_position.distance_to(p)
		obj_t = clampf((18.0 - d) / 14.0, 0.0, 1.0)
		if int(dm.estado) == GwDamian.S.PERSIGUE:
			obj_t = 1.0
		elif int(dm.estado) == GwDamian.S.DORMIDO:
			obj_t = 0.0
	var md = juego.madre
	if md and md.activa:
		obj_t = maxf(obj_t, 0.9)
	if juego.entidad:
		obj_t = maxf(obj_t, juego.entidad.cerca * 0.75)
	tension = move_toward(tension, obj_t, delta * (0.6 if obj_t > tension else 0.15))
	# capas
	var mezcla: Dictionary = MEZCLA[zona]
	for c in _capas:
		var v: float = mezcla.get(c, -60.0)
		if c == "dron":
			v = lerpf(v, -12.0, tension)
		if _k_callado > 0.0:
			v = lerpf(v, -60.0, _k_callado)
		if c == "aullido":
			# rachas: el aullido sube y baja despacio
			var t := Time.get_ticks_msec() / 1000.0
			v += 5.0 * sin(t * 0.21) + 3.0 * sin(t * 0.53 + 1.3)
		_obj[c] = v
		var a = _capas[c]
		a.volume_db = move_toward(a.volume_db, v, delta * (14.0 if v > a.volume_db else 9.0))
	# lo de fuera, apagado por los muros; escondido en un armario, también lo de la casa (y tu respiración se oye más)
	var hist = juego.get("historia")
	var escondido: bool = hist != null and not hist.escondido.is_empty()
	var corte: float = FILTRO[zona]
	if escondido:
		corte = minf(corte, 700.0)
	_lp.cutoff_hz = lerpf(_lp.cutoff_hz, corte, minf(1.0, delta * 2.5))
	_lp_sala.cutoff_hz = lerpf(_lp_sala.cutoff_hz, 1500.0 if escondido else 20000.0, minf(1.0, delta * 4.0))
	# eco de sala: medir el sitio
	_t_medir -= delta
	if _t_medir <= 0.0:
		_t_medir = 0.5
		_medir(p)
	_reverb(delta)
	# sonidos con sitio (ventanas, chimenea, calderas, tetera)
	_t_vent -= delta
	if _t_vent <= 0.0:
		_t_vent = 0.5
		_ventanas_tick(p)
	_ventanas_volumen(delta)
	_t_fuentes -= delta
	if _t_fuentes <= 0.0:
		_t_fuentes = 0.6
		_fuentes_tick(p)
	# sonidos sueltos y lo que se mueve alrededor
	if _callado <= 0.0:
		_sueltos(delta, p, cam)
		_moviles(delta, p, cam, sala)

func _medir(p: Vector3) -> void:
	var w: PhysicsDirectSpaceState3D = juego.get_world_3d().direct_space_state
	var suma := 0.0
	var n := 0
	for i in 8:
		var a := TAU * float(i) / 8.0
		var dir := Vector3(sin(a), 0, cos(a))
		var q := PhysicsRayQueryParameters3D.create(p, p + dir * 25.0, 1)
		var h := w.intersect_ray(q)
		suma += 25.0 if h.is_empty() else p.distance_to(h["position"])
		n += 1
	_tam = suma / float(n)
	var qu := PhysicsRayQueryParameters3D.create(p, p + Vector3.UP * 20.0, 1)
	var hu := w.intersect_ray(qu)
	_techo = 20.0 if hu.is_empty() else p.distance_to(hu["position"])

func _reverb(delta: float) -> void:
	var piedra := zona in ["sotano", "camaras"]
	var fuera := zona == "fuera"
	var size := clampf(_tam / 9.0, 0.12, 0.9)
	var wet := 0.03 if fuera else (0.1 + 0.16 * size)
	var damp := 0.6
	if piedra:
		wet += 0.12
		damp = 0.2
		size = clampf(size + 0.2, 0.3, 0.95)
	elif zona == "atico":
		damp = 0.75
	var k := minf(1.0, delta * 1.5)
	_rev.room_size = lerpf(_rev.room_size, size, k)
	_rev.wet = lerpf(_rev.wet, wet, k)
	_rev.damping = lerpf(_rev.damping, damp, k)
	_rev.predelay_msec = lerpf(_rev.predelay_msec, 10.0 + size * 60.0, k)
	# primeras reflexiones: más fuertes en un cuarto pequeño, más débiles en uno grande, casi nada fuera
	var er_db := -60.0 if fuera else lerpf(-9.0, -16.0, clampf((_tam - 1.5) / 6.0, 0.0, 1.0))
	if piedra:
		er_db += 2.5
	elif zona == "porche":
		er_db -= 6.0
	_er.tap1_level_db = lerpf(_er.tap1_level_db, er_db, k)
	_er.tap2_level_db = lerpf(_er.tap2_level_db, er_db - 2.5, k)
	# los retardos (ida y vuelta hasta las paredes) solo cambian de vez en cuando: moverlos poco a poco desafina
	_t_er -= delta
	var t1 := clampf(_tam * 2.0 / 0.343 * 0.5, 5.0, 38.0)
	if _t_er <= 0.0 and absf(t1 - _er.tap1_delay_ms) > _er.tap1_delay_ms * 0.25:
		_t_er = 2.5
		_er.tap1_delay_ms = t1
		_er.tap2_delay_ms = t1 * 1.47 + 3.0
		_er.feedback_delay_ms = t1 * 2.3 + 6.0
	# en la piedra, el sonido rebota entre las paredes un rato
	if _er.feedback_active != piedra:
		_er.feedback_active = piedra

## Un sonido en un punto (pasa por el bus que toque).
func en(nombre: String, pos: Vector3, db: float, alcance: float, bus := BUS_SALA, tono := 1.0) -> AudioStreamPlayer3D:
	if not ZarekSonido.hay(nombre):
		return null
	var a := AudioStreamPlayer3D.new()
	a.stream = ZarekSonido.uno(nombre)
	a.volume_db = db
	a.max_distance = alcance
	a.unit_size = 4.0
	a.pitch_scale = tono
	a.bus = bus
	a.set_meta("seco", true)
	juego.add_child(a)
	a.global_position = pos
	a.play()
	a.finished.connect(a.queue_free)
	return a

## Un sonido que se mueve: sigue la función `camino(k)` (k de 0 a 1) durante `dur` segundos y se borra al acabar.
## `desde`: segundo de la grabación por el que empieza (los bucles largos se oyen a trozos).
func movil(nombre: String, camino: Callable, dur: float, db: float, bus: String, tono := 1.0, desde := 0.0, sin_caida := true) -> AudioStreamPlayer3D:
	if not ZarekSonido.hay(nombre):
		return null
	var a := AudioStreamPlayer3D.new()
	a.stream = ZarekSonido.uno(nombre)
	a.volume_db = db
	a.pitch_scale = tono
	a.bus = bus
	a.panning_strength = 1.7
	a.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	if sin_caida:
		# lejos pero claro (una ráfaga a diez metros): el volumen es el que se pide
		a.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		a.attenuation_filter_db = 0.0
		a.max_distance = 0.0
		a.set_meta("lecho", true)
	else:
		a.unit_size = 2.5
		a.max_distance = 30.0
	a.set_meta("seco", true)
	juego.add_child(a)
	a.global_position = camino.call(0.0)
	a.play(desde)
	var w: WeakRef = weakref(a)
	var tw := a.create_tween()
	tw.tween_method(func(k: float):
		var s = w.get_ref()
		if s:
			(s as Node3D).global_position = camino.call(k), 0.0, 1.0, dur)
	tw.tween_callback(func():
		var s = w.get_ref()
		if s:
			(s as Node).queue_free())
	return a

## Un trueno que llega desde un lado del cielo y rueda hacia el otro: dos copias, la segunda desde otra dirección
## y un poco después (fuera suena abierto; dentro, apagado por los muros como todo lo de fuera).
var _t_truena := -9.0
## ¿Está sonando un trueno de los fuertes? Tapa casi cualquier ruido (el ¡CLAC! de la cizalla).
func truena() -> bool:
	return Time.get_ticks_msec() / 1000.0 - _t_truena < 3.2
func trueno(nombre: String, db: float) -> void:
	if db > -10.0:
		_t_truena = Time.get_ticks_msec() / 1000.0
	if not ZarekSonido.hay(nombre) or juego.player == null:
		return
	var p: Vector3 = juego.player.camera.global_position
	var st: AudioStream = ZarekSonido.uno(nombre)
	var ang := _rng.randf() * TAU
	var lado := 1.0 if _rng.randf() < 0.5 else -1.0
	for k in 2:
		var a := AudioStreamPlayer3D.new()
		a.stream = st
		a.bus = BUS_FUERA
		a.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		a.attenuation_filter_db = 0.0
		a.max_distance = 0.0
		a.panning_strength = 1.3
		a.max_db = 6.0
		# +2,5 dB: lo que pierde un sonido 3D frente a uno normal (el trueno de antes iba sin sitio)
		a.volume_db = db + 2.5 - (0.0 if k == 0 else 4.5)
		a.pitch_scale = 1.0 if k == 0 else 0.94
		a.set_meta("seco", true)
		a.set_meta("lecho", true)
		juego.add_child(a)
		var aa := ang + (0.0 if k == 0 else lado * _rng.randf_range(1.8, 2.6))
		a.global_position = p + Vector3(sin(aa), 0.3, cos(aa)) * 40.0
		a.finished.connect(a.queue_free)
		if k == 0:
			a.play()
		else:
			var w: WeakRef = weakref(a)
			get_tree().create_timer(_rng.randf_range(0.12, 0.3)).timeout.connect(func():
				var s = w.get_ref()
				if s:
					(s as AudioStreamPlayer3D).play())

func _alrededor(p: Vector3, cam: Camera3D, dmin: float, dmax: float, detras := 0.4) -> Vector3:
	var ang := _rng.randf() * TAU
	if _rng.randf() < detras:
		# mejor a la espalda o de lado: lo que no ves asusta más
		var f := -cam.global_transform.basis.z
		ang = atan2(-f.x, -f.z) + _rng.randf_range(-1.2, 1.2)
	var d := _rng.randf_range(dmin, dmax)
	return p + Vector3(sin(ang), 0, cos(ang)) * d

## El ángulo (en el suelo) que queda justo a la espalda de Evan (con la misma cuenta que _alrededor).
func _atras(cam: Camera3D) -> float:
	var f := -cam.global_transform.basis.z
	return atan2(-f.x, -f.z)

func _sueltos(delta: float, p: Vector3, cam: Camera3D) -> void:
	var fuera := zona in ["fuera", "porche"]
	var bajo := zona in ["sotano", "camaras"]
	# el bosque (también se oye, apagado, desde dentro)
	if not bajo:
		_t_fuera -= delta * (1.0 if fuera else 0.6)
		if _t_fuera <= 0.0:
			_t_fuera = _rng.randf_range(5.0, 13.0)
			var r := _rng.randf()
			if r < 0.3:
				# un búho en un árbol, lejos
				var q := _alrededor(p, cam, 25.0, 55.0, 0.2)
				en("gw_buho", q + Vector3(0, _rng.randf_range(6, 12), 0), _rng.randf_range(-4, 2), 90.0, BUS_FUERA, _rng.randf_range(0.95, 1.05))
			elif r < 0.5:
				var q := _alrededor(p, cam, 20.0, 45.0, 0.3)
				en("gw_cuervo", q + Vector3(0, _rng.randf_range(8, 14), 0), _rng.randf_range(-6, 0), 80.0, BUS_FUERA, _rng.randf_range(0.9, 1.05))
			elif r < 0.78:
				# una rama que se parte cerca, a la espalda: ¿hay alguien?
				var q := _alrededor(p, cam, 7.0, 22.0, 0.75)
				en("gw_rama", q, _rng.randf_range(-6, 0) if fuera else -10.0, 40.0, BUS_FUERA, _rng.randf_range(0.85, 1.1))
			else:
				var q := _alrededor(p, cam, 12.0, 30.0, 0.3)
				en("gw_tension", q + Vector3(0, 6, 0), -8.0, 45.0, BUS_FUERA, _rng.randf_range(0.6, 0.8))
		_t_perro -= delta
		if _t_perro <= 0.0:
			_t_perro = _rng.randf_range(70.0, 160.0)
			var q := _alrededor(p, cam, 150.0, 220.0, 0.0)
			en("gw_perro_lejos", q, 8.0, 400.0, BUS_FUERA, _rng.randf_range(0.9, 1.0))
	# truenos que ruedan a lo lejos, entre los rayos
	_t_trueno -= delta
	if _t_trueno <= 0.0:
		_t_trueno = _rng.randf_range(30.0, 70.0)
		trueno("gw_trueno_lejos", -8.0 if not bajo else -22.0)
	# la casa: madera que cruje encima y a los lados, la estructura, una ventana vieja
	if not fuera:
		_t_dentro -= delta
		if _t_dentro <= 0.0:
			_t_dentro = _rng.randf_range(4.0, 11.0)
			var r := _rng.randf()
			if r < 0.5:
				var q := _alrededor(p, cam, 2.0, 7.0, 0.6)
				var arriba := _rng.randf() < 0.55
				en("gw_crujido_casa", q + Vector3(0, minf(_techo, 3.2) if arriba else 0.2, 0), _rng.randf_range(-10, -3), 22.0, BUS_SALA, _rng.randf_range(0.8, 1.1))
			elif r < 0.7:
				var q := _alrededor(p, cam, 3.0, 9.0, 0.5)
				en("gw_tension", q + Vector3(0, 2.5, 0), -9.0, 25.0, BUS_SALA, _rng.randf_range(0.75, 1.0))
			elif r < 0.85 and not bajo:
				var q := _alrededor(p, cam, 4.0, 10.0, 0.5)
				en("gw_ventana_vieja", q + Vector3(0, 1.5, 0), -8.0, 25.0, BUS_SALA, _rng.randf_range(0.85, 1.05))
			elif r < 0.93:
				var q := _alrededor(p, cam, 3.0, 8.0, 0.6)
				en("gw_sabana", q + Vector3(0, 1.0, 0), -12.0, 15.0, BUS_SALA, _rng.randf_range(0.8, 1.0))
			else:
				var q := _alrededor(p, cam, 2.0, 5.0, 0.8)
				en("gw_cuerda", q + Vector3(0, 2.6, 0), -12.0, 14.0, BUS_SALA, _rng.randf_range(0.85, 1.0))

# ================================================================== lo que se mueve alrededor
func _moviles(delta: float, p: Vector3, cam: Camera3D, sala: String) -> void:
	var fuera := zona in ["fuera", "porche"]
	var bajo := zona in ["sotano", "camaras"]
	# ráfagas: cuando los árboles se doblan (la misma racha que mueve las plantas), o de vez en cuando
	_t_racha -= delta
	var r := float(juego.get("racha_viento")) if juego.get("racha_viento") != null else 0.0
	var sube := r > 0.72 and _racha_antes <= 0.72
	_racha_antes = r
	if not bajo and ((_t_racha <= 0.0 and sube) or _t_racha < -12.0):
		_t_racha = _rng.randf_range(9.0, 17.0)
		racha(p, cam, fuera)
	# cuervos que pasan por encima, graznando
	if fuera:
		_t_cuervos -= delta
		if _t_cuervos <= 0.0:
			_t_cuervos = _rng.randf_range(50.0, 110.0)
			cuervos_pasan(p)
	if fuera:
		return
	# por dentro de las paredes corre algo
	_t_paredes -= delta
	if _t_paredes <= 0.0:
		_t_paredes = _rng.randf_range(40.0, 90.0)
		en_las_paredes(p)
	# algo se arrastra en la planta de arriba (no en la buhardilla: encima solo está el tejado)
	if zona in ["baja", "alta", "sotano"]:
		_t_arriba -= delta
		if _t_arriba <= 0.0:
			_t_arriba = _rng.randf_range(55.0, 120.0)
			# en la historia, si arriba no hay nadie, no se oye a nadie
			if not (juego.terror and juego.terror.en_historia()):
				arrastre_arriba(p)
	# ramas que caen en el tejado (arriba del todo)
	if zona == "atico":
		_t_tejado -= delta
		if _t_tejado <= 0.0:
			_t_tejado = _rng.randf_range(18.0, 40.0)
			var q := p + Vector3(_rng.randf_range(-5, 5), maxf(_techo, 1.5) + 0.6, _rng.randf_range(-5, 5))
			en("gw_tejado", q, _rng.randf_range(-13.0, -7.0), 24.0, BUS_SALA, _rng.randf_range(0.85, 1.1))
	# moscas en los sitios de Damian
	_mosca_tick(delta, cam, sala)

## Una ráfaga que cruza de un lado a otro (por detrás o por delante) con las hojas detrás; dentro se oye apagada y
## las ventanas cercanas golpean una tras otra a su paso.
func racha(p: Vector3, cam: Camera3D, fuera: bool) -> void:
	var atras := _atras(cam)
	var lado := 1.0 if _rng.randf() < 0.5 else -1.0
	var por_detras := _rng.randf() < 0.6
	var a0 := atras + (0.0 if por_detras else PI) + lado * _rng.randf_range(0.9, 1.6)
	var a1 := a0 - lado * _rng.randf_range(2.2, 3.0)
	var dist := _rng.randf_range(7.0, 12.0)
	var alto := _rng.randf_range(2.5, 6.0)
	var dur := _rng.randf_range(4.2, 5.4)
	var camino := func(k: float) -> Vector3:
		var ang := lerpf(a0, a1, k)
		return p + Vector3(sin(ang) * dist, alto, cos(ang) * dist)
	movil("gw_racha", camino, dur, -3.0 if fuera else -9.0, BUS_FUERA, _rng.randf_range(0.9, 1.06))
	if fuera:
		# las hojas se mueven al pasar: un trozo de la grabación de hojas que sigue a la ráfaga, un poco detrás
		var camino2 := func(k: float) -> Vector3:
			var ang := lerpf(a0, a1, clampf(k * 1.1 - 0.1, 0.0, 1.0))
			return p + Vector3(sin(ang) * (dist - 2.0), alto * 0.7, cos(ang) * (dist - 2.0))
		var h := movil("gw_hojas", camino2, dur, -60.0, BUS_FUERA, _rng.randf_range(0.95, 1.05), _rng.randf_range(0.0, 20.0))
		if h:
			var tw := h.create_tween()
			tw.tween_property(h, "volume_db", -6.0, dur * 0.4).set_trans(Tween.TRANS_SINE)
			tw.tween_property(h, "volume_db", -60.0, dur * 0.6).set_trans(Tween.TRANS_SINE)
	else:
		_ventanas_golpean(p, a0, a1, dur)

## Al pasar la ráfaga, las ventanas cercanas de la planta tiemblan una tras otra, en el orden en que pasa.
func _ventanas_golpean(p: Vector3, a0: float, a1: float, dur: float) -> void:
	var cand: Array = []
	for i in _ventanas.size():
		var v: Dictionary = _ventanas[i]
		var c := _v3(v["c"])
		if absf(c.y - p.y) > 2.2:
			continue
		var d := Vector2(c.x - p.x, c.z - p.z).length()
		if d < 1.0 or d > 11.0:
			continue
		var ang := atan2(c.x - p.x, c.z - p.z)
		# dónde cae en el recorrido de la ráfaga (0..1)
		var k := clampf(_entre_angulos(ang, a0, a1), 0.0, 1.0)
		cand.append([k, c])
	cand.shuffle()
	for i in mini(cand.size(), 3):
		var k: float = cand[i][0]
		var c: Vector3 = cand[i][1]
		var t := 0.4 + k * dur * 0.75 + _rng.randf_range(0.0, 0.2)
		get_tree().create_timer(t).timeout.connect(func():
			ZarekSonido.en(self, "gw_traqueteo" if _rng.randf() < 0.6 else "gw_ventana_vieja", c, _rng.randf_range(-9.0, -4.0), 16.0, _rng.randf_range(0.85, 1.1)))

func _entre_angulos(a: float, a0: float, a1: float) -> float:
	var total := a1 - a0
	if absf(total) < 0.01:
		return 0.0
	var d := wrapf(a - a0, -PI, PI)
	return d / total

## Una bandada de cuervos que pasa por encima graznando, de un lado a otro.
func cuervos_pasan(p: Vector3) -> void:
	var ang := _rng.randf() * TAU
	var dir := Vector3(sin(ang), 0, cos(ang))
	var p0 := p + dir * 28.0 + Vector3(0, _rng.randf_range(10.0, 14.0), 0)
	var p1 := p - dir * 28.0 + Vector3(_rng.randf_range(-6, 6), _rng.randf_range(12.0, 16.0), _rng.randf_range(-6, 6))
	var n := _rng.randi_range(4, 6)
	for i in n:
		var k := (float(i) + _rng.randf_range(0.0, 0.5)) / float(n)
		var q := p0.lerp(p1, k)
		get_tree().create_timer(k * 5.5).timeout.connect(func():
			en("gw_cuervo", q, _rng.randf_range(-4.0, 0.0), 90.0, BUS_FUERA, _rng.randf_range(0.88, 1.08)))

## Algo corre por dentro de una pared cercana: rasca, se para, sigue, a veces chilla. Suena dentro del muro (el
## oído lo apaga) y va de un lado a otro de la pared.
func en_las_paredes(p: Vector3) -> void:
	if not ZarekSonido.hay("gw_rascar"):
		return
	var w: PhysicsDirectSpaceState3D = juego.get_world_3d().direct_space_state
	var o := p + Vector3(0, -0.9, 0)
	for intento in 10:
		var ang := _rng.randf() * TAU
		var dir := Vector3(sin(ang), 0, cos(ang))
		var h := w.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dir * 4.5, GwOido.CAPA))
		# solo muros de verdad (no una puerta)
		if h.is_empty() or o.distance_to(h.position) < 1.0 or h.collider != juego.get("oido_cuerpo"):
			continue
		var nrm: Vector3 = h.normal
		nrm.y = 0.0
		if nrm.length_squared() < 0.5:
			continue
		nrm = nrm.normalized()
		var tang := nrm.cross(Vector3.UP).normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
		var dentro: Vector3 = (h.position as Vector3) - nrm * 0.45
		var largo := _rng.randf_range(1.6, 3.4)
		var n := _rng.randi_range(4, 8)
		var t := 0.0
		for k in n:
			var q := dentro + tang * largo * float(k) / float(n - 1) + Vector3(0, _rng.randf_range(-0.6, 1.4), 0)
			var chilla := _rng.randf() < 0.18
			get_tree().create_timer(t).timeout.connect(func():
				ZarekSonido.en(self, "gw_raton" if chilla else "gw_rascar", q, -7.0 if chilla else -5.0, 10.0, _rng.randf_range(0.95, 1.3)))
			# corre, se para a escuchar, sigue
			t += _rng.randf_range(0.25, 0.5) if _rng.randf() < 0.7 else _rng.randf_range(0.9, 1.6)
		return

## En la planta de arriba alguien arrastra algo pesado: dos o tres tirones que van de un sitio a otro (se oye a través
## del suelo, apagado).
func arrastre_arriba(p: Vector3) -> void:
	if not ZarekSonido.hay("gw_arrastre"):
		return
	var arriba := p + Vector3(0, 3.0, 0)
	var ang := _rng.randf() * TAU
	var dir := Vector3(sin(ang), 0, cos(ang))
	var desde := arriba + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3))
	var t := 0.0
	for k in _rng.randi_range(2, 4):
		var q := desde + dir * 0.9 * float(k)
		get_tree().create_timer(t).timeout.connect(func():
			ZarekSonido.en(self, "gw_arrastre", q, -2.0, 18.0, _rng.randf_range(0.8, 0.95)))
		t += _rng.randf_range(1.4, 2.6)

## Moscas: en los sitios de Damian una da vueltas alrededor de la cabeza (más fuerte cuando pasa junto a la oreja),
## se aleja y vuelve.
func _mosca_tick(delta: float, cam: Camera3D, sala: String) -> void:
	var aqui := sala in SALAS_MOSCA
	if _mosca == null:
		_t_mosca -= delta
		if aqui and _t_mosca <= 0.0 and ZarekSonido.hay("gw_mosca"):
			_t_mosca = _rng.randf_range(14.0, 30.0)
			_mosca = AudioStreamPlayer3D.new()
			var st: AudioStream = ZarekSonido.uno("gw_mosca")
			if st is AudioStreamOggVorbis:
				st = st.duplicate()
				(st as AudioStreamOggVorbis).loop = true
			_mosca.stream = st
			_mosca.unit_size = 0.55
			_mosca.max_distance = 9.0
			_mosca.panning_strength = 1.8
			_mosca.volume_db = -60.0
			_mosca.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
			_mosca.set_meta("seco", true)
			_mosca.set_meta("lecho", true)
			juego.add_child(_mosca)
			_mosca.global_position = cam.global_position + Vector3(2, 0, 2)
			_mosca.play(_rng.randf() * 3.0)
			_mosca_t = _rng.randf_range(7.0, 13.0)
			_mosca_fase = _rng.randf() * TAU
			_mosca_giro = _rng.randf_range(1.6, 2.8) * (1.0 if _rng.randf() < 0.5 else -1.0)
		return
	_mosca_t -= delta
	_mosca_fase += delta * _mosca_giro
	if _rng.randf() < delta * 0.4:
		_mosca_giro = -_mosca_giro   # cambia de sentido de golpe, como hacen
	var t := Time.get_ticks_msec() / 1000.0
	var r := 0.55 + 0.45 * (0.5 + 0.5 * sin(t * 0.9)) + 0.25 * sin(t * 3.1)
	var vete := clampf(-_mosca_t / 2.0, 0.0, 1.0)    # al final se aleja
	r += vete * 7.0
	var o := cam.global_position + Vector3(cos(_mosca_fase) * r, -0.05 + 0.3 * sin(t * 1.7) + 0.08 * sin(t * 7.0), sin(_mosca_fase) * r)
	_mosca.global_position = _mosca.global_position.lerp(o, minf(1.0, delta * 6.0))
	var obj := -11.0 if (aqui and vete < 0.01) else -60.0
	_mosca.volume_db = move_toward(_mosca.volume_db, obj, delta * (30.0 if obj > _mosca.volume_db else 16.0))
	if (_mosca_t < -2.5 or not aqui) and _mosca.volume_db <= -58.0:
		_mosca.queue_free()
		_mosca = null

# ================================================================== ventanas
func _v3(a) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

func _preparar_ventanas() -> void:
	if not FileAccess.file_exists(D + "ventanas.json"):
		return
	_ventanas = JSON.parse_string(FileAccess.get_file_as_string(D + "ventanas.json"))
	for i in (3 if ZarekJuego.movil() else 4):
		var a := AudioStreamPlayer3D.new()
		a.name = "Ventana%d" % i
		a.unit_size = 1.4
		a.max_distance = 15.0
		a.volume_db = -60.0
		a.bus = BUS_SALA
		add_child(a)
		_v_huecos.append({"a": a, "v": -1, "db": -60.0})

## Qué suena en cada ventana: casi todas, la lluvia contra el cristal; algunas, las gotas del alféizar; las de arriba
## (rotas), el viento que se cuela; las de la biblioteca, la oficina y el archivo, los papeles que mueve la corriente.
func _sonido_ventana(i: int) -> Array:
	var v: Dictionary = _ventanas[i]
	var sala := String(v.get("sala", ""))
	if sala in SALAS_PAPELES and i % 2 == 0:
		return ["gw_papeles", -9.0]
	if String(v.get("lv", "")) == "2" and i % 2 == 1:
		return ["gw_viento_ventana", -8.0]
	if i % 3 == 1:
		return ["gw_goteo_cristal", -6.0]
	if i % 7 == 3:
		return ["gw_viento_ventana", -9.0]
	return ["gw_lluvia_dentro", -4.0]

func _ventanas_tick(p: Vector3) -> void:
	if _v_huecos.is_empty():
		return
	var dentro := zona in ["baja", "alta", "atico"]
	var mejores: Array = []
	if dentro:
		var cand: Array = []
		for i in _ventanas.size():
			var c := _v3(_ventanas[i]["c"])
			if absf(c.y - p.y) > 2.6:
				continue
			var d := c.distance_to(p)
			if d < 13.0:
				cand.append([d, i])
		cand.sort_custom(func(x, y): return x[0] < y[0])
		for k in mini(cand.size(), _v_huecos.size()):
			mejores.append(int(cand[k][1]))
	# las que ya suenan y siguen cerca se quedan; las que no, se apagan; los huecos libres toman las nuevas
	for h in _v_huecos:
		if int(h["v"]) >= 0 and not int(h["v"]) in mejores:
			h["obj"] = -60.0
	for i in mejores:
		var ya := false
		for h in _v_huecos:
			if int(h["v"]) == i:
				h["obj"] = float(h["db"])
				ya = true
		if ya:
			continue
		for h in _v_huecos:
			var a: AudioStreamPlayer3D = h["a"]
			if int(h["v"]) < 0 or (float(h.get("obj", -60.0)) <= -60.0 and a.volume_db <= -58.0):
				var s := _sonido_ventana(i)
				if not ZarekSonido.hay(String(s[0])):
					break
				var st := _bucle(String(s[0]))
				a.stream = st
				var v: Dictionary = _ventanas[i]
				var n := Vector3(float(v["n"][0]), 0.0, float(v["n"][1]))
				a.global_position = _v3(v["c"]) + n * 0.25 + Vector3(0, -0.2, 0)
				a.volume_db = -60.0
				a.play(_rng.randf() * maxf(0.5, st.get_length() - 1.0))
				h["v"] = i
				h["db"] = float(s[1])
				h["obj"] = float(s[1])
				break

func _bucle(nombre: String) -> AudioStream:
	if not _bucles.has(nombre):
		var st: AudioStream = ZarekSonido.uno(nombre)
		if st is AudioStreamOggVorbis:
			st = st.duplicate()
			(st as AudioStreamOggVorbis).loop = true
		_bucles[nombre] = st
	return _bucles[nombre]

func _ventanas_volumen(delta: float) -> void:
	for h in _v_huecos:
		var a: AudioStreamPlayer3D = h["a"]
		var obj := float(h.get("obj", -60.0))
		if not a.playing:
			continue
		a.volume_db = move_toward(a.volume_db, obj, delta * (12.0 if obj > a.volume_db else 20.0))
		if obj <= -60.0 and a.volume_db <= -59.5:
			a.stop()
			h["v"] = -1

# ================================================================== fuego, calderas, tetera
func _preparar_fuentes() -> void:
	if not FileAccess.file_exists(D + "amueblado.json"):
		return
	var amu: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(D + "amueblado.json"))
	for pz in amu.get("piezas", []):
		var m := String(pz["m"])
		var q := _v3(pz["p"])
		if m.ends_with("fuego_hogar"):
			_fuente("gw_fuego", q + Vector3(0, 0.35, 0), -1.0, 2.2, 18.0)
			_fuente("gw_chimenea", q + Vector3(0, 1.4, 0), -7.0, 2.0, 12.0)
		elif m.ends_with("kit/caldera"):
			_fuente("gw_caldera", q + Vector3(0, 0.8, 0), -6.0, 2.5, 16.0, 0.72)
			_fuente("gw_fuego", q + Vector3(0, 0.5, 0), -14.0, 1.2, 8.0, 0.7)
		elif m.ends_with("vintage_kettle"):
			_fuente("gw_tetera", q + Vector3(0, 0.1, 0), -9.0, 1.0, 9.0)

func _fuente(nombre: String, q: Vector3, db: float, unidad: float, alcance: float, tono := 1.0) -> void:
	if not ZarekSonido.hay(nombre):
		return
	var a := AudioStreamPlayer3D.new()
	a.name = "Fuente_" + nombre
	var st: AudioStream = ZarekSonido.uno(nombre)
	if st is AudioStreamOggVorbis:
		st = st.duplicate()
		(st as AudioStreamOggVorbis).loop = true
	a.stream = st
	a.volume_db = db
	a.unit_size = unidad
	a.max_distance = alcance
	a.pitch_scale = tono
	a.bus = BUS_SALA
	add_child(a)
	a.global_position = q
	_fuentes.append({"a": a, "d": alcance})

## Las fuentes suenan solo cerca (no se decodifica lo que no se oye).
func _fuentes_tick(p: Vector3) -> void:
	for f in _fuentes:
		var a: AudioStreamPlayer3D = f["a"]
		var cerca := a.global_position.distance_to(p) < float(f["d"]) + 2.0
		if cerca and not a.playing:
			a.play(_rng.randf() * maxf(0.5, a.stream.get_length() - 1.0))
		elif not cerca and a.playing:
			a.stop()
