extends Node3D
class_name GwCorte
## Cortar la cadena de la puerta principal con el dedo. La vista se acerca al eslabón y la segueta va y viene con el
## dedo (o con el ratón). Lo que se corta depende de cuánto se mueve; el ruido, de lo deprisa que va. Con aceite en la
## hoja suena la mitad. El juego no se para: si Damian viene, hay que soltarla y esconderse.
## El control está aparte (`mover`): dedo, ratón o palanca dan lo mismo, metros de sierra.

const LARGO := 13.0            # metros de sierra por eslabón
const MANGO := Vector3(-0.186, -0.040, 0.0)      # el puño de la segueta
const TRAMO := 0.23            # cuánto da de sí la hoja, de punta a punta
var juego: Node3D
var partida: GwPartida
var relato: GwRelato
var abierto := false
var hecho := [0.0, 0.0, 0.0]
var i := 0
var _x := 0.0                 # dónde va la hoja
var _pide := 0.0              # lo que ha pedido el dedo y falta por mover
var _v := 0.0
var _t_oye := 0.0
var _t_snd := 0.0
var _dir := 1.0
var _eslabones: Array = []
var _polvo: CPUParticles3D
var _sierra: Node3D
var _de: Transform3D
var _cam: Camera3D
var _t := 0.0
var _hueco: Array = []        # la raja de cada eslabón
var _ayuda := 0.0

func construir(j: Node3D, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	relato = r
	_cadena()

## La cadena: por los dos tiradores, floja, con tres eslabones marcados a la altura de los ojos.
func _cadena() -> void:
	var c := GwRelato.CADENA
	var a := c + Vector3(-0.17, 0.05, 0.0)
	var b := c + Vector3(0.17, 0.05, 0.0)
	var n := 0
	for vuelta in 2:
		var z := -0.012 - vuelta * 0.03
		var baja := 0.13 + vuelta * 0.05
		for k in 9:
			var u := (k + 0.5) / 9.0
			var p := a.lerp(b, u) - Vector3(0, sin(u * PI) * baja, 0) + Vector3(0, 0, z)
			var u2 := u + 0.05
			var q := a.lerp(b, u2) - Vector3(0, sin(u2 * PI) * baja, 0) + Vector3(0, 0, z)
			var e := _eslabon("eslabon", p, (q - p).normalized(), k % 2 == 0)
			if vuelta == 1 and k in [2, 4, 6]:
				_eslabones.append(e)
	_eslabones.resize(3)
	# lo que cuelga, con el candado
	for k in 4:
		_eslabon("eslabon", c + Vector3(0.02, -0.21 - k * 0.062, -0.05), Vector3.DOWN, k % 2 == 0)
	var ca: Node3D = relato._pon("zarek/objetos/candado_viejo", c + Vector3(0.02, -0.5, -0.05), PI)
	if ca:
		ca.name = "Candado"

func _eslabon(m: String, p: Vector3, eje: Vector3, de_canto: bool) -> Node3D:
	var e: Node3D = relato._pon("greywood/hogar/" + m, p, 0.0)
	if e == null:
		return null
	var x := eje.cross(Vector3.BACK).normalized() if not de_canto else Vector3.BACK
	if x.length() < 0.5:
		x = Vector3.RIGHT
	var z := x.cross(eje).normalized()
	e.global_basis = Basis(x, eje, z).scaled(Vector3.ONE * 0.86)
	return e

func estado() -> Dictionary:
	return {"hecho": hecho.duplicate(), "i": i, "nueva": nueva}

func aplicar(s: Dictionary) -> void:
	hecho = Array(s.get("hecho", [0.0, 0.0, 0.0]))
	i = int(s.get("i", 0))
	nueva = bool(s.get("nueva", false))
	for k in i:
		_partir(k, false)

func _partir(k: int, suena := true) -> void:
	var e: Node3D = _eslabones[k]
	if e == null or e.has_meta("roto"):
		return
	var nu: Node3D = relato._pon("greywood/hogar/eslabon_cortado", e.global_position, 0.0)
	if nu:
		nu.global_transform = e.global_transform
		nu.global_basis = nu.global_basis * Basis(Vector3.UP, 0.12)
		nu.set_meta("roto", true)
	e.queue_free()
	_eslabones[k] = nu
	if suena:
		ZarekSonido.en(juego, "impacto_metal", nu.global_position, 0.0, 20.0, 1.25)
		ZarekSonido.en(juego, "cadenas", nu.global_position, -4.0, 20.0, 1.1)

func abrir() -> void:
	if abierto or i >= 3:
		return
	abierto = true
	_t = 0.0
	_pide = 0.0
	_ayuda = 0.0
	var pl: AetherPlayerFP = juego.player
	pl.frozen = true
	pl.velocity = Vector3.ZERO
	_cam = Camera3D.new()
	_cam.fov = pl.camera.fov
	_cam.keep_aspect = pl.camera.keep_aspect
	_cam.near = 0.02
	_cam.cull_mask = pl.camera.cull_mask
	_cam.environment = pl.camera.environment
	add_child(_cam)
	_de = pl.camera.global_transform
	_cam.global_transform = _de
	_cam.current = true
	if _sierra == null:
		_sierra = relato._pon("greywood/hogar/segueta", _eslabones[i].global_position, 0.0)
		_polvo = _chispas()
		_sierra.add_child(_polvo)
	_sierra.visible = true
	if juego.evan and juego.evan.mano:
		juego.evan.mano.al_gesto(_cam, "m_sierra")
	GwGesto.suelta_mando(juego)

func cerrar() -> void:
	if not abierto:
		return
	abierto = false
	var pl: AetherPlayerFP = juego.player
	pl.frozen = false
	if juego.evan and juego.evan.mano:
		juego.evan.mano.fin_gesto()
	pl.camera.current = true
	if _cam:
		_cam.queue_free()
		_cam = null
	_sierra.visible = false
	partida.guardar()

func _chispas() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 26
	p.lifetime = 0.7
	p.emitting = false
	p.direction = Vector3(0, -1, 0)
	p.spread = 22.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.4
	p.gravity = Vector3(0, -3.0, 0)
	p.local_coords = false
	var q := BoxMesh.new()
	q.size = Vector3(0.0016, 0.0016, 0.0016)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.46, 0.4)
	m.metallic = 0.7
	m.roughness = 0.4
	q.material = m
	p.mesh = q
	return p

## Metros de sierra que pide el control (con signo).
func mover(m: float) -> void:
	_pide = clampf(_pide + m, -TRAMO, TRAMO)

func _input(ev: InputEvent) -> void:
	if not abierto:
		return
	var alto := float(get_viewport().get_visible_rect().size.y)
	if ev is InputEventScreenDrag:
		mover((ev as InputEventScreenDrag).relative.x / alto * 0.55)
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT and not DisplayServer.is_touchscreen_available():
		mover((ev as InputEventMouseMotion).relative.x / alto * 0.55)

func tick(delta: float) -> void:
	if not abierto:
		return
	_t += delta
	var pl: AetherPlayerFP = juego.player
	var dm: GwDamian = juego.damian
	if partida.preso or dm.estado == GwDamian.S.GOLPE or Input.is_action_just_pressed("usar") and _t > 0.5:
		cerrar()
		return
	# la palanca o el joystick también mueven la sierra
	var j := Input.get_axis("ui_left", "ui_right")
	if absf(j) > 0.2:
		mover(j * delta * 0.9)
	var e: Node3D = _eslabones[i]
	var c := e.global_position
	# la hoja sigue al dedo hasta donde da de sí
	var paso := clampf(_pide, -delta * 1.9, delta * 1.9)
	_pide -= paso
	var x0 := _x
	_x = clampf(_x + paso, -TRAMO * 0.5, TRAMO * 0.5)
	var movido := absf(_x - x0)
	_v = lerpf(_v, movido / maxf(delta, 0.0001), minf(1.0, delta * 12.0))
	if movido > 0.0:
		hecho[i] = float(hecho[i]) + movido / LARGO
		var d := signf(_x - x0)
		if d != _dir and _t_snd <= 0.0:
			_dir = d
			_t_snd = 0.16
			var con: bool = relato.aceite > 0
			ZarekSonido.en(juego, "segueta" if ZarekSonido.hay("segueta") else "gw_rascar", c, lerpf(-16.0, 1.0, clampf(_v / 1.4, 0.0, 1.0)) - (7.0 if con else 0.0), 30.0, lerpf(0.8, 1.2, clampf(_v / 1.4, 0.0, 1.0)))
			partida.vibrar(12, clampf(_v * 0.4, 0.1, 0.6))
	_t_snd -= delta
	_polvo.emitting = _v > 0.12
	# lo que se oye: despacio, a unos pasos; deprisa, en toda la planta
	_t_oye -= delta
	if _t_oye <= 0.0 and _v > 0.15:
		_t_oye = 0.45
		var r := lerpf(3.0, 19.0, clampf((_v - 0.35) / 1.1, 0.0, 1.0)) * (0.5 if relato.aceite > 0 else 1.0)
		dm.oir(c, r)
	# la vista, cerca del eslabón, con el pulso
	var k := smoothstep(0.0, 0.6, _t)
	var ojo := c + Vector3(-0.07, 0.2, -0.5)
	var mira := Transform3D(Basis(), ojo + Vector3(sin(_t * 1.3) * 0.004, sin(_t * 1.9) * 0.003, 0)).looking_at(c + Vector3(0, -0.015, 0), Vector3.UP)
	_cam.global_transform = _de.interpolate_with(mira, k)
	var hondo := float(hecho[i]) * 0.012
	# la hoja a lo largo de X, encima del eslabón, y el mango hacia Evan
	# (de lado: el dedo a la derecha, la sierra a la derecha), con los dientes contra el hierro y el arco hacia arriba
	var b := Basis(Vector3.UP, 0.22) * Basis(Vector3.RIGHT, -0.2)
	_sierra.global_transform = Transform3D(b, c + b * Vector3(_x, 0.0, 0) + Vector3(0, 0.004, -0.008 + hondo))
	_polvo.position = Vector3(-_x, 0, 0)
	if juego.evan and juego.evan.mano:
		juego.evan.mano.gesto_en(_sierra.to_global(MANGO), delta)
	if float(hecho[i]) >= (0.62 if i == 2 and not nueva else 1.0):
		if i == 2 and not nueva:
			_se_parte()
		else:
			_cortado()

## La cadena ya no está.
func quita() -> void:
	for e in _eslabones:
		if is_instance_valid(e):
			(e as Node3D).visible = false
	for n in get_children():
		if n is Node3D:
			(n as Node3D).visible = false

## La hoja que llevaba Nora: el último eslabón se puede acabar.
var nueva := false
func hoja_nueva() -> void:
	nueva = true
	relato.aceite = 0

func _cortado() -> void:
	_partir(i)
	i += 1
	partida.vibrar(120, 0.8)
	cerrar()
	relato.eslabon_cortado(i)

## Con el último a medias, la hoja salta.
func _se_parte() -> void:
	ZarekSonido.en(juego, "impacto_metal", _sierra.global_position, 6.0, 40.0, 1.6)
	partida.vibrar(200, 1.0)
	cerrar()
	relato.hoja_rota()
