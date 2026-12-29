extends CharacterBody3D
class_name GwDamian
## Damian en GREYWOOD: su cuerpo (GwDamianModelo: máscara de retazos, abrigo, y hacha, machete o motosierra) recorriendo las rutas de
## patrulla del plano (marcas «pat»: planta baja, sótano y fuera), con su farol al cinto. Ve a Evan (cono, distancia
## según la linterna y si va agachado, y un rayo que no atraviesa muros ni puertas), le oye correr y oye las puertas.
## Persigue corriendo, abre las puertas que encuentra (de una patada si persigue), busca donde le perdió y vuelve a
## su ruta. Si le alcanza, levanta el hacha (medio segundo para apartarse) y pega: la salud, la captura y la derrota las
## lleva partida.gd. En los escondites no le ve, salvo si le vio meterse; pero aprende: los que Evan repite los revisa,
## y delante de uno escucha (hay que contener la respiración). También sigue las gotas de sangre.

enum S { DORMIDO, PATRULLA, INVESTIGA, PERSIGUE, VUELVE, GOLPE, CIEGO, REVISA, FUERA, ROMPE, RETIRA, ESCALERA, ACECHA }

const ANDA := 1.3
const INVESTIGA_V := 2.3
const CORRE := 4.1
## Persiguiendo corre casi como Evan: solo se le gana mientras dure el aliento, y hay que quitarse de su vista. (La huida del final lleva su
## propio ritmo, `prisa`.)
const CAZA_V := [4.15, 4.6, 4.95, 5.2]
func corre_v() -> float:
	var v: float = CAZA_V[partida.dif] if partida and prisa <= 1.0 else CORRE * prisa
	return v * (float([0.97, 1.0, 1.03, 1.05][partida.dif if partida else 1]) if ruge() else 1.0)
var furia := false          # el encierro y la huida: no se rinde ante una puerta
var prisa := 1.0            # la huida: corre más, no olvida, no se retira y casi no se para
const VE_LEJOS := 15.0

var juego: Node
var estado := S.DORMIDO
var rutas := {}            # planta -> [Vector3]
var planta := "0"
var ruta: Array = []
var i_ruta := 0
var dir_ruta := 1
var objetivo := Vector3.ZERO
var visto := Vector3.ZERO
var t_estado := 0.0
var t_sin_ver := 0.0
var t_atasco := 0.0
var t_activo := 0.0
var t_paso := 0.0
var t_gruñido := 6.0
var t_cambio := 0.0
var le_ve := false
var vio_esconderse := false
var atrapadas := 0
var model: GwDamianModelo
var _cur := ""
var escena := false          # lo lleva una escena (te agarra)
var _alterna := false        # un golpe con cada mano
var _motor: AudioStreamPlayer3D
var _motor_a: AudioStreamPlayer3D
var _t_desc := 0.0           # te ha visto: se planta, levanta la cabeza y ruge antes de correr
var _ult_desc := -99.0
var _abre := {}              # la puerta que está abriendo: {d, t, modo, da, dura, p, yaw}
var _saca := false           # te está sacando del escondite
var _t_echar := 0.0
var _fase_paso := 0.0
var farol: OmniLight3D
var musica: AudioStreamPlayer
var _musica_obj := -60.0
var _negro: ColorRect
var _rng := RandomNumberGenerator.new()
var partida: GwPartida
## Las plantas que el plano no traía: por arriba también anda (antes, en las dos plantas de arriba no había nadie).
const RUTAS_EXTRA := {
	"1": [[0.6, 7.2], [0.6, 4.0], [1.9, 2.5], [2.2, 1.2], [2.3, 0.5], [5.0, 0.5], [2.3, 0.5], [2.2, -4.4], [1.9, -6.2], [2.2, -4.4], [2.2, 1.2],
		[1.9, 2.5], [0.4, 3.6], [-2.0, 5.5], [-5.4, 5.5], [-6.6, 6.0], [-5.4, 5.5], [-2.0, 5.5], [0.6, 7.2]],
	"2": [[-0.3, -5.6], [-0.3, -0.4], [-0.4, -3.5], [-2.6, -3.5], [-5.4, -3.4], [-5.9, -2.2], [-8.6, -2.1], [-5.9, -2.2], [-5.4, -3.4],
		[-2.6, -3.5], [-0.3, -3.6], [-0.3, -5.6]],
}
## Lo que hace en la casa: en estos puntos de su ruta se para a trabajar (se le oye desde lejos). Cada una: planta,
## dónde se pone, hacia dónde mira, qué suena.
const TAREAS := [
	["0", Vector2(9.5, -7.0), Vector2(9.3, -5.2), "cortar"],
	["-1", Vector2(9.0, -7.6), Vector2(11.4, -5.5), "serrar"],
	["0", Vector2(10.8, 7.6), Vector2(9.9, 6.0), "servir"],
]
var tarea := {}            # {que, t, golpe}
var _t_habito := 0.0
var _luz_t := {}           # interruptor -> cuándo lo tocó
var _tarea_hecha := -1
var _dado := false           # el golpe en curso ya ha contado
var _t_ciego := 0.0
var _t_sangre := 0.0
var _t_descanso := 0.0
var _t_revisa := 0.0
## Le han dado: aturdido de pie («golpe»), en el suelo («caido»), con el pie en un cepo («cepo») o electrocutado
## («chispa»). Suma heridas; con bastantes se retira a curarse y tarda en volver (cada vez menos).
var fuera_modo := ""
var _t_fuera := 0.0
var heridas := 0.0
var retiradas := 0
var _puerta := {}            # la que está intentando tirar
var _t_golpe_puerta := 0.0
var _porrazos := 0
var inmune := 0.0
var _revisado := false
## Las escaleras por las que anda de verdad (de abajo arriba): persigue de una planta a otra, y en ellas puede resbalar.
const ESCALERAS := [
	{"a": "0", "b": "1", "pts": [[-3.0, 2.6], [-3.0, -3.3], [-2.4, -4.15], [2.3, -4.15]]},
	{"a": "1", "b": "2", "pts": [[2.45, -7.3], [2.45, -8.15], [-3.3, -8.15], [-3.3, -7.2]]},
	{"a": "-1", "b": "0", "pts": [[4.2, -7.8], [4.5, -6.9], [4.5, -1.4], [4.5, -0.2]]},
	# su túnel: del taller al cobertizo, y de ahí al bosque
	{"a": "-1", "b": "ext", "llano": true, "pts3": [Vector3(11.9, -2.58, -2.1), Vector3(13.4, -2.6, -2.1), Vector3(16.2, -2.66, -3.0), Vector3(19.0, -2.7, -6.4), Vector3(20.4, -2.7, -9.0),
		Vector3(22.4, -2.72, -11.3), Vector3(25.2, -2.68, -12.2), Vector3(28.6, -2.6, -12.6), Vector3(31.2, -2.48, -11.6), Vector3(31.4, -2.33, -9.9), Vector3(30.3, -2.13, -9.3), Vector3(29.6, -2.04, -9.3),
		Vector3(25.6, 0.03, -9.3), Vector3(24.95, 0.03, -8.7), Vector3(24.5, 0.03, -8.0), Vector3(22.6, 0.0, -8.0)]},
]
var _tramos := {}            # escalera -> {p: [Vector3], l}
var _esc := {}               # la que está subiendo o bajando: {k, s, dir, tras}
var _t_cojo := 0.0
var _tras_caza := false
var _respiro := 0.0          # después de una persecución tarda más en volver a tu planta
var _t_gota := 0.0

func construir(datos: Dictionary, j: Node) -> void:
	juego = j
	_rng.randomize()
	add_to_group("zarek_oyentes")
	collision_layer = 0
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.9
	cs.shape = cap
	cs.position.y = 0.95
	add_child(cs)
	for m in datos.get("marcas", []):
		if String(m.get("k", "")) != "pat" or not m.has("ruta"):
			continue
		var lv := String(m["lv"])
		var y := 0.0 if lv == "ext" else float(datos.get("niveles", {}).get(lv, {}).get("y", 0.0))
		var pts: Array = []
		for q in m["ruta"]:
			pts.append(Vector3(float(q[0]), y, float(q[1])))
		rutas[lv] = pts
	for lv in RUTAS_EXTRA:
		var y := float(datos.get("niveles", {}).get(lv, {}).get("y", 0.0))
		var pts: Array = []
		for q in RUTAS_EXTRA[lv]:
			pts.append(Vector3(float(q[0]), y, float(q[1])))
		rutas[lv] = pts
	camino = GwCamino.new()
	camino.cargar(juego)
	model = GwDamianModelo.new()
	model.rotation.y = PI
	add_child(model)
	model.choque.excluye = [get_rid(), juego.player.get_rid()] as Array[RID]
	model.toma("hacha")
	# la motosierra se oye antes de verla: al ralentí andando y acelerada cuando corre
	_motor = _reproductor_motor("gw_motosierra")
	_motor_a = _reproductor_motor("gw_motosierra_acelera")
	# el farol al cinto: su luz se ve venir por los pasillos y por debajo de las puertas
	farol = OmniLight3D.new()
	farol.light_color = Color(1.0, 0.62, 0.3)
	farol.light_energy = 1.6
	farol.omni_range = 6.5
	farol.omni_attenuation = 1.3
	farol.shadow_enabled = false
	farol.position = Vector3(-0.27, 1.0, 0.0)
	add_child(farol)
	musica = AudioStreamPlayer.new()
	musica.volume_db = -60.0
	add_child(musica)
	# el fundido cuando te atrapa
	var capa := CanvasLayer.new()
	capa.layer = 70
	add_child(capa)
	_negro = ColorRect.new()
	_negro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_negro.color = Color(0, 0, 0, 0)
	_negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_negro)
	gestos = GwDamianGestos.new(self)
	mente = GwMente.new()
	mente.name = "Mente"
	add_child(mente)
	mente.construir(self, juego)
	_dormir()
	# para fotos: GW_DAMIAN_EN="x,y,z,giro" (quieto, de guardia)
	var en := OS.get_environment("GW_DAMIAN_EN")
	if en != "":
		var v := en.split(",")
		global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
		rotation.y = float(v[3])
		visible = true
		estado = S.PATRULLA
		if v.size() > 5:
			model.toma(v[5])
		_animar(v[4] if v.size() > 4 else "idle")
		set_physics_process(false)
		set_meta("foto", true)

func _dormir() -> void:
	estado = S.DORMIDO
	_esc = {}
	_t_cojo = 0.0
	_abre = {}
	_saca = false
	_t_desc = 0.0
	if model:
		model.rotation.x = 0.0
		model.position = Vector3.ZERO
	visible = false
	_motor_tick(0.0)
	global_position = Vector3(0, -40, 0)
	set_physics_process(false)

## Aparece en la ruta de una planta, en el punto más lejos de Evan que no vea.
func aparecer(lv: String) -> void:
	if vive:
		return          # ya está en la casa: vendrá andando
	if not rutas.has(lv):
		return
	planta = lv
	_esc = {}
	ruta = rutas[lv]
	var pj: Vector3 = presa().global_position
	var mejor := 0
	var md := -1.0
	for k in ruta.size():
		var d: float = (ruta[k] as Vector3).distance_to(pj)
		if d > md and not _ve_punto(ruta[k] + Vector3(0, 1.6, 0), pj + Vector3(0, 1.5, 0)):
			md = d
			mejor = k
	i_ruta = mejor
	global_position = ruta[mejor] + Vector3(0, 0.05, 0)
	_cam = PackedVector2Array()
	_cam_p = Vector3.INF
	visible = true
	tarea = {}
	_tarea_hecha = -1
	_abre = {}
	_cur = ""
	_coge_arma(lv)
	set_physics_process(true)
	_poner(S.PATRULLA)

func _reproductor_motor(n: String) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	if ZarekSonido.hay(n):
		var st: AudioStreamOggVorbis = ZarekSonido.uno(n).duplicate()
		st.loop = true
		a.stream = st
	a.unit_size = 7.0
	a.max_distance = 80.0
	a.volume_db = -60.0
	a.position = Vector3(0, 1.1, -0.4)
	add_child(a)
	return a

## (sierra.gd) El motor en marcha; apretando el gatillo.
var motor := false
var aprieta := false
var _t_nota_motor := 0.0
func ruge() -> bool:
	return motor and model.arma == "motosierra"

func _motor_tick(delta: float) -> void:
	var si: bool = visible and model.arma == "motosierra" and (motor or not vive)
	if si and partida and delta > 0.0:
		# de cerca se nota en las manos y en el suelo
		var le := presa().global_position.distance_to(global_position)
		_t_nota_motor -= delta
		if le < 9.0 and _t_nota_motor <= 0.0:
			_t_nota_motor = 0.16
			var kk := 1.0 - le / 9.5
			partida.vibrar(70, 0.25 + 0.75 * kk)
			presa().shake(0.55 * kk * kk)
	var fuerte: bool = si and aprieta or si and estado in [S.PERSIGUE, S.GOLPE, S.ROMPE] or si and estado == S.ESCALERA and int(_esc.get("tras", 0)) == S.PERSIGUE
	for q in [[_motor, si and not fuerte, -3.0], [_motor_a, fuerte, 2.0]]:
		var a: AudioStreamPlayer3D = q[0]
		a.volume_db = move_toward(a.volume_db, q[2] if q[1] else -60.0, delta * (220.0 if q[1] else 110.0)) if delta > 0.0 else -60.0
		if q[1] and not a.playing and a.is_inside_tree():
			a.play()
		elif a.playing and a.volume_db <= -59.0:
			a.stop()

## Qué lleva esta vez. Nunca cambia de arma delante de Evan: solo al aparecer.
func _coge_arma(lv: String) -> void:
	if not _con_arma:
		return
	if partida and partida.aparte() and partida.relato.sierra:      # en la historia, la que toca en cada parte
		var con_radio := dia.size() == 1 and String(dia[0][3]) == "jugar"
		model.toma("" if con_radio else partida.relato.sierra.arma())
		partida.relato.sierra.al_lado(con_radio)
		return
	var n: String = ["hacha", "machete"][_rng.randi() % 2]
	if furia:
		n = "motosierra"
	elif prisa > 1.0:
		n = "hacha"
	elif partida and partida.cap >= 5 and not partida.aparte() and _rng.randf() < (0.4 if lv == "-1" else 0.15):
		n = "motosierra"
	model.toma(n)
	if n == "motosierra":
		ZarekSonido.en(self, "gw_motosierra_arranca", global_position + Vector3(0, 1.1, 0), 6.0, 70.0)
var _con_arma := true

# ================================================================================================== a quién sigue
## Todos los que se pueden perseguir. Hoy, solo Evan; en una partida con amigos, cada jugador se apunta al grupo
## «gw_jugadores» y Damian va a por el que tiene más cerca (o al que ya perseguía, si no se le ha escapado).
var _presa: AetherPlayerFP
func presa() -> AetherPlayerFP:
	if _presa and is_instance_valid(_presa) and (estado in [S.PERSIGUE, S.GOLPE] or Engine.get_physics_frames() == _presa_f):
		return _presa
	_presa_f = Engine.get_physics_frames()
	var l := get_tree().get_nodes_in_group("gw_jugadores") if is_inside_tree() else []
	if l.size() < 2:
		_presa = juego.player
		return _presa
	var md := 1e9
	for n: Node3D in l:
		var d := n.global_position.distance_to(global_position) + absf(n.global_position.y - global_position.y) * 4.0
		if d < md:
			md = d
			_presa = n as AetherPlayerFP
	return _presa
var _presa_f := -1

# ================================================================================================== vive en la casa
## Con `vive`, Damian está siempre en algún sitio concreto de la casa y va andando a todas partes: nunca aparece ni se
## borra. Su día es este, siempre en el mismo orden: por eso se puede aprender. [planta, dónde se pone, hacia dónde mira,
## qué hace, segundos]
var vive := false
const DIA := [
	["-1", Vector2(9.0, -7.6), Vector2(11.4, -5.5), "serrar", 42.0],
	["0", Vector2(9.3, -3.62), Vector2(9.3, -5.2), "cortar", 38.0],      # de espaldas a la puerta: antes la miraba de frente y no había quien se acercase
	["0", Vector2(9.3, 3.3), Vector2(9.3, 5.4), "servir", 24.0],
	["0", Vector2(-0.5, 7.55), Vector2(-0.5, 9.0), "cadena", 7.0],         # ¿sigue cerrada?
	["0", Vector2(7.7, -7.7), Vector2(7.0, -8.4), "olla", 13.2],           # llena el plato
	["1", Vector2(-3.12, 5.5), Vector2(-6.0, 5.5), "mama", 9.4],           # lo deja, llama, espera
	["1", Vector2(-2.45, 5.35), Vector2(-6.0, 5.5), "cena", 62.0],         # cena con ella, cada uno a un lado de la puerta, y se duerme
	["1", Vector2(-2.75, 5.1), Vector2(-4.0, 5.1), "recoge", 4.3],       # el plato vacío de la otra vez
	["0", Vector2(7.5, -2.62), Vector2(7.43, -1.5), "friega", 17.0],
	["0", Vector2(-0.5, -6.8), Vector2(-0.5, -9.0), "mirar", 6.0],
]
## Mientras Evan busca la llave de su cinto: casi todo el rato en la cocina y en el comedor, siempre de espaldas a la puerta. La ocasión vuelve
## cada minuto y medio, no cada cinco.
const DIA_LLAVE := [
	["-1", Vector2(9.0, -7.6), Vector2(11.4, -5.5), "serrar", 24.0],
	["0", Vector2(9.3, -3.62), Vector2(9.3, -5.2), "cortar", 60.0],
	["0", Vector2(9.3, 3.3), Vector2(9.3, 5.4), "servir", 34.0],
	["0", Vector2(9.3, -3.62), Vector2(9.3, -5.2), "cortar", 60.0],
	["0", Vector2(9.3, 3.3), Vector2(9.3, 5.4), "servir", 34.0],
]
var dia: Array = DIA
## Trabajando, con el ruido del cuchillo y la cabeza baja, no se entera de lo que pasa a su espalda.
func distraido() -> bool:
	if mente and mente.atras > 0.0 and mente.atras < 2.3:
		return false
	return trabaja() or estado == S.PATRULLA and carga != ""      # con el plato en la mano mira el plato: así se le puede seguir
func trabaja() -> bool:
	return estado == S.PATRULLA and not tarea.is_empty() and String(tarea["que"]) in ["cortar", "servir", "serrar", "olla", "friega", "cena"]
var i_dia := 0
var _cita := {}              # adónde va ahora: {lv, p, m, que, t}
var _t_sordo := 0.0          # acaba de dejarte: unos segundos sin fijarse en nada
var _t_cita := 0.0

# ---- el respiro. El miedo se gasta si está siempre encima: después de cada encuentro (o de un rato rondándote) hace su vida en otra parte de la
# casa, y oye peor. Nunca se borra: si vas a donde está, está.
var tregua := 0.0
var _rondando := 0.0
var _t_aparta := 0.0
var _sin_nada := 0.0          # segundos seguidos sin tenerte cerca (para medir)
func _da_tregua(k := 1.0) -> void:
	var antes := _cita if String(_cita.get("que", "")) == "rabia" else {}
	if not vive or prisa > 1.0 or _me_buscan():
		return
	tregua = maxf(tregua, [390.0, 300.0, 185.0, 95.0][partida.dif if partida else 1] * k)
	_rondando = 0.0
	manda(_parte_lejos(), minf(tregua, 70.0) if dia.size() > 4 else -1.0)
	if not antes.is_empty():          # primero los puñetazos; luego, a lo suyo
		_vuelta = {"cita": _cita}
		_cita = antes

## Cuando la historia pide encontrarle (la llave de su cinto), sigue su día sin esquivar a nadie.
func _me_buscan() -> bool:
	return partida != null and partida.relato.activa and partida.relato.fase == GwRelato.F.LLAVE

## Dónde tiene Evan lo siguiente que hacer: durante el respiro, Damian tampoco se pone ahí.
func _meta_de_evan() -> Vector3:
	if partida == null or not partida.relato.activa or not GwRelato.PASOS.has(partida.relato.fase):
		return Vector3.INF
	var q: Array = GwRelato.PASOS[partida.relato.fase]
	for x in juego.datos.get("salas", []):
		if String(x["lv"]) == String(q[4]) and String(x["n"]) == String(q[5]):
			var c := Vector2.ZERO
			for z in x["p"]:
				c += Vector2(float(z[0]), float(z[1])) / (x["p"] as Array).size()
			return Vector3(c.x, y_de(String(q[4])), c.y)
	return Vector3.INF

## La parte de su día que queda más lejos de Evan y de adonde va Evan.
func _parte_lejos() -> int:
	var me := 0
	var md := -1.0
	var ps: Array[Vector3] = [presa().global_position]
	var meta := _meta_de_evan()
	if meta != Vector3.INF:
		ps.append(meta)
	for i in dia.size():
		var l := String(dia[i][0])
		var q: Vector2 = dia[i][1]
		var d := 1e9
		for z: Vector3 in ps:
			d = minf(d, Vector2(q.x - z.x, q.y - z.z).length() + (16.0 if absf(y_de(l) - z.y) > 2.0 else 0.0))
		if l == planta:
			d += 4.0
		# las plantas por las que Evan tiene que pasar para llegar, tampoco: se lo encontraba en la escalera
		if meta != Vector3.INF and absf(meta.y - ps[0].y) > 2.0 and y_de(l) > minf(meta.y, ps[0].y) + 1.0 and y_de(l) < maxf(meta.y, ps[0].y) + 1.0:
			d -= 9.0
		if String(dia[i][3]) == "mirar":       # plantado en un pasillo cinco minutos, no: donde trabaja
			d -= 14.0
		elif String(dia[i][3]) in ["mama", "cena", "recoge", "friega", "cadena"]:
			d -= 60.0
		if d > md:
			md = d
			me = i
	return me

## Lo siguiente de su día. En el respiro no sigue: se busca otro sitio donde no estorbe y se queda.
func _siguiente() -> void:
	if gestos and not dia.is_empty():
		gestos.acaba(String(dia[i_dia % dia.size()][3]))
	if _tras_falta:
		_tras_falta = false
		_vuelta = {}
		manda(0)
		mente.siente("comida")
		if _rabia():
			var r := _cita
			manda(0)
			_vuelta = {"cita": _cita}
			_cita = r
		return
	if _vuelta.has("cita"):          # había vuelto a por algo: sigue con lo de antes
		_cita = _vuelta["cita"]
		_vuelta = {}
		_t_cita = 0.0
		return
	var sig := (i_dia + 1) % dia.size()
	if tregua > 15.0 and dia.size() > 4 and not _me_buscan() and carga == "":
		# en el respiro sigue su día, salvo que lo siguiente le lleve a donde está Evan o adonde va
		if _estorba(_cita_de(dia[sig])["p"]):
			manda(_parte_lejos(), minf(tregua, 60.0))
			return
	var que := String(dia[i_dia][3])
	if que == "mama" and dia == DIA and _rut() and not _rut().cena_juntos() and String(dia[sig][3]) == "cena":
		sig = (sig + 1) % dia.size()
	i_dia = sig
	_cita = _cita_de(dia[i_dia])
	_t_cita = 0.0
	_andado = 0.0
	if _con_madre() and _rut():
		_rut().acaba(que, String(_cita["que"]))
	_sortea()

## ¿Su día de ahora incluye darle de comer a ella?
func _con_madre() -> bool:
	return dia == DIA or dia == GwInes.DIA_SEIS

func _rut() -> GwRutina:
	return partida.relato.rutina if partida and partida.relato.activa else null

## ¿Ese sitio está donde está Evan, o donde tiene lo siguiente que hacer?
func _estorba(p: Vector3) -> bool:
	var pj := presa().global_position
	var meta := _meta_de_evan()
	return p.distance_to(pj) < 11.0 and absf(p.y - pj.y) < 2.2 or meta != Vector3.INF and p.distance_to(meta) < 8.0 and absf(p.y - meta.y) < 2.2

# ---- lo que lleva en la mano (carne del taller, el plato de su madre, el vacío)
var carga := ""
func coge_carga(ruta: String, tam: float) -> void:
	carga = ruta
	model.lleva(ruta, tam, true)
	_cur = ""
func deja_carga() -> void:
	carga = ""
	model.suelta_izq()
	_cur = ""

# ---- no es un reloj: a mitad de camino se para a escuchar, se queda mirando a la nada o vuelve a por algo que se ha dejado
var _pausa := 0.0
var _pausa_a := "idle"
var _pausa_m := Vector3.INF
var _vuelta := {}
var _andado := 0.0
var _percance := ""
var _percance_en := 0.0
func _sortea() -> void:
	_percance = ""
	if not _con_madre() or _me_buscan() or tregua > 0.0 and _rng.randf() < 0.5:
		return
	var u := _rng.randf()
	_percance_en = _rng.randf_range(2.5, 7.0)
	if u < 0.16 and carga == "":
		_percance = "olvido"
	elif u < 0.34:
		_percance = "quieto"
	elif u < 0.46:
		_percance = "escucha"

func _percance_tick() -> void:
	var que := _percance
	_percance = ""
	match que:
		"olvido":
			if (_cita["p"] as Vector3).distance_to(global_position) < 5.0 or _desde == Vector3.INF or String(_cita["lv"]) != planta:
				return
			_pausa = 2.1
			_pausa_a = "idle"
			_pausa_m = Vector3.INF
			_vuelta = {"cita": _cita}
			_cita = {"lv": planta, "p": _desde, "m": _desde_m, "que": "mirar", "t": 4.5}
			_t_cita = 0.0
			ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 1.7, 0), -8.0, 16.0, 0.8)
		"quieto":
			_pausa = _rng.randf_range(4.0, 8.5)
			_pausa_a = "idle"
			_pausa_m = Vector3.INF
			ZarekSonido.en(self, "damian_resp", global_position + Vector3(0, 1.7, 0), -6.0, 16.0, 0.75)
		"escucha":
			_pausa = 3.6
			_pausa_a = "idle"
			_pausa_m = juego.madre.global_position + Vector3(0, 1.5, 0) if juego.madre else Vector3.INF
var _desde := Vector3.INF
var _desde_m := Vector2.ZERO

## Su madre golpea el suelo: se para, levanta la cabeza hacia ella y va a la olla.
func oye_a_su_madre(p: Vector3) -> void:
	_pausa = 3.4
	_pausa_a = "idle"
	_pausa_m = p + Vector3(0, 1.0, 0)
	if carga != "":
		if "carne" in carga:
			_rut().carne.visible = true
		deja_carga()
	_vuelta = {}
	_percance = ""
	manda(4)

var mente: GwMente
var gestos: GwDamianGestos
var _t_rabia := false        # le han engañado: en cuanto vuelva a lo suyo, la paga con la pared
var _tras_falta := false     # la carne no está donde la dejó
## Se para, mira hacia p y piensa: olfatea, se rasca, busca con la mirada.
func piensa(p: Vector3, como: String, t: float) -> void:
	_pausa = t
	_pausa_a = como
	_pausa_m = p
	_cur = ""
	if como == "rasca" and mente:
		mente._rasca.call_deferred()
func _cita_corta() -> void:
	tarea = {}
	_t_escucha = 0.0
	if estado in [S.INVESTIGA, S.ACECHA]:
		_poner(S.PATRULLA)

## Ha visto que alguien ha tocado algo (una puerta abierta que él deja cerrada, una luz).
func le_extrana(p: Vector3, hace: float) -> void:
	_pausa = 1.9
	_pausa_a = "idle"
	_pausa_m = p
	if mente:
		mente.siente("pista")
	ZarekSonido.en(self, "damian_olfatea", global_position + Vector3(0, 1.7, 0), -4.0, 18.0)
	if hace > 100.0 or tregua > 0.0 or _me_buscan() or carga != "" or partida == null or _rng.randf() > [0.1, 0.3, 0.5, 0.7][partida.dif]:
		return
	partida.consejo("extrana", "Ha encontrado algo que has tocado tú: una puerta abierta, una luz. Cierra y apaga lo que dejes atrás, o vendrá a mirar.")
	var v := p - global_position
	v.y = 0.0
	var q := Vector3(p.x, global_position.y, p.z) + v.normalized() * 2.6
	get_tree().create_timer(1.9, false).timeout.connect(func():
		if estado == S.PATRULLA and _sosp <= 0.0 and carga == "":
			objetivo = q
			_revisado = false
			_registra = 1 if partida.dif >= 1 else 0
			_poner(S.INVESTIGA))

func _tregua_tick(delta: float, pj: Vector3) -> void:
	# su día cambia mientras Evan busca la llave
	if vive and _me_buscan() != (dia == DIA_LLAVE) and dia in [DIA, DIA_LLAVE] and estado == S.PATRULLA and _esc.is_empty():
		dia = DIA_LLAVE if _me_buscan() else DIA
		if tarea.is_empty():
			manda(1 if _me_buscan() else 0)
		else:
			i_dia = 0
	tregua = maxf(0.0, tregua - delta)
	if tregua > 0.0 and _me_buscan():      # ahora es Evan quien va a por él: sigue su día, que no se quede horas encerrado en el taller
		tregua = 0.0
		if not tarea.is_empty():
			tarea["t"] = minf(float(tarea["t"]), 25.0)
		if _cita.has("t"):
			_cita["t"] = minf(float(_cita["t"]), 30.0)
	var d := pj.distance_to(global_position)
	# en el respiro, si Evan viene hacia donde trabaja o lo siguiente que tiene que hacer está ahí, se va a otra parte antes de cruzarse
	_t_aparta -= delta
	if tregua > 20.0 and dia.size() > 4 and _t_aparta <= 0.0 and estado == S.PATRULLA and _sosp <= 0.0 and _esc.is_empty() and not _me_buscan():
		_t_aparta = 4.0
		var meta := _meta_de_evan()
		var cita: Vector3 = _cita.get("p", global_position)
		var estorba := cita.distance_to(pj) < 11.0 and absf(cita.y - pj.y) < 2.2 or meta != Vector3.INF and cita.distance_to(meta) < 8.0 and absf(cita.y - meta.y) < 2.2
		if estorba and carga == "":
			var k := _parte_lejos()
			if k != i_dia:
				_t_aparta = 25.0
				manda(k, minf(tregua, 60.0))
	_sin_nada = 0.0 if d < 14.0 and absf(pj.y - global_position.y) < 2.2 else _sin_nada + delta
	if estado in [S.PATRULLA, S.VUELVE] and tarea.is_empty() and tregua <= 0.0 and d < 12.0 and absf(pj.y - global_position.y) < 2.2 and _sosp <= 0.0:
		_rondando += delta
		if _rondando > [18.0, 26.0, 40.0, 60.0][partida.dif if partida else 1]:
			_da_tregua(0.5)
	else:
		_rondando = maxf(0.0, _rondando - delta * 0.2)

## Entra en la casa haciendo ya lo que toca (parte 0 = el taller).
func vivir(parte := 0) -> void:
	vive = true
	_t_descanso = 0.0
	parte = parte % maxi(1, dia.size())
	i_dia = parte
	var c: Array = dia[parte]
	planta = String(c[0])
	ruta = rutas[planta]
	_esc = {}
	tarea = {}
	_abre = {}
	_cur = ""
	global_position = Vector3((c[1] as Vector2).x, y_de(planta) + 0.03, (c[1] as Vector2).y)
	i_ruta = _punto_ruta_cercano()
	_cam = PackedVector2Array()
	_cam_p = Vector3.INF
	visible = true
	_coge_arma(planta)
	set_physics_process(true)
	estado = S.PATRULLA
	_cita = _cita_de(c)
	_pausa = 0.0
	_vuelta = {}
	_percance = ""
	_banco = {}
	_sale_a = Vector3.INF
	model.suelta_der()
	model.recoge_arma(0.01)
	if carga != "":
		deja_carga()
	if dia == DIA and String(c[3]) == "mama" and _rut():
		coge_carga(GwRutina.CARGA["mama"][0], GwRutina.CARGA["mama"][1])

## La altura del suelo de cada planta (fuera, la del claro).
func y_de(lv: String) -> float:
	return 0.0 if lv == "ext" else float(juego.datos["niveles"][lv]["y"])

func _cita_de(c: Array) -> Dictionary:
	var y := y_de(String(c[0]))
	return {"lv": String(c[0]), "p": Vector3((c[1] as Vector2).x, y, (c[1] as Vector2).y), "m": c[2], "que": String(c[3]), "t": float(c[4]) * (_rng.randf_range(0.75, 1.35) if _con_madre() and not String(c[3]) in ["mama", "recoge", "cadena"] else 1.0)}

## Deja lo que hacía y se va a otra parte de su día (andando). `t`: cuánto se queda allí.
func manda(parte: int, t := -1.0) -> void:
	i_dia = parte
	_cita = _cita_de(dia[parte])
	if t > 0.0:
		_cita["t"] = t
	_t_cita = 0.0
	tarea = {}
	_vuelta = {}
	_percance = ""
	_cur = ""

func _vida_tick(delta: float) -> void:
	if _pausa > 0.0:
		_pausa -= delta
		velocity = Vector3.ZERO
		_animar(_pausa_a if carga == "" else "idle")
		if _pausa_m != Vector3.INF and Vector2(_pausa_m.x - global_position.x, _pausa_m.z - global_position.z).length() > 0.6:
			rotation.y = inercia.giro(rotation.y, atan2(_pausa_m.x - global_position.x, _pausa_m.z - global_position.z) + PI, 1.6, delta)
		return
	_pausa_m = Vector3.INF
	# las puertas suyas las vuelve a cerrar con llave
	if juego.puertas and Engine.get_physics_frames() % 30 == 0:
		for dd in juego.puertas.puertas:
			if dd.get("suya", false) and dd["abierta"] and not dd.get("libre", false):
				var c: Vector3 = juego.puertas.centro(dd)
				var lejos := Vector2(c.x - global_position.x, c.z - global_position.z).length()
				if absf(c.y - global_position.y - 1.1) < 1.5 and lejos > 1.6 and lejos < 6.0:
					juego.puertas.abrir(dd, false)
	if not tarea.is_empty():
		_tarea_tick(delta)
		if tarea.is_empty():
			if _banco.is_empty():
				_siguiente()
			else:
				_banco["sig"] = true
		return
	if not _banco.is_empty():
		_banco_sale(delta)
		return
	if _cita.is_empty():
		_cita = _cita_de(dia[i_dia])
		_t_cita = 0.0
	_t_cita += delta
	if _cita.has("lim") and _t_cita > float(_cita["lim"]):
		_siguiente()
		return
	if _t_cita > 95.0:          # algo le corta el paso: lo deja para luego
		i_dia = (i_dia + 1) % dia.size()
		_cita = {}
		return
	if String(_cita["lv"]) != planta:
		var k := sig_escalera(planta, String(_cita["lv"]))
		if k < 0:
			_cita = {}
			i_dia = (i_dia + 1) % dia.size()
			return
		_hacia_escalera(k, ANDA, delta, S.PATRULLA)
		return
	_andado += delta
	if _percance != "" and _andado > _percance_en and _abre.is_empty():
		_percance_tick()
		if _pausa > 0.0:
			return
	if _ir(_cita["p"], ANDA, delta):
		if estado != S.PATRULLA:
			return
		_percance = ""
		_desde = _cita["p"]
		_desde_m = _cita["m"]
		tarea = {"i": -1, "que": _cita["que"], "t": float(_cita["t"]), "golpe": 0.4, "m": _cita["m"]}
		if String(_cita["que"]) == "olla" and _rut() and _rut().robada:
			_rut().robada = false
			tarea["que"] = "falta"
			tarea["t"] = 8.4
			_tras_falta = true
			return
		_banco_empieza()
		if _banco.is_empty() and _rut():
			_rut().empieza(String(_cita["que"]))

# ================================================================================================== el sitio exacto donde trabaja
## Se arrima a la mesa, a la olla o al fregadero hasta que las manos llegan; si le hacen falta las dos, apoya el arma en el mueble y al acabar la
## coge. [qué, planta, dónde pone los pies, hacia dónde mira, si suelta el arma]
const BANCOS := [
	["cortar", "0", Vector2(9.3, -4.22), Vector2(9.3, -6.0), false],
	["cortar", "0", Vector2(4.75, -6.37), Vector2(4.75, -5.0), false],
	["olla", "0", Vector2(6.92, -7.78), Vector2(6.92, -9.0), true],
	["friega", "0", Vector2(7.43, -2.24), Vector2(7.43, -1.0), true],
	["cadena", "0", Vector2(-0.55, 8.32), Vector2(-0.55, 10.0), false],
	["recoge", "1", Vector2(-3.10, 5.1), Vector2(-4.5, 5.1), false],
]
const CORTA_T := [0.62, 1.50, 2.38]
const POSA_T := 0.92
var _banco := {}
var _sale_a := Vector3.INF
var _t_sale := 0.0
func _banco_empieza() -> void:
	var que := String(tarea["que"])
	if model.arma == "motosierra" or que == "cortar" and model.arma == "":
		return
	var x: Array = []
	if _cita.has("banco"):
		x = _cita["banco"]
		for k in ["it", "puerta", "anim"]:
			if _cita.has(k):
				tarea[k] = _cita[k]
	else:
		for z in BANCOS:
			if z[0] == que and z[1] == planta and (z[2] as Vector2).distance_to(Vector2(global_position.x, global_position.z)) < 1.7:
				x = z
	if x.is_empty():
		return
	tarea["m"] = x[3]
	_banco = {"p": x[2], "m": x[3], "libre": x[4], "base": Vector2(global_position.x, global_position.z), "fase": "va", "t": 0.0, "que": que}

## Unos pasos cortos hasta un punto; true cuando está y mira a donde debe.
func _arrima(p: Vector2, m: Vector2, delta: float) -> bool:
	var a := Vector2(global_position.x, global_position.z)
	var d := p - a
	var hacia := m - p if d.length() < 0.22 else d
	var yaw := atan2(hacia.x, hacia.y) + PI
	rotation.y = inercia.giro(rotation.y, yaw, 5.0, delta)
	var falta := absf(wrapf(yaw - rotation.y, -PI, PI))
	velocity = Vector3.ZERO
	if d.length() > 0.012:
		var q := a + d.limit_length(delta * 0.75 * lerpf(1.0, 0.25, clampf((falta - 0.5) / 1.5, 0.0, 1.0)))
		global_position = Vector3(q.x, global_position.y, q.y)
		_andar(0.75)
		return false
	_animar("idle")
	return falta < 0.10 and d.length() <= 0.012

func _banco_fase(f: String) -> void:
	_banco["fase"] = f
	_banco["t"] = 0.0
	_banco["hecho"] = false

func _banco_tick(delta: float) -> void:
	_banco["t"] = float(_banco["t"]) + delta
	var t := float(_banco["t"])
	velocity = Vector3.ZERO
	match String(_banco["fase"]):
		"va":
			if _arrima(_banco["p"], _banco["m"], delta) or t > 5.0:
				if _rut():
					_rut().empieza(String(_banco["que"]))
				if _banco["libre"] and model.arma != "":
					_banco_fase("posa")
					model.otra_vez("posa", 0.3)
					_cur = "posa"
				else:
					_banco_fase("hace")
		"posa":
			if not _banco["hecho"] and t >= POSA_T:
				_banco["hecho"] = true
				model.posa_arma(y_de(planta))
				ZarekSonido.en(self, "golpe_madera", global_position + global_basis.x * 0.4 + Vector3(0, 0.3, 0), -12.0, 14.0, 1.2)
			if t > model.dura("posa") - 0.15:
				_banco_fase("hace")
		"coge":
			if not _banco["hecho"] and t >= model.dura("posa") - POSA_T:
				_banco["hecho"] = true
				model.recoge_arma()
				ZarekSonido.en(self, "gw_arrastre", global_position + Vector3(0, 0.3, 0), -14.0, 12.0, 1.4)
			if t > model.dura("posa") - 0.1:
				model.recoge_arma(0.1)
				_banco_fase("vuelve")
		"vuelve":
			if _arrima(_banco["base"], _banco["base"] * 2.0 - (_banco["p"] as Vector2), delta) or t > 4.0 or Vector2(global_position.x, global_position.z).distance_to(_banco["base"]) < 0.05:
				_banco = {}

## Ha acabado: deja lo que tenía en las manos, coge el arma y se aparta.
func _banco_acaba() -> void:
	if _rut():
		_rut().deja(String(_banco["que"]))
	model.suelta_der()
	if carga == "":
		model.suelta_izq()
	if model.posada:
		_banco_fase("coge")
		model.al_reves("posa", 0.3)
		_cur = "posa_r"
	else:
		_banco_fase("vuelve")

func _banco_sale(delta: float) -> void:
	if Vector2(global_position.x, global_position.z).distance_to(_banco["p"]) > 2.0:       # algo se lo ha llevado de ahí
		_banco_corta()
		return
	if String(_banco["fase"]) in ["va", "posa", "hace"]:
		_banco_acaba()
	if String(_banco.get("fase", "")) == "vuelve" and _banco.get("sig", false):
		_banco["sig"] = false
		_siguiente()
	_banco_tick(delta)

## Lo interrumpen (te ha oído, algo le cae encima): el arma otra vez en la mano y un paso atrás.
func _banco_corta() -> void:
	if _banco.is_empty():
		return
	if Vector2(global_position.x, global_position.z).distance_to(_banco["p"]) < 2.0:
		_sale_a = Vector3(_banco["base"].x, 0, _banco["base"].y)
		_t_sale = 0.7
		if _rut():
			_rut().deja(String(_banco["que"]))
	_banco = {}
	model.suelta_der()
	if carga == "":
		model.suelta_izq()
	model.recoge_arma(0.28)

## ¿Acaba de pasar por el segundo x de la animación n?
var _an_n := ""
var _an_a := 0.0
var _an_b := 0.0
func _reloj(n: String) -> void:
	var a := model.anim.current_animation_position if model.anim.current_animation == n else 0.0
	_an_a = _an_b if _an_n == n else 0.0
	_an_b = a
	_an_n = n
func _pasa(x: float) -> bool:
	return _an_a < x and _an_b >= x if _an_b >= _an_a else x > _an_a or x <= _an_b

func _banco_hace(delta: float) -> void:
	var que := String(tarea["que"])
	var o := global_position + Vector3(0, 1.0, 0)
	var f := -global_basis.z
	match que:
		"cortar":
			_animar("corta")
			_reloj("corta")
			for x: float in CORTA_T:
				if _pasa(x):
					ZarekSonido.en(self, "golpe_madera", o + f * 0.45, 3.0, 34.0, _rng.randf_range(0.68, 0.76))
					ZarekSonido.en(self, "carne", o + f * 0.45, 0.0, 22.0, _rng.randf_range(0.85, 0.98))
			if _pasa(3.4):
				ZarekSonido.en(self, "carne", o + f * 0.45, -9.0, 14.0, 0.7)
		"olla":
			if not tarea.has("cosas"):
				tarea["cosas"] = true
				model.lleva("greywood/hogar/plato_comido", 0.24, true)
				model.lleva_der("zarek/objetos/coci_old_spoon", 0.36)
				model.desde(model._der, GwRelato.OLLA + Vector3(0.08, 0.16, 0.05), 0.4)
				if _rut():
					model.desde(model._cosa, _rut().PLATO_COCINA, 0.4)
			_animar("llena")
			_reloj("llena")
			if _pasa(0.52):
				ZarekSonido.en(self, "chapoteo", GwRelato.OLLA + Vector3(0, 0.2, 0), -5.0, 18.0, _rng.randf_range(1.0, 1.2))
			if _pasa(2.2):
				ZarekSonido.en(self, "carne", GwRelato.OLLA + Vector3(0, 0.2, 0), -2.0, 20.0, _rng.randf_range(0.9, 1.05))
				if not tarea.has("lleno"):
					tarea["lleno"] = true
					model.lleva("greywood/hogar/plato_guiso", 0.24, true)
		"friega":
			if not tarea.has("cosas"):
				tarea["cosas"] = true
				model.lleva("greywood/hogar/plato_comido", 0.24, true)
				if _rut():
					model.desde(model._cosa, _rut().sucios.global_position + Vector3(0, 0.08, 0), 0.45)
				ZarekSonido.en(self, "grifo", GwRutina.FREGADERO, -4.0, 26.0, 1.0)
			_animar("friega")
			_reloj("friega")
			for x: float in [0.35, 1.05, 1.75, 2.45, 5.2]:
				if _pasa(x):
					ZarekSonido.en(self, "gw_rascar", o + f * 0.5, -14.0, 12.0, _rng.randf_range(1.2, 1.4))
			if _pasa(3.7):
				ZarekSonido.en(self, "chapoteo", GwRutina.FREGADERO, -7.0, 18.0, _rng.randf_range(1.0, 1.3))
			if _pasa(4.7):
				ZarekSonido.en(self, "gw_loza", GwRutina.FREGADERO, -10.0, 18.0, 1.1)
		"cadena":
			if not tarea.has("cosas"):
				tarea["cosas"] = true
				model.otra_vez("jala", 0.3)
				_cur = "jala"
			if _cur == "jala":
				_reloj("jala")
				for x: float in [0.72, 1.32]:
					if _pasa(x):
						ZarekSonido.en(self, "cadenas", GwRelato.CADENA, 0.0, 34.0, _rng.randf_range(0.9, 1.05))
						juego.puertas.tiembla(juego.puertas.por_id("0:-0.5:9"), 0.7)
				if _an_b >= model.dura("jala") - 0.05:
					_animar("olfatea")
					ZarekSonido.en(self, "damian_olfatea", o + Vector3(0, 0.7, 0), -4.0, 20.0)
		"recoge":
			if not tarea.has("cosas"):
				tarea["cosas"] = true
				if _rut() == null or not _rut().hay_vacio():
					tarea["t"] = 0.0
					return
				model.otra_vez("recoge", 0.3)
				_cur = "recoge"
			_reloj("recoge")
			if _pasa(1.95) and _rut() and _rut().hay_vacio():
				var pv: Vector3 = _rut().vacio.global_position
				_rut().recoge()
				carga = GwRutina.CARGA["friega"][0]
				model.lleva(carga, GwRutina.CARGA["friega"][1], true)
				model.desde(model._cosa, pv, 0.22)
				ZarekSonido.en(self, "gw_loza", pv, -8.0, 16.0, 0.95)
			if _an_b >= model.dura("recoge") - 0.05:
				tarea["t"] = 0.0
		"luz":
			if not tarea.has("cosas"):
				tarea["cosas"] = true
				model.otra_vez("apaga", 0.25)
				_cur = "apaga"
			_reloj("apaga")
			if _pasa(0.62):
				_pulsa_luz(tarea["it"])
			if _an_b >= model.dura("apaga") - 0.05:
				tarea["t"] = 0.0
		"cierra":
			var an := String(tarea.get("anim", "cierra"))
			var d: Dictionary = tarea["puerta"]
			if not tarea.has("cosas"):
				tarea["cosas"] = true
				model.otra_vez(an, 0.25)
				_cur = an
			_reloj(an)
			if _pasa(0.50):
				if juego.player.global_position.distance_to(juego.puertas.centro(d)) > 0.9 and d["abierta"]:
					juego.puertas.abrir(d, false, Vector3.INF, 0.0, false, 0.75)
			if _an_b >= minf(model.dura(an), 2.2) - 0.05:
				var hace := float(tarea.get("hace", 0.0))
				tarea["t"] = 0.0
				le_extrana(juego.puertas.centro(d), hace)

func _pulsa_luz(it: Dictionary) -> void:
	var cid: String = it["c"]
	var suya: float = juego.elec.circuitos[cid].get("evan", -999.0)
	juego.elec.pulsar_interruptor(it)
	if suya > 0.0:
		juego.elec.circuitos[cid].erase("evan")
		le_extrana(it["pos"], t_reloj - suya)

## Va hasta el interruptor (o hasta la puerta) andando y lo hace con la mano. false = desde aquí no llega derecho.
func _va_a(que: String, pies: Vector3, mira: Vector3, extra: Dictionary) -> bool:
	if not vive or carga != "" or not _vuelta.is_empty() or not _banco.is_empty() or not tarea.is_empty() or _cita.is_empty() or not _esc.is_empty() or _pausa > 0.0 or model.arma == "motosierra" or camino == null:
		return false
	var h := Vector2(mira.x - pies.x, mira.z - pies.z).normalized()
	var p := Vector2(pies.x, pies.z)
	var a := Vector2(global_position.x, global_position.z)
	var ante := p
	var vale := false
	for k: float in [0.0, 0.15, 0.3, 0.45]:
		ante = p - h * k
		if camino.recto(planta, a, ante):
			vale = true
			break
	if not vale:
		return false
	_vuelta = {"cita": _cita}
	_percance = ""
	_cita = {"lv": planta, "p": Vector3(ante.x, global_position.y, ante.y), "m": Vector2(mira.x, mira.z), "que": que, "t": 9.0, "lim": 7.0, "banco": [que, planta, p, p + h * 2.0, false]}
	_cita.merge(extra)
	_t_cita = 0.0
	return true

## Cierra una puerta que él no dejó abierta. Se pone del lado de la cerradura, fuera de lo que barre la hoja.
func va_a_cerrar(d: Dictionary, hace: float) -> bool:
	if d["nodos"].size() != 1 or String(d["k"]) in ["secreta", "blindada"]:
		return false
	var c: Vector3 = juego.puertas.centro(d)
	var n := Vector3(float(d["n"][0]), 0, float(d["n"][1])).normalized()
	if (global_position - c).dot(n) < 0.0:
		n = -n
	var h: Dictionary = d["nodos"][0]
	var dir: Vector3 = h["dir"]
	var piv: Node3D = h["piv"]
	var canto: Vector3 = piv.global_position + dir * float(h["ancho"])
	var de_mi_lado := (Basis(Vector3.UP, float(h["ang"])) * dir).dot(n) > 0.0
	var izq := Vector3.UP.cross(-n)
	var corre := 0.13 if dir.dot(izq) < 0.0 else (-0.15 if de_mi_lado else 0.13)
	var pies := canto + n * 0.62 - izq * corre
	pies.y = global_position.y
	return _va_a("cierra", pies, pies - n, {"puerta": d, "anim": "cierra" if de_mi_lado else "abre", "hace": hace})

## La siguiente escalera para ir de una planta a otra, aunque haya varias por medio.
const PLANTAS := ["ext", "-1", "0", "1", "2"]
func sig_escalera(a: String, b: String) -> int:
	var ia := PLANTAS.find(a)
	var ib := PLANTAS.find(b)
	if ia < 0 or ib < 0 or ia == ib:
		return -1
	return _escalera_entre(a, PLANTAS[ia + signi(ib - ia)])

## En qué planta está un punto; fuera de la casa (y en la cabaña o el cobertizo), «ext».
var _pl_p := Vector3.INF
var _pl_r := "0"
func planta_p(p: Vector3) -> String:
	if p.y < -1.0 or p.y > 2.4:
		return _planta_de(p.y)
	if p.distance_to(_pl_p) > 0.35:
		_pl_p = p
		var d: String = juego._donde(p).get_slice(" · ", 0)
		_pl_r = "ext" if d == "Fuera" or GwLugares.es(d) else "0"
	return _pl_r

## La primera vez: ya está ahí, trabajando en la cocina. Lo primero que se sabe de él son los golpes del cuchillo.
func empezar_en_casa() -> void:
	aparecer("0")
	var t: Array = TAREAS[0]
	var q := Vector3((t[1] as Vector2).x, global_position.y, (t[1] as Vector2).y)
	if presa().global_position.distance_to(q) < 9.0 or _ve_punto(q + Vector3(0, 1.6, 0), presa().camera.global_position):
		return
	global_position = q
	i_ruta = _punto_ruta_cercano()
	_empezar_tarea(0, 26.0)

func _empezar_tarea(i: int, t: float) -> void:
	_tarea_hecha = i
	tarea = {"i": i, "que": String(TAREAS[i][3]), "t": t, "golpe": 0.4}

func _tarea_tick(delta: float) -> void:
	tarea["t"] = float(tarea["t"]) - delta
	tarea["golpe"] = float(tarea["golpe"]) - delta
	velocity = Vector3.ZERO
	if mente and mente.se_vuelve(delta):
		return
	if not _banco.is_empty():
		tarea["golpe"] = 0.4
		if String(_banco["fase"]) != "hace":
			tarea["t"] = float(tarea["t"]) + delta
			_banco_tick(delta)
			return
	var m: Vector2 = tarea["m"] if tarea.has("m") else TAREAS[int(tarea["i"])][2]
	if mira_a != Vector3.INF:
		m = Vector2(mira_a.x, mira_a.z)
	rotation.y = inercia.giro(rotation.y, atan2(m.x - global_position.x, m.y - global_position.z) + PI, 5.0, delta)
	if not _banco.is_empty():
		_banco_hace(delta)
	elif float(tarea["golpe"]) <= 0.0:
		var o := global_position + Vector3(0, 1.0, 0)
		if tarea["que"] == "cortar":
			# tres o cuatro golpes seguidos y una pausa
			tarea["n"] = int(tarea.get("n", 0)) + 1
			if int(tarea["n"]) == int(tarea.get("cae", -1)):
				# se le resbala un cuchillo de la mesa: se agacha a por él
				tarea["golpe"] = 5.4
				model.otra_vez("deja", 0.35)
				_cur = "deja"
				ZarekSonido.en(self, "impacto_metal", global_position - global_basis.z * 0.7 + Vector3(0, 0.1, 0), 4.0, 30.0, 1.25)
				ZarekSonido.en(self, "damian_gruñe", o + Vector3(0, 0.7, 0), -4.0, 18.0, 0.85)
				return
			if not tarea.has("cae"):
				tarea["cae"] = _rng.randi_range(5, 22)
			tarea["golpe"] = 1.05 if int(tarea["n"]) % 4 != 0 else _rng.randf_range(2.2, 3.6)
			model.otra_vez("golpe", 0.25, 1.25)
			_cur = "golpe"
			var dd := o
			get_tree().create_timer(0.45).timeout.connect(func():
				ZarekSonido.en(self, "golpe_madera", dd, 3.0, 34.0, 0.72)
				ZarekSonido.en(self, "carne", dd, 0.0, 22.0, 0.9))
		elif tarea["que"] == "servir":
			# pone la mesa: platos, cubiertos, y una pausa larga mirando la silla vacía
			tarea["n"] = int(tarea.get("n", 0)) + 1
			tarea["golpe"] = 2.6 if int(tarea["n"]) % 4 != 0 else 4.5
			_animar("sirve" if int(tarea["n"]) % 4 != 0 else "idle")
			if int(tarea["n"]) % 4 != 0:
				var tono := _rng.randf_range(0.9, 1.1)
				get_tree().create_timer(1.15, false).timeout.connect(func(): ZarekSonido.en(self, "gw_loza", o, -6.0, 22.0, tono))
		elif tarea["que"] == "jugar":
			# sentado en el suelo, con la radio: aprieta, escucha, vuelve a apretar
			_t_sordo = 9.0
			tarea["golpe"] = 8.0
			if not tarea.has("radio"):
				tarea["radio"] = true
				model.lleva("greywood/hogar/radio_mano", 0.22, false, Vector3(0, 0.055, 0.012))
			model.otra_vez("sentado", 0.5)
			_cur = "sentado"
			if juego.partida.relato.fase != GwRelato.F.JUEGA or global_position.distance_to(presa().global_position) > 5.0:
				for i in 3:
					get_tree().create_timer(i * 0.45, false).timeout.connect(func(): ZarekSonido.en(self, "gw_clic", o, 2.0, 14.0, 1.3))
		elif tarea["que"] == "olla":
			# saca trozos de un papel y los echa, uno a uno
			tarea["n"] = int(tarea.get("n", 0)) + 1
			tarea["golpe"] = 2.6
			_animar("sirve")
			get_tree().create_timer(1.2, false).timeout.connect(func():
				ZarekSonido.en(self, "carne", GwRelato.OLLA + Vector3(0, 0.2, 0), 2.0, 22.0, 0.95)
				ZarekSonido.en(self, "chapoteo", GwRelato.OLLA + Vector3(0, 0.2, 0), -8.0, 18.0, 1.2))
		elif tarea["que"] == "mirar":
			# se para, levanta la cabeza y olfatea
			tarea["n"] = int(tarea.get("n", 0)) + 1
			tarea["golpe"] = _rng.randf_range(2.6, 3.8)
			var que: String = ["buscar", "olfatea", "rasca", "espera_1", "espera_3", "seca_cara"][_rng.randi() % 6] if int(tarea["n"]) % 2 == 1 else "idle"
			_animar(que)
			if que == "rasca":
				tarea["golpe"] = 5.1
				for i in 3:
					get_tree().create_timer(1.2 + i * 0.75, false).timeout.connect(func(): ZarekSonido.en(self, "gw_rascar", global_position + Vector3(0, 1.75, 0), -4.0, 14.0, 1.3))
			elif que != "idle":
				tarea["golpe"] = maxf(float(tarea["golpe"]), model.dura(NOMBRES.get(que, que)) - 0.1 if que != "buscar" else 0.0)
				if que in ["olfatea", "buscar", "espera_3"]:
					ZarekSonido.en(self, "damian_olfatea", global_position + Vector3(0, 1.7, 0), -4.0, 20.0)
		elif tarea["que"] == "falta":
			# la mesa vacía: mira, no lo entiende, se rasca la cabeza… y lo entiende
			tarea["n"] = int(tarea.get("n", 0)) + 1
			tarea["golpe"] = 3.4 if int(tarea["n"]) == 1 else 9.0
			_animar("buscar" if int(tarea["n"]) == 1 else "rasca")
			ZarekSonido.en(self, "damian_olfatea" if int(tarea["n"]) == 1 else "damian_gruñe", global_position + Vector3(0, 1.7, 0), 0.0, 26.0, 0.85)
			if partida and int(tarea["n"]) == 2:
				partida.consejo("sin_carne", "La carne que cortó no está. Tiene que bajar a por más, y su madre seguirá sin comer.")
		elif tarea["que"] == "rabia":
			tarea["golpe"] = 99.0
			model.otra_vez("rabia", 0.3)
			_cur = "rabia"
			ZarekSonido.en(self, "damian_rugido", global_position + Vector3(0, 1.7, 0), 2.0, 34.0, 0.92)
			for tt: float in [0.62, 1.16]:
				get_tree().create_timer(tt, false).timeout.connect(func():
					if _cur == "rabia":
						ZarekSonido.en(self, "impacto_mueble", global_position - global_basis.z * 0.6 + Vector3(0, 1.4, 0), 6.0, 36.0, 0.75)
						if partida and global_position.distance_to(presa().global_position) < 9.0:
							partida.vibrar(70, 0.6))
		elif tarea["que"] == "mama":
			# le deja la cena a su madre delante de la puerta y espera, sin moverse, a que le diga algo
			tarea["n"] = int(tarea.get("n", 0)) + 1
			if int(tarea["n"]) == 1 and (carga != "" or _rut() == null):
				tarea["golpe"] = 4.4
				model.otra_vez("deja", 0.4)
				_cur = "deja"
				if carga == "":
					model.lleva("greywood/hogar/plato_guiso", 0.24, true)
				get_tree().create_timer(1.95, false).timeout.connect(_deja_plato)
			elif not tarea.has("llamo"):
				# tres golpes con los nudillos, y escucha
				tarea["llamo"] = true
				tarea["golpe"] = 9.0
				tarea["t"] = 5.0
				model.otra_vez("llama", 0.3)
				_cur = "llama"
				var pu: Dictionary = juego.puertas.por_id(GwRutina.PUERTA)
				if not pu.is_empty() and not pu["abierta"]:
					var hasta := Vector3(-3.32, global_position.y, 5.5)
					create_tween().tween_property(self, "global_position", hasta, 0.6)
					for tt: float in [0.95, 1.35, 1.75]:
						get_tree().create_timer(tt, false).timeout.connect(func():
							if _cur == "llama":
								ZarekSonido.en(self, "golpe_madera", Vector3(-3.9, 5.75, 5.5), 0.0, 34.0, 1.35))
				if _rut():
					get_tree().create_timer(2.4, false).timeout.connect(_rut().ha_llamado)
			else:
				_animar("idle")
		elif tarea["que"] == "cena":
			# sentado en el suelo delante de la puerta de ella, con un trozo de carne en la mano: cenan juntos, cada uno a un lado
			tarea["n"] = int(tarea.get("n", 0)) + 1
			if int(tarea["n"]) == 1 and juego.madre and not juego.madre.mansa:
				tarea["t"] = 1.0          # ella anda suelta: deja el plato y se va
				tarea["golpe"] = 9.0
				_animar("idle")
			elif int(tarea["n"]) <= 3:
				tarea["golpe"] = 9.0
				if int(tarea["n"]) == 1:
					model.lleva("zarek/objetos/x_carne_meat", 0.13)
					model.otra_vez("cena", 0.7)
					_cur = "cena"
				for tt: float in [1.35, 3.85]:
					get_tree().create_timer(tt, false).timeout.connect(func():
						if _cur == "cena":
							ZarekSonido.en(self, "carne", global_position + Vector3(0, 0.8, 0), -4.0, 14.0, 1.15))
			else:
				tarea["golpe"] = 8.0
				if not tarea.has("duerme"):
					tarea["duerme"] = true
					model.suelta_izq()
					model.otra_vez("dormido", 1.0)
					_cur = "dormido"
				ZarekSonido.en(self, "damian_resp", global_position + Vector3(0, 0.9, 0), -2.0, 16.0, 0.62)
		elif tarea["que"] == "recoge":
			tarea["n"] = int(tarea.get("n", 0)) + 1
			tarea["golpe"] = 9.0
			if int(tarea["n"]) == 1 and _rut() and _rut().vacio.visible:
				model.otra_vez("deja", 0.4)
				_cur = "deja"
				get_tree().create_timer(1.95, false).timeout.connect(func():
					if not tarea.is_empty() and String(tarea["que"]) == "recoge" and _rut().recoge():
						carga = GwRutina.CARGA["friega"][0]
						model.lleva(carga, GwRutina.CARGA["friega"][1], true)
						ZarekSonido.en(self, "gw_loza", global_position + Vector3(0, 0.3, 0), -8.0, 16.0, 0.95))
			else:
				tarea["t"] = minf(float(tarea["t"]), 0.6)
		elif tarea["que"] == "friega":
			tarea["n"] = int(tarea.get("n", 0)) + 1
			tarea["golpe"] = 2.6
			_animar("sirve")
			if int(tarea["n"]) == 1:
				ZarekSonido.en(self, "grifo", GwRutina.FREGADERO, -4.0, 26.0, 1.0)
			ZarekSonido.en(self, "chapoteo", GwRutina.FREGADERO, -8.0, 18.0, _rng.randf_range(1.0, 1.3))
			if int(tarea["n"]) % 3 == 0:
				ZarekSonido.en(self, "gw_loza", GwRutina.FREGADERO, -10.0, 20.0, 1.1)
		elif tarea["que"] == "cadena":
			# tira de la cadena de la puerta principal
			tarea["n"] = int(tarea.get("n", 0)) + 1
			tarea["golpe"] = 4.6
			if int(tarea["n"]) == 1:
				model.otra_vez("abre", 0.4)
				_cur = "abre"
				get_tree().create_timer(0.5, false).timeout.connect(func():
					ZarekSonido.en(self, "cadenas", GwRelato.CADENA, 0.0, 34.0, 0.95)
					juego.puertas.tiembla(juego.puertas.por_id("0:-0.5:9"), 0.7))
			else:
				_animar("olfatea")
		else:
			# repasa el filo: la piedra va y viene
			tarea["n"] = int(tarea.get("n", 0)) + 1
			if int(tarea["n"]) % 6 == 1:
				model.otra_vez("afila", 0.35)
				_cur = "afila"
			tarea["golpe"] = 0.9
			if int(tarea["n"]) % 6 != 5:
				ZarekSonido.en(self, "gw_arrastre", o, -3.0, 24.0, 1.7)
	if not tarea.is_empty() and float(tarea["t"]) <= 0.0:
		tarea = {}
		_cur = ""

## El plato se queda en el suelo, delante de la puerta de su madre (solo hay uno: el de la última vez).
var _plato: Node3D
func _deja_plato() -> void:
	if tarea.is_empty() or String(tarea["que"]) != "mama" or model._cosa == null:
		model.suelta_izq()
		return
	var p := model._cosa.global_position
	model.suelta_izq()
	carga = ""
	if _rut():
		_rut().plato_puesto(p)
		ZarekSonido.en(self, "gw_loza", p, -4.0, 20.0, 0.85)
		return
	if _plato == null or not is_instance_valid(_plato):
		_plato = (load("res://greywood/hogar/plato_guiso.glb") as PackedScene).instantiate()
		get_parent().add_child(_plato)
	_plato.global_position = Vector3(p.x, y_de(_planta_de(global_position.y)) + 0.005, p.z)
	ZarekSonido.en(self, "gw_loza", _plato.global_position, -4.0, 20.0, 0.85)

## Anda por su casa: apaga la luz de las salas que deja (también la que diste tú) y a veces enciende otra.
func _habitos(delta: float) -> void:
	_t_habito -= delta
	if _t_habito > 0.0 or juego.elec == null:
		return
	_t_habito = 0.5
	var sala_e: String = juego.lbl_sala.text.get_slice(" · ", 0)
	for it in juego.elec.interruptores:
		var q: Vector3 = it["pos"]
		if absf(q.y - global_position.y - 1.25) > 1.0 or Vector2(q.x - global_position.x, q.z - global_position.z).length() > 1.9:
			continue
		var cid: String = it["c"]
		if t_reloj - float(_luz_t.get(cid, -99.0)) < 35.0:
			continue
		if vive and (carga != "" or not _vuelta.is_empty() or not tarea.is_empty() or not _banco.is_empty() or _cita.is_empty() or not _esc.is_empty() or estado != S.PATRULLA):
			continue
		_luz_t[cid] = t_reloj
		var sala := cid.get_slice("|", 1)
		var on: bool = juego.elec.sala_encendida(cid)
		if on and (sala != sala_e or _rng.randf() < 0.35) and _rng.randf() < 0.75:
			_a_la_luz(it)
		elif not on and _rng.randf() < 0.3 and juego.elec.corriente and not juego.interior.todas_fundidas(cid):
			_a_la_luz(it)
		return
func _a_la_luz(it: Dictionary) -> void:
	if not vive:
		_pulsa_luz(it)
		return
	var n: Vector3 = it["normal"]
	var pies: Vector3 = it["pos"] + n * 0.46 - Vector3.UP.cross(-n) * 0.055
	pies.y = global_position.y
	_va_a("luz", pies, pies - n, {"it": it})
var t_reloj := 0.0
var t_parado := 0.0

func _poner(e: S) -> void:
	# a media escalera no puede andar por el mapa de una planta: primero la termina
	if not _esc.is_empty() and e in [S.PATRULLA, S.VUELVE, S.INVESTIGA, S.PERSIGUE, S.RETIRA, S.ACECHA]:
		if e == S.PERSIGUE and estado != S.GOLPE and _esc["tras"] != S.PERSIGUE:
			ZarekSonido.en(self, "damian_rugido", global_position + Vector3(0, 1.7, 0), 2.0, 30.0)
		_esc["tras"] = e
		e = S.ESCALERA
	if e == S.ROMPE:
		_persiguiendo = estado == S.PERSIGUE
	if e != estado and OS.get_environment("GW_VER_DAMIAN") != "":
		var pi := get_stack()
		print("DM %.1f %s → %s en %s por %s" % [Time.get_ticks_msec() / 1000.0, S.keys()[estado], S.keys()[e], global_position.snapped(Vector3.ONE * 0.1), pi.slice(1, 4).map(func(x): return "%s:%d" % [x["function"], x["line"]])])
	var era := estado
	estado = e
	t_estado = 0.0
	_t_invest = [8.0, 10.0, 14.0, 17.0][partida.dif] if partida else 14.0
	t_parado = 0.0
	t_atasco = 0.0
	_abre = {}
	_pausa = 0.0
	if carga != "" and not e in [S.PATRULLA, S.VUELVE, S.ESCALERA]:
		var que_c := carga
		var don := model._cosa.global_position if model._cosa else global_position + Vector3(0, 1.0, 0)
		deja_carga()
		if _rut():
			_rut().se_le_cae(que_c, don)
	if e in [S.VUELVE, S.PATRULLA] and _tras_caza:
		_tras_caza = false
		_t_calma = [75.0, 50.0, 30.0, 15.0][partida.dif] if partida else 50.0
		_da_tregua.call_deferred()
	match e:
		S.PERSIGUE:
			_recazas = _recazas + 1 if t_reloj - _ult_caza < 70.0 else 0
			_ult_caza = t_reloj
			_respiro = 35.0
			_tras_caza = true
			_descubre(era)
			_musica_obj = -6.0
			ZarekSonido.en(self, "damian_rugido", global_position + Vector3(0, 1.7, 0), 2.0, 30.0)
		S.GOLPE:
			_dado = false
			_golpea()
			ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 1.7, 0), 2.0, 20.0, 1.15)
		S.REVISA:
			_t_revisa = 0.0
		S.PATRULLA, S.VUELVE:
			llamado = false
			_revisado = false
			_musica_obj = -60.0

## Lo llama greywood cada fotograma.
func tick(delta: float, dentro: bool, sala: String) -> void:
	if has_meta("foto"):
		return
	musica.volume_db = move_toward(musica.volume_db, _musica_obj, delta * (40.0 if _musica_obj > musica.volume_db else 8.0))
	if musica.volume_db <= -59.0 and musica.playing and _musica_obj < -50.0:
		musica.stop()
	if estado == S.DORMIDO:
		if _t_descanso > 0.0:
			_t_descanso -= delta
			if _t_descanso > 0.0:
				return
			t_activo = 60.0
		# despierta cuando Evan lleva un rato dentro de la casa
		if dentro:
			t_activo += delta
		if t_activo > 24.0 and atrapadas == 0 and planta_fija == "":
			empezar_en_casa()
		elif t_activo > 45.0:
			var lv := _planta_de(presa().global_position.y) if planta_fija == "" else planta_fija
			aparecer(lv if rutas.has(lv) else "0")
		return
	if tarea.is_empty() and model._cosa and carga == "":
		model.suelta_izq()
	if vive:
		return
	# cambia de planta (sin que se le vea) si Evan lleva un rato en otra con ruta
	if estado in [S.PATRULLA, S.VUELVE]:
		var lvj := _planta_de(presa().global_position.y)
		if not dentro:
			lvj = "ext"
		if planta_fija != "":
			lvj = planta_fija
		if lvj != planta and rutas.has(lvj):
			t_cambio += delta
			if t_cambio > 30.0 + _respiro and tarea.is_empty() and _escalera_entre(planta, lvj) >= 0:
				# sube o baja andando: se le oye por la escalera
				t_cambio = 0.0
				_respiro = 0.0
				objetivo = presa().global_position + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3))
				_revisado = true
				_poner(S.INVESTIGA)
				_t_invest = 40.0
			elif t_cambio > 30.0 + _respiro and tarea.is_empty() and not _me_ve_evan():
				t_cambio = 0.0
				aparecer(lvj)
		else:
			t_cambio = 0.0

func _physics_process(delta: float) -> void:
	if estado == S.DORMIDO or escena:
		return
	_motor_tick(delta)
	# con un papel abierto o en una escena no se mueve nada
	if (juego.historia and juego.historia.panel.visible) or (partida and (partida.foto.escena or partida.inventos and partida.inventos.viendo)):
		velocity = Vector3.ZERO
		return
	t_estado += delta
	t_reloj += delta
	inmune = maxf(0.0, inmune - delta)
	# en la escalera el cuerpo se asienta en cada peldaño; si la deja por otra vía (te coge, le caes encima, se le recoloca), vuelve a su sitio:
	# si no, seguía andando por la casa con los pies hundidos en el suelo
	if _esc.is_empty() and estado != S.FUERA and absf(model.position.y) > 0.001:
		model.position.y = move_toward(model.position.y, 0.0, delta * 1.2)
	_cojo_tick(delta)
	if not _abre.is_empty():
		_abre_tick(delta)
		return
	var pl: AetherPlayerFP = presa()
	if estado != S.PATRULLA and not tarea.is_empty():
		tarea = {}
		_cur = ""
	if estado != S.PATRULLA and not _banco.is_empty():
		_banco_corta()
	if _sale_a != Vector3.INF:
		_t_sale -= delta
		var pa := Vector3(_sale_a.x, global_position.y, _sale_a.z)
		global_position = global_position.move_toward(pa, delta * 1.5)
		if _t_sale <= 0.0 or global_position.distance_to(pa) < 0.02 or estado == S.FUERA:
			_sale_a = Vector3.INF
	if estado in [S.PATRULLA, S.VUELVE]:
		_habitos(delta)
	var escondido: bool = juego.historia != null and not juego.historia.escondido.is_empty()
	_t_sordo = maxf(0.0, _t_sordo - delta)
	_t_calma = maxf(0.0, _t_calma - delta)
	var pj := pl.global_position
	le_ve = _nota(not escondido and _t_sordo <= 0.0 and not estado in [S.FUERA, S.RETIRA] and _ve_a_evan(), pj, delta)
	if mente:
		mente.tick(delta, pj, escondido)
	_tregua_tick(delta, pj)
	_cabeza_tick(delta, pj)
	if _sosp > 0.12 and _mirando_te and not le_ve:
		return
	_atento = maxf(0.0, _atento - delta / 26.0)
	if _t_escucha > 0.0:
		_t_escucha -= delta
		if estado in [S.PATRULLA, S.VUELVE] and not le_ve and _esc.is_empty():
			velocity = Vector3.ZERO
			_animar("idle")
			# primero la cabeza; el cuerpo, medio segundo después
			if _t_escucha < 1.75:
				rotation.y = inercia.giro(rotation.y, atan2(_escucha_p.x - global_position.x, _escucha_p.z - global_position.z) + PI, 2.2, delta)
			return
	if gestos and gestos.tick(delta, pj):
		return
	match estado:
		S.PATRULLA:
			if le_ve:
				visto = pj
				_poner(S.PERSIGUE)
			elif _oler(delta):
				pass
			elif vive:
				_vida_tick(delta)
			elif not tarea.is_empty():
				_tarea_tick(delta)
			else:
				var p: Vector3 = ruta[i_ruta]
				if _ir(p, ANDA, delta):
					for k in TAREAS.size():
						var tt: Array = TAREAS[k]
						if String(tt[0]) == planta and _tarea_hecha != k and Vector2(p.x, p.z).distance_to(tt[1]) < 0.6:
							_empezar_tarea(k, _rng.randf_range(9.0, 16.0))
							break
					if tarea.is_empty() and _tarea_hecha >= 0 and _rng.randf() < 0.1:
						_tarea_hecha = -1
					i_ruta += dir_ruta
					if i_ruta >= ruta.size() or i_ruta < 0:
						dir_ruta = -dir_ruta
						i_ruta = clampi(i_ruta + dir_ruta * 2, 0, ruta.size() - 1)
		S.INVESTIGA:
			if le_ve:
				visto = pj
				_poner(S.PERSIGUE)
			elif t_estado <= _t_invest and planta_p(objetivo) != planta and sig_escalera(planta, planta_p(objetivo)) >= 0:
				_hacia_escalera(sig_escalera(planta, planta_p(objetivo)), INVESTIGA_V, delta, S.INVESTIGA)
			elif _ir(objetivo, INVESTIGA_V if global_position.distance_to(objetivo) > 5.5 else ANDA * 1.12, delta) or t_estado > _t_invest:
				_animar("buscar")
				velocity = Vector3.ZERO
				t_parado += delta
				if llamado and planta == "0" and _llego(objetivo) and Vector2(objetivo.x - 9.9, objetivo.z - 7.5).length() < 1.6:
					llamado = false
					i_ruta = _punto_ruta_cercano()
					_poner(S.PATRULLA)
					_empezar_tarea(2, 24.0)
				elif escondido and not _revisado and _toca_revisar():
					_poner(S.REVISA)
				elif _oler(delta):
					pass
				elif t_estado > 3.2 and _registra > 0 and _otro_sitio():
					pass
				elif t_estado > 5.0 and _llego(objetivo) or vive and t_parado > 5.0:
					_nada_ahi()
				elif t_estado > _t_invest:
					_nada_ahi()
		S.PERSIGUE:
			if _t_desc > 0.0:
				_t_desc -= delta
				velocity = Vector3.ZERO
				visto = pj
				t_sin_ver = 0.0
				rotation.y = inercia.giro(rotation.y, atan2(pj.x - global_position.x, pj.z - global_position.z) + PI, 7.0, delta)
				if pj.distance_to(global_position) > 2.6:
					return
				_t_desc = 0.0
			if le_ve:
				visto = pj
				t_sin_ver = 0.0
				vio_esconderse = false
				_t_ojo = 0.0
			else:
				t_sin_ver += delta
				_t_ojo += delta
				# no le ve, pero le oye correr: sigue el ruido. Para perderle hay que doblar la esquina y dejar de correr
				if prisa <= 1.0 and not escondido and pl.running and absf(pj.y - global_position.y) < 2.0 and pj.distance_to(global_position) < ([5.0, 9.0, 11.0, 13.0][partida.dif] if partida else 9.0) and not ruge():
					visto = pj
					t_sin_ver = minf(t_sin_ver, 0.8)
					if partida and _t_ojo > 1.2:
						partida.consejo("te_oye", "Aunque no te vea, te oye correr. Dobla la esquina, deja de correr y agáchate o escóndete.")
				if prisa > 1.0 and absf(pj.y - global_position.y) < 2.0:
					visto = pj
					t_sin_ver = 0.0
					vio_esconderse = true
				# si te metes delante de él, te saca; si ya habías doblado la esquina, no sabe dónde (en Fácil y Normal, con menos margen)
				if escondido and pj.distance_to(global_position) < ([6.5, 8.0, 9.0, 10.0][partida.dif] if partida else 9.0) and _t_ojo < ([0.15, 0.55, 0.9, 1.1][partida.dif] if partida else 0.6):
					vio_esconderse = true
			if escondido and vio_esconderse:
				# le vio meterse: va al escondite y le saca
				if _ir(juego.historia.escondido["pos"], corre_v(), delta) or global_position.distance_to(juego.historia.escondido["pos"]) < 1.6:
					_sacar()
			elif not escondido and pj.distance_to(global_position) < 1.75 and absf(pj.y - global_position.y) < 1.2 and partida and partida.marca and partida.marca.le_huele(self):
				# huele a su madre: se para, le olfatea y le deja en paz
				_poner(S.VUELVE)
				_t_sordo = 9.0
				piensa(pj, "olfatea", 4.6)
				ZarekSonido.en(self, "damian_olfatea", global_position + Vector3(0, 1.7, 0), 4.0, 16.0)
				_da_tregua(0.35)
			elif not escondido and pj.distance_to(global_position) < 1.45 and absf(pj.y - global_position.y) < 1.2:
				_poner(S.GOLPE)
			elif prisa <= 1.0 and not escondido and _tras_por_escalera(pj, delta):
				pass
			elif mente and not escondido and mente.corta():
				pass
			elif t_sin_ver > (float(partida.d()["olvida"]) if partida else 3.5):
				_ult_caza = t_reloj
				if mente:
					mente.siente("perdido")
				# una persecución es una, no seis seguidas: si le has dado esquinazo otra vez, gruñe y se va a lo suyo
				if vive and partida and prisa <= 1.0 and _recazas >= [1, 2, 3, 5][partida.dif]:
					_t_sordo = maxf(_t_sordo, [12.0, 9.0, 6.0, 3.0][partida.dif])
					ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 1.7, 0), 2.0, 24.0, 0.8)
					partida.consejo("se_va", "Ha perdido tu rastro y se va. Tienes un rato tranquilo: aprovéchalo.")
					_poner(S.VUELVE)
					_rabia()
				else:
					objetivo = visto
					_revisado = false
					_registra = [0, 1, 2, 3][partida.dif] if partida else 1
					_t_calma = maxf(_t_calma, [12.0, 4.0, 2.0, 0.0][partida.dif] if partida else 4.0)
					_poner(S.INVESTIGA)
			else:
				_ir(visto, corre_v(), delta)
		S.GOLPE:
			velocity = Vector3.ZERO
			var hacia := atan2(pj.x - global_position.x, pj.z - global_position.z) + PI
			_no_encima(pj, delta)
			if t_estado < 0.55:
				rotation.y = inercia.giro(rotation.y, hacia, 9.0, delta)
				# da un paso hacia delante con el golpe: andar hacia atrás no basta
				if t_estado > 0.12 and not _saca and _esc.is_empty() and partida and Vector2(pj.x - global_position.x, pj.z - global_position.z).length() > 1.15:
					var paso := Vector3(sin(rotation.y + PI), 0, cos(rotation.y + PI)) * delta * float([1.0, 1.9, 2.3, 2.6][partida.dif])
					var qg := global_position + paso
					if camino == null or not camino.hay or camino.recto(planta, Vector2(global_position.x, global_position.z), Vector2(qg.x, qg.z)):
						global_position = qg
			elif _saca:
				# el brazo ya te tiene: fuera del escondite
				_saca = false
				_dado = true
				if not juego.historia.escondido.is_empty():
					juego.historia.salir()
				# al tirar de ti sales justo donde está él: se echa atrás, al lado donde quepa entero (antes quedaban uno dentro del otro)
				var hs := Vector3(global_position.x - pl.global_position.x, 0, global_position.z - pl.global_position.z)
				if hs.length() < 0.9:
					hs = _frente_libre(pl.global_position, hs.normalized() if hs.length() > 0.06 else Vector3(sin(rotation.y), 0, cos(rotation.y)))
					var qs := pl.global_position + hs * 1.02
					qs.y = global_position.y
					create_tween().tween_property(self, "global_position", qs, 0.16)
					rotation.y = atan2(-hs.x, -hs.z) + PI
				if pl.global_position.distance_to(global_position) < 3.0:
					_dar()
			elif not _dado:
				_dado = true
				var frente := Vector3(sin(rotation.y + PI), 0, cos(rotation.y + PI))
				var hv := Vector3(pj.x - global_position.x, 0, pj.z - global_position.z)
				if hv.length() < 1.75 and absf(pj.y - global_position.y) < 1.3 and (hv.length() < 0.6 or frente.dot(hv.normalized()) > 0.3) and not escondido:
					_dar()
				else:
					ZarekSonido.en(self, "impacto_madera", global_position + Vector3(0, 0.4, 0) + frente, -2.0, 24.0, 0.8)
			elif t_estado > ([2.2, 1.65, 1.45, 1.3][partida.dif] if partida and prisa <= 1.0 else 1.55):      # lo que tarda en levantar otra vez el arma: tu ventaja
				if partida and partida.preso:
					# atado ya no hace falta más: se va y vuelve luego
					partida.t_vuelve = 22.0
					partida._aviso_vuelve = false
					descansar(22.0)
				else:
					visto = pj
					t_sin_ver = 0.0
					_poner(S.PERSIGUE)
		S.CIEGO:
			velocity = Vector3.ZERO
			_t_ciego -= delta
			_animar("ciego")
			if _t_ciego <= 0.0:
				objetivo = visto
				_revisado = false
				_poner(S.INVESTIGA)
		S.FUERA:
			velocity = Vector3.ZERO
			_t_fuera -= delta
			if fuera_modo == "golpe" and _cur == "dolor" and model.anim.current_animation == "" and _t_fuera > 0.4:
				_animar("ciego" if _t_fuera > 1.6 else "idle")
			if _t_fuera <= 0.0:
				_levantarse()
		S.ROMPE:
			_romper_puerta(delta)
		S.RETIRA:
			var lejos: Vector3 = objetivo
			if (_ir(lejos, INVESTIGA_V, delta) or t_estado > 9.0) and not _me_ve_evan() or t_estado > 16.0:
				descansar([70.0, 55.0, 42.0, 35.0][mini(retiradas - 1, 3)])
		S.REVISA:
			_revisar_escondite(delta, escondido)
		S.ESCALERA:
			_escalera_tick(delta, pj, escondido)
		S.ACECHA:
			if le_ve:
				visto = pj
				_poner(S.PERSIGUE)
			else:
				mente.acecha(delta)
		S.VUELVE:
			if le_ve:
				visto = pj
				_poner(S.PERSIGUE)
			elif vive:
				_t_cita = 0.0
				_poner(S.PATRULLA)
			else:
				var k := _punto_ruta_cercano()
				if _ir(ruta[k], ANDA, delta):
					i_ruta = k
					_poner(S.PATRULLA)
	# pasos y gruñidos
	var vh := Vector2(velocity.x, velocity.z).length()
	if vh > 0.3 and _pisa():
		ZarekSonido.en(self, "damian_paso", global_position + Vector3(0, 0.1, 0), -4.0 if estado == S.PERSIGUE else -9.0, 22.0, _rng.randf_range(0.9, 1.05))
		var lejos_e := pj.distance_to(global_position)
		if partida and partida.sordo and lejos_e < 16.0:
			partida.vibrar(int(lerpf(90.0, 25.0, lejos_e / 16.0)), lerpf(1.0, 0.25, lejos_e / 16.0))
			partida.pulso(global_position, 1.0 - lejos_e / 17.0)
		elif partida and lejos_e < 13.0 and absf(pj.y - global_position.y) < 2.4 and partida.ajustes and bool(partida.ajustes.v.get("pasos", true)):
			partida.pulso(global_position, (0.9 if estado == S.PERSIGUE else 0.6) * (1.0 - lejos_e / 17.0), Color(0.55, 0.05, 0.03) if estado == S.PERSIGUE else Color(0.62, 0.64, 0.66))
			partida.vibrar(12, 0.35 * (1.0 - lejos_e / 14.0))
	t_gruñido -= delta
	if t_gruñido <= 0.0 and mente and mente.callado():
		t_gruñido = 2.0
	elif t_gruñido <= 0.0:
		t_gruñido = _rng.randf_range(7.0, 15.0)
		ZarekSonido.en(self, ["damian_resp", "damian_gruñe", "damian_olfatea", "damian_risa"][_rng.randi() % 4], global_position + Vector3(0, 1.7, 0), -6.0, 18.0)
	farol.light_energy = 1.6 + sin(Time.get_ticks_msec() * 0.011) * 0.12

## Ha mirado y no hay nadie. Puede que se le ocurra otra cosa.
func _nada_ahi() -> void:
	if mente and mente.nada():
		return
	_poner(S.VUELVE)
	if _t_rabia:
		_t_rabia = false
		if vive and tarea.is_empty() and carga == "" and _rabia():
			var r := _cita
			_vuelta = {}
			_cita = _cita_de(dia[i_dia])
			_vuelta = {"cita": _cita}
			_cita = r

## Anda hacia p por el mapa de caminos; true al llegar (o cuando no se puede llegar más cerca).
var camino: GwCamino
var _cam: PackedVector2Array = []
var _cam_i := 0
var _cam_p := Vector3.INF
var _t_cam := 0.0
var inercia := GwInercia.new()
func _ir(p: Vector3, v: float, delta: float) -> bool:
	var aqui := Vector2(global_position.x, global_position.z)
	_t_cam -= delta
	if _cam_p.distance_to(p) > 0.4 or _t_cam <= 0.0 or _cam.is_empty():
		if _cam_p.distance_to(p) > 0.4 or _t_cam <= 0.0:
			_t_cam = 0.35 if v >= 3.5 else 1.5
			_cam_p = p
			_cam = camino.ruta(planta, global_position, p) if camino and camino.hay else PackedVector2Array([aqui, Vector2(p.x, p.z)])
			_cam_i = mini(1, _cam.size() - 1)
	if _cam.is_empty():
		_parar()
		return true
	var fin := _cam[_cam.size() - 1]
	if aqui.distance_to(fin) < 0.32 or aqui.distance_to(Vector2(p.x, p.z)) < 0.32:
		_parar()
		return true
	# el punto más lejano al que se llega recto
	while _cam_i < _cam.size() - 1 and aqui.distance_to(_cam[_cam_i]) < 0.2:
		_cam_i += 1
	var meta := _cam[_cam_i]
	if camino and camino.hay:
		for k in [14, 9, 5, 2]:
			if _cam_i + k < _cam.size() and camino.recto(planta, aqui, _cam[_cam_i + k]):
				meta = _cam[_cam_i + k]
				_cam_i += maxi(0, k - 6) if k > 6 else 0
				break
	meta = _rodea(meta, delta)
	var d := meta - aqui
	if d.length() < 0.02:
		return false
	var dir := Vector3(d.x, 0, d.y).normalized()
	var yaw := atan2(dir.x, dir.z)
	var falta := absf(wrapf(yaw + PI - rotation.y, -PI, PI))
	rotation.y = inercia.giro(rotation.y, yaw + PI, (9.0 if v >= 3.5 else 5.0), delta)
	_abrir_puertas(dir)
	if estado == S.ROMPE or not _abre.is_empty():
		velocity = Vector3.ZERO
		return false
	# al fuego no se acerca: se queda enfrente, resoplando
	if partida and partida.inventos and not partida.inventos.fuegos.is_empty() and partida.inventos.arde(global_position + dir * 1.0):
		velocity = Vector3.ZERO
		_animar("buscar")
		if t_gruñido > 2.5:
			t_gruñido = 1.4
		partida.inventos.cierra_paso()
		return false
	if _t_cojo > 0.0:
		v *= 0.6
	elif gestos:
		v *= gestos.paso(v)
	var corre := v >= 3.5
	# al girar mucho, frena; y si tiene que dar media vuelta andando, primero gira en el sitio
	var vm := v * lerpf(1.0, 0.35 if corre else 0.0, clampf((falta - 0.5) / (1.6 if corre else 0.9), 0.0, 1.0))
	if not corre:      # llega frenando
		vm = minf(vm, sqrt(2.0 * 1.5 * aqui.distance_to(fin)) + 0.15)
	if velocity == Vector3.ZERO:
		inercia.v = 0.0
	var vv := inercia.anda(vm, delta, 7.5 if corre else 1.9, 11.0 if corre else 2.8)
	# las curvas, curvas: avanza hacia donde mira si por ahí hay suelo, no de lado
	var va := dir
	var frente := -global_basis.z
	if falta < 0.75 and d.length() > 0.45 and camino and camino.hay:
		var q := frente.lerp(dir, 0.25 + falta * 0.6).normalized()
		if camino.recto(planta, aqui, aqui + Vector2(q.x, q.z) * 0.4):
			va = q
	va = inercia.rumbo(va, delta, 16.0 if corre else 9.0)
	var paso := minf(vv * delta, d.length())
	var antes := global_position
	velocity = va * maxf(vv, 0.01)
	global_position += va * paso
	if juego.puertas and _t_rodeo < 3.0:
		var ap: Vector3 = juego.puertas.aparta(global_position)
		_aparta_v = _aparta_v.lerp(ap.limit_length(delta * (1.2 if corre else 0.7)) / delta, 1.0 - exp(-delta * 10.0)) if ap != Vector3.ZERO else _aparta_v * exp(-delta * 14.0)
		global_position += _aparta_v * delta
	# la planta que pisa manda sobre la apuntada: si no, atravesaba el suelo
	if _esc.is_empty() and juego.datos["niveles"].has(planta) and absf(float(juego.datos["niveles"][planta]["y"]) - global_position.y) > 0.9:
		var de := _planta_de(global_position.y + 0.3)
		if de != planta and rutas.has(de):
			if OS.has_feature("editor"):
				print("GW Damian: estaba en %s y creía estar en %s (%s)" % [de, planta, global_position])
			planta = de
			ruta = rutas[de]
			i_ruta = _punto_ruta_cercano()
			_cam = PackedVector2Array()
			_cam_p = Vector3.INF
	var y := camino.altura(planta, Vector2(global_position.x, global_position.z), global_position.y) if camino else global_position.y
	global_position.y = move_toward(global_position.y, y, delta * 2.6)
	# el paso, a lo que ha avanzado de verdad
	_v_real = lerpf(_v_real, Vector2(global_position.x - antes.x, global_position.z - antes.z).length() / maxf(delta, 0.0001), 1.0 - exp(-delta * 12.0))
	if vv < 0.12 and _v_real < 0.2:
		_animar("idle")
	else:
		_andar(_v_real)
	return false
var _aparta_v := Vector3.ZERO
var _v_real := 0.0

## Una hoja abierta en medio: por la punta; y si por ahí no cabe, la cierra de un empujón y sigue.
var _t_rodeo := 0.0
func _rodea(meta: Vector2, delta: float) -> Vector2:
	if juego.puertas == null:
		return meta
	var r: Array = juego.puertas.esquiva(global_position, meta)
	if (r[1] as Dictionary).is_empty():
		_t_rodeo = maxf(0.0, _t_rodeo - delta * 0.5)
		return meta
	_t_rodeo += delta
	var aqui := Vector2(global_position.x, global_position.z)
	if _t_rodeo > 0.9 or camino and camino.hay and not camino.recto(planta, aqui, r[0]):
		_t_rodeo = 0.0
		juego.puertas.abrir(r[1], false)
		return meta
	return r[0]

func _parar() -> void:
	velocity = Vector3.ZERO
	inercia.para()
	_v_real = 0.0
	_animar("idle")

func _llego(p: Vector3) -> bool:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() < 0.6

func _abrir_puertas(dir: Vector3) -> void:
	if juego.puertas == null:
		return
	for dd in juego.puertas.puertas:
		if dd["abierta"] or String(dd["k"]) == "secreta" or dd.get("cadena", false) or dd.get("atrancada", false):
			continue
		# las que tienen llave las deja como están (abrirlas él te quitaría el acertijo)
		if not (dd["cerrojo"] as Dictionary).is_empty() and not bool(dd.get("libre", false)):
			continue
		var c: Vector3 = juego.puertas.centro(dd)
		if absf(c.y - (global_position.y + 1.1)) > 1.2:
			continue
		var v := c - global_position
		v.y = 0.0
		# sin pararse a abrirla (con prisa, en una escena), la empuja antes: si no, llegaba con la hoja a medio girar y la cruzaba
		if v.length() < (2.0 if prisa > 1.0 or escena else 1.35) and v.normalized().dot(dir) > (0.75 if v.length() > 1.35 else 0.3):
			# bloqueada con un mueble: hay que tirarla (paseando, da media vuelta)
			if dd.has("bloqueo"):
				if estado == S.RETIRA:
					t_estado = 99.0
					return
				_puerta = dd
				_porrazos = 0
				_t_golpe_puerta = 0.5
				_poner(S.ROMPE)
				return
			if not dd.get("suya", false):
				dd["libre"] = true
			if prisa > 1.0 or not _esc.is_empty() or escena:
				juego.puertas.abrir(dd, true, global_position, 0.0, estado == S.PERSIGUE, 0.0 if estado == S.PERSIGUE else 0.6)
				if estado == S.PERSIGUE:
					ZarekSonido.en(self, "portazo", c, 0.0, 26.0)
				return
			_empieza_puerta(dd, "patada" if estado == S.PERSIGUE or estado == S.INVESTIGA and mente and mente.ira > 0.6 else "abre")
			return

func _punto_ruta_cercano() -> int:
	var k := 0
	var md := 1e9
	for i in ruta.size():
		var d: float = (ruta[i] as Vector3).distance_to(global_position)
		if d < md:
			md = d
			k = i
	return k

const NOMBRES := {"idle": "quieto", "buscar": "busca", "attack": "golpe", "walk": "anda", "run": "corre"}
## Una postura o un movimiento por su nombre. «rodillas» y «tumbado» son posturas quietas sacadas de levantarse y de caer.
func _animar(n: String, vel := 1.0) -> void:
	if model == null:
		return
	if _cur == n:
		if n in ["idle", "buscar", "dolor"]:
			model.anim.speed_scale = vel
		return
	_cur = n
	match n:
		"rodillas":
			model.otra_vez("levanta", 0.8, 0.0, 1.95)
		"tumbado":
			model.otra_vez("cae", 0.18, 0.0, model.dura("cae") - 0.02)
		"acostarse":
			model.otra_vez("levanta", 0.7, -0.75, model.dura("levanta") - 0.05)
		"attack":
			_golpea(vel)
			_cur = n
		_:
			model.otra_vez(NOMBRES.get(n, n), 0.45 if n in ["idle", "buscar"] else 0.28, vel)

## Andar, trotar o cojear, según lo deprisa que vaya: cada animación a su paso para que los pies no patinen.
func _andar(v: float) -> void:
	var n := "corre" if v > 1.75 else ("cojo" if _t_cojo > 0.0 else "anda")
	var suyo := gestos.andar(v) if gestos and n == "anda" else ""
	if estado == S.INVESTIGA and prisa <= 1.0 and _t_cojo <= 0.0 and v > 1.45 and v < 2.6:
		n = "furia"          # ya no busca: va
	elif n == "anda" and estado in [S.PATRULLA, S.VUELVE] and prisa <= 1.0 and model.arma != "":
		n = _modo_anda()
		if n == "arrastra":      # al lado de una mesa, el arma arrastrada la cruzaba
			_t_mesa -= get_physics_process_delta_time()
			if _t_mesa < 0.5 or _t_mesa > 0.8 and _t_mesa < 1.2:
				var cj := BoxShape3D.new()
				cj.size = Vector3(2.3, 0.5, 2.3)
				var qs := PhysicsShapeQueryParameters3D.new()
				qs.shape = cj
				qs.transform = Transform3D(global_basis.orthonormalized(), global_position + Vector3(0, 0.75, 0))
				qs.collision_mask = 1
				_t_mesa = 0.8
				for r in get_world_3d().direct_space_state.intersect_shape(qs, 12):
					if r["collider"] is Node and String((r["collider"] as Node).name).begins_with("ChoquesInterior"):
						_t_mesa = 1.6
						break
			if _t_mesa > 0.8:
				n = "anda"
		if n != "anda" and _t_hueco > 0.0:      # por una puerta, los brazos recogidos: con el arma al hombro el codo no cabía
			n = "anda"
	if suyo != "" and n in ["anda", "pasea", "arrastra"] and model.anim.has_animation(suyo):
		n = suyo
	if carga != "" and n in ["anda", "pasea", "arrastra"] and model.arma != "motosierra":
		n = "anda_lleva"
	if _cur != n:
		_cur = n
		model.haz(n, 0.35, maxf(v, 0.35))
	elif model.PASO.has(model.nombre(n)):
		model.anim.speed_scale = maxf(v, 0.35) / float(GwDamianModelo.PASO[model.nombre(n)])

## Hay una puerta aquí al lado (se mira cinco veces por segundo).
var _t_hueco := 0.0
var _t_mhueco := 0.0
func _hueco_tick(delta: float) -> void:
	_t_hueco -= delta
	_t_mhueco -= delta
	if _t_mhueco > 0.0 or juego.puertas == null:
		return
	_t_mhueco = 0.2
	for d in juego.puertas.puertas:
		var c: Vector3 = juego.puertas.centro(d)
		if absf(c.y - global_position.y - 1.1) < 1.2 and Vector2(c.x - global_position.x, c.z - global_position.z).length() < 1.5:
			_t_hueco = 0.7
			return

## Cada vez que cambia de sitio, un andar: como siempre, con el arma al hombro o arrastrándola (el hacha araña el suelo y se le oye venir).
var _modo := "anda"
var _modo_i := -99
var _t_arrastra := 0.0
var _t_mesa := 0.0
func _modo_anda() -> String:
	var ahora := i_dia * 10 + (1 if tregua > 0.0 else 0)
	var humor := mente.andar() if mente and mente.activa() else ""
	if humor != "":
		_modo_i = -99
		return humor
	if ahora != _modo_i:
		_modo_i = ahora
		var u := _rng.randf()
		_modo = "arrastra" if u < 0.36 and model.arma == "hacha" and planta != "ext" else ("pasea" if u < 0.62 else "anda")
	return _modo

## Andando por su casa no lleva la vista clavada al frente: de vez en cuando echa un ojo a un lado (más si sospecha o busca).
var _t_ojea := 3.0
var _ojo_p := Vector3.INF
func _ojea(delta: float, m: GwMira) -> void:
	_t_ojea -= delta
	if _t_ojea > 0.0:
		if _ojo_p != Vector3.INF:
			m.mira(_ojo_p, 0.85)
		else:
			m.deja()
		return
	if _ojo_p != Vector3.INF:
		_ojo_p = Vector3.INF
		_t_ojea = _rng.randf_range(1.2, 4.0) if estado == S.INVESTIGA else _rng.randf_range(3.5, 11.0)
		return
	var a := _rng.randf_range(0.45, 1.15) * (1.0 if _rng.randf() < 0.5 else -1.0)
	_ojo_p = global_position + (-global_basis.z).rotated(Vector3.UP, a) * 4.0 + Vector3(0, _rng.randf_range(0.5, 1.9), 0)
	_t_ojea = _rng.randf_range(0.7, 2.1)

## Lo que hace con la cabeza y con el techo, haga lo que haga el cuerpo.
var _t_dintel := 0.0
func _cabeza_tick(delta: float, pj: Vector3) -> void:
	var m: GwMira = model.mira
	if escena or estado in [S.FUERA, S.CIEGO, S.GOLPE, S.REVISA, S.RETIRA] or not tarea.is_empty() or gestos and gestos.que != "":
		m.deja()
	elif _t_escucha > 0.0 and estado in [S.PATRULLA, S.VUELVE]:
		m.mira(_escucha_p + Vector3(0, 1.3, 0))
	elif _sosp > 0.12 and _mirando_te:
		m.mira(pj + Vector3(0, 1.4, 0))
	elif estado == S.PERSIGUE and le_ve:
		m.mira(pj + Vector3(0, 1.5, 0), 0.8)
	elif estado in [S.PATRULLA, S.VUELVE, S.INVESTIGA] and carga == "":
		_ojea(delta, m)
	else:
		m.deja()
	_hueco_tick(delta)
	_t_dintel -= delta
	if _t_dintel <= 0.0:
		_t_dintel = 0.12
		# un dintel, una viga, el techo de un túnel: agacha la cabeza
		var f := -global_basis.z if velocity.length() < 0.2 else velocity.normalized()
		var o := global_position + Vector3(0, 1.3, 0)
		var sp := get_world_3d().direct_space_state
		var baja := 9.0
		for k in [0.05, 0.45, 0.8]:
			var q: Vector3 = o + f * k
			if k > 0.1 and not sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, q, 1, [get_rid()])).is_empty():
				break
			var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(q, q + Vector3(0, 1.1, 0), 1, [get_rid()]))
			if not r.is_empty():
				baja = minf(baja, float(r["position"].y) - global_position.y)
		m.encorva = 0.0 if estado in [S.FUERA, S.CIEGO] or not _esc.is_empty() else 0.62 * clampf((2.13 - baja) / 0.22, 0.0, 1.0)
	if _cur == "arrastra" and velocity.length() > 0.3:
		_t_arrastra -= delta
		if _t_arrastra <= 0.0:
			_t_arrastra = _rng.randf_range(0.75, 0.95)
			ZarekSonido.en(self, "segueta" if ZarekSonido.hay("segueta") else "gw_arrastre", global_position + global_basis.z * 0.55 + Vector3(0, 0.05, 0), 1.0, 26.0, _rng.randf_range(0.42, 0.5))

## Te ha perdido: si hay una pared cerca, dos puñetazos.
func _rabia() -> bool:
	var sp := get_world_3d().direct_space_state
	var o := global_position + Vector3(0, 1.42, 0)
	for i in 12:
		var a := rotation.y + i * TAU / 12.0
		var d := Vector3(sin(a), 0, cos(a))
		var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 2.6, 1, [get_rid()]))
		if r.is_empty() or absf((r["normal"] as Vector3).y) > 0.1:
			continue
		var n: Vector3 = Vector3(r["normal"].x, 0, r["normal"].z).normalized()
		var w: Vector3 = r["position"]
		var liso := true
		for q: Vector3 in [Vector3(0, 0.25, 0), Vector3(0, -0.8, 0), n.cross(Vector3.UP) * 0.3, n.cross(Vector3.UP) * -0.3]:
			var r2 := sp.intersect_ray(PhysicsRayQueryParameters3D.create(w + n * 0.7 + q, w - n * 0.1 + q, 1, [get_rid()]))
			liso = liso and not r2.is_empty() and absf((r2["position"] as Vector3).distance_to(w + n * 0.7 + q) - 0.7) < 0.06
		if not liso:
			continue
		var p := w + n * 0.62
		if camino and camino.hay and not camino.recto(planta, Vector2(global_position.x, global_position.z), Vector2(p.x, p.z)):
			continue
		_cita = {"lv": planta, "p": Vector3(p.x, global_position.y, p.z), "m": Vector2(w.x - n.x, w.z - n.z), "que": "rabia", "t": 4.3}
		_t_cita = 0.0
		return true
	return false

## Los pies que pisan en cada animación (parte del ciclo en que apoya cada uno).
const PISA := {"anda": [0.37, 0.86], "pasea": [0.37, 0.86], "arrastra": [0.37, 0.86], "furia": [0.36, 0.86], "corre": [0.24, 0.72], "cojo": [0.14, 0.50], "sube": [0.02, 0.50], "baja": [0.02, 0.50], "sube_corre": [0.03, 0.52]}
func _pisa() -> bool:
	if not PISA.has(_cur):
		return false
	var f := model.anim.current_animation_position / maxf(0.1, model.anim.current_animation_length)
	var antes := _fase_paso
	_fase_paso = f
	for x: float in PISA[_cur]:
		if (antes < x and f >= x) or (f < antes and (x > antes or x <= f)):
			return true
	return false

## El golpe: con el hacha, unas veces a una mano y otras a dos; la motosierra, de lado a lado. Da a los 0,55 s.
func _golpea(vel := 1.0) -> void:
	_alterna = not _alterna
	_cur = "golpe"
	if model.arma == "motosierra":
		model.otra_vez("golpe", 0.15, 1.7 * vel)
	elif model.arma == "hacha" and _alterna:
		model.otra_vez("golpe_2", 0.15, 1.1 * vel)
	else:
		model.otra_vez("golpe", 0.15, 1.06 * vel)

## Te ha visto: se para en seco, levanta la cabeza y ruge. Es el segundo que tienes para correr.
func _descubre(era: int) -> void:
	_t_desc = 0.0
	if _duda(era):
		return
	if prisa > 1.0 or not _esc.is_empty() or not era in [S.PATRULLA, S.VUELVE, S.INVESTIGA, S.ACECHA] or t_reloj - _ult_desc < 40.0:
		return
	if global_position.distance_to(presa().global_position) < 4.0 or not juego.historia.escondido.is_empty():
		return
	_ult_desc = t_reloj
	_t_desc = [1.4, 1.1, 0.9, 0.75][partida.dif] if partida else 1.1
	_cur = "descubre"
	model.otra_vez("descubre", 0.15, model.dura("descubre") / _t_desc)

## La cara de su padre (mis_c.gd, «mascaras»): la primera vez que le ve con ella no corre. Se queda quieto, baja el arma y mira. Luego se da cuenta.
func _duda(era: int) -> bool:
	if partida == null or not partida.relato.activa or int(partida.relato.hechos.get("mascara", 0)) != 1 or prisa > 1.0 or not _esc.is_empty() or not era in [S.PATRULLA, S.VUELVE, S.INVESTIGA, S.ACECHA] or partida.relato.fase >= GwRelato.F.JUEGA and partida.relato.fase <= GwRelato.F.HUYE:
		return false
	if global_position.distance_to(presa().global_position) < 2.9 or not juego.historia.escondido.is_empty():
		return false
	partida.relato.hechos["mascara"] = 2
	_ult_desc = t_reloj
	_t_desc = [8.5, 7.0, 6.0, 5.0][partida.dif]
	_cur = "duda"
	model.haz("espera_1", 0.5)
	if juego.ambiente:
		juego.ambiente.callar(_t_desc)
	ZarekSonido.en(self, "damian_resp", global_position + Vector3(0, 1.7, 0), 0.0, 20.0, 0.75)
	juego.aviso("Me tapo la cara con la de su padre. Se ha parado. Ha bajado el hacha.")
	get_tree().create_timer(_t_desc * 0.62, false).timeout.connect(func():
		if _cur == "duda":
			juego.aviso("Ladea la cabeza. No va a durar. ¡Vete!"))
	return true

## No se mete dentro de Evan: si está pegado, se echa atrás lo justo para dar el golpe.
func _no_encima(pj: Vector3, delta: float) -> void:
	var v := Vector3(global_position.x - pj.x, 0, global_position.z - pj.z)
	if v.length() > 0.95 or not _esc.is_empty():
		return
	if v.length() < 0.02:
		v = Vector3(sin(rotation.y), 0, cos(rotation.y)) * 0.02
	var q := global_position + v.normalized() * minf(0.95 - v.length(), delta * 1.6)
	if camino == null or not camino.hay or camino.recto(planta, Vector2(global_position.x, global_position.z), Vector2(q.x, q.z)):
		global_position = q

# ------------------------------------------------------------------------------------------------- abrir puertas
## Se planta delante y la abre con la mano; persiguiendo, de una patada.
func _empieza_puerta(d: Dictionary, modo: String) -> void:
	var m := Vector3(float(d["m"][0]), global_position.y, float(d["m"][1]))
	var n := Vector3(float(d["n"][0]), 0, float(d["n"][1])).normalized()
	if n.dot(global_position - m) < 0.0:
		n = -n
	var yaw := atan2(-n.x, -n.z) + PI          # mirando a la puerta
	var b := Basis(Vector3.UP, yaw)
	# en su cuerpo (mira a −Z): la mano izquierda llega a 20 cm a su izquierda, y la patada va por el medio
	var h: Dictionary = d["nodos"][0]
	var pomo := (h["piv"] as Node3D).global_position + (h["dir"] as Vector3) * (float(h["ancho"]) - 0.09)
	var lejos := 0.20 if (pomo - m).dot(b.x) < 0.0 else 0.0      # con el pomo a su derecha no se sale del hueco
	var q := (Vector3(pomo.x, global_position.y, pomo.z) + b * Vector3(lejos, 0, 0.66)) if modo == "abre" else m + n * 1.18
	if camino and camino.hay and not camino.recto(planta, Vector2(global_position.x, global_position.z), Vector2(q.x, q.z)):
		q = global_position
	var vel := 1.3 if modo == "abre" else 1.55
	_abre = {"d": d, "t": 0.0, "modo": modo, "da": (0.62 if modo == "abre" else 0.50) / vel, "dura": (1.35 if modo == "abre" else 1.05) / vel, "p": q, "yaw": yaw, "hecho": false}
	velocity = Vector3.ZERO
	var oreja := mente.escucha_puerta(d) if mente and modo == "abre" else 0.0
	if oreja > 0.0:
		_abre["oreja"] = oreja
		_cur = "escucha"
		model.otra_vez("escucha", 0.35, model.dura("escucha") / (oreja + 1.6))
		ZarekSonido.en(self, "damian_olfatea", global_position + Vector3(0, 1.6, 0), -2.0, 14.0, 0.9)
		return
	_cur = modo
	model.otra_vez(modo, 0.18, vel)
	if modo == "abre":
		ZarekSonido.en(self, "pomo", juego.puertas.centro(d), -6.0, 14.0)
		juego.puertas.pomo(d, "gira", 0.8)

func _abre_tick(delta: float) -> void:
	velocity = Vector3.ZERO
	var d: Dictionary = _abre["d"]
	if _abre.has("oreja"):
		_abre["oreja"] = float(_abre["oreja"]) - delta
		if float(_abre["oreja"]) <= 0.0:
			_abre.erase("oreja")
			_cur = "abre"
			model.otra_vez("abre", 0.25, 1.3)
			ZarekSonido.en(self, "pomo", juego.puertas.centro(d), -6.0, 14.0)
			juego.puertas.pomo(d, "gira", 0.8)
	else:
		_abre["t"] = float(_abre["t"]) + delta
	var q: Vector3 = _abre["p"]
	global_position += inercia.arrimo(global_position, q, delta, 9.0 if _abre["modo"] == "patada" else 7.0, 2.4 if _abre["modo"] == "patada" else 1.4)
	rotation.y = inercia.giro(rotation.y, float(_abre["yaw"]), 9.0, delta)
	if not _abre["hecho"] and float(_abre["t"]) >= float(_abre["da"]):
		_abre["hecho"] = true
		if not d["abierta"] and not d.has("bloqueo"):
			juego.puertas.abrir(d, true, global_position, 0.0, _abre["modo"] == "patada")
			if _abre["modo"] == "patada":
				ZarekSonido.en(self, "portazo", juego.puertas.centro(d), 2.0, 30.0)
	if float(_abre["t"]) >= float(_abre["dura"]):
		_abre = {}
		_cam_p = Vector3.INF      # desde aquí, camino nuevo

func _ojos() -> Vector3:
	return global_position + Vector3(0, 1.75, 0)

func _ve_punto(desde: Vector3, hasta: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(desde, hasta, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.is_empty()

var no_mira := false
## (miedo.gd) Se queda delante del armario, escuchando, sin abrir.
func espera_fuera(p: Vector3) -> void:
	no_mira = true
	_t_sordo = 30.0
	objetivo = p
	_poner(S.INVESTIGA)
	_revisado = true
	t_estado = 0.0

func _ve_a_evan() -> bool:
	if has_meta("no_ve") or no_mira:      # pruebas, y mientras ella está con él en el armario
		return false
	var pl: AetherPlayerFP = presa()
	var ojo_e := pl.camera.global_position
	var v := ojo_e - _ojos()
	var dist := v.length()
	if dist < 2.2:
		# pegado a su espalda, agachado y sin prisa, no se entera (acecho.gd)
		if (pl.crouching or distraido() and not pl.running) and estado in [S.PATRULLA, S.VUELVE] and Vector3(sin(rotation.y + PI), 0, cos(rotation.y + PI)).dot(Vector3(v.x, 0, v.z).normalized()) < -0.1:
			return false
		# a oscuras, agachado y sin moverse: puede pasar a dos pasos
		if dist > 1.3 and estado in [S.PATRULLA, S.VUELVE, S.INVESTIGA] and partida and partida.guaridas.tapado() and pl.moving < 0.12 and prisa <= 1.0 and not ruge():
			return false
		return _ve_punto(_ojos(), ojo_e)
	if _t_descanso > 0.0 and estado != S.PERSIGUE:
		return false
	var alcance := VE_LEJOS * (float(partida.d()["ve"]) if partida else 1.0) * (1.3 if juego.flash.visible else 0.85) * (0.6 if pl.crouching else 1.0) * (0.6 if _t_calma > 0.0 else 1.0) * (0.7 if tregua > 0.0 else 1.0) * (0.6 if distraido() else 1.0)
	if estado != S.PERSIGUE and partida and partida.guaridas.tapado():
		alcance = minf(alcance, 2.6)      # agachado en la oscuridad
	if dist > alcance:
		return false
	# el cuerpo mira a su −Z (rotation.y = rumbo + PI)
	var frente := Vector3(sin(rotation.y + PI), 0, cos(rotation.y + PI))
	if gestos and gestos.mira_atras():
		frente = frente.rotated(Vector3.UP, 2.3)      # por encima del hombro
	var vh := Vector3(v.x, 0, v.z).normalized()
	if frente.dot(vh) < (0.62 if distraido() else 0.34):
		return false
	return _ve_punto(_ojos(), ojo_e)

## No te descubre en el mismo instante en que cruzas por delante: primero se para, gruñe y mira hacia ti. Ese segundo es para apagar la luz,
## agacharte o quitarte de en medio. Cuanto más cerca, menos dura; a tres metros o persiguiéndote, nada.
var _sosp := 0.0
var _mirando_te := false
var _t_calma := 0.0          # después de una persecución se fija menos un rato: que no te encuentre otra vez al minuto
func _nota(ve: bool, pj: Vector3, delta: float) -> bool:
	_mirando_te = false
	if not ve or prisa > 1.0 or not estado in [S.PATRULLA, S.VUELVE, S.INVESTIGA, S.ACECHA]:
		var antes := _sosp
		_sosp = maxf(0.0, _sosp - delta * 0.45)
		if not ve and antes > 0.45 and _sosp <= 0.45 and estado in [S.PATRULLA, S.VUELVE] and tarea.is_empty() and not vive and _esc.is_empty():
			objetivo = _sosp_p          # algo ha visto: va a mirar
			_revisado = false
			_poner(S.INVESTIGA)
			_t_invest = 7.0
		return ve
	var dist := pj.distance_to(global_position)
	if dist < [1.9, 2.3, 2.8, 3.2][partida.dif if partida else 1]:
		return true
	_sosp_p = pj
	if _sosp <= 0.0:
		ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 1.7, 0), 0.0, 22.0, 0.95)
	var tope: float = [2.5, 1.75, 1.0, 0.55][partida.dif if partida else 1] * (0.55 + 0.75 * clampf(dist / 12.0, 0.0, 1.0)) * (1.4 if estado == S.ACECHA else 1.0) * (1.5 if _t_calma > 0.0 else 1.0) * (1.6 if tregua > 0.0 else 1.0) * (1.25 if partida and partida.relato.preguntas and partida.relato.preguntas.sabe("nino") else 1.0) * (0.6 if estado == S.INVESTIGA else 1.0)
	_sosp += delta / tope
	if partida and partida.ajustes and bool(partida.ajustes.v.get("pasos", true)):
		partida.pulso(global_position, 0.45 + 0.55 * _sosp, Color(0.85, 0.5, 0.12).lerp(Color(0.7, 0.08, 0.04), _sosp))
		partida.consejo("sosp", "Se ha parado y mira hacia ti: el borde se pone naranja. Apaga la luz, agáchate o quítate de su vista antes de que se ponga rojo.")
	if _sosp >= 1.0:
		_sosp = 0.0
		return true
	if tarea.is_empty() and _esc.is_empty():
		_mirando_te = true
		velocity = Vector3.ZERO
		if _sosp > 0.12:
			_animar("idle")
			rotation.y = inercia.giro(rotation.y, atan2(pj.x - global_position.x, pj.z - global_position.z) + PI, 3.0, delta)
	return false
var _sosp_p := Vector3.ZERO

func _me_ve_evan() -> bool:
	var cam: Camera3D = presa().camera
	var v := (global_position + Vector3(0, 1.2, 0)) - cam.global_position
	if v.length() > 30.0:
		return false
	if (-cam.global_transform.basis.z).dot(v.normalized()) < 0.5:
		return false
	return _ve_punto(cam.global_position, global_position + Vector3(0, 1.2, 0))

## Un ruido: Evan corriendo cerca, una puerta, algo que cae.
## Lo que suena al caer, romperse o chocar (ZarekObjetoFisico y botellas llaman a todo el grupo «zarek_oyentes»).
func oir_ruido(p: Vector3, fuerza: float) -> void:
	oir(p, fuerza)

func oir(p: Vector3, fuerza: float) -> void:
	if estado in [S.DORMIDO, S.PERSIGUE, S.GOLPE, S.CIEGO, S.FUERA, S.ROMPE, S.RETIRA] or _t_sordo > 0.0:
		return
	if absf(p.y - global_position.y) > 3.0:
		return
	var r := fuerza * (0.25 if ruge() else 1.0) * (0.6 if _t_calma > 0.0 else 1.0) * (0.75 if tregua > 0.0 else 1.0) * (0.5 if distraido() else 1.0)
	var d := p.distance_to(global_position)
	if d >= r:
		return
	# a mitad de una jugada (cortarte el paso, esperarte a oscuras) no la deja por un ruido lejano
	if estado == S.ACECHA and d > 3.5:
		return
	# un ruido suelto (una puerta, un interruptor) no le trae: se queda quieto escuchando. El segundo, o uno fuerte o pegado a él, sí
	if fuerza < 11.0 and d > 2.6 and estado in [S.PATRULLA, S.VUELVE] and prisa <= 1.0:
		if t_reloj - _ult_ruido < 1.2:
			return
		_ult_ruido = t_reloj
		_atento += 0.55
		if _atento < 1.0:
			_escucha_p = p
			_t_escucha = 2.4
			ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 1.7, 0), -5.0, 18.0, 0.85)
			if partida:
				partida.consejo("escucha", "Te ha oído y se ha parado a escuchar. No hagas más ruido: si no oye nada, sigue a lo suyo.")
			return
	_atento = 0.0
	_t_escucha = 0.0
	if mente and mente.ruido(p):
		return
	objetivo = p
	_revisado = false
	_poner(S.INVESTIGA)
var _t_ojo := 0.0              # segundos sin verle de verdad (aunque le oiga)
var _registra := 0             # escondites que mira por la zona antes de darse por vencido
## Ha perdido el rastro: va a mirar a otro escondite de por allí.
func _otro_sitio() -> bool:
	_registra -= 1
	var mejor := Vector3.INF
	var bd := 1e9
	for e in juego.historia.escondites:
		if not GwGuaridas.vale(e):
			continue
		var q: Vector3 = e.get("salida", e["pos"])
		if absf(q.y - global_position.y) > 1.5 or q.distance_to(global_position) < 1.8 or q.distance_to(global_position) > 9.0:
			continue
		var s := q.distance_to(visto) + _rng.randf_range(0.0, 4.0)
		if s < bd:
			bd = s
			mejor = q
	if mejor == Vector3.INF:
		return false
	objetivo = mejor
	_revisado = false
	_poner(S.INVESTIGA)
	return true
var _recazas := 0              # veces que te ha vuelto a ver en la misma persecución
var _ult_caza := -999.0
var _atento := 0.0
var _ult_ruido := -9.0
var _t_escucha := 0.0
var _escucha_p := Vector3.ZERO

## El hacha da: la salud la lleva partida.gd.
func _dar() -> void:
	atrapadas += 1
	if gestos:
		gestos.mancho = true
	ZarekSonido.en(self, "damian_hacha", global_position + Vector3(0, 1.5, 0), 4.0, 20.0)
	if partida:
		partida.danar(36.0, "damian")

## Le saca del escondite: el golpe es seguro.
func _sacar() -> void:
	vio_esconderse = false
	var e: Dictionary = juego.historia.escondido
	var p: Vector3 = e["pos"]
	_poner(S.GOLPE)
	_saca = true
	juego.historia._rendija.visible = false
	var fuera := Vector3((e["salida"] as Vector3).x - p.x, 0, (e["salida"] as Vector3).z - p.z)
	if fuera.length() > 0.05:
		var q := p + fuera.normalized() * 1.25
		q.y = global_position.y
		if global_position.distance_to(q) < 1.6:
			global_position = q
		rotation.y = atan2(-fuera.x, -fuera.z) + PI
	_cur = "saca"
	model.otra_vez("saca" if String(e["tipo"]) != "cama" else "golpe_2", 0.12, 1.25)
	if e["tipo"] in ["armario", "baul"]:
		ZarekSonido.en(self, "armario", p + Vector3(0, 1, 0), 2.0, 16.0, 1.2)
	if partida:
		partida.vibrar(160, 1.0)
		presa().shake(1.6)

## Un golpe, un tiro, una trampa. modo: golpe | caido | cepo | chispa. Devuelve false si no le afecta.
func herir(modo: String, t: float, dano: float) -> bool:
	if estado in [S.DORMIDO, S.RETIRA] or inmune > 0.0:
		return false
	# ya aturdido, otro golpe duele pero no le deja clavado para siempre: con bastante, se levanta y se va
	if estado == S.FUERA and modo == "golpe":
		heridas += dano * 0.6
		if heridas >= 3.0 + retiradas:
			_t_fuera = minf(_t_fuera, 0.25)
		return true
	heridas += dano
	if modo == "caido" and partida and partida.acecho and partida.acecho.nivel() >= 4:
		t += 3.0          # pisa mal con la izquierda: le cuesta levantarse
	if prisa > 1.0:
		t = minf(t, 9000.0) * 0.5 if t < 9000.0 else t
	fuera_modo = modo
	_t_fuera = t - 1.2 if modo == "caido" and t > 5.0 and t < 9000.0 else t      # levantarse le lleva otro rato
	tarea = {}
	_musica_obj = -60.0
	vio_esconderse = false
	_poner(S.FUERA)
	model.position = Vector3.ZERO
	model.rotation.x = 0.0
	_abre = {}
	_saca = false
	match modo:
		"caido":
			_cur = "tumbado"
			model.otra_vez("cae", 0.12, 1.25)
			get_tree().create_timer(0.8, false).timeout.connect(func():
				if estado == S.FUERA:
					ZarekSonido.en(self, "impacto_mueble", global_position + Vector3(0, 0.2, 0), 2.0, 26.0, 0.6))
		"cepo", "chispa":
			_cur = modo
			model.otra_vez(modo, 0.15)
		"sueno":             # las pastillas: se deja caer sentado y se le va la cabeza
			_cur = "dormido"
			model.otra_vez("dormido", 1.1)
			ZarekSonido.en(self, "impacto_mueble", global_position + Vector3(0, 0.2, 0), -4.0, 20.0, 0.7)
			return true
		_:
			_cur = "dolor"
			model.otra_vez("dolor", 0.12, clampf(model.dura("dolor") / maxf(0.1, t), 0.7, 1.6))
	ZarekSonido.en(self, "damian_rugido" if dano >= 1.0 else "damian_gruñe", global_position + Vector3(0, 1.6, 0), 3.0, 30.0, 1.15)
	return true

## Evan le empuja: trastabilla hacia atrás y tarda en saber dónde está. No le hace daño ni cuenta para que se retire.
func empujado(de: Vector3, t: float) -> void:
	var a := visto
	inmune = 0.0
	if not herir("golpe", t, 0.0):
		return
	_dado = true
	if mente:
		mente.siente("empujon")
	visto = a if a != Vector3.ZERO else global_position
	_no_sabe = true
	_t_calma = maxf(_t_calma, 6.0)
	var h := Vector3(global_position.x - de.x, 0, global_position.z - de.z)
	h = h.normalized() if h.length() > 0.05 else Vector3(sin(rotation.y), 0, cos(rotation.y))
	if _esc.is_empty():
		var q := global_position
		for l in [1.15, 0.8, 0.5, 0.25]:
			q = global_position + h * float(l)
			if camino == null or not camino.hay or camino.recto(planta, Vector2(global_position.x, global_position.z), Vector2(q.x, q.z)):
				break
		create_tween().tween_property(self, "global_position", q, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
var _no_sabe := false

func tumbado() -> bool:
	return estado == S.FUERA and _cur in ["tumbado", "dormido"]

func _levantarse() -> void:
	model.position = Vector3.ZERO
	if fuera_modo == "caido":
		# del suelo se levanta despacio
		fuera_modo = "levanta"
		_t_fuera = 2.3
		inmune = 2.7
		_cur = "levanta"
		model.otra_vez("levanta", 0.0, model.dura("levanta") / 2.3)
		ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 0.8, 0), 0.0, 22.0, 0.85)
		return
	model.rotation.x = 0.0
	inmune = maxf(inmune, 0.7)
	if fuera_modo == "sueno":           # se despierta: se pone en pie sin saber dónde está
		fuera_modo = "despierta"
		_t_fuera = 1.4
		_cur = "idle"
		model.otra_vez("busca", 1.2)
		ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 1.0, 0), 0.0, 22.0, 0.85)
		return
	if heridas >= 3.0 + retiradas and prisa <= 1.0:
		_retirarse()
		return
	if global_position.distance_to(presa().global_position) < 12.0 and not _no_sabe:
		visto = presa().global_position
	_no_sabe = false
	objetivo = visto
	_revisado = false
	_poner(S.INVESTIGA)

func _retirarse() -> void:
	heridas = 0.0
	retiradas += 1
	# al punto de su ruta más lejos de Evan
	var pj: Vector3 = presa().global_position
	var md := -1.0
	for q in ruta:
		var dd: float = (q as Vector3).distance_to(pj)
		if dd > md:
			md = dd
			objetivo = q
	_poner(S.RETIRA)
	if partida:
		partida.consejo("retira", "Se va, cojeando. Volverá, y cada vez tardará menos. Aprovecha.")

## Tira la puerta a golpes. Si no te ha visto entrar, prueba un par de veces y se va.
func _romper_puerta(delta: float) -> void:
	velocity = Vector3.ZERO
	if _puerta.is_empty() or not _puerta.has("bloqueo"):
		if not _puerta.is_empty() and not _puerta["abierta"]:
			juego.puertas.abrir(_puerta, true, global_position)
		t_sin_ver = 0.0
		_poner(S.PERSIGUE)
		return
	var c: Vector3 = juego.puertas.centro(_puerta)
	var nn := Vector3(float(_puerta["n"][0]), 0, float(_puerta["n"][1])).normalized()
	if nn.dot(global_position - c) < 0.0:
		nn = -nn
	rotation.y = inercia.giro(rotation.y, atan2(-nn.x, -nn.z) + PI, 6.0, delta)
	if _esc.is_empty():
		# a la distancia de la patada o del hombro, de frente
		var q := Vector3(c.x, global_position.y, c.z) + nn * (0.92 if _porrazos % 2 == 1 else 1.18)
		if camino == null or not camino.hay or camino.recto(planta, Vector2(global_position.x, global_position.z), Vector2(q.x, q.z)):
			global_position = global_position.lerp(q, minf(1.0, delta * 5.0))
	_t_golpe_puerta -= delta
	if _t_golpe_puerta > 0.0:
		return
	if not _persiguiendo and not furia and _porrazos >= 2:
		ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 1.7, 0), -2.0, 18.0)
		# en la puerta de la escalera: se da la vuelta por donde vino
		if not _esc.is_empty():
			_esc = {}
			global_position.y = y_de(planta) + 0.02 if absf(global_position.y - y_de(planta)) < 0.5 else global_position.y
		_poner(S.VUELVE)
		dir_ruta = -dir_ruta
		return
	_t_golpe_puerta = 1.25
	_porrazos += 1
	_cur = "puerta"
	if model.arma == "motosierra":
		model.otra_vez("golpe", 0.15, 1.7)
	else:
		model.otra_vez("patada" if _porrazos % 2 == 1 else "hombro", 0.15, 1.3)
	var pu := _puerta
	get_tree().create_timer(0.4, false).timeout.connect(func():
		if estado == S.ROMPE and pu.has("bloqueo"):
			juego.bloqueos.porrazo(pu, 3 if model.arma == "motosierra" else 1))
var _persiguiendo := false

## Se queda sin aparecer un rato (te ha atado, o te ha dejado).
func descansar(t: float) -> void:
	if OS.get_environment("GW_VER_DM") != "":
		print("GW dm descansa %.0f · %s" % [t, get_stack().map(func(x): return "%s:%s" % [x["function"], x["line"]])])
	_musica_obj = -60.0
	vio_esconderse = false
	if vive:
		# no se borra: se va andando a lo suyo, a la parte de su rutina que quede más lejos de Evan (si no, al soltarte de la silla
		# se volvía a su taller, que es donde estabas). Mientras se va, ni oye ni mira
		_t_sordo = [55.0, 42.0, 32.0, 24.0][partida.dif] if partida else 38.0
		_abre = {}
		_saca = false
		tregua = maxf(tregua, [390.0, 300.0, 185.0, 95.0][partida.dif if partida else 1])
		_rondando = 0.0
		manda(_parte_lejos(), tregua if dia.size() > 4 else clampf(t, 20.0, 60.0))
		_poner(S.PATRULLA)
		return
	_dormir()
	_t_descanso = t
	t_activo = 0.0

## Vuelve al taller donde te tiene atado.
func entrar_taller() -> void:
	if vive:
		_t_sordo = 0.0
		tarea = {}
		objetivo = presa().global_position
		_revisado = true
		_poner(S.INVESTIGA)
		_t_invest = 60.0
		return
	_esc = {}
	_t_descanso = 0.0
	planta = "-1"
	ruta = rutas["-1"]
	global_position = Vector3(5.0, -2.55, -6.9)
	i_ruta = _punto_ruta_cercano()
	_cam = PackedVector2Array()
	_cam_p = Vector3.INF
	visible = true
	tarea = {}
	set_physics_process(true)
	objetivo = presa().global_position
	_poner(S.INVESTIGA)

## El flash en la cara.
func cegar(t: float) -> void:
	if estado in [S.DORMIDO, S.FUERA, S.RETIRA]:
		return
	_t_ciego = t
	visto = global_position
	ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 1.7, 0), 4.0, 24.0, 1.1)
	_cur = ""
	_poner(S.CIEGO)

## Un jadeo dentro del escondite.
func oir_escondido() -> void:
	if estado == S.DORMIDO or juego.historia.escondido.is_empty():
		return
	if escena or partida and partida.relato and partida.relato.miedo.guion and partida.dif < 2:      # (miedo.mesa) la primera vez, una tos no te mata
		return
	if global_position.distance_to(presa().global_position) < 7.0 and absf(global_position.y - presa().global_position.y) < 2.0:
		vio_esconderse = true
		visto = presa().global_position
		t_sin_ver = 0.0
		_poner(S.PERSIGUE)

## ¿Hay gotas de sangre cerca? Las sigue hasta la más nueva.
## Algo que suena fuerte en cualquier sitio de la casa (una radio, una lámpara que cae): va, aunque sea en otra planta.
func atraer(p: Vector3) -> void:
	if estado in [S.DORMIDO, S.PERSIGUE, S.GOLPE, S.CIEGO, S.FUERA, S.ROMPE, S.RETIRA]:
		return
	var lv := planta_p(p)
	if lv != planta and sig_escalera(planta, lv) < 0:
		if not rutas.has(lv) or _me_ve_evan():
			return
		aparecer(lv)
	tarea = {}
	objetivo = p
	_revisado = false
	_poner(S.INVESTIGA)
	_t_invest = 45.0
var _t_invest := 14.0

## La campanilla: acude esté donde esté (menos tirado en el suelo o encima de Evan). Si no se le ve por la casa, sale de
## su ruta más lejana y viene andando.
func llamar(p: Vector3) -> void:
	if estado == S.DORMIDO:
		if _t_descanso > 0.0 and fuera_modo != "":
			return          # curándose: no puede
		_t_descanso = 0.0
		t_activo = 60.0
		var lv := planta_p(p)
		if not rutas.has(lv):
			lv = "0"
		aparecer(lv)
	llamado = true
	atraer(p)
	if estado == S.INVESTIGA:
		_revisado = true
var llamado := false
## La primera noche la lleva noche.gd: en qué planta tiene que quedarse y hacia dónde mira mientras sirve.
var planta_fija := ""
var mira_a := Vector3.INF

func _oler(delta: float) -> bool:
	if _t_sordo > 0.0:      # acaba de dejarte: ni la sangre
		return false
	_t_sangre -= delta
	if _t_sangre > 0.0 or partida == null:
		return false
	_t_sangre = 0.8
	var g: Vector3 = partida.olfatear(global_position)
	if g == Vector3.INF or absf(g.y - global_position.y) > 1.0:
		return false
	tarea = {}
	objetivo = g
	ZarekSonido.en(self, "damian_olfatea", global_position + Vector3(0, 1.4, 0), -4.0, 18.0)
	_poner(S.INVESTIGA)
	t_estado = 0.0
	return true

## Evan está escondido cerca. La primera vez no se le ocurre mirar; cada vez que repite el mismo sitio, más.
func _toca_revisar() -> bool:
	_revisado = true
	if partida == null or partida.explorar:
		return false
	var e: Dictionary = juego.historia.escondido
	var p: Vector3 = e["pos"]
	if ruge():      # con la motosierra no escucha: abre lo que tenga cerca
		return absf(p.y - global_position.y) < 1.5 and Vector2(p.x - global_position.x, p.z - global_position.z).length() < [3.5, 5.0, 6.5, 8.0][partida.dif]
	if absf(p.y - global_position.y) > 1.5 or Vector2(p.x - global_position.x, p.z - global_position.z).length() > 7.5:
		return false
	var clave := "%s|%.0f" % [e["t"], p.x]
	var n := int(partida.usos.get(clave, 0))
	partida.usos[clave] = n + 1
	return _rng.randf() < ([0.35, 0.5, 0.65, 0.8][mini(n, 3)] if partida.dif <= 1 else [0.3, 0.65, 0.95][mini(n, 2)]) * float(partida.d()["revisa"])

## Se planta delante y escucha: si Evan respira, abre. Los que ya conoce de sobra los abre sin más.
func _revisar_escondite(delta: float, escondido: bool) -> void:
	if not escondido:
		_poner(S.PERSIGUE if le_ve else S.VUELVE)
		return
	if partida.aguanta.activo:       # tirando de la puerta: lo lleva GwAguanta
		velocity = Vector3.ZERO
		return
	var e: Dictionary = juego.historia.escondido
	var p: Vector3 = e["pos"]
	var lejos := Vector2(p.x - global_position.x, p.z - global_position.z).length()
	if t_estado < 9.0 and lejos > 1.35 and _t_revisa <= 0.0:
		if not _ir(p, ANDA, delta):
			return
	if _t_revisa <= 0.0:
		_t_revisa = _rng.randf_range(4.0, 5.4)
		var como := "agacha" if String(e["tipo"]) == "cama" else "escucha"
		if como == "escucha" and String(e["tipo"]) == "armario" and mente and mente.llama_al_armario(int(partida.usos.get("%s|%.0f" % [e["t"], p.x], 0))):
			como = "llama"
			_t_revisa = 5.2
			for tt: float in [0.95, 1.35, 1.75]:
				get_tree().create_timer(tt * _t_revisa / model.dura("llama"), false).timeout.connect(func():
					if _cur == "llama":
						ZarekSonido.en(self, "golpe_madera", p + Vector3(0, 1.35, 0), -2.0, 24.0, 1.4)
						partida.vibrar(45, 0.8))
			partida.consejo("nudillos", "Está llamando a la puerta del armario. Este escondite ya se lo sabe: no respires, y la próxima vez busca otro.")
		_cur = como
		model.otra_vez(como, 0.4, model.dura(como) / _t_revisa)
		ZarekSonido.en(self, "damian_olfatea", global_position + Vector3(0, 1.6, 0), 2.0, 16.0, 0.9)
		partida.vibrar(60, 0.5)
		if como == "agacha":
			# se le ve bajar por el hueco: las rodillas, la mano, la cara
			partida.vibrar(140, 0.9)
			var h: GwHistoria = juego.historia
			create_tween().tween_property(h, "rendija_k", 0.6, 1.6).set_trans(Tween.TRANS_SINE)
			partida.mision.urgente("¡APÁRTATE DE ÉL!", "Arrástrate con el mando hacia el otro lado", Vector3.INF, _t_revisa - 0.6)
	velocity = Vector3.ZERO
	# delante de la puerta del armario (o del canto de la cama), de frente
	var fu := Vector3((e["salida"] as Vector3).x - p.x, 0, (e["salida"] as Vector3).z - p.z)
	if fu.length() > 0.05:
		var qd := p + fu.normalized() * (1.25 if _cur in ["escucha", "llama"] else 1.38)
		if camino == null or not camino.hay or camino.recto(planta, Vector2(global_position.x, global_position.z), Vector2(qd.x, qd.z)):
			global_position = global_position.lerp(Vector3(qd.x, global_position.y, qd.z), minf(1.0, delta * 4.0))
	rotation.y = inercia.giro(rotation.y, atan2(p.x - global_position.x, p.z - global_position.z) + PI, 5.0, delta)
	var antes := _t_revisa
	_t_revisa -= delta
	# le deja un instante para reaccionar; después, cualquier aliento le delata
	if String(e["tipo"]) == "cama":
		# mira por debajo: hay que estar en el otro lado cuando la cara llega al suelo
		if _cur == "agacha" and antes >= 1.5 and _t_revisa < 1.5 and not partida.prueba and not partida.guaridas.lejos_de(global_position):
			_t_revisa = 0.0
			partida.mision.urgente("", "", Vector3.INF, 0.0)
			_sacar()
			return
	elif antes < 2.9 and partida.guaridas.ruido >= 1.0:
		_t_revisa = 0.0
		if not _tira_de_la_puerta(true):
			_sacar()
		return
	if _t_revisa <= 0.0:
		var n := int(partida.usos.get("%s|%.0f" % [e["t"], p.x], 0))
		_t_revisa = 0.0
		if n >= (7 if partida.dif <= 1 else 4):
			_sacar()     # este ya se lo sabe
		elif _tira_de_la_puerta(false):
			pass
		else:
			ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 1.6, 0), -2.0, 16.0, 0.9)
			_nada_ahi()

## Pegado a la puerta, escuchando (guaridas.gd: ahí moverse suena).
func escuchando() -> bool:
	return estado == S.REVISA and _t_revisa > 0.0 and _t_revisa < 3.4

## Antes de abrir el armario, tira: si Evan la sujeta por dentro (GwAguanta), cree que está atrancado. oido = le ha oído respirar.
var _tirones := 0
func _tira_de_la_puerta(oido: bool) -> bool:
	if String(juego.historia.escondido.get("tipo", "")) != "armario" or vio_esconderse or prisa > 1.0 or partida.prueba and not has_meta("tira"):
		return false
	var prob: float = [1.0, 0.9, 0.65, 0.45][partida.dif] if oido else ([0.25, 0.32, 0.4, 0.5][partida.dif] if _tirones > 0 else 0.7)
	if _rng.randf() > prob and not has_meta("tira"):
		return false
	_tirones += 1
	partida.consejo("puerta", "Está tirando de la puerta. Mantén el dedo puesto para sujetarla hasta que se canse; entre tirones puedes aflojar. Si te ha visto entrar, no servirá.")
	partida.aguanta.empieza()
	return true

func se_cansa_de_tirar() -> void:
	_t_revisa = 0.0
	_cur = ""
	_nada_ahi()

func _planta_de(y: float) -> String:
	if y < -5.0:
		return "-2"
	if y < -0.5:
		return "-1"
	if y < 4.0:
		return "0"
	if y < 7.6:
		return "1"
	return "2"

# ================================================================================================== las escaleras
## El recorrido de una escalera punto a punto (cada 20 cm), con la altura de cada peldaño medida con rayos.
func tramo(k: int) -> Dictionary:
	if _tramos.has(k):
		return _tramos[k]
	var e: Dictionary = ESCALERAS[k]
	if e.has("pts3"):
		var lp: Array = []
		var lt := 0.0
		var sq := [0.0]
		for i in (e["pts3"] as Array).size() - 1:
			var a3: Vector3 = e["pts3"][i]
			var b3: Vector3 = e["pts3"][i + 1]
			var n3 := maxi(1, int(a3.distance_to(b3) / 0.4))
			for j in n3 + (1 if i == (e["pts3"] as Array).size() - 2 else 0):
				lp.append(a3.lerp(b3, float(j) / n3))
		for i in lp.size() - 1:
			lt += Vector2(lp[i].x, lp[i].z).distance_to(Vector2(lp[i + 1].x, lp[i + 1].z))
			sq.append(lt)
		_tramos[k] = {"p": lp, "s": sq, "l": lt}
		return _tramos[k]
	var y := float(juego.datos["niveles"][e["a"]]["y"])
	var pts: Array = e["pts"]
	var l: Array = []
	var sp := get_world_3d().direct_space_state
	for i in pts.size() - 1:
		var a := Vector2(pts[i][0], pts[i][1])
		var b := Vector2(pts[i + 1][0], pts[i + 1][1])
		var n := maxi(1, int(a.distance_to(b) / 0.2))
		for j in n + (1 if i == pts.size() - 2 else 0):
			var q := a.lerp(b, float(j) / n)
			var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, y + 0.75, q.y), Vector3(q.x, y - 0.6, q.y), 1))
			if not r.is_empty():
				y = float(r["position"].y)
			l.append(Vector3(q.x, y, q.y))
	var largo := 0.0
	var ss := [0.0]
	for i in l.size() - 1:
		largo += Vector2(l[i].x, l[i].z).distance_to(Vector2(l[i + 1].x, l[i + 1].z))
		ss.append(largo)
	# los peldaños, como una rampa: los pies no dan saltos
	var suave: Array = []
	for i in l.size():
		var m := 0.0
		var c := 0
		for j in range(maxi(0, i - 1), mini(l.size(), i + 2)):
			m += l[j].y
			c += 1
		suave.append(Vector3(l[i].x, m / c, l[i].z))
	_tramos[k] = {"p": suave, "s": ss, "l": largo}
	return _tramos[k]

func punto(k: int, s: float) -> Vector3:
	var t := tramo(k)
	var ss: Array = t["s"]
	for i in ss.size() - 1:
		if s <= float(ss[i + 1]):
			return (t["p"][i] as Vector3).lerp(t["p"][i + 1], clampf((s - float(ss[i])) / maxf(0.001, float(ss[i + 1]) - float(ss[i])), 0.0, 1.0))
	return t["p"][ss.size() - 1]

## Hacia dónde mira la rampa en ese punto (para dejar el aceite pegado a los escalones).
func normal(k: int, s: float) -> Vector3:
	var d := (punto(k, s + 0.35) - punto(k, s - 0.35)).normalized()
	return d.cross(Vector3.UP).normalized().cross(d).normalized()

## {k, s, d, l}: la escalera más cercana a p (que esté a su altura).
func escalera_cerca(p: Vector3) -> Dictionary:
	var mejor := {}
	var md := 1.6
	for k in ESCALERAS.size():
		var t := tramo(k)
		for i in (t["p"] as Array).size():
			var q: Vector3 = t["p"][i]
			if absf(q.y - p.y) > 0.7:
				continue
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d < md:
				md = d
				mejor = {"k": k, "s": t["s"][i], "d": d, "l": t["l"]}
	return mejor

func _escalera_entre(a: String, b: String) -> int:
	for k in ESCALERAS.size():
		if ESCALERAS[k]["a"] == a and ESCALERAS[k]["b"] == b or ESCALERAS[k]["a"] == b and ESCALERAS[k]["b"] == a:
			return k
	return -1

func en_escalera(k: int) -> bool:
	return not _esc.is_empty() and int(_esc["k"]) == k

func donde_escalera() -> float:
	return float(_esc.get("s", -99.0))

func _hacia_escalera(k: int, v: float, delta: float, tras: S) -> void:
	var sube := String(ESCALERAS[k]["a"]) == planta
	var ini := punto(k, 0.0 if sube else float(tramo(k)["l"]))
	if _ir(ini, v, delta) or Vector2(ini.x - global_position.x, ini.z - global_position.z).length() < 0.45:
		if estado == S.ROMPE:
			return
		if Vector2(ini.x - global_position.x, ini.z - global_position.z).length() > 1.4:
			_t_invest = 0.0       # no se llega: lo deja
			return
		var t0 := _t_invest
		_esc = {"k": k, "s": 0.0 if sube else float(tramo(k)["l"]), "dir": 1.0 if sube else -1.0, "tras": tras}
		_poner(tras)
		_t_invest = t0

## Evan huye por una escalera: detrás.
func _tras_por_escalera(pj: Vector3, delta: float) -> bool:
	var suelo := y_de(planta) if juego.datos["niveles"].has(planta) else 0.0
	if planta == planta_p(pj) and absf(pj.y - suelo) < (0.55 if planta != "ext" else 1.0):
		_t_esc = 0.0
		return false
	var k := -1
	var c := escalera_cerca(pj)
	if not c.is_empty() and planta in [ESCALERAS[c["k"]]["a"], ESCALERAS[c["k"]]["b"]]:
		k = int(c["k"])
	else:
		k = sig_escalera(planta, planta_p(pj))
	if k < 0:
		return false
	_t_esc += delta
	if _t_esc > 14.0:
		return false
	t_sin_ver = minf(t_sin_ver, 1.0)
	_hacia_escalera(k, corre_v(), delta, S.PERSIGUE)
	return true
var _t_esc := 0.0

func _escalera_tick(delta: float, pj: Vector3, escondido: bool) -> void:
	var k := int(_esc["k"])
	var l := float(tramo(k)["l"])
	var caza: bool = _esc["tras"] == S.PERSIGUE
	if le_ve:
		visto = pj
		if not caza:
			_poner(S.PERSIGUE)
			_musica_obj = -6.0
			return
	if caza and not escondido and pj.distance_to(global_position) < 1.45 and absf(pj.y - global_position.y) < 1.3:
		_poner(S.GOLPE)
		return
	# si Evan se da la vuelta, él también
	if caza and le_ve:
		var c := escalera_cerca(pj)
		var s_e := float(_esc["s"])
		if not c.is_empty() and int(c["k"]) == k:
			s_e = float(c["s"])
		elif absf(pj.y - punto(k, 0.0).y) < 0.6:
			s_e = -1.0
		elif absf(pj.y - punto(k, l).y) < 0.6:
			s_e = l + 1.0
		if absf(s_e - float(_esc["s"])) > 0.7:
			_esc["dir"] = signf(s_e - float(_esc["s"]))
	var t := _tiro(k, float(_esc["s"]))
	var v := (CORRE * 0.8 if caza else ANDA * 1.12) * (0.6 if _t_cojo > 0.0 else 1.0)
	if not t.is_empty():
		# en los peldaños, al paso que dan sus piernas
		var T := float(t["T"])
		if caza and _t_cojo <= 0.0:
			v = minf(v, 4.0 * T / 0.54) if float(_esc["dir"]) > 0.0 else minf(v, 2.9)
		else:
			v = 2.0 * T / 0.92
	var antes := global_position
	var s := float(_esc["s"]) + float(_esc["dir"]) * v * delta
	var p := punto(k, clampf(s, 0.0, l))
	var dir := Vector3(p.x - antes.x, 0, p.z - antes.z)
	if dir.length() > 0.001:
		dir = dir.normalized()
		_abrir_puertas(dir)
		if estado == S.ROMPE:
			velocity = Vector3.ZERO
			return
		rotation.y = inercia.giro(rotation.y, atan2(dir.x, dir.z) + PI, 8.0, delta)
	_esc["s"] = clampf(s, 0.0, l)
	# entra en la escalera desde donde esté, sin dar un salto hasta la línea del medio
	var pone := Vector3(p.x - antes.x, 0, p.z - antes.z).limit_length(delta * maxf(2.2, v * 1.35))
	global_position = Vector3(antes.x + pone.x, move_toward(antes.y, p.y, delta * 3.2), antes.z + pone.z)
	velocity = dir * v
	_anima_escalera(k, clampf(s, 0.0, l), v, caza and _t_cojo <= 0.0)
	if s <= 0.0 or s >= l:
		_acaba_escalera(String(ESCALERAS[k]["a"] if s <= 0.0 else ESCALERAS[k]["b"]), p)

## Los tiros de peldaños de cada escalera: hacia dónde suben, el canto de la primera huella (a lo largo de ese rumbo), su altura, huella, tabica y
## cuántos hay. Sirve para que cada pie caiga en su escalón.
const TIROS := {
	0: [{"d": Vector2(0, -1), "e": -1.6, "y": 0.95, "T": 0.3637, "R": 0.15, "n": 12}, {"d": Vector2(1, 0), "e": -1.964, "y": 2.75, "T": 0.3122, "R": 0.15, "n": 12}],
	1: [{"d": Vector2(-1, 0), "e": -1.9395, "y": 4.584, "T": 0.255, "R": 0.1842, "n": 19}],
	2: [{"d": Vector2(0, 1), "e": -6.3, "y": -2.421, "T": 0.2632, "R": 0.1789, "n": 19}],
}

func _tiro(k: int, s: float) -> Dictionary:
	var a := punto(k, maxf(0.0, s - 0.05))
	var b := punto(k, minf(float(tramo(k)["l"]), s + 0.05))
	var rumbo := Vector2(b.x - a.x, b.z - a.z).normalized()
	for t: Dictionary in TIROS.get(k, []):
		var u: float = (t["d"] as Vector2).dot(Vector2(a.x + b.x, a.z + b.z) * 0.5)
		var i := (u - float(t["e"])) / float(t["T"])
		if rumbo.dot(t["d"]) > 0.95 and i > -0.5 and i < float(t["n"]) - 0.45:
			return t
	return {}

func _anima_escalera(k: int, s: float, v: float, corre: bool) -> void:
	var t := _tiro(k, s)
	var sube := float(_esc["dir"]) > 0.0
	if t.is_empty() or corre and not sube:
		_andar(v)
		model.position.y = lerpf(model.position.y, 0.0, 0.2)
		return
	var n := ("sube_corre" if corre else "sube") if sube else "baja"
	if carga != "" and not corre and model.arma != "motosierra":
		n += "_lleva"
	var e: Array = GwDamianModelo.ESCALONES[n]
	var T := float(t["T"])
	var R := float(t["R"])
	var u: float = (t["d"] as Vector2).dot(Vector2(global_position.x, global_position.z))
	var delante := -float(e[2]) * T / 0.28
	var alto := float(e[3]) * R / 0.18
	var y := 0.0
	var fase := 0.0
	if sube:
		var i := (u + delante - float(t["e"])) / T
		y = float(t["y"]) + R * i - alto
		fase = fposmod(i / (4.0 if corre else 2.0), 1.0)
	else:
		var j := (u - delante - float(t["e"])) / T
		y = float(t["y"]) + R * (j - 1.0) - alto
		fase = fposmod(-j / 2.0, 1.0)
	if _cur != n:
		_cur = n
		model.otra_vez(n, 0.3, 0.0)
	model.anim.seek(fase * model.anim.current_animation_length, true)
	model.position.y = lerpf(model.position.y, clampf(y - global_position.y, -0.3, 0.3), 0.25)

func _acaba_escalera(lv: String, p: Vector3) -> void:
	model.position.y = 0.0
	var tras: int = _esc["tras"]
	var t0 := _t_invest
	_esc = {}
	planta = lv
	ruta = rutas[lv]
	i_ruta = _punto_ruta_cercano()
	_cam = PackedVector2Array()
	_cam_p = Vector3.INF
	t_cambio = 0.0
	_t_esc = 0.0
	global_position = p
	if tras == S.PERSIGUE:
		# llega arriba: sabe por dónde se ha ido, no dónde está
		estado = S.PERSIGUE
		t_estado = 0.0
		if absf(visto.y - p.y) > 1.5:
			visto = Vector3(presa().global_position.x, p.y, presa().global_position.z) if presa().global_position.distance_to(p) < 7.0 else p
		t_sin_ver = 1.5
	elif tras == S.RETIRA:
		objetivo = ruta[(i_ruta + ruta.size() / 2) % ruta.size()]
		_poner(S.RETIRA)
	else:
		_poner(tras)
		_t_invest = maxf(14.0, t0)

## Aceite en los escalones: rueda hasta abajo.
func rodar() -> bool:
	if _esc.is_empty() or inmune > 0.0 or estado in [S.DORMIDO, S.FUERA, S.RETIRA]:
		return false
	var k := int(_esc["k"])
	var s0 := float(_esc["s"])
	heridas += 3.0
	fuera_modo = "rueda"
	_t_fuera = 99.0
	tarea = {}
	_musica_obj = -60.0
	estado = S.FUERA
	t_estado = 0.0
	velocity = Vector3.ZERO
	_cur = "rueda"
	model.otra_vez("agacha", 0.12, 0.0, 2.4)      # hecho un ovillo
	ZarekSonido.en(self, "damian_rugido", global_position + Vector3(0, 1.6, 0), 6.0, 50.0, 1.25)
	var dura := 0.55 + s0 * 0.2
	var signo := -1.0 if float(_esc["dir"]) > 0.0 else 1.0     # subiendo cae de espaldas; bajando, de cabeza
	var vueltas := maxf(1.0, roundf(s0 / 2.4))
	var fin := signo * TAU * vueltas
	var medio := 0.42            # la altura de su centro hecho un ovillo
	var tw := create_tween()
	tw.tween_method(func(u: float):
		global_position = punto(k, s0 * (1.0 - u))
		model.rotation.x = fin * u
		model.position = Vector3(0, medio + 0.22 * absf(sin(u * PI * vueltas * 2.0)) * (1.0 - u), 0) - model.basis.orthonormalized() * Vector3(0, medio, 0), 0.0, 1.0, dura).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	for i in int(dura / 0.2):
		get_tree().create_timer(0.2 * i + 0.15, false).timeout.connect(func():
			ZarekSonido.en(self, "impacto_mueble" if i % 2 == 0 else "tablon", global_position, 4.0, 50.0, _rng.randf_range(0.6, 0.85))
			if partida:
				partida.vibrar(70, 0.7))
	tw.tween_callback(func():
		var lv := String(ESCALERAS[k]["a"])
		_esc = {}
		planta = lv
		ruta = rutas[lv]
		_cam_p = Vector3.INF
		global_position = punto(k, 0.0)
		model.rotation.x = 0.0
		model.position = Vector3.ZERO
		_animar("tumbado")
		fuera_modo = "caido"
		_t_fuera = 7.4
		ZarekSonido.en(self, "impacto_mueble", global_position, 8.0, 60.0, 0.5)
		if partida:
			partida._mancha(global_position))
	return true

## Un clavo en el pie: anda peor, deja gotas y se le oye arrastrarlo.
func cojear(t: float) -> void:
	_t_cojo = t

func _cojo_tick(delta: float) -> void:
	if _t_cojo <= 0.0:
		return
	_t_cojo -= delta
	if Vector2(velocity.x, velocity.z).length() < 0.2:
		return
	_t_gota -= delta
	if _t_gota <= 0.0:
		_t_gota = 0.62
		if partida:
			partida._mancha(global_position + global_transform.basis.x * 0.12)
		ZarekSonido.en(self, "gw_arrastre", global_position, -8.0, 26.0, 1.5)

## El arma en la mano o no (en el último rato la deja en el suelo; a la mesa no se sienta con ella).
## (seis.gd) Las dos últimas cosas que hace.
func quita_mascara() -> void:
	model.otra_vez("mascara", 0.4)
	_cur = "mascara"
	get_tree().create_timer(2.45, false).timeout.connect(model.quitar_mascara)
func abraza() -> void:
	model.suelta_mascara(global_position.y)
	model.otra_vez("abraza", 0.35)
	_cur = "abraza"
	get_tree().create_timer(model.dura("abraza") - 0.05, false).timeout.connect(func():
		model.otra_vez("abrazado", 0.2)
		_cur = "abrazado")

func con_hacha(si: bool) -> void:
	_con_arma = si
	model.toma("hacha" if si else "")

# ================================================================================================== te agarra
func puede_agarrar() -> bool:
	return visible and _esc.is_empty() and model.arma != "motosierra" and global_position.distance_to(presa().global_position) < 3.2

## La captura, vista desde los ojos de Evan: te coge por la ropa, te mira de cerca y golpea. Acaba en negro. La vista es suya (cámara propia).
## Hacia dónde, alrededor de Evan, cabe su cuerpo entero (lo más cerca de donde ya está): si no, se metía en el mueble de al lado.
func _frente_libre(p: Vector3, hacia: Vector3) -> Vector3:
	var esp := get_world_3d().direct_space_state
	var ci := CylinderShape3D.new()
	ci.radius = 0.36
	ci.height = 1.35
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ci
	q.collision_mask = 1
	q.exclude = [get_rid(), juego.player.get_rid()]
	for g in [0.0, 0.35, -0.35, 0.7, -0.7, 1.1, -1.1, 1.6, -1.6, 2.1, -2.1, 2.7, -2.7, PI]:
		var d := hacia.rotated(Vector3.UP, g)
		q.transform = Transform3D(Basis(), p + d * 1.18 + Vector3(0, 0.98, 0))
		if esp.intersect_shape(q, 1).is_empty() and esp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p + d * 1.18 + Vector3(0, 1.2, 0), 1, q.exclude)).is_empty():
			return d
	return hacia

func agarra(pl: AetherPlayerFP) -> void:
	escena = true
	velocity = Vector3.ZERO
	_musica_obj = -60.0
	_abre = {}
	_saca = false
	var hacia := Vector3(global_position.x - pl.global_position.x, 0, global_position.z - pl.global_position.z)
	hacia = hacia.normalized() if hacia.length() > 0.1 else -pl.global_transform.basis.z
	hacia = _frente_libre(pl.global_position, hacia)
	var sitio := pl.global_position + hacia * 1.18
	sitio.y = global_position.y
	var de := global_position
	var yaw := atan2(-hacia.x, -hacia.z) + PI
	var yaw0 := rotation.y
	model.position = Vector3.ZERO
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 92.0
	cam.near = 0.04
	cam.far = pl.camera.far
	cam.cull_mask = 0xFFFFF & ~(1 << 19)
	juego.add_child(cam)
	var c0 := pl.camera.global_transform
	cam.global_transform = c0
	cam.current = true
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.9, 0.78)
	luz.light_energy = 0.7
	luz.omni_range = 2.6
	luz.position = Vector3(0.16, 0.2, 0.0)
	cam.add_child(luz)
	_cur = "atrapa"
	model.otra_vez("atrapa", 0.12)
	ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 1.7, 0), 5.0, 20.0, 0.85)
	var cab := model.esqueleto.find_bone("mixamorig_Head")
	if cab < 0:
		cab = model.esqueleto.find_bone("mixamorig:Head")
	var t := 0.0
	var hechos := 0
	while t < 2.80:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if get_tree().paused:
			continue
		var dt := get_process_delta_time()
		t += dt
		global_position = de.lerp(sitio, smoothstep(0.0, 0.22, t))
		rotation.y = lerp_angle(yaw0, yaw, smoothstep(0.0, 0.2, t))
		var k := smoothstep(0.42, 1.2, t)
		var g := smoothstep(2.66, 2.76, t)
		var susto := exp(-maxf(t - 0.27, 0.0) * 9.0) * float(t > 0.27)
		var base := Transform3D(Basis(Vector3.UP, yaw + PI), sitio)
		var tb := Vector3(sin(t * 7.1), sin(t * 9.3 + 1.0), 0) * 0.004 * (1.0 + 3.0 * k)
		var pos := base * (Vector3(0, lerpf(1.58, 1.66, k), lerpf(1.18, 0.98, k)) + tb + Vector3(0.10 * g, -0.16 * g, 0.14 * g + 0.05 * susto))
		var ojo := model.esqueleto.global_transform * model.esqueleto.get_bone_global_pose(cab).origin
		var m := Transform3D(Basis(), pos).looking_at(ojo + Vector3(0, 0.02, 0))
		m.basis = m.basis * Basis(Vector3.FORWARD, 0.5 * g + 0.05 * susto)
		cam.global_transform = c0.interpolate_with(m, smoothstep(0.0, 0.26, t))
		if hechos == 0 and t > 0.3:
			hechos = 1
			ZarekSonido.en(self, "impacto_tela", pos, 4.0, 10.0, 0.7)
			if partida:
				partida.vibrar(140, 0.9)
		elif hechos == 1 and t > 0.95:
			hechos = 2
			ZarekSonido.en(self, "damian_resp", ojo, 6.0, 12.0, 0.8)
		elif hechos == 2 and t > 2.70:
			hechos = 3
			ZarekSonido.en(self, "damian_hacha", pos, 6.0, 20.0)
			ZarekSonido.en(self, "carne", pos, 4.0, 12.0, 0.8)
			if partida:
				partida.vibrar(400, 1.0)
	escena = false
	cam.queue_free()
	pl.camera.current = true
