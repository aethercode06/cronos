extends Node
class_name GwCuerpo
## Estar dentro del juego: las manos de Evan (GwManos y GwEvanBrazos: la linterna en la izquierda, todo lo demás con la derecha) y la luz que
## sale del cristal de la linterna con un poco de temblor;
## pasos según el suelo (madera, alfombra, baldosa, piedra, escalón, hierba, barro), tablas que crujen, respiración
## al correr o cuando algo asusta, latidos con Damian cerca, el ruido al agacharse, y un punto en el centro para
## saber qué se mira.

var juego: Node
const FOV := 84.0
var mano: GwManos
var flash_node: Node3D
var _t := 0.0
var _snd_paso: AudioStreamPlayer3D
var _pie := 1.0               # el pie que pisa: -1 izquierdo, 1 derecho (el paso suena un poco hacia ese lado)
var _snd_resp: AudioStreamPlayer
var _snd_latido: AudioStreamPlayer
var _t_corriendo := 0.0
var _t_resp := 0.0
var _t_latido := 0.0
var _miedo := 0.0
var _agachado := false
var _alfombras: Array = []    # [centro x, z, medio ancho, medio fondo, giro, y]
var _salas_t := {}            # nombre de sala -> tipo
var punto: Control

func construir(j: Node, amu: Dictionary) -> void:
	juego = j
	for s in juego.datos.get("salas", []):
		_salas_t[String(s["n"])] = String(s.get("t", ""))
	for p in amu.get("piezas", []):
		if String(p["m"]).ends_with("alfombra_sala"):
			var sc: Array = p.get("s", [1, 1, 1])
			var pa: Array = p["p"]
			_alfombras.append([float(pa[0]), float(pa[2]), float(sc[0]) * 0.5, float(sc[2]) * 0.5, float(p["r"]), float(pa[1])])
	var pl: AetherPlayerFP = juego.player
	# campo de visión como el de un ojo: 84° a lo ancho (antes 72° en vertical = ~115° a lo ancho en el
	# teléfono, como un ojo de pez: todo lejos y pequeño, nada se sentía cerca)
	pl.camera.keep_aspect = Camera3D.KEEP_WIDTH
	pl.base_fov = FOV
	pl.camera.fov = FOV
	# andar pesa: antes a 3,1 m/s (casi trotando) y sin apenas balanceo, la cámara patinaba por la casa
	pl.walk_speed = 2.25
	pl.run_speed = 4.9
	pl.balanceo = 1.7
	pl.peso = 1.0
	pl.roza.connect(func(l: float): ZarekSonido.en(juego, "impacto_tela", pl.camera.global_position + pl.global_basis.x * l * 0.35 - Vector3(0, 0.3, 0), -17.0, 5.0, randf_range(0.85, 1.1)))
	# la linterna en la mano: la luz sale de su cristal
	mano = GwManos.new()
	mano.name = "Manos"
	add_child(mano)
	mano.construir(juego)
	flash_node = Node3D.new()
	flash_node.name = "Linterna"
	juego.add_child(flash_node)
	var f: SpotLight3D = juego.flash
	f.get_parent().remove_child(f)
	flash_node.add_child(f)
	f.position = Vector3.ZERO
	f.rotation = Vector3.ZERO
	# la linterna no alumbra lo que llevas en la mano (a medio metro lo quemaba de blanco): lo alumbra una luz suave
	for l in [f, juego.flash_halo]:
		(l as Light3D).light_cull_mask = 0xFFFFF & ~(1 << 19)
	# los pasos suenan abajo y un poco hacia el pie que pisa (izquierda, derecha, izquierda…)
	_snd_paso = AudioStreamPlayer3D.new()
	_snd_paso.volume_db = -11.0
	_snd_paso.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	_snd_paso.attenuation_filter_db = 0.0
	_snd_paso.max_distance = 0.0
	_snd_paso.panning_strength = 1.3
	_snd_paso.max_db = 6.0
	_snd_paso.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	_snd_paso.set_meta("lecho", true)
	add_child(_snd_paso)
	_snd_resp = _reproductor(-12.0)
	_snd_latido = _reproductor(-60.0)
	pl.step.connect(_paso)
	# el punto del centro
	var capa := CanvasLayer.new()
	capa.layer = 45
	juego.add_child(capa)
	punto = Control.new()
	punto.set_anchors_preset(Control.PRESET_FULL_RECT)
	punto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	punto.draw.connect(func():
		var c := punto.size * 0.5
		var activo: bool = juego.lbl_usar != null and juego.lbl_usar.text != ""
		punto.draw_circle(c, 3.2 if activo else 2.0, Color(1.0, 0.95, 0.85, 0.85 if activo else 0.35)))
	capa.add_child(punto)

func _reproductor(db: float) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.volume_db = db
	add_child(a)
	return a

## Lo llama greywood cada fotograma (antes de mirar lo que alumbra la linterna).
func tick(delta: float, escondido: bool) -> void:
	_t += delta
	var pl: AetherPlayerFP = juego.player
	var cam := pl.camera
	mano.tick(delta)
	punto.visible = juego.get("partida") == null or juego.partida.menu == null
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	var corre := pl.running and v > 3.0
	var mov := clampf(v / 3.0, 0.0, 1.0)
	var l0 := mano.ev.luz_linterna()
	var ge: GwGesto = juego.partida.relato.gesto if juego.get("partida") != null and juego.partida.relato else null
	if ge and ge.abierto and ge.apoyada:      # hacen falta las dos manos: la linterna, apoyada al lado, alumbrando lo que hace
		l0 = ge.luz_apoyada()
	var atras := ge != null and ge.abierto and ge.atr > 0.22      # vuelto por encima del hombro: la luz va con los ojos
	if atras:
		l0 = Transform3D(ge._cam.global_basis, ge._cam.global_position + ge._cam.global_basis * Vector3(-0.12, -0.16, -0.12))
	var pos := l0.origin
	var ojos: Node3D = mano.ev.get_parent()      # la vista del jugador o la del gesto
	# pegada a una pared o a una puerta, la linterna (que va por delante de los ojos) quedaba al otro lado
	var q := PhysicsRayQueryParameters3D.create(ojos.global_position, pos + (pos - ojos.global_position).normalized() * 0.08)
	q.exclude = [pl.get_rid()]
	var hp: Dictionary = juego.get_world_3d().direct_space_state.intersect_ray(q)
	mano.pegada = not hp.is_empty()
	if mano.pegada:
		pos = ojos.global_position.lerp(hp.position, 0.6)
	if juego.telas and juego.telas.pegada > 0.0:
		pos = pos.lerp(ojos.global_position + ojos.global_basis.z * 0.30, juego.telas.pegada)
	if ge and ge.abierto and not atras and not ge.apoyada and not ge._g.is_empty() and not ge._g.has("camara"):      # en la mano: apunta a lo que está haciendo la otra
		var hacia: Vector3 = ge._g["mira"]
		pos = pos.lerp(ojos.global_position, 0.45)      # algo más atrás que el cristal: a un palmo y de lado, el haz solo rozaba lo que alumbra
		if hacia.distance_to(pos) > 0.12 and absf((hacia - pos).normalized().y) < 0.98:
			l0 = Transform3D(Basis(), pos).looking_at(hacia, Vector3.UP)
	flash_node.global_position = pos
	# la mano no es una cámara: la luz va con un poco de retraso y un temblor muy leve (más al correr o con miedo)
	var tiembla := 1.0 + _miedo * 2.5 + (1.5 if corre else 0.0)
	# con las manos temblando la luz tiembla con ellas (el hueso ya la mueve), y estos dos se notan menos
	var temblor := Quaternion(Vector3(1, 0, 0), (sin(_t * 1.7) * 0.004 + sin(_t * 4.3) * 0.0015) * tiembla) * Quaternion(Vector3(0, 1, 0), sin(_t * 1.3 + 1.0) * 0.005 * tiembla)
	# el retraso al girar ya lo lleva el brazo: la luz solo lo sigue
	flash_node.quaternion = flash_node.quaternion.slerp(l0.basis.get_rotation_quaternion() * temblor, minf(1.0, delta * 26.0))
	var partida = juego.get("partida")
	var atado: bool = partida != null and partida.preso and partida._negro.color.a < 0.995
	mano.raiz.visible = (pl.camera.current or mano.gesticula) and (not escondido or partida != null and partida.aguanta.activo or mano.gestos.tapando) and not (partida and (partida.preso and not atado or not partida.jugando or partida.matando))
	# respiración: al correr un rato, y cuando algo asusta
	_t_corriendo = _t_corriendo + delta if corre else maxf(0.0, _t_corriendo - delta * 0.6)
	_miedo = maxf(0.0, _miedo - delta * 0.12)
	var damian: Node = juego.get("damian")
	var cerca := 99.0
	if damian != null and damian.visible:
		cerca = damian.global_position.distance_to(pl.global_position)
		if damian.estado == GwDamian.S.PERSIGUE:
			_miedo = maxf(_miedo, 1.0)
		elif cerca < 10.0:
			_miedo = maxf(_miedo, 0.5)
	var jadeo := clampf((_t_corriendo - 2.5) / 3.0, 0.0, 1.0)
	var resp_k := maxf(jadeo, _miedo * 0.8)
	# escondido en un armario la respiración se oye siempre, cerca y encerrada (lo de fuera llega amortiguado)
	if escondido:
		resp_k = maxf(resp_k, 0.25)
	_t_resp -= delta
	# conteniendo la respiración no suena nada… salvo el corazón, más fuerte
	var aguanta: bool = partida != null and partida.conteniendo
	if resp_k > 0.15 and not aguanta and _t_resp <= 0.0:
		_t_resp = lerpf(2.2, 0.9, resp_k)
		_snd_resp.stream = ZarekSonido.uno("aliento")
		_snd_resp.volume_db = lerpf(-20.0, -8.0, resp_k) + (4.0 if escondido else 0.0)
		_snd_resp.pitch_scale = randf_range(0.95, 1.08)
		_snd_resp.play()
	# latidos con Damian cerca o persiguiendo
	var lat := clampf(1.0 - (cerca - 3.0) / 12.0, 0.0, 1.0) if cerca < 15.0 else 0.0
	lat = maxf(lat, 0.6 if _miedo > 0.9 else 0.0)
	if aguanta:
		lat = maxf(lat, 0.35 + 0.65 * (1.0 - partida.aire))
	if partida and partida.jugando and partida.salud < 30.0:
		lat = maxf(lat, 0.35)
	_t_latido -= delta
	if lat > 0.05 and _t_latido <= 0.0:
		_t_latido = lerpf(1.05, 0.42, lat)
		_snd_latido.stream = ZarekSonido.uno("latido")
		_snd_latido.volume_db = lerpf(-24.0, -4.0, lat)
		_snd_latido.play()
		if partida and lat > 0.3:
			partida.vibrar(28, lat * 0.6)
	# agacharse suena (ropa, rodillas en la madera)
	if pl.crouching != _agachado:
		_agachado = pl.crouching
		ZarekSonido.en(juego, "crujido" if _agachado else "impacto_tela", pl.global_position + Vector3(0, 0.3, 0), -18.0, 6.0, 1.3)
	if punto:
		punto.queue_redraw()

## Un susto (lo llaman la madre, los sucesos y Damian al verte): más respiración y temblor un rato.
func asustar(k := 1.0) -> void:
	_miedo = maxf(_miedo, k)
	var pa = juego.get("partida")
	if pa and k > 0.45:
		pa.vibrar(int(60 + 90 * k), 0.4 + 0.4 * k)

func _paso(ruido: float) -> void:
	var pl: AetherPlayerFP = juego.player
	var pp := pl.global_position
	var sala: String = juego.lbl_sala.text.get_slice(" · ", 0)
	var sup := "madera"
	var tono := 1.0
	var t := String(_salas_t.get(sala, ""))
	if sala.begins_with("Fuera") or sala == "":
		# fuera: tierra y grava en los caminos, hierba en el resto
		sup = "grava" if juego.has_method("en_camino") and juego.en_camino(pp) else "hierba"
	elif t in ["bano", "cocina", "servicio"]:
		sup = "baldosa"
	elif pp.y < -0.5 or t in ["tunel", "ritual", "sello", "contencion", "taller", "tecnico"]:
		sup = "baldosa"
		tono = 0.82
	elif t == "porche":
		sup = "madera"
		tono = 0.92
	else:
		for a in _alfombras:
			if absf(float(a[5]) - pp.y) > 0.4:
				continue
			var dx := pp.x - float(a[0])
			var dz := pp.z - float(a[1])
			var r := -float(a[4])
			var lx := dx * cos(r) - dz * sin(r)
			var lz := dx * sin(r) + dz * cos(r)
			if absf(lx) < float(a[2]) and absf(lz) < float(a[3]):
				sup = "alfombra"
				break
	# en una escalera (entre dos plantas)
	var niv: Dictionary = juego.datos.get("niveles", {})
	var sobre := 99.0
	for lv in niv:
		sobre = minf(sobre, absf(pp.y - float(niv[lv]["y"])))
	if sobre > 0.3 and not sala.begins_with("Fuera") and pp.y > -7.0:
		sup = "escalera"
	if not ZarekSonido.hay("paso_" + sup):
		sup = "madera"
	_snd_paso.stream = ZarekSonido.uno("paso_" + sup)
	_snd_paso.pitch_scale = tono * randf_range(0.93, 1.07)
	# +3 dB: un sonido 3D casi delante sale 3 dB más bajo por cada lado que uno normal (medido)
	_snd_paso.volume_db = -14.0 + clampf(ruido, 0.0, 8.0) * 1.1
	_pie = -_pie
	var cam := pl.camera
	var dcha := cam.global_basis.x
	dcha.y = 0.0
	dcha = dcha.normalized() if dcha.length_squared() > 0.001 else Vector3.RIGHT
	var fr := -cam.global_basis.z
	fr.y = 0.0
	fr = fr.normalized() if fr.length_squared() > 0.001 else Vector3.FORWARD
	# Godot no mira la altura al repartir entre los oídos: el punto va algo por delante para que el lado se note poco
	# (unos 2-3 dB, medido con tests/gw_panoramica.tscn)
	_snd_paso.global_position = cam.global_position + dcha * (0.22 * _pie) + fr * 0.55 + Vector3(0, -1.25, 0)
	_snd_paso.play()
	var pa_ = juego.get("partida")
	if pa_ and pa_.relato and pa_.relato.rutina:
		pa_.relato.rutina.paso(pp, pl._yaw, _pie, sala.begins_with("Fuera") or sala == "")
	# las tablas viejas crujen (más arriba; agachado casi nunca)
	if sup in ["madera", "escalera", "alfombra"] and not pl.crouching and randf() < (0.16 if pl.running else 0.07):
		ZarekSonido.en(juego, "crujido", pp + Vector3(0, 0.1, 0), -10.0 if pl.running else -15.0, 12.0, randf_range(0.85, 1.1))
		if juego.get("damian") != null:
			juego.damian.oir(pp, 7.0)
