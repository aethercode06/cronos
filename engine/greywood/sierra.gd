extends Node3D
class_name GwSierra
## Qué arma lleva Damian en cada parte (relato.gd) y las cuatro escenas de la motosierra.
## - Hacha: la casa (1, 2, 4) y el final. Machete: el bosque (3) y la despensa (6). Nunca la cambia si Evan puede verlo.
## - Motosierra: 2, solo se oye, abajo (la prueba); 4, el apagón: te busca un par de minutos a oscuras y a veces la apaga de golpe; 5, la huida del
##   sótano; 6, atraviesa la puerta de la despensa contigo dentro.
## Con el motor en marcha casi no oye, pero corre más, tira las puertas y esconderse cerca de él no sirve (cazador.gd, `motor`).

var juego: Node
var partida: GwPartida
var re: GwRelato
var hechos := {}
var en_prueba := false
var con := ""               # escena en marcha: prueba | busca | huye | puerta
var _t := 0.0
var _t_fase := 0.0
var _f := -1
var _rng := RandomNumberGenerator.new()

func construir(j: Node, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	re = r
	_rng.randomize()

func estado() -> Dictionary:
	return hechos.duplicate()

func aplicar(s: Dictionary) -> void:
	hechos = s.duplicate()
	para()

## Fuera la escena que haya (al cargar, al despertar en el taller, al morir).
func para() -> void:
	con = ""
	_t = 0.0
	_vez += 1
	if _hoja and is_instance_valid(_hoja):
		_hoja.queue_free()
	_hoja = null
	var dm: GwDamian = juego.damian
	if dm:
		dm.motor = false
		dm.aprieta = false
		if dm.escena and _escena_mia:
			dm.escena = false
	_escena_mia = false
var _vez := 0
var _escena_mia := false

func arma() -> String:
	var F := GwRelato.F
	var f := re.fase
	if con in ["prueba", "busca", "huye", "puerta"]:
		return "motosierra"
	if f >= F.ROTA and f < F.AGUA:
		return "machete"
	if f >= F.DESPENSA and f < F.ABAJO:
		return "machete"
	return "hacha"

func _seg(t: float) -> Signal:
	return get_tree().create_timer(t, false).timeout

## ¿Se le puede ver, o casi? (para cambiar de arma)
func _a_la_vista() -> bool:
	var dm: GwDamian = juego.damian
	var pj: Vector3 = juego.player.global_position
	return dm.visible and (dm.global_position.distance_to(pj) < 7.0 and absf(dm.global_position.y - pj.y) < 2.5 or partida.foto._visible_en_camara(dm.global_position + Vector3(0, 1.2, 0), 60.0))

func tick(delta: float) -> void:
	if juego.damian == null:
		return
	var dm: GwDamian = juego.damian
	if re.fase != _f:
		_f = re.fase
		_t_fase = 0.0
	_t_fase += delta
	# el arma que toca, cuando no lo ve
	if dm.model.arma != "" and not dm.escena and dm.model.arma != arma() and dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE, GwDamian.S.DORMIDO] and not _a_la_vista():
		dm.model.toma(arma())
		dm._cur = ""
	if partida.prueba and not en_prueba:
		return
	var F := GwRelato.F
	var pj: Vector3 = juego.player.global_position
	match con:
		"":
			if re.fase == F.ESLABON and _t_fase > 1.0 and not hechos.has("puerta") and Engine.get_process_frames() % 20 == 0 and en_despensa() and _puede():
				puerta()
			if not hechos.has("prueba") and re.fase in [F.LLAVE, F.TALLER] and _t_fase > 25.0 and pj.y > 0.4 and dm.planta == "-1" and dm.estado == GwDamian.S.PATRULLA and dm.global_position.distance_to(pj) > 8.0 and not re.miedo.guion and not partida.preso:
				_prueba()
			elif not hechos.has("busca") and re.hechos.has("golpe") and re.fase in [F.INES, F.GENERADOR] and _t_fase > 48.0 and _puede() and not re.miedo.guion and re.miedo._sube <= 0.0 and (dm.global_position.distance_to(pj) > 10.0 or absf(dm.global_position.y - pj.y) > 2.0) and pj.y > 0.4 and not String(juego._donde(pj)).begins_with("Fuera"):
				_busca()
		"busca":
			_busca_tick(delta)
		"huye":
			_t += delta
			if re.fase != F.HUYE:
				_apaga()
		"puerta":
			_puerta_tick(delta)

func _puede() -> bool:
	var ma: GwMadre = juego.madre
	return not partida.preso and not re.ocupado() and juego.historia.escondido.is_empty() and juego.damian.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] and (ma == null or ma.caza == GwMadre.C.VAGA and not ma.activa)

func _arranca(veces := 2) -> void:
	var dm: GwDamian = juego.damian
	var v := _vez
	for i in veces:
		ZarekSonido.en(dm, "gw_motosierra_arranca", dm.global_position + Vector3(0, 1.1, 0), 8.0, 75.0, 0.92 + 0.08 * i)
		partida.vibrar(60, 0.4)
		await _seg(0.95)
		if v != _vez or not is_inside_tree():
			return
	dm.motor = true

func _apaga() -> void:
	con = ""
	var dm: GwDamian = juego.damian
	dm.motor = false
	dm.aprieta = false

# ------------------------------------------------------------------------------------------ 2: abajo, solo se oye
func _prueba() -> void:
	hechos["prueba"] = 1
	con = "prueba"
	var v := _vez
	var dm: GwDamian = juego.damian
	if not _a_la_vista():
		dm.model.toma("motosierra")
	juego.ambiente.callar(4.0)
	await _seg(1.6)
	if v != _vez:
		return
	await _arranca(3)
	if v != _vez:
		return
	juego.evan.asustar(1.1)
	juego.interior.mecer_cerca(juego.player.global_position + Vector3(0, 2.4, 0), 8.0, 0.04)
	await _seg(1.4)
	for q in [1.5, 0.9, 2.4]:
		if v != _vez:
			return
		dm.aprieta = true
		await _seg(q)
		dm.aprieta = false
		await _seg(0.7)
	if v != _vez:
		return
	juego.aviso("Abajo. Eso es una motosierra.")
	await _seg(1.6)
	if v != _vez:
		return
	_apaga()
	await _seg(3.0)
	if v == _vez:
		juego.aviso("La ha apagado.")

# ------------------------------------------------------------------------------------------ 4: el apagón
const DURA := [80.0, 105.0, 130.0, 160.0]
var _t_pista := 0.0
var _t_calla := 0.0
var _callada := 0.0
func _busca() -> void:
	hechos["busca"] = 1
	con = "busca"
	_t = 0.0
	_t_pista = 0.0
	_callada = 0.0
	_t_calla = _rng.randf_range(24.0, 34.0)
	var v := _vez
	var dm: GwDamian = juego.damian
	dm.model.toma("motosierra") if not _a_la_vista() else null
	if dm.model.arma != "motosierra":
		con = ""
		hechos.erase("busca")
		return
	dm.tregua = 0.0
	dm._t_sordo = 0.0
	juego.ambiente.callar(6.0)
	await _seg(2.6)
	if v != _vez:
		return
	await _arranca(3)
	if v != _vez:
		return
	juego.evan.asustar(1.5)
	juego.aviso("La motosierra. En lo oscuro. Viene a buscarme.")
	partida.consejo("sierra", "Con el motor en marcha casi no te oye: puedes correr. Pero corre más que antes, tira las puertas y esconderte cerca de él no sirve. Guíate por el sonido y aléjate. Si el motor se calla, sigue ahí.")

func _busca_tick(delta: float) -> void:
	var dm: GwDamian = juego.damian
	_t += delta
	var ma: GwMadre = juego.madre
	if ma:      # los dos a la vez, no
		ma.t_proxima = maxf(ma.t_proxima, 12.0)
		ma._t_cita = maxf(ma._t_cita, 45.0)
	if partida.preso or dm.estado == GwDamian.S.DORMIDO:
		_apaga()
		return
	if _t < 5.6:
		return
	# a veces la apaga de golpe: el silencio
	if _callada > 0.0:
		_callada -= delta
		if _callada <= 0.0 and dm.estado != GwDamian.S.GOLPE:
			_arranca(1)
			_t_calla = _rng.randf_range(30.0, 44.0)
	elif dm.motor and dm.estado in [GwDamian.S.INVESTIGA, GwDamian.S.PATRULLA, GwDamian.S.VUELVE]:
		_t_calla -= delta
		if _t_calla <= 0.0:
			dm.motor = false
			_callada = _rng.randf_range(7.0, 11.0)
			juego.ambiente.callar(_callada)
			if not hechos.has("calla"):
				hechos["calla"] = 1
				juego.aviso("Ha parado el motor. ¿Dónde está?")
	# va mirando por donde cree que está
	_t_pista -= delta
	if _t_pista <= 0.0 and dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE]:
		_t_pista = 7.0
		var pj: Vector3 = juego.player.global_position
		var a := _rng.randf() * TAU
		var q := pj + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(3.0, 8.0)
		var cm: GwCamino = dm.camino
		var lv: String = dm._planta_de(pj.y + 0.1)
		if cm and cm.hay:
			var ru := cm.ruta(lv, pj, Vector3(q.x, pj.y, q.z))
			if not ru.is_empty():
				q = Vector3(ru[ru.size() - 1].x, pj.y, ru[ru.size() - 1].y)
		dm.llamar(q)
	if _t > float(DURA[partida.dif]) and dm.estado != GwDamian.S.PERSIGUE and dm.estado != GwDamian.S.GOLPE and _callada <= 0.0 or _t > 240.0:
		_apaga()
		dm._poner(GwDamian.S.VUELVE)
		dm._da_tregua(0.8)
		juego.aviso("Se ha cansado. Baja otra vez.")
		partida.guardar()

# ------------------------------------------------------------------------------------------ 5: la huida
var _suelo: Node3D
## Mientras juega con la radio, la tiene al lado, en el suelo.
func al_lado(si: bool) -> void:
	var dm: GwDamian = juego.damian
	if not si:
		if _suelo:
			_suelo.visible = false
		return
	if _suelo == null:
		_suelo = (load(GwDamianModelo.RUTA + "arma_motosierra.glb") as PackedScene).instantiate()
		add_child(_suelo)
		_suelo.rotation = Vector3(-PI / 2, 0.0, PI / 2)
	var c := GwPuertas._caja(_suelo)
	var p := Vector3(GwInes.SITIO.x - 0.75, dm.y_de("-1"), GwInes.SITIO.y + 0.35)
	_suelo.global_position += p - Vector3(c.get_center().x, c.position.y, c.get_center().z)
	_suelo.visible = true

## Se levanta, la coge y tira del arranque.
func la_coge() -> void:
	con = "huye"
	_t = 0.0
	hechos["huye"] = 1
	al_lado(false)
	juego.damian.model.toma("motosierra")
	juego.damian._cur = ""

func corre() -> void:
	juego.damian.motor = true

# ------------------------------------------------------------------------------------------ 6: la puerta de la despensa
const P_DESP := "0:3:-7"
const P_SALIDA := "0:6:-7"
var _hoja: Node3D
var _astillas: CPUParticles3D
var _corte: MeshInstance3D
var _motor_p: AudioStreamPlayer3D
## ¿Está Evan dentro de la despensa?
func en_despensa() -> bool:
	var p: Vector3 = juego.player.global_position
	return p.x > 3.35 and p.x < 5.8 and absf(p.y - 0.8) < 1.0 and p.distance_to(GwSeis.DESP) < 3.4

func puerta() -> bool:
	if hechos.has("puerta") or con != "" or partida.prueba and not en_prueba:
		return false
	var d: Dictionary = juego.puertas.por_id(P_DESP)
	var dm: GwDamian = juego.damian
	if d.is_empty() or dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.DORMIDO] or _a_la_vista() or partida.preso:
		return false
	hechos["puerta"] = 1
	con = "puerta"
	_t = 0.0
	_hito = 0
	re.no_guarda = true
	return true
var _hito := 0

func _puerta_tick(delta: float) -> void:
	_t += delta
	var d: Dictionary = juego.puertas.por_id(P_DESP)
	var c: Vector3 = juego.puertas.centro(d)
	var dm: GwDamian = juego.damian
	var pl: AetherPlayerFP = juego.player
	var n := Vector3(1, 0, 0)            # hacia dentro de la despensa
	if juego.madre:
		juego.madre.t_proxima = maxf(juego.madre.t_proxima, 25.0)
		juego.madre._t_cita = maxf(juego.madre._t_cita, 60.0)
	if partida.preso or dm.estado == GwDamian.S.DORMIDO:
		re.no_guarda = false
		para()
		return
	match _hito:
		0:      # el portazo, con Evan dentro
			_hito = 1
			_escena_mia = true
			dm.escena = true
			dm.model.toma("motosierra")
			dm.planta = "0"
			dm.tarea = {}
			dm.velocity = Vector3.ZERO
			dm.global_position = Vector3(c.x, dm.y_de("0") + 0.02, c.z) - n * 1.15
			dm.rotation.y = atan2(n.x, n.z) + PI
			dm.model.otra_vez("sierra_quieto", 0.0)
			juego.puertas.abrir(d, false, Vector3.INF, 0.0, true)
			d["atrancada"] = true
			ZarekSonido.en(juego, "portazo", c, 10.0, 60.0, 0.9)
			pl.shake(2.0)
			partida.vibrar(250, 1.0)
			juego.evan.asustar(1.4)
			juego.ambiente.callar(4.0)
			var s: Dictionary = juego.puertas.por_id(P_SALIDA)
			if not s.is_empty():
				s["atrancada"] = false
				s["libre"] = true
		1:
			if _t > 1.8:
				_hito = 2
				_arranca(2)
				juego.aviso("Me ha encerrado.")
		2:      # la punta asoma
			if _t > 4.4:
				_hito = 3
				_monta_hoja(c, n)
				dm.aprieta = true
				dm.model.otra_vez("sierra_corta", 0.15)
				juego.evan.asustar(1.8)
				partida.vibrar(500, 1.0)
				pl.shake(3.0)
				juego.aviso("¡La otra puerta! ¡Por la cocina!")
		3:
			var k := clampf((_t - 4.4) / 6.4, 0.0, 1.0)
			_mueve_hoja(c, n, k)
			if dm.model.anim.current_animation != "sierra_corta" or not dm.model.anim.is_playing():
				dm.model.otra_vez("sierra_corta", 0.1)
			var lejos := pl.global_position.distance_to(c)
			if lejos < 7.0 and Engine.get_process_frames() % 8 == 0:
				pl.shake(1.1 * (1.0 - lejos / 8.0))
				partida.vibrar(60, 1.0 - lejos / 8.0)
			if k >= 1.0:
				_hito = 4
				_hoja.queue_free()
				_hoja = null
				d["atrancada"] = false
				juego.puertas.abrir(d, true, dm.global_position, 0.0, true)
				ZarekSonido.en(juego, "madera_rota", c, 10.0, 60.0, 0.8)
				ZarekSonido.en(juego, "damian_rugido", c, 8.0, 50.0, 0.9)
				pl.shake(3.0)
				dm.escena = false
				_escena_mia = false
				dm.aprieta = false
				dm._cur = ""
				dm.visto = pl.global_position
				dm.t_sin_ver = 0.0
				dm._t_sordo = 0.0
				dm.tregua = 0.0
				dm._t_desc = 0.0
				dm._poner(GwDamian.S.PERSIGUE)
		4:
			if _t > 14.0 and dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] or _t > 90.0:
				re.no_guarda = false
				_apaga()
				dm._da_tregua(0.8)
				partida.guardar()

func _monta_hoja(c: Vector3, n: Vector3) -> void:
	_hoja = Node3D.new()
	add_child(_hoja)
	var s: Node3D = (load(GwDamianModelo.RUTA + "arma_motosierra.glb") as PackedScene).instantiate()
	s.name = "s"
	_hoja.add_child(s)
	# la espada, hacia dentro; el motor queda al otro lado de la puerta
	_astillas = CPUParticles3D.new()
	_astillas.amount = 70
	_astillas.lifetime = 0.8
	_astillas.direction = (n + Vector3(0, 0.35, 0)).normalized()
	_astillas.spread = 32.0
	_astillas.gravity = Vector3(0, -7.0, 0)
	_astillas.initial_velocity_min = 1.0
	_astillas.initial_velocity_max = 3.6
	_astillas.angular_velocity_min = -500.0
	_astillas.angular_velocity_max = 500.0
	_astillas.particle_flag_rotate_y = false
	var b := BoxMesh.new()
	b.size = Vector3(0.028, 0.005, 0.009)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.46, 0.33, 0.2)
	m.roughness = 1.0
	b.material = m
	_astillas.mesh = b
	_astillas.scale_amount_min = 0.5
	_astillas.scale_amount_max = 1.7
	_hoja.add_child(_astillas)
	# el tajo que va dejando
	_corte = MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(1, 1, 1)
	var mc := StandardMaterial3D.new()
	mc.albedo_color = Color(0.01, 0.008, 0.006)
	mc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = mc
	_corte.mesh = q
	_corte.ignore_occlusion_culling = true
	_hoja.add_child(_corte)
	for g in s.find_children("*", "MeshInstance3D", true, false):
		(g as MeshInstance3D).ignore_occlusion_culling = true

const ALTO_0 := 0.72          # desde el centro de la puerta
const ALTO_1 := -0.45
func _mueve_hoja(c: Vector3, n: Vector3, k: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	# entra de un empujón, baja a tirones
	var mete := smoothstep(0.0, 0.05, k)
	var baja := clampf(k - 0.05, 0.0, 1.0) / 0.95
	baja = baja + sin(baja * 25.0) * 0.014
	var y := lerpf(ALTO_0, ALTO_1, clampf(baja, 0.0, 1.0))
	var lado := Vector3(-n.z, 0, n.x)
	var tie := Vector3(0, sin(t * 71.0), cos(t * 63.0)) * 0.006
	var o := c + Vector3(0, y, 0) + lado * 0.06 + tie
	var s: Node3D = _hoja.get_node("s")
	# el arma tiene el origen en el asa de atrás y la espada hacia +Y (armas.py); la punta, a unos 75 cm
	# en diagonal, para que se vea la espada entera; el motor (los primeros 42 cm) se queda al otro lado
	var e := (n + Vector3(0, 0.50 + 0.10 * sin(k * 17.0), 0) + lado * 0.45).normalized()
	var x := Vector3.UP.cross(e).normalized()
	s.global_transform = Transform3D(Basis(x, e, x.cross(e)), o - e * lerpf(0.90, 0.46, mete))
	_astillas.global_position = o + n * 0.05
	var alto := maxf(0.02, ALTO_0 - y)
	_corte.global_transform = Transform3D(Basis(n, Vector3.UP, -lado).scaled_local(Vector3(0.075, alto, 0.016)), c + Vector3(0, ALTO_0 - alto * 0.5, 0) + lado * 0.06)
