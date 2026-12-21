class_name GwAmbiente
extends Node
## El sonido de Greywood como en una casa de verdad (grabaciones reales, zarek/sonidos/gw_*.ogg):
## - eco de sala: el tamaño del sitio se mide con rayos cada medio segundo y la reverberación lo sigue
##   (cuarto pequeño seco, vestíbulo amplio, sótano y cámaras de piedra con mucho eco, fuera casi nada);
## - lo de fuera (bosque, viento, lluvia, truenos) va por un bus con filtro: dentro se oye apagado, a través
##   de los muros, y en el sótano casi nada;
## - capas de fondo por zona que se funden al pasar de una a otra;
## - sonidos sueltos colocados en 3D alrededor de Evan: búhos y cuervos en los árboles, ramas que se parten
##   detrás, un perro muy lejos, truenos que ruedan; dentro, la madera que cruje encima y a los lados, la
##   estructura que se queja, una ventana vieja que golpea;
## - un zumbido grave que sube cuando Damian está cerca o la madre aparece.
## GW_SIN=ambiente lo quita.

const BUS_FUERA := "GwFuera"
const BUS_SALA := "GwSala"

var juego: Node3D
var _lp: AudioEffectLowPassFilter
var _rev: AudioEffectReverb
var _capas := {}          # nombre → AudioStreamPlayer
var _obj := {}            # nombre → volumen objetivo (dB)
var _t_medir := 0.0
var _t_fuera := 4.0
var _t_dentro := 3.0
var _t_perro := 60.0
var _t_trueno := 25.0
var _rng := RandomNumberGenerator.new()
var _tam := 0.0           # tamaño medio del sitio (m)
var _techo := 3.0
var zona := "fuera"
var tension := 0.0        # 0..1 (lo sube Damian cerca o la madre)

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

# volumen de cada capa por zona (lo que no sale, en silencio)
const MEZCLA := {
	"fuera": {"bosque": 0.0, "aullido": -10.0, "hojas": -6.0, "dron": -31.0},
	"porche": {"bosque": -3.0, "aullido": -12.0, "hojas": -11.0, "goteo_alero": -5.0, "dron": -29.0},
	"baja": {"bosque": -6.0, "aullido": -11.0, "tono_casa": -6.0, "viento_casa": -10.0, "viento_ventana": -16.0, "dron": -27.0},
	"alta": {"bosque": -8.0, "aullido": -10.0, "tono_casa": -7.0, "viento_casa": -9.0, "lluvia_tejado": -12.0, "viento_ventana": -15.0, "dron": -27.0},
	"atico": {"bosque": -9.0, "aullido": -8.0, "tono_casa": -9.0, "lluvia_tejado": -5.0, "crujidos_viento": -6.0, "dron": -25.0},
	"sotano": {"bosque": -21.0, "aullido": -19.0, "hueco": -12.0, "sotano": -6.0, "dron": -23.0},
	"camaras": {"hueco": -7.0, "tunel": -6.0, "dron": -17.0},
}

# filtro de lo de fuera (Hz) y reverberación (tamaño, amortiguación, mezcla) por zona
const FILTRO := {"fuera": 20000.0, "porche": 9000.0, "baja": 900.0, "alta": 1000.0, "atico": 1400.0, "sotano": 320.0, "camaras": 200.0}

func construir(j: Node3D) -> void:
	juego = j
	_rng.randomize()
	_buses()
	for c in CAPAS:
		var a := AudioStreamPlayer.new()
		a.name = "Capa_" + c
		var st: AudioStream = ZarekSonido.uno(CAPAS[c][0])
		if st is AudioStreamOggVorbis:
			st = st.duplicate()
			(st as AudioStreamOggVorbis).loop = true
		a.stream = st
		a.bus = CAPAS[c][1]
		a.volume_db = -60.0
		add_child(a)
		_capas[c] = a
		_obj[c] = -60.0
	# todo lo que suena en un punto de la casa pasa por la sala (con su eco)
	juego.get_tree().node_added.connect(_nuevo)
	for n in juego.find_children("*", "AudioStreamPlayer3D", true, false):
		_nuevo(n)

func empezar() -> void:
	for c in _capas:
		var a: AudioStreamPlayer = _capas[c]
		a.play(_rng.randf() * maxf(0.1, a.stream.get_length() - 1.0) if a.stream else 0.0)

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
	_rev = AudioEffectReverb.new()
	_rev.room_size = 0.3
	_rev.damping = 0.5
	_rev.wet = 0.1
	_rev.dry = 1.0
	_rev.hipass = 0.2
	_rev.predelay_msec = 25.0
	_rev.spread = 0.8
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

func tick(delta: float) -> void:
	var pl = juego.player
	if pl == null:
		return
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
	tension = move_toward(tension, obj_t, delta * (0.6 if obj_t > tension else 0.15))
	# capas
	var mezcla: Dictionary = MEZCLA[zona]
	for c in _capas:
		var v: float = mezcla.get(c, -60.0)
		if c == "dron":
			v = lerpf(v, -12.0, tension)
		if c == "aullido":
			# rachas: el aullido sube y baja despacio
			var t := Time.get_ticks_msec() / 1000.0
			v += 5.0 * sin(t * 0.21) + 3.0 * sin(t * 0.53 + 1.3)
		_obj[c] = v
		var a: AudioStreamPlayer = _capas[c]
		a.volume_db = move_toward(a.volume_db, v, delta * (14.0 if v > a.volume_db else 9.0))
	# lo de fuera, apagado por los muros
	var corte: float = FILTRO[zona]
	_lp.cutoff_hz = lerpf(_lp.cutoff_hz, corte, minf(1.0, delta * 2.5))
	# eco de sala: medir el sitio
	_t_medir -= delta
	if _t_medir <= 0.0:
		_t_medir = 0.5
		_medir(p)
	_reverb(delta)
	# sonidos sueltos
	_sueltos(delta, p, cam)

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

## Un sonido en un punto (pasa por el bus que toque).
func en(nombre: String, pos: Vector3, db: float, alcance: float, bus := BUS_SALA, tono := 1.0) -> void:
	if not ZarekSonido.hay(nombre):
		return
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

func _alrededor(p: Vector3, cam: Camera3D, dmin: float, dmax: float, detras := 0.4) -> Vector3:
	var ang := _rng.randf() * TAU
	if _rng.randf() < detras:
		# mejor a la espalda o de lado: lo que no ves asusta más
		var f := -cam.global_transform.basis.z
		ang = atan2(-f.x, -f.z) + _rng.randf_range(-1.2, 1.2)
	var d := _rng.randf_range(dmin, dmax)
	return p + Vector3(sin(ang), 0, cos(ang)) * d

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
		var a := AudioStreamPlayer.new()
		a.stream = ZarekSonido.uno("gw_trueno_lejos")
		a.volume_db = -8.0 if not bajo else -22.0
		a.bus = BUS_FUERA
		add_child(a)
		a.play()
		a.finished.connect(a.queue_free)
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
