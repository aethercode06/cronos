extends Node3D
class_name GwMiedo
## El miedo de la historia (relato.gd): lo que asusta aparte de ellos dos.
## - SUSTOS pequeños: uno cada dos o tres minutos, nunca el mismo dos veces en la partida, y siempre con un silencio antes. Una de cada
##   cuatro veces el silencio llega, las luces bajan… y no pasa nada.
## - Un MOMENTO por parte, y cada uno rompe algo que parecía seguro: 1, el piso de arriba (la madre embiste su puerta); 2, la luz (se va
##   delante de Tomás); 3, la salida del pozo (Damian mira desde arriba y lo tapa); 4, la puerta con cadena (abel.gd: se suelta) y sube a
##   buscarte; 5, la lámpara (la bombilla estalla y ella entra) y el armario (ella ya está dentro); 6, la llama (sopla la cerilla).
## Con cualquiera de los dos encima, o a mitad de algo que se hace con las manos, la casa no añade nada.
## La madre se deja ver en madre.gd (_avistar).

var juego: Node
var partida: GwPartida
var re: GwRelato
var hechos := {}             # sustos y momentos ya vistos (va en la partida guardada)
var _t := 0.0
var _t_sig := 40.0
var _callando := -1.0        # segundos que faltan para que pase; < 0 = no toca
var _nada := false           # esta vez, solo el silencio
var _ult_nada := false
var _rng := RandomNumberGenerator.new()
var oscuro := 0.0            # segundos sin luz ninguna (lámparas y linterna)
var sin_salir := false       # tiene la cara a un palmo: ahora no se sale
var guion := false           # hay un momento en marcha
var _ultimo := ""
var _pasos := 0.0
var _t_paso := 0.0
var _p_pasos := Vector3.ZERO

const PARTE_SUSTOS := {
	1: ["mecedora", "pomo", "grifo", "caer", "pelota"],
	2: ["cajones", "cruces", "caer", "golpes", "silla_ruedas", "cucarachas"],
	3: ["pasos_detras", "rama", "bicicleta", "goteo"],
	4: ["silla", "cuadros", "triciclo", "huellas", "sillas", "puerta"],
	5: ["platos", "golpes_siguen", "frio", "cucarachas", "bombilla"],
	6: ["levitar", "manos", "ojos", "portazo", "huellas"],
}
const DE_CASA := ["levitar", "cruces", "sillas", "manos", "pomo", "puerta", "ojos", "cucarachas"]      # entidad.gd
const CADA := {1: [65.0, 95.0], 2: [80.0, 120.0], 3: [85.0, 125.0], 4: [80.0, 120.0], 5: [75.0, 110.0], 6: [70.0, 105.0]}      # quien se queda parado o perdido no puede estar tranquilo

func construir(j: Node, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	re = r
	_rng.randomize()

func estado() -> Dictionary:
	return {"hechos": hechos.duplicate()}

func aplicar(s: Dictionary) -> void:
	hechos = (s.get("hechos", {}) as Dictionary).duplicate()
	_t_sig = 70.0
	_callando = -1.0
	oscuro = 0.0
	guion = false
	sin_salir = false
	if partida.mision:
		partida.mision.oculta = false
		partida.mision.urgente("", "", Vector3.INF, 0.0)
	_pasos = 0.0

func parte() -> int:
	var F := GwRelato.F
	var f := re.fase
	if f < F.LLAVE:
		return 1
	if f < F.ROTA:
		return 2
	if f < F.CASA:
		return 3
	if f < F.INES:
		return 4
	return 5 if f < F.DESPENSA else 6

func _calmo() -> bool:
	if partida.preso or re.ocupado() or re.no_guarda or guion or partida.matando or not juego.historia.escondido.is_empty() or juego.historia.panel.visible:
		return false
	if partida.camara.abierta or partida.acertijos and partida.acertijos.activo != "":
		return false
	var dm: GwDamian = juego.damian
	var pj: Vector3 = juego.player.global_position
	if dm and dm.visible:
		if not dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE, GwDamian.S.DORMIDO, GwDamian.S.RETIRA]:
			return false
		if absf(dm.global_position.y - pj.y) < 2.0 and dm.global_position.distance_to(pj) < 8.0:
			return false
	var ma: GwMadre = juego.madre
	if ma and ma.visible and (ma.caza != GwMadre.C.VAGA or ma.activa or ma._ci.has("paso") or not ma._mo.is_empty()):
		return false
	return re.fase >= GwRelato.F.MESA and re.fase < GwRelato.F.ABAJO

func _process(delta: float) -> void:
	if juego == null or re == null or not re.activa or partida.explorar:
		return
	# lo que ya está en marcha sigue aunque la partida espere
	var te: GwTerror = juego.terror
	var cam: Camera3D = juego.player.camera
	if te:
		te._huellas_tick(delta)
		te._golpes_tick(delta)
		te._frio_tick(delta)
		te._pico = maxf(0.0, te._pico - delta * 0.35)
		if juego.post_mat:
			var marca: float = (0.12 + 0.04 * sin(_t * 2.1)) * smoothstep(0.3, 0.9, partida.marca.v)
			juego.post_mat.set_shader_parameter("miedo", clampf(te._pico + marca, 0.0, 0.85))
	if juego.entidad:
		juego.entidad._lev_tick(delta)
		juego.entidad._manos_tick(delta, cam)
		juego.entidad._ojos_tick(delta, cam)
	oscuro = maxf(0.0, oscuro - delta)

## (greywood.gd) La linterna no alumbra en la oscuridad total.
func linterna_k() -> float:
	return 0.0 if oscuro > 0.0 else 1.0

func tick(delta: float) -> void:
	_t += delta
	_pasos_tick(delta)
	_madre_sube(delta)
	if partida.prueba and not en_prueba:
		return
	_momentos(delta)
	if _callando >= 0.0:
		_callando -= delta
		if not _calmo():
			_callando = -1.0
			_t_sig = 35.0
		elif _callando < 0.0:
			_ahora()
		return
	if not _calmo():
		_t_sig = maxf(_t_sig, 12.0)
		return
	_t_sig -= delta
	if _t_sig > 0.0:
		return
	# silencio primero
	_nada = not _ult_nada and hechos.size() > 1 and _rng.randf() < 0.2
	_callando = _rng.randf_range(4.0, 7.0)
	if juego.ambiente:
		juego.ambiente.callar(_callando + 1.5)
	if _nada:
		juego.interior.parpadear(_sala(), 1.6)
		if juego.flash.visible and _rng.randf() < 0.6:
			juego.falla_linterna = maxf(juego.falla_linterna, 0.7)

var en_prueba := false
var cuenta := 0

func _sala() -> String:
	return juego.lbl_sala.text.get_slice(" · ", 0)

func _espera_sig() -> void:
	var c: Array = CADA[parte()]
	_t_sig = _rng.randf_range(c[0], c[1]) * float([1.25, 1.0, 0.9, 0.8][partida.dif])

func _ahora() -> void:
	_ult_nada = _nada
	if _nada:
		_t_sig = _rng.randf_range(30.0, 50.0)
		if partida.prueba:
			print("GW miedo: nada")
		return
	var pa := parte()
	var l: Array = (PARTE_SUSTOS[pa] as Array).filter(func(x): return not hechos.has(x))
	l.shuffle()
	# lo que quedó sin salir en las partes de antes
	for k in range(pa - 1, 0, -1):
		l += (PARTE_SUSTOS[k] as Array).filter(func(x): return not hechos.has(x) and not x in l)
	for s: String in l:
		if hacer(s):
			_espera_sig()
			return
	_t_sig = 14.0      # aquí no cabe ninguno: en otro sitio

func hacer(s: String) -> bool:
	var pl: AetherPlayerFP = juego.player
	var ok := false
	var fuera: bool = _sala().begins_with("Fuera")
	match s:
		"pasos_detras":
			if fuera:
				_pasos = 16.0
				_t_paso = 1.0
				_p_pasos = pl.global_position + pl.camera.global_basis.z * 7.0
				ok = true
		"rama":
			if fuera:
				var a := pl.global_position + pl.camera.global_basis.z.rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * 6.0
				ZarekSonido.en(juego, "gw_rama", Vector3(a.x, pl.global_position.y + 0.3, a.z), 6.0, 30.0, 0.8)
				_susto(0.8)
				ok = true
		"bicicleta":
			ok = juego.paranormal != null and juego.paranormal.hacer("bicicleta")
		"goteo":
			if pl.global_position.y < -1.0 and not fuera:
				ZarekSonido.en(juego, "chapoteo", pl.global_position + pl.camera.global_basis.z * 5.0, 2.0, 24.0, 0.8)
				_susto(0.7)
				ok = true
		_:
			if fuera:
				return false
			if s in DE_CASA:
				ok = juego.entidad != null and juego.entidad.hacer(s, pl.camera, _sala())
			elif juego.terror:
				ok = juego.terror.hacer(s)
	if ok:
		hechos[s] = 1
		cuenta += 1
		_ultimo = s
		if partida.prueba:
			print("GW miedo: %s (parte %d, %s)" % [s, parte(), _sala()])
	return ok

func _susto(k: float) -> void:
	if juego.terror:
		juego.terror._susto(k)
	elif juego.evan:
		juego.evan.asustar(k)
	partida.vibrar(int(120.0 * k), minf(1.0, 0.7 * k))

## En el bosque: algo anda cuando andas y se para un paso después que tú. Si te das la vuelta, no hay nada.
func _pasos_tick(delta: float) -> void:
	if _pasos <= 0.0:
		return
	_pasos -= delta
	var pl: AetherPlayerFP = juego.player
	if not _sala().begins_with("Fuera"):
		_pasos = 0.0
		return
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	var w := _p_pasos - pl.global_position
	w.y = 0.0
	if (-pl.camera.global_basis.z).dot(w.normalized()) > 0.5:
		_pasos = 0.0          # te has vuelto: silencio
		juego.ambiente.callar(4.0)
		return
	var obj := pl.global_position + pl.camera.global_basis.z * 5.5
	obj.y = pl.global_position.y
	_p_pasos = _p_pasos.move_toward(obj, delta * 4.0)
	_t_paso -= delta
	if v > 0.4:
		if _t_paso <= 0.0:
			_t_paso = 0.62 if v < 3.0 else 0.4
			ZarekSonido.en(juego, "paso_hierba", _p_pasos + Vector3(0, 0.1, 0), 3.0, 22.0, 0.72)
		_queda = 2
	elif _queda > 0 and _t_paso <= 0.0:
		_queda -= 1
		_t_paso = 0.75
		ZarekSonido.en(juego, "paso_hierba", _p_pasos + Vector3(0, 0.1, 0), 5.0, 22.0, 0.68)
		if _queda == 0:
			_susto(0.6)
var _queda := 0

# ================================================================================================== los momentos
func _seg(t: float) -> Signal:
	return get_tree().create_timer(t, false).timeout

var _t_fase := 0.0
var _f_ant := -1
func _momentos(delta: float) -> void:
	if re.fase != _f_ant:
		_f_ant = re.fase
		_t_fase = 0.0
	_t_fase += delta
	if guion:
		return
	var F := GwRelato.F
	var pj: Vector3 = juego.player.global_position
	if re.fase == F.PUERTA and not hechos.has("m0") and _t_fase > 6.6 and _sala() == "Comedor" and not guion and not juego.damian.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]:
		mesa()
	elif re.fase == F.LLAVE and not hechos.has("mv") and _t_fase > 9.0 and _sala().begins_with("Vestíbulo") and pj.z > 3.5 and pj.y < 2.0 and _calmo():
		escalera()
	elif not hechos.has("m1") and re.fase == F.LLAVE and _t_fase > 55.0 and pj.y > 0.4 and pj.y < 2.0 and not _sala().begins_with("Fuera") and _calmo():
		embiste()
	elif not hechos.has("m2") and re.fase == F.CORTAR and _t_fase > 0.9 and re._tomas and pj.distance_to(re._tomas.global_position) < 6.5 and pj.y < -1.0 and not re.ocupado():
		tomas_gira()

## Parte 1, la primera vez que de verdad está encima. Damian ha oído la radio: sube, entra en el comedor y se para junto a la mesa.
## Si Evan se ha metido debajo, le ve las botas, le oye oler… y él se agacha. Si no, es una persecución como las demás.
const MESA_P := Vector3(8.4, 0.8, 5.6)
func mesa() -> void:
	hechos["m0"] = 1
	guion = true
	var dm: GwDamian = juego.damian
	var h: GwHistoria = juego.historia
	var pl: AetherPlayerFP = juego.player
	juego.ambiente.callar(9.0)
	ZarekSonido.en(dm, "damian_rugido", dm.global_position + Vector3(0, 1.6, 0), 12.0, 80.0, 0.8)
	juego.interior.mecer_cerca(pl.global_position + Vector3(0, 2.4, 0), 9.0, 0.08)
	_susto(0.9)
	partida.vibrar(200, 0.8)
	juego.aviso("Él también ha oído la radio. ¡Viene hacia aquí!")
	partida.mision.urgente("¡ESCÓNDETE DEBAJO DE LA MESA!", "Acércate a la mesa del comedor y toca USAR", MESA_P, 60.0)
	dm.tregua = 0.0
	dm._t_sordo = 0.0
	dm.carga = ""
	dm.llamar(Vector3(8.0, 0.8, 3.4))
	var t0 := 0.0
	var dentro := false
	var pisa := 0.0
	while t0 < 50.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t0 += dt
		if dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.FUERA] or partida.preso or not partida.jugando:
			break
		if dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] and dm._esc.is_empty():
			dm.llamar(Vector3(8.0, 0.8, 3.4))          # que no se distraiga por el camino
		var bajo: bool = not h.escondido.is_empty() and String(h.escondido["t"]) == "Bajo la mesa"
		if bajo and dm._esc.is_empty() and absf(dm.global_position.y - 0.8) < 0.6 and Vector2(dm.global_position.x - 8.0, dm.global_position.z - 2.6).length() < 1.7:
			dentro = true
			break
		# entra y Evan sigue ahí de pie
		if h.escondido.is_empty() and _sala() == "Comedor" and dm._esc.is_empty() and absf(dm.global_position.y - 0.8) < 0.6 and Vector2(dm.global_position.x - 8.0, dm.global_position.z - 3.0).length() < 1.5:
			dm.visto = pl.global_position
			dm.t_sin_ver = 0.0
			dm._poner(GwDamian.S.PERSIGUE)
			break
	if not dentro:
		partida.mision.urgente("", "", Vector3.INF, 0.0)
		guion = false
		return
	# ya no lo lleva él: lo lleva la escena
	dm.escena = true
	dm._abre = {}
	dm.velocity = Vector3.ZERO
	var pu0: Dictionary = juego.puertas.por_id("0:8:2")      # por donde entra: de par en par (entornada, la cruzaba)
	if not pu0.is_empty() and not pu0["abierta"]:
		juego.puertas.abrir(pu0, true, dm.global_position, 0.0, false, 0.5)
		await get_tree().create_timer(0.55, false).timeout
	partida.mision.urgente("Quieto. No salgas", "Está dentro. Si se agacha, arrástrate con el mando al otro lado", Vector3.INF, 60.0)
	var e: Dictionary = h.escondido
	var fu: Vector3 = (e["salida"] as Vector3) - (e["pos"] as Vector3)
	fu.y = 0.0
	fu = fu.normalized() if fu.length() > 0.1 else Vector3(0, 0, -1)
	var q: Vector3 = (e["pos"] as Vector3) + fu * 1.42
	var via: PackedVector2Array = dm.camino.ruta("0", dm.global_position, q)
	via.append(Vector2(q.x, q.z))
	var i := 0
	ZarekSonido.en(dm, "damian_resp", dm.global_position + Vector3(0, 1.6, 0), 6.0, 20.0, 0.85)
	while i < via.size() and not h.escondido.is_empty():
		await get_tree().process_frame
		var dt := get_process_delta_time()
		var d := Vector3(via[i].x - dm.global_position.x, 0, via[i].y - dm.global_position.z)
		if d.length() < 0.12:
			i += 1
			continue
		dm.global_position += d.normalized() * minf(d.length(), 0.85 * dt)
		if i < via.size() - 1:
			dm.global_position += juego.puertas.aparta(dm.global_position).limit_length(dt * 0.7)
		dm.rotation.y = dm.inercia.giro(dm.rotation.y, atan2(d.x, d.z) + PI, 4.0, dt)
		dm.model.haz("arrastra" if dm.model.arma == "hacha" else "anda", 0.3, 0.85)
		pisa -= dt
		if pisa <= 0.0:
			pisa = 0.68
			ZarekSonido.en(juego, "damian_paso", dm.global_position, 6.0, 26.0, 0.82)
			partida.vibrar(45, 0.6)
			juego.interior.mecer_cerca(dm.global_position + Vector3(0, 2.4, 0), 5.0, 0.03)
	if h.escondido.is_empty():
		_suelta_mesa(dm, true)
		return
	dm.model.haz("quieto", 0.35)
	var gira := func(seg: float):
		var u := 0.0
		while u < seg:
			await get_tree().process_frame
			var dt := get_process_delta_time()
			u += dt
			var w: Vector3 = (e["pos"] as Vector3) - dm.global_position
			dm.rotation.y = dm.inercia.giro(dm.rotation.y, atan2(w.x, w.z) + PI, 2.0, dt)
	await gira.call(2.2)
	ZarekSonido.en(juego, "damian_olfatea", dm.global_position + Vector3(0, 1.6, 0), 8.0, 16.0, 0.85)
	partida.vibrar(90, 0.5)
	await gira.call(2.0)
	if h.escondido.is_empty():
		_suelta_mesa(dm, true)
		return
	# la radio, en el bolsillo: un chasquido
	partida.mision.urgente("¡APÁRTATE DE ÉL!", "Arrástrate con el mando hacia el otro lado", Vector3.INF, 30.0)
	ZarekSonido.en(juego, "estatica", pl.camera.global_position + Vector3(0, -0.5, 0), -8.0, 6.0, 1.2)
	partida.vibrar(60, 0.7)
	await _seg(0.7)
	sin_salir = true
	dm.model.otra_vez("agacha", 0.35, dm.model.dura("agacha") / 6.0)
	# se le ve bajar: primero las rodillas, la mano… y la cara. El farol del cinto se la alumbra desde abajo
	create_tween().tween_property(h, "rendija_k", 0.66, 2.2).set_trans(Tween.TRANS_SINE)
	var li := OmniLight3D.new()
	li.light_color = Color(1.0, 0.62, 0.32)
	li.omni_range = 2.6
	li.light_energy = 0.0
	add_child(li)
	li.global_position = (e["pos"] as Vector3) + fu * 0.85 + Vector3(0, 0.16, 0)
	create_tween().tween_property(li, "light_energy", 0.9, 1.6)
	create_tween().tween_method(func(k: float): pl.set_look(lerp_angle(pl.rotation.y, atan2(-fu.x, -fu.z), k * 0.12), lerpf(pl.head.rotation.x, 0.12, k * 0.12)), 0.0, 1.0, 1.8)
	ZarekSonido.en(juego, "crujido", dm.global_position, 4.0, 14.0, 0.7)
	await _seg(1.7)
	partida.mision.oculta = true
	var oye := false
	var u := 0.0
	ZarekSonido.en(juego, "damian_resp", e["pos"] + fu * 0.8 + Vector3(0, 0.35, 0), 12.0, 14.0, 0.75)
	_susto(1.5)
	pl.shake(0.7)
	var ti := create_tween()
	ti.tween_interval(3.0)
	ti.tween_property(li, "light_energy", 0.0, 0.8)
	ti.tween_callback(li.queue_free)
	while u < 2.6:
		await get_tree().process_frame
		u += get_process_delta_time()
		if u > 1.0 and not partida.guaridas.lejos_de(dm.global_position):
			oye = true
	if h.escondido.is_empty() or oye and partida.dif >= 2 and not partida.prueba:
		_suelta_mesa(dm, true)
		return
	if oye:
		ZarekSonido.en(juego, "damian_risa", e["pos"] + fu * 0.9 + Vector3(0, 0.4, 0), 8.0, 14.0, 0.7)
		pl.shake(1.2)
		await _seg(1.0)
	partida.mision.oculta = false
	# arriba, la campanilla
	ZarekSonido.en(juego, "gw_campanilla_sola", juego.madre.global_position + Vector3(0, 1, 0), 10.0, 80.0, 0.9)
	await _seg(1.9)
	ZarekSonido.en(juego, "damian_gruñe", dm.global_position + Vector3(0, 1.2, 0), 4.0, 20.0, 0.85)
	dm.model.haz("quieto", 0.5)
	await _seg(0.8)
	_suelta_mesa(dm, false)
	await _seg(6.0)
	juego.aviso("Se ha ido arriba. Ella lo ha llamado. Ahora." if h.escondido.is_empty() else "Lo ha llamado ella, desde arriba. Se va. Sal cuando dejes de oírle.")

## Vuelve a llevarse él: o te ha visto, o sube a donde le llaman.
func _suelta_mesa(dm: GwDamian, te_ve: bool) -> void:
	sin_salir = false
	partida.mision.oculta = false
	dm.escena = false
	dm._cur = ""
	partida.mision.urgente("", "", Vector3.INF, 0.0)
	if te_ve:
		dm.vio_esconderse = true
		dm.visto = juego.player.global_position
		dm.t_sin_ver = 0.0
		dm._poner(GwDamian.S.PERSIGUE)
	else:
		dm._t_sordo = 25.0
		dm.tregua = 70.0
		dm._poner(GwDamian.S.VUELVE)
		dm.llamar(Vector3(-2.4, 4.43, 5.5))      # a la puerta de ella
	guion = false

## La parte de su día que le lleva arriba, a la puerta de ella.
func _arriba(dm: GwDamian) -> int:
	for i in dm.dia.size():
		if String(dm.dia[i][0]) == "1":
			return i
	return dm.i_dia

## Parte 1, después de mirar la cadena. Cruje la escalera a la espalda; al volverse, un relámpago: está en mitad de la escalera, quieto, mirando.
## No baja. Se va la luz un momento, se le oye subir, y ya no está.
func escalera() -> void:
	var dm: GwDamian = juego.damian
	var pl: AetherPlayerFP = juego.player
	var cam: Camera3D = pl.camera
	var tr: Dictionary = dm.tramo(0)
	var s := -1.0
	var s2 := -1.0
	var esp: PhysicsDirectSpaceState3D = juego.get_world_3d().direct_space_state
	for k in 24:            # lo más arriba de la escalera que se vea entero desde donde está Evan
		var sk := float(tr["l"]) * lerpf(0.55, 0.12, k / 23.0)
		var libre := true
		for al: float in [0.4, 0.8, 1.2, 1.5, 1.75]:
			var ry := PhysicsRayQueryParameters3D.create(cam.global_position, dm.punto(0, sk) + Vector3(0, al, 0), GwOido.CAPA)
			ry.exclude = [pl.get_rid(), dm.get_rid()]
			if not esp.intersect_ray(ry).is_empty():
				libre = false
		# que no le tape la lámpara del poste de abajo
		var q0 := dm.punto(0, sk)
		var li := Geometry2D.get_closest_point_to_segment(GwEscaleras.EP_POSTE0, Vector2(cam.global_position.x, cam.global_position.z), Vector2(q0.x, q0.z)).distance_to(GwEscaleras.EP_POSTE0)
		if libre and li > 0.55:
			s = sk
			break
		if libre and s2 < 0.0:
			s2 = sk
	if s < 0.0:
		s = s2
	if s < 0.0:
		return
	s = maxf(0.6, s - 1.3)      # con margen: que no le tape el canto del piso al moverse un poco
	var p := dm.punto(0, s)
	if partida.foto._visible_en_camara(dm.global_position + Vector3(0, 1.4, 0), 40.0) or partida.foto._visible_en_camara(p + Vector3(0, 1.4, 0), 40.0):
		return          # que mire a otra parte primero
	if absf(dm.global_position.y - pl.global_position.y) < 2.0 and dm.global_position.distance_to(pl.global_position) < 9.0 or dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.FUERA, GwDamian.S.CIEGO]:
		return
	hechos["mv"] = 1
	guion = true
	dm.escena = true
	dm._abre = {}
	dm._banco = {}
	dm.tarea = {}
	dm._esc = {}
	dm.velocity = Vector3.ZERO
	dm.global_position = p
	var w := pl.global_position - p
	dm.rotation.y = atan2(w.x, w.z) + PI
	dm.model.otra_vez("quieto", 0.0)
	dm.model.mira.mira(cam.global_position)
	juego.ambiente.callar(14.0)
	partida.mision.oculta = true
	await _seg(1.8)
	var u := 0.0
	var t_cruje := 0.0
	var visto := false
	while u < 14.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		u += dt
		t_cruje -= dt
		if t_cruje <= 0.0:
			t_cruje = 3.4
			ZarekSonido.en(juego, "gw_crujido_casa", p + Vector3(0, 0.2, 0), 10.0, 40.0, 0.7)
			ZarekSonido.en(juego, "paso_madera", p, 8.0, 40.0, 0.66)
			partida.vibrar(40, 0.5)
		if partida.foto._visible_en_camara(p + Vector3(0, 1.5, 0), 40.0) and (-cam.global_basis.z).dot((p + Vector3(0, 1.3, 0) - cam.global_position).normalized()) > 0.82:
			visto = true
			break
	if visto:
		if juego.elec and juego.elec.lbl:
			juego.elec._t_aviso = 0.0
			juego.elec.lbl.modulate.a = 0.0
		# la vista se le va hacia él; el dedo manda
		create_tween().tween_method(func(_k: float):
			var q := dm.global_position + Vector3(0, 1.35, 0) - cam.global_position
			pl.set_look(lerp_angle(pl.rotation.y, atan2(-q.x, -q.z), 0.07), lerp_angle(pl.head.rotation.x, asin(clampf(q.normalized().y, -1.0, 1.0)), 0.07)), 0.0, 1.0, 3.0)
		await _seg(0.45)
		juego._t_rayo = 0.0
		var l := OmniLight3D.new()
		l.light_color = Color(0.74, 0.84, 1.0)
		l.omni_range = 7.5
		l.light_energy = 0.0
		add_child(l)
		l.global_position = p + Vector3(0, 2.3, 0) + Vector3(w.x, 0, w.z).normalized() * 1.7
		var tw := create_tween()
		var k: float = juego.destellos()
		tw.tween_property(l, "light_energy", 5.5 * k, 0.05)
		tw.tween_property(l, "light_energy", 1.4 * k, 0.18)
		tw.tween_property(l, "light_energy", 4.2 * k, 0.07)
		tw.tween_property(l, "light_energy", 0.7 * k, 1.9)
		ZarekSonido.en(juego, "susto", p + Vector3(0, 1.5, 0), 8.0, 40.0, 0.7)
		_susto(1.8)
		pl.shake(1.2)
		partida.vibrar(420, 1.0)
		create_tween().tween_property(pl, "base_fov", GwCuerpo.FOV * 0.45, 0.55).set_trans(Tween.TRANS_SINE)
		await _seg(2.1)
		dm.model.mira.mira(cam.global_position)
		await _seg(0.9)
		create_tween().tween_property(pl, "base_fov", GwCuerpo.FOV, 0.4)
		l.queue_free()
	# la luz se va; sube sin prisa
	oscuro = 2.3 if visto else 0.0
	var a := s
	var l0 := float(tr["l"])
	var n := 0
	while a < l0:
		await _seg(0.38 if visto else 0.05)
		a = minf(l0, a + 0.9)
		dm.global_position = dm.punto(0, a)
		ZarekSonido.en(juego, "damian_paso", dm.global_position, 6.0, 40.0, 0.85)
		n += 1
	dm.model.mira.deja()
	dm.escena = false
	dm._cur = ""
	dm.planta = "1"
	dm.ruta = dm.rutas["1"]
	dm._t_sordo = 20.0
	dm.tregua = maxf(dm.tregua, 60.0)
	dm._poner(GwDamian.S.VUELVE)
	dm.manda(_arriba(dm), 45.0)
	guion = false
	partida.mision.oculta = false
	if visto:
		juego.aviso("Me ha visto. Me ha mirado… y se ha ido. ¿Por qué no ha bajado?")

## Parte 1. Arriba, en su cuarto: pasos descalzos que corren y tres embestidas contra la puerta con cadena. Damian sube a calmarla: pasa por la
## escalera, y Evan está en medio.
func embiste() -> void:
	hechos["m1"] = 1
	guion = true
	var c: Vector3 = juego.puertas.centro(juego.puertas.por_id(GwMadre.PUERTA_M))
	var pl: AetherPlayerFP = juego.player
	juego.ambiente.callar(8.0)
	await _seg(2.4)
	for i in 10:
		ZarekSonido.en(juego, "paso_madera", Vector3(-11.8, 4.5, 9.0).lerp(Vector3(-4.6, 4.5, 5.5), i / 9.0), 8.0, 45.0, 0.74)
		await _seg(0.17)
	for i in 3:
		ZarekSonido.en(juego, "impacto_mueble", c, 12.0, 80.0, 0.6)
		ZarekSonido.en(juego, "golpe_madera", c, 10.0, 80.0, 0.6)
		ZarekSonido.en(juego, "cadenas", c, 4.0, 60.0, 1.1)
		juego.puertas.tiembla(juego.puertas.por_id(GwMadre.PUERTA_M), 1.0)
		juego.interior.mecer_cerca(pl.global_position + Vector3(0, 2.4, 0), 10.0, 0.1)
		juego.interior.parpadear(_sala(), 0.5)
		pl.shake(1.6)
		_polvo(pl.global_position)
		_susto([1.0, 0.8, 1.2][i])
		await _seg([0.85, 0.62, 1.1][i])
	ZarekSonido.en(juego, "madre_gime", c, 12.0, 80.0, 0.62)
	juego.aviso("Arriba. Algo se ha tirado contra una puerta. Algo grande.")
	partida.vibrar(400, 0.8)
	await _seg(3.4)
	guion = false
	var dm: GwDamian = juego.damian
	if dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] and dm.planta != "1":
		ZarekSonido.en(dm, "damian_gruñe", dm.global_position + Vector3(0, 1.6, 0), 6.0, 45.0, 0.9)
		dm.llamar(Vector3(-2.4, 4.43, 5.5))
		juego.aviso("Y él va para allá, corriendo. Tiene que pasar por la escalera. ¡Escóndete!")

## Parte 2. Con la cizalla ya en la mano, se va la luz del taller y la de la linterna. La cadena cruje. Cuando vuelve, Tomás está mirando.
func tomas_gira() -> void:
	hechos["m2"] = 1
	guion = true
	var n: Node3D = re._tomas
	var g := n.global_position
	juego.ambiente.callar(7.0)
	ZarekSonido.en(juego, "zumbido", g + Vector3(0, 1.0, 0), 0.0, 14.0, 1.6)
	juego.interior.parpadear(_sala(), 1.1)
	juego.falla_linterna = maxf(juego.falla_linterna, 1.0)
	await _seg(1.0)
	oscuro = 3.4
	ZarekSonido.en(juego, "interruptor", g + Vector3(0, 1.4, 0), 4.0, 20.0, 0.6)
	await _seg(0.9)
	ZarekSonido.en(juego, "cadenas", g + Vector3(0, 2.0, 0), 4.0, 20.0, 0.8)
	partida.vibrar(80, 0.5)
	await _seg(1.0)
	ZarekSonido.en(juego, "gw_cuerda", g + Vector3(0, 2.0, 0), 6.0, 20.0, 0.6)
	ZarekSonido.en(juego, "impacto_tela", g + Vector3(0, 1.0, 0), 4.0, 16.0, 0.7)
	await _seg(1.0)
	var p: Vector3 = juego.player.camera.global_position
	re.mira_tomas = atan2(p.x - g.x, p.z - g.z)
	await _seg(0.55)
	oscuro = 0.0
	_susto(1.6)
	juego.player.shake(1.4)
	ZarekSonido.en(juego, "susto", g + Vector3(0, 1.0, 0), 0.0, 20.0, 0.8)
	juego.aviso("Se ha dado la vuelta.")
	guion = false

## Parte 3. Recién caído al pozo: una luz arriba. Damian se asoma, mira, y tapa la boca.
func pozo() -> void:
	if hechos.has("m3"):
		return
	hechos["m3"] = 1
	var dm: GwDamian = juego.damian
	if dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.DORMIDO]:
		return
	guion = true
	var b := GwMundo.POZO
	var lado := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, GwMundo.POZO_R + 0.4)
	dm.escena = true
	dm.velocity = Vector3.ZERO
	# de pie junto al brocal, echado hacia delante y con la cara vuelta hacia el fondo
	dm.global_position = b + lado * 0.80 + Vector3(0, 0.02, 0)
	dm.rotation.y = atan2(-lado.x, -lado.z) + PI
	dm.model.otra_vez("quieto", 0.0)
	dm.model.mira.encorva = 0.0
	_sin_tapar(dm.model, true)          # el suelo del bosque lo daba por tapado
	juego.ambiente.callar(12.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.66, 0.34)
	l.omni_range = 11.0
	l.light_energy = 0.0
	add_child(l)
	l.global_position = b + Vector3(0, 0.45, 0) - lado * 0.42      # el farol, colgado por dentro: le alumbra la cara desde abajo
	await _seg(1.6)
	for i in 3:
		ZarekSonido.en(juego, "damian_paso", b + lado * (3.0 - i * 0.8), 6.0, 30.0, 0.9)
		await _seg(0.55)
	create_tween().tween_property(l, "light_energy", 3.2, 1.6)
	dm.model.mira.encorva = 1.12
	dm.model.mira.mira(juego.player.camera.global_position)
	juego.aviso("Una luz. Ahí arriba.")
	# los ojos se acostumbran a lo lejos: la boca del pozo está a ocho metros
	create_tween().tween_property(juego.player, "base_fov", GwCuerpo.FOV * 0.52, 2.2).set_trans(Tween.TRANS_SINE)
	await _seg(2.6)
	ZarekSonido.en(juego, "damian_resp", b + Vector3(0, 1.2, 0), 10.0, 30.0, 0.8)
	_susto(1.3)
	await _seg(3.4)
	ZarekSonido.en(juego, "damian_risa", b + Vector3(0, 1.2, 0), 6.0, 30.0, 0.85)
	await _seg(1.6)
	# la tapa
	ZarekSonido.en(juego, "gw_piedra", b + Vector3(0, 0.9, 0), 12.0, 40.0, 0.6)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.9)
	create_tween().tween_property(juego.player, "base_fov", GwCuerpo.FOV, 1.4).set_trans(Tween.TRANS_SINE)
	await _seg(1.0)
	ZarekSonido.en(juego, "impacto_mueble", b + Vector3(0, 0.9, 0), 12.0, 40.0, 0.5)
	partida.vibrar(400, 1.0)
	juego.player.shake(1.5)
	juego.aviso("Lo ha tapado. Sabe por dónde voy a salir.")
	l.queue_free()
	dm.model.mira.encorva = 0.0
	dm.model.mira.deja()
	_sin_tapar(dm.model, false)
	dm.global_position = Vector3(b.x + lado.x * 2.2, 0.05, b.z + lado.z * 2.2)
	dm.escena = false
	dm._cur = ""
	guion = false

## Parte 4. Al soltarse, sube hasta donde está Evan; se planta en la puerta, lo mira y sigue su camino.
var _sube := 0.0
func sube_a_verte() -> void:
	hechos["m4"] = 1
	_sube = 60.0
	juego.madre._t_cita = maxf(juego.madre._t_cita, 70.0)

func _madre_sube(delta: float) -> void:
	if _sube <= 0.0:
		return
	_sube -= delta
	var ma: GwMadre = juego.madre
	var pl: AetherPlayerFP = juego.player
	if ma.caza == GwMadre.C.ESCALERA:
		return
	if ma.caza != GwMadre.C.VAGA or ma.activa:
		_sube = 0.0
		return
	ma.t_proxima = maxf(ma.t_proxima, 9.0)
	var lejos := ma.global_position.distance_to(pl.global_position)
	if lejos < 5.2 and absf(ma.global_position.y - pl.global_position.y) < 1.0 and ma._libre(ma.global_position + Vector3(0, 1.5, 0), pl.camera.global_position):
		_sube = 0.0
		ma._sale_a_escena()
		ma._cual = "fondo"
		ma._como = 0
		ma.model.haz("quieta2", 0.3)
		ma.anim.seek(3.2, true)
		return
	if ma._t_act < 0.0 and (ma._ci.is_empty() or not ma._ci.get("sube", false) or (ma._ci["p"] as Vector3).distance_to(pl.global_position) > 3.0):
		ma._ci = {"lv": juego.damian._planta_de(pl.global_position.y + 0.1), "p": pl.global_position, "m": pl.global_position, "que": "quieta", "t": 3.0, "prisa": true, "sube": true}
		ma._t_ci = 0.0

## Parte 5, abajo. En el borde de la luz, sonríe; la bombilla estalla. (madre.gd)
func revienta() -> bool:
	if hechos.has("luz") or re.fase < GwRelato.F.JUEGA or juego.terror == null:
		return false
	if not juego.interior.sala_con_luz(_sala()):
		return false
	hechos["luz"] = 1
	for i in 4:
		if not juego.terror._bombilla(juego.player.global_position) or not juego.interior.sala_con_luz(_sala()):
			break
	_susto(1.6)
	juego.player.shake(2.0)
	partida.vibrar(350, 1.0)
	juego.aviso("¡La bombilla! ¡Una cerilla, el flash, lo que sea!")
	return true

## Parte 6. Se inclina hacia la cerilla, sin prisa, y la sopla. (madre.gd)
func sopla() -> bool:
	if hechos.has("m6") or parte() < 6 or partida._t_cerilla <= 0.0 or guion:
		return false
	hechos["m6"] = 1
	_soplar()
	return true

func _soplar() -> void:
	var ma: GwMadre = juego.madre
	ma.model.gesto("susurra", 5)
	juego.ambiente.callar(6.0)
	await _seg(0.8)
	ZarekSonido.en(juego, "aliento", ma.global_position + Vector3(0, 1.5, 0), 6.0, 12.0, 1.3)
	await _seg(0.35)
	partida._apaga_llama()
	_susto(1.6)
	partida.vibrar(300, 1.0)
	await _seg(0.5)
	juego.aviso("La ha soplado. Ha soplado la cerilla. ¡Corre!")

# ================================================================================================== parte 5: el armario
## Una sola vez en la partida: Evan se mete en un armario huyendo de Damian y ella ya estaba dentro.
func al_esconderse(e: Dictionary) -> void:
	if String(e["tipo"]) != "armario" or hechos.has("m5") or guion or not re.activa or partida.prueba and not en_prueba:
		return
	var F := GwRelato.F
	if re.fase < F.INES or re.fase >= F.ABAJO or re.no_guarda or not partida.recuerda or GwLugares.es(_sala()):
		return
	var dm: GwDamian = juego.damian
	var ma: GwMadre = juego.madre
	if not dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.INVESTIGA, GwDamian.S.REVISA] or dm.estado == GwDamian.S.INVESTIGA and dm.global_position.distance_to(e["pos"]) > 14.0:
		return
	# nadie la ve entrar: si Evan la tiene a la vista, no puede estar aquí dentro
	if partida.matando or ma.caza != GwMadre.C.VAGA or ma.activa or ma._en_pantalla() or ma._ret >= 0.0:
		return
	hechos["m5"] = 1
	_dentro(e)

func _dentro(e: Dictionary) -> void:
	guion = true
	var ma: GwMadre = juego.madre
	var dm: GwDamian = juego.damian
	var pl: AetherPlayerFP = juego.player
	var hi: GwHistoria = juego.historia
	var sal: Vector3 = hi.escondido["salida"]
	var pos: Vector3 = e["pos"]
	var f := Vector3(sal.x - pos.x, 0, sal.z - pos.z).normalized()
	ma._poner(GwMadre.C.SE_VA)          # la lleva este guion
	ma.visible = false
	ma._humo.emitting = false
	ma.global_position = pos - f * 0.3
	ma.rotation.y = atan2(f.x, f.z)
	juego.ambiente.callar(9.0)
	dm.espera_fuera(sal + f * 1.6)
	await _seg(1.9)
	var oreja := func(k: float) -> Vector3: return pl.camera.global_position - f * 0.35 + f.cross(Vector3.UP) * k
	if not hi.escondido.is_empty():
		ZarekSonido.en(juego, "aliento", oreja.call(0.25), -9.0, 4.0, 0.62)
		partida.vibrar(40, 0.3)
	await _seg(1.9)
	if not hi.escondido.is_empty():
		ZarekSonido.en(juego, "aliento", oreja.call(-0.25), -1.0, 4.0, 0.55)
		partida.vibrar(90, 0.5)
		juego.aviso("No estoy solo aquí dentro.")
	# si se vuelve a mirar, antes
	var w := 0.0
	while w < 1.9 and not hi.escondido.is_empty() and (-pl.camera.global_basis.z).dot(-f) < 0.2:
		await get_tree().process_frame
		w += get_process_delta_time()
	if hi.escondido.is_empty() or partida.fin != "" or partida.preso:
		# ha salido a tiempo: ella se queda dentro y sale cuando no la ve nadie
		if partida.prueba or OS.get_environment("SU_VER") != "":
			print("GW miedo: salió antes (%s)" % [pl.global_position])
		dm.no_mira = false
		_se_queda(ma, sal)
		guion = false
		return
	# la cara
	partida.matando = true
	pl.frozen = true
	hi._rendija.visible = false
	juego.ui.visible = false
	juego.touch.visible = false
	partida.capa.visible = false
	partida.diario.visible = false
	ma.visible = true
	ma.model.process_mode = Node.PROCESS_MODE_INHERIT
	partida.vibrar(400, 1.0)
	ZarekSonido.en(juego, "susto", pl.camera.global_position, 2.0, 12.0, 0.8)
	juego.evan.asustar(1.8)
	var si := true
	if not partida.prueba or ma.forzado == "mata":
		# en la oscuridad del armario te agarra, pero aquí no mata: si no te sueltas tú, te echa fuera ella
		si = await ma.mata.hacer(ma, pl, true, true)
		if not is_inside_tree():
			return
	ma.visible = false
	partida.capa.visible = true
	partida.diario.visible = true
	juego.ui.visible = true
	juego.touch.visible = true
	ma.mata.acaba(pl)
	partida.matando = false
	pl.frozen = false
	hi.salir()
	pl.set_look(atan2(f.x, f.z), 0.0)          # de cara al armario, que se cierra solo
	ZarekSonido.en(juego, "portazo", pos + Vector3(0, 1.2, 0), 8.0, 40.0, 1.1)
	ZarekSonido.en(juego, "madre_gime", pos + Vector3(0, 1.4, 0), 6.0, 40.0, 1.2)
	partida.danar(10.0 if si else 26.0, "madre")
	partida.marca.sube(0.36)
	partida._t_tocado = partida.tiempo
	pl.shake(3.0)
	if juego.evan.mano:
		juego.evan.mano.empellon()
	cerrados.append(pos)
	# él la ha oído: se para, baja la cabeza y se va
	if dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.INVESTIGA, GwDamian.S.REVISA, GwDamian.S.VUELVE]:
		dm._poner(GwDamian.S.VUELVE)
	dm._t_sordo = 25.0
	dm.no_mira = false
	dm._da_tregua(0.7)
	juego.aviso("¡Estaba dentro! ¡Estaba ahí dentro!")
	guion = false
	get_tree().create_timer(5.0, false).timeout.connect(func():
		juego.aviso("Él la ha oído gritar. Ha bajado la cabeza y se ha ido."))
	_se_queda(ma, sal)

var cerrados: Array = []      # en ese armario no se vuelve a meter
func cerrado(p: Vector3) -> bool:
	for q: Vector3 in cerrados:
		if q.distance_to(p) < 0.6:
			return true
	return false

## Sigue dentro del armario hasta que Evan se aleja o deja de verlo; entonces sale y sigue con lo suyo.
func _se_queda(ma: GwMadre, sal: Vector3) -> void:
	var w := 0.0
	while is_inside_tree() and ma.caza == GwMadre.C.SE_VA:
		await get_tree().process_frame
		w += get_process_delta_time()
		var lejos: float = juego.player.global_position.distance_to(sal)
		if w > 12.0 and (lejos > 9.0 or w > 45.0 and lejos > 4.0) and not ma._en_pantalla(sal):
			break
	if not is_inside_tree() or ma.caza != GwMadre.C.SE_VA:
		return
	ma.global_position = Vector3(sal.x, ma.juego.damian.y_de(ma.juego.damian._planta_de(sal.y + 0.1)), sal.z)
	ma._planta = juego.damian._planta_de(sal.y + 0.1)
	ma._poner(GwMadre.C.VAGA)
	ma.t_proxima = maxf(ma.t_proxima, 60.0)
	ma._t_cita = maxf(ma._t_cita, 90.0)

# ================================================================================================== piezas
## Polvo que cae del techo.
func _polvo(p: Vector3) -> void:
	var h := CPUParticles3D.new()
	h.amount = 46
	h.lifetime = 1.8
	h.one_shot = true
	h.explosiveness = 0.75
	h.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	h.emission_box_extents = Vector3(2.4, 0.03, 2.4)
	h.direction = Vector3.DOWN
	h.spread = 12.0
	h.gravity = Vector3(0, -2.6, 0)
	h.initial_velocity_min = 0.1
	h.initial_velocity_max = 0.7
	h.scale_amount_min = 0.4
	h.scale_amount_max = 1.4
	var q := QuadMesh.new()
	q.size = Vector2(0.014, 0.014)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.59, 0.54)
	m.roughness = 1.0
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	h.mesh = q
	add_child(h)
	h.global_position = p + Vector3(0, 2.9, 0)
	h.emitting = true
	get_tree().create_timer(3.0, false).timeout.connect(h.queue_free)

func _sin_tapar(n: Node, si: bool) -> void:
	for m in n.find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).ignore_occlusion_culling = si
