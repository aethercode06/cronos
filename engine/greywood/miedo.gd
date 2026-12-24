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
var _t_sig := 80.0
var _callando := -1.0        # segundos que faltan para que pase; < 0 = no toca
var _nada := false           # esta vez, solo el silencio
var _ult_nada := false
var _rng := RandomNumberGenerator.new()
var oscuro := 0.0            # segundos sin luz ninguna (lámparas y linterna)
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
const CADA := {1: [150.0, 200.0], 2: [120.0, 175.0], 3: [110.0, 165.0], 4: [110.0, 165.0], 5: [95.0, 145.0], 6: [90.0, 135.0]}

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
			var marca := 0.13 + 0.05 * sin(_t * 2.1) if partida.marca_ella > 0.0 else 0.0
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
	_nada = not _ult_nada and hechos.size() > 1 and _rng.randf() < 0.27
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
		_t_sig = _rng.randf_range(45.0, 75.0)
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
	if not hechos.has("m1") and re.fase in [F.PUERTA, F.LLAVE] and _t_fase > 9.0 and pj.y > 0.4 and pj.y < 2.0 and not _sala().begins_with("Fuera") and _calmo():
		embiste()
	elif not hechos.has("m2") and re.fase == F.CORTAR and _t_fase > 0.9 and re._tomas and pj.distance_to(re._tomas.global_position) < 6.5 and pj.y < -1.0 and not re.ocupado():
		tomas_gira()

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
	if ma.caza != GwMadre.C.VAGA or ma.activa or ma._en_pantalla() or ma._ret >= 0.0:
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
	partida.marca_ella = partida.DURA_MARCA[partida.dif]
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
