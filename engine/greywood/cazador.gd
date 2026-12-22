extends CharacterBody3D
class_name GwDamian
## Damian en GREYWOOD: el modelo de Zarek (damian.glb, con el hacha y sus animaciones) recorriendo las rutas de
## patrulla del plano (marcas «pat»: planta baja, sótano y fuera), con su farol al cinto. Ve a Evan (cono, distancia
## según la linterna y si va agachado, y un rayo que no atraviesa muros ni puertas), le oye correr y oye las puertas.
## Persigue corriendo, abre las puertas que encuentra (de una patada si persigue), busca donde le perdió y vuelve a
## su ruta. Si le alcanza, levanta el hacha (medio segundo para apartarse) y pega: la salud, la captura y la derrota las
## lleva partida.gd. En los escondites no le ve, salvo si le vio meterse; pero aprende: los que Evan repite los revisa,
## y delante de uno escucha (hay que contener la respiración). También sigue las gotas de sangre.

enum S { DORMIDO, PATRULLA, INVESTIGA, PERSIGUE, VUELVE, GOLPE, CIEGO, REVISA, FUERA, ROMPE, RETIRA }

const ANDA := 1.55
const INVESTIGA_V := 2.3
const CORRE := 4.1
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
var model: Node3D
var anim: AnimationPlayer
var _cur := ""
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
	var ps: PackedScene = load("res://zarek/modelos/damian.glb")
	model = ps.instantiate()
	model.rotation.y = PI
	model.scale = Vector3.ONE * 1.08
	add_child(model)
	ZarekMateriales.arreglar(model, true)
	var found := model.find_children("*", "AnimationPlayer", true, false)
	if found.size() > 0:
		anim = found[0]
		for n in ["hacha_guardia", "hacha_caminar", "hacha_correr", "hacha_buscar"]:
			if anim.has_animation(n):
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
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
	_dormir()
	# para fotos: GW_DAMIAN_EN="x,y,z,giro" (quieto, de guardia)
	var en := OS.get_environment("GW_DAMIAN_EN")
	if en != "":
		var v := en.split(",")
		global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
		rotation.y = float(v[3])
		visible = true
		estado = S.PATRULLA
		_animar("idle")
		set_physics_process(false)
		set_meta("foto", true)

func _dormir() -> void:
	estado = S.DORMIDO
	if model:
		model.rotation.x = 0.0
		model.position = Vector3.ZERO
	visible = false
	global_position = Vector3(0, -40, 0)
	set_physics_process(false)

## Aparece en la ruta de una planta, en el punto más lejos de Evan que no vea.
func aparecer(lv: String) -> void:
	if not rutas.has(lv):
		return
	planta = lv
	ruta = rutas[lv]
	var pj: Vector3 = juego.player.global_position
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
	set_physics_process(true)
	_poner(S.PATRULLA)

## La primera vez: ya está ahí, trabajando en la cocina. Lo primero que se sabe de él son los golpes del cuchillo.
func empezar_en_casa() -> void:
	aparecer("0")
	var t: Array = TAREAS[0]
	var q := Vector3((t[1] as Vector2).x, global_position.y, (t[1] as Vector2).y)
	if juego.player.global_position.distance_to(q) < 9.0 or _ve_punto(q + Vector3(0, 1.6, 0), juego.player.camera.global_position):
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
	var m: Vector2 = TAREAS[int(tarea["i"])][2]
	rotation.y = lerp_angle(rotation.y, atan2(m.x - global_position.x, m.y - global_position.z) + PI, minf(1.0, delta * 5.0))
	if float(tarea["golpe"]) <= 0.0:
		var o := global_position + Vector3(0, 1.0, 0)
		if tarea["que"] == "cortar":
			# tres o cuatro golpes seguidos y una pausa
			tarea["n"] = int(tarea.get("n", 0)) + 1
			tarea["golpe"] = 1.05 if int(tarea["n"]) % 4 != 0 else _rng.randf_range(2.2, 3.6)
			_cur = ""
			_animar("attack", 1.25)
			var dd := o
			get_tree().create_timer(0.45).timeout.connect(func():
				ZarekSonido.en(self, "golpe_madera", dd, 3.0, 34.0, 0.72)
				ZarekSonido.en(self, "carne", dd, 0.0, 22.0, 0.9))
		else:
			tarea["golpe"] = _rng.randf_range(0.75, 0.95)
			_animar("buscar")
			ZarekSonido.en(self, "gw_arrastre", o, -3.0, 24.0, 1.7)
	if float(tarea["t"]) <= 0.0:
		tarea = {}
		_cur = ""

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
		_luz_t[cid] = t_reloj
		var sala := cid.get_slice("|", 1)
		var on: bool = juego.elec.sala_encendida(cid)
		if on and (sala != sala_e or _rng.randf() < 0.35) and _rng.randf() < 0.75:
			juego.elec.pulsar_interruptor(it)
		elif not on and _rng.randf() < 0.3 and juego.elec.corriente and not juego.interior.todas_fundidas(cid):
			juego.elec.pulsar_interruptor(it)
		return
var t_reloj := 0.0

func _poner(e: S) -> void:
	if e == S.ROMPE:
		_persiguiendo = estado == S.PERSIGUE
	estado = e
	t_estado = 0.0
	_t_invest = 14.0
	t_atasco = 0.0
	match e:
		S.PERSIGUE:
			_musica_obj = -6.0
			if not musica.playing:
				musica.stream = ZarekSonido.uno("persecucion")
				musica.play()
			ZarekSonido.en(self, "damian_rugido", global_position + Vector3(0, 1.7, 0), 2.0, 30.0)
		S.GOLPE:
			_dado = false
			_cur = ""
			_animar("attack", 1.5)
			ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 1.7, 0), 2.0, 20.0, 1.15)
		S.REVISA:
			_t_revisa = 0.0
		S.PATRULLA, S.VUELVE:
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
		if t_activo > 24.0 and atrapadas == 0:
			empezar_en_casa()
		elif t_activo > 45.0:
			var lv := _planta_de(juego.player.global_position.y)
			aparecer(lv if rutas.has(lv) else "0")
		return
	# cambia de planta (sin que se le vea) si Evan lleva un rato en otra con ruta
	if estado in [S.PATRULLA, S.VUELVE]:
		var lvj := _planta_de(juego.player.global_position.y)
		if not dentro:
			lvj = "ext"
		if lvj != planta and rutas.has(lvj):
			t_cambio += delta
			if t_cambio > 30.0 and tarea.is_empty() and not _me_ve_evan():
				t_cambio = 0.0
				aparecer(lvj)
		else:
			t_cambio = 0.0

func _physics_process(delta: float) -> void:
	if estado == S.DORMIDO:
		return
	# con un papel abierto o en una escena no se mueve nada
	if (juego.historia and juego.historia.panel.visible) or (partida and partida.maya.escena):
		velocity = Vector3.ZERO
		return
	t_estado += delta
	t_reloj += delta
	inmune = maxf(0.0, inmune - delta)
	var pl: AetherPlayerFP = juego.player
	if estado != S.PATRULLA and not tarea.is_empty():
		tarea = {}
		_cur = ""
	if estado in [S.PATRULLA, S.VUELVE]:
		_habitos(delta)
	var escondido: bool = juego.historia != null and not juego.historia.escondido.is_empty()
	le_ve = not escondido and not estado in [S.FUERA, S.RETIRA] and _ve_a_evan()
	var pj := pl.global_position
	match estado:
		S.PATRULLA:
			if le_ve:
				visto = pj
				_poner(S.PERSIGUE)
			elif _oler(delta):
				pass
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
			elif _ir(objetivo, INVESTIGA_V, delta) or t_estado > _t_invest:
				_animar("buscar")
				velocity = Vector3.ZERO
				if escondido and not _revisado and _toca_revisar():
					_poner(S.REVISA)
				elif _oler(delta):
					pass
				elif t_estado > 5.0 and _llego(objetivo):
					_poner(S.VUELVE)
				elif t_estado > _t_invest:
					_poner(S.VUELVE)
		S.PERSIGUE:
			if le_ve:
				visto = pj
				t_sin_ver = 0.0
				vio_esconderse = false
			else:
				t_sin_ver += delta
				if prisa > 1.0 and absf(pj.y - global_position.y) < 2.0 and (partida == null or partida.climax.fase != GwClimax.F.PRESION):
					visto = pj
					t_sin_ver = 0.0
					vio_esconderse = true
				if escondido and pj.distance_to(global_position) < 9.0 and t_sin_ver < 0.6:
					vio_esconderse = true
			if escondido and vio_esconderse:
				# le vio meterse: va al escondite y le saca
				if _ir(juego.historia.escondido["pos"], CORRE * prisa, delta) or global_position.distance_to(juego.historia.escondido["pos"]) < 1.6:
					_sacar()
			elif not escondido and pj.distance_to(global_position) < 1.45 and absf(pj.y - global_position.y) < 1.2:
				_poner(S.GOLPE)
			elif t_sin_ver > (float(partida.d()["olvida"]) if partida else 3.5):
				objetivo = visto
				_revisado = false
				_poner(S.INVESTIGA)
			else:
				_ir(visto, CORRE * prisa, delta)
		S.GOLPE:
			velocity = Vector3.ZERO
			var hacia := atan2(pj.x - global_position.x, pj.z - global_position.z) + PI
			if t_estado < 0.5:
				rotation.y = lerp_angle(rotation.y, hacia, minf(1.0, delta * 9.0))
			elif not _dado:
				_dado = true
				var frente := Vector3(sin(rotation.y + PI), 0, cos(rotation.y + PI))
				var hv := Vector3(pj.x - global_position.x, 0, pj.z - global_position.z)
				if hv.length() < 1.75 and absf(pj.y - global_position.y) < 1.3 and (hv.length() < 0.6 or frente.dot(hv.normalized()) > 0.3) and not escondido:
					_dar()
				else:
					ZarekSonido.en(self, "impacto_madera", global_position + Vector3(0, 0.4, 0) + frente, -2.0, 24.0, 0.8)
			elif t_estado > 1.55:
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
			_animar("dolor" if t_estado < 0.9 else "buscar")
			if _t_ciego <= 0.0:
				objetivo = visto
				_revisado = false
				_poner(S.INVESTIGA)
		S.FUERA:
			velocity = Vector3.ZERO
			_t_fuera -= delta
			if fuera_modo == "chispa":
				model.position = Vector3(_rng.randf_range(-0.025, 0.025), 0, _rng.randf_range(-0.025, 0.025))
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
		S.VUELVE:
			if le_ve:
				visto = pj
				_poner(S.PERSIGUE)
			else:
				var k := _punto_ruta_cercano()
				if _ir(ruta[k], ANDA, delta):
					i_ruta = k
					_poner(S.PATRULLA)
	# pasos y gruñidos
	var vh := Vector2(velocity.x, velocity.z).length()
	t_paso -= delta * vh
	if t_paso <= 0.0 and vh > 0.3:
		t_paso = 1.25
		ZarekSonido.en(self, "damian_paso", global_position + Vector3(0, 0.1, 0), -4.0 if estado == S.PERSIGUE else -9.0, 22.0, _rng.randf_range(0.9, 1.05))
		if partida and pj.distance_to(global_position) < 6.0:
			partida.vibrar(16, 0.45 * (1.0 - pj.distance_to(global_position) / 7.0))
	t_gruñido -= delta
	if t_gruñido <= 0.0:
		t_gruñido = _rng.randf_range(7.0, 15.0)
		ZarekSonido.en(self, ["damian_resp", "damian_gruñe", "damian_olfatea", "damian_risa"][_rng.randi() % 4], global_position + Vector3(0, 1.7, 0), -6.0, 18.0)
	farol.light_energy = 1.6 + sin(Time.get_ticks_msec() * 0.011) * 0.12

## Anda hacia p por el mapa de caminos; true al llegar (o cuando no se puede llegar más cerca).
var camino: GwCamino
var _cam: PackedVector2Array = []
var _cam_i := 0
var _cam_p := Vector3.INF
var _t_cam := 0.0
func _ir(p: Vector3, v: float, delta: float) -> bool:
	var aqui := Vector2(global_position.x, global_position.z)
	_t_cam -= delta
	if _cam_p.distance_to(p) > 0.4 or _t_cam <= 0.0 or _cam.is_empty():
		if _cam_p.distance_to(p) > 0.4 or _t_cam <= 0.0:
			_t_cam = 0.35 if v >= CORRE else 1.5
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
	var d := meta - aqui
	if d.length() < 0.02:
		return false
	var dir := Vector3(d.x, 0, d.y).normalized()
	var yaw := atan2(dir.x, dir.z)
	var falta := absf(wrapf(yaw + PI - rotation.y, -PI, PI))
	rotation.y = lerp_angle(rotation.y, yaw + PI, minf(1.0, delta * (9.0 if v >= CORRE else 5.0)))
	_abrir_puertas(dir)
	if estado == S.ROMPE:
		velocity = Vector3.ZERO
		return false
	# al girar mucho, frena (no patina de lado)
	var vv := v * lerpf(1.0, 0.35, clampf((falta - 0.6) / 1.6, 0.0, 1.0))
	var paso := minf(vv * delta, d.length())
	velocity = dir * vv
	global_position += dir * paso
	var y := camino.altura(planta, Vector2(global_position.x, global_position.z), global_position.y) if camino else global_position.y
	global_position.y = move_toward(global_position.y, y, delta * 2.6)
	_animar("run" if v >= CORRE else "walk", 1.0 if v >= CORRE else v / ANDA * 0.9)
	return false

func _parar() -> void:
	velocity = Vector3.ZERO
	_animar("idle")

func _llego(p: Vector3) -> bool:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() < 0.6

func _abrir_puertas(dir: Vector3) -> void:
	if juego.puertas == null:
		return
	for dd in juego.puertas.puertas:
		if dd["abierta"] or String(dd["k"]) == "secreta":
			continue
		# las que tienen llave las deja como están (abrirlas él te quitaría el acertijo)
		if not (dd["cerrojo"] as Dictionary).is_empty() and not bool(dd.get("libre", false)):
			continue
		var c: Vector3 = juego.puertas.centro(dd)
		if absf(c.y - (global_position.y + 1.1)) > 1.2:
			continue
		var v := c - global_position
		v.y = 0.0
		if v.length() < 1.35 and v.normalized().dot(dir) > 0.3:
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
			dd["libre"] = true
			juego.puertas.abrir(dd, true, global_position)
			if estado == S.PERSIGUE:
				ZarekSonido.en(self, "portazo", c, 0.0, 26.0)

func _punto_ruta_cercano() -> int:
	var k := 0
	var md := 1e9
	for i in ruta.size():
		var d: float = (ruta[i] as Vector3).distance_to(global_position)
		if d < md:
			md = d
			k = i
	return k

func _animar(n: String, vel := 1.0) -> void:
	if anim == null:
		return
	var real := String(ZarekElena.ANIM_DAMIAN.get(n, n))
	if not anim.has_animation(real):
		return
	anim.speed_scale = vel
	if _cur != n:
		_cur = n
		anim.play(real, 0.25)

func _ojos() -> Vector3:
	return global_position + Vector3(0, 1.75, 0)

func _ve_punto(desde: Vector3, hasta: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(desde, hasta, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.is_empty()

func _ve_a_evan() -> bool:
	var pl: AetherPlayerFP = juego.player
	var ojo_e := pl.camera.global_position
	var v := ojo_e - _ojos()
	var dist := v.length()
	if dist < 2.2:
		return _ve_punto(_ojos(), ojo_e)
	if _t_descanso > 0.0 and estado != S.PERSIGUE:
		return false
	var alcance := VE_LEJOS * (float(partida.d()["ve"]) if partida else 1.0) * (1.3 if juego.flash.visible else 0.85) * (0.6 if pl.crouching else 1.0)
	if dist > alcance:
		return false
	# el cuerpo mira a su −Z (rotation.y = rumbo + PI)
	var frente := Vector3(sin(rotation.y + PI), 0, cos(rotation.y + PI))
	var vh := Vector3(v.x, 0, v.z).normalized()
	if frente.dot(vh) < 0.34:
		return false
	return _ve_punto(_ojos(), ojo_e)

func _me_ve_evan() -> bool:
	var cam: Camera3D = juego.player.camera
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
	if estado in [S.DORMIDO, S.PERSIGUE, S.GOLPE, S.CIEGO, S.FUERA, S.ROMPE, S.RETIRA]:
		return
	if absf(p.y - global_position.y) > 3.0:
		return
	if p.distance_to(global_position) < fuerza:
		objetivo = p
		_revisado = false
		_poner(S.INVESTIGA)

## El hacha da: la salud la lleva partida.gd.
func _dar() -> void:
	atrapadas += 1
	ZarekSonido.en(self, "damian_hacha", global_position + Vector3(0, 1.5, 0), 4.0, 20.0)
	if partida:
		partida.danar(36.0, "damian")

## Le saca del escondite: el golpe es seguro.
func _sacar() -> void:
	juego.historia.salir()
	vio_esconderse = false
	_poner(S.GOLPE)
	t_estado = 0.25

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
	if prisa > 1.0:
		t = minf(t, 9000.0) * 0.5 if t < 9000.0 else t
	fuera_modo = modo
	_t_fuera = t
	tarea = {}
	_musica_obj = -60.0
	vio_esconderse = false
	_poner(S.FUERA)
	_cur = ""
	_animar("dolor", 1.0 if modo != "chispa" else 2.4)
	ZarekSonido.en(self, "damian_rugido" if dano >= 1.0 else "damian_gruñe", global_position + Vector3(0, 1.6, 0), 3.0, 30.0, 1.15)
	if modo == "caido":
		var tw := create_tween()
		tw.tween_property(model, "rotation:x", -PI * 0.5, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(model, "position:y", 0.16, 0.45)
		tw.tween_callback(func(): ZarekSonido.en(self, "impacto_mueble", global_position + Vector3(0, 0.2, 0), 2.0, 26.0, 0.6))
	return true

func _levantarse() -> void:
	model.position = Vector3.ZERO
	if fuera_modo == "caido":
		# del suelo se levanta despacio
		fuera_modo = "levanta"
		_t_fuera = 0.95
		inmune = 1.4
		create_tween().tween_property(model, "rotation:x", 0.0, 0.85).set_trans(Tween.TRANS_SINE)
		ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 0.8, 0), 0.0, 22.0, 0.85)
		return
	model.rotation.x = 0.0
	inmune = maxf(inmune, 0.7)
	_cur = ""
	if heridas >= 3.0 + retiradas and prisa <= 1.0:
		_retirarse()
		return
	if global_position.distance_to(juego.player.global_position) < 12.0:
		visto = juego.player.global_position
	objetivo = visto
	_revisado = false
	_poner(S.INVESTIGA)

func _retirarse() -> void:
	heridas = 0.0
	retiradas += 1
	# al punto de su ruta más lejos de Evan
	var pj: Vector3 = juego.player.global_position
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
	rotation.y = lerp_angle(rotation.y, atan2(c.x - global_position.x, c.z - global_position.z) + PI, minf(1.0, delta * 6.0))
	_t_golpe_puerta -= delta
	if _t_golpe_puerta > 0.0:
		return
	_t_golpe_puerta = 1.25
	_porrazos += 1
	_cur = ""
	_animar("attack", 1.4)
	juego.bloqueos.porrazo(_puerta)
	if not _persiguiendo and not furia and _porrazos >= 2 and _puerta.has("bloqueo"):
		ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 1.7, 0), -2.0, 18.0)
		_poner(S.VUELVE)
		dir_ruta = -dir_ruta
var _persiguiendo := false

## Se queda sin aparecer un rato (te ha atado, o te ha dejado).
func descansar(t: float) -> void:
	_musica_obj = -60.0
	vio_esconderse = false
	_dormir()
	_t_descanso = t
	t_activo = 0.0

## Vuelve al taller donde te tiene atado.
func entrar_taller() -> void:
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
	objetivo = juego.player.global_position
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
	if global_position.distance_to(juego.player.global_position) < 7.0 and absf(global_position.y - juego.player.global_position.y) < 2.0:
		vio_esconderse = true
		visto = juego.player.global_position
		t_sin_ver = 0.0
		_poner(S.PERSIGUE)

## ¿Hay gotas de sangre cerca? Las sigue hasta la más nueva.
## Algo que suena fuerte en cualquier sitio de la casa (una radio, una lámpara que cae): va, aunque sea en otra planta.
func atraer(p: Vector3) -> void:
	if estado in [S.DORMIDO, S.PERSIGUE, S.GOLPE, S.CIEGO, S.FUERA, S.ROMPE, S.RETIRA]:
		return
	var lv := _planta_de(p.y)
	if lv != planta:
		if not rutas.has(lv) or _me_ve_evan():
			return
		aparecer(lv)
	tarea = {}
	objetivo = p
	_revisado = false
	_poner(S.INVESTIGA)
	_t_invest = 32.0
var _t_invest := 14.0

func _oler(delta: float) -> bool:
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
	if absf(p.y - global_position.y) > 1.5 or Vector2(p.x - global_position.x, p.z - global_position.z).length() > 7.5:
		return false
	var clave := "%s|%.0f" % [e["t"], p.x]
	var n := int(partida.usos.get(clave, 0))
	partida.usos[clave] = n + 1
	return _rng.randf() < [0.3, 0.65, 0.95][mini(n, 2)] * float(partida.d()["revisa"])

## Se planta delante y escucha: si Evan respira, abre. Los que ya conoce de sobra los abre sin más.
func _revisar_escondite(delta: float, escondido: bool) -> void:
	if not escondido:
		_poner(S.PERSIGUE if le_ve else S.VUELVE)
		return
	var e: Dictionary = juego.historia.escondido
	var p: Vector3 = e["pos"]
	var lejos := Vector2(p.x - global_position.x, p.z - global_position.z).length()
	if t_estado < 9.0 and lejos > 1.35 and _t_revisa <= 0.0:
		if not _ir(p, ANDA, delta):
			return
	if _t_revisa <= 0.0:
		_t_revisa = _rng.randf_range(4.0, 5.4)
		ZarekSonido.en(self, "damian_olfatea", global_position + Vector3(0, 1.6, 0), 2.0, 16.0, 0.9)
		partida.vibrar(60, 0.5)
	velocity = Vector3.ZERO
	_animar("buscar")
	rotation.y = lerp_angle(rotation.y, atan2(p.x - global_position.x, p.z - global_position.z) + PI, minf(1.0, delta * 5.0))
	var antes := _t_revisa
	_t_revisa -= delta
	# le deja un instante para reaccionar; después, cualquier aliento le delata
	if antes < 2.9 and not partida.conteniendo:
		_t_revisa = 0.0
		_sacar()
		return
	if _t_revisa <= 0.0:
		var n := int(partida.usos.get("%s|%.0f" % [e["t"], p.x], 0))
		_t_revisa = 0.0
		if n >= 4:
			_sacar()     # este ya se lo sabe
		else:
			ZarekSonido.en(self, "damian_gruñe", global_position + Vector3(0, 1.6, 0), -2.0, 16.0, 0.9)
			_poner(S.VUELVE)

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
