extends Node3D
class_name GwMadre
## La madre: el cuerpo de Adela con Azmoreth dentro (modelo, pelo, falda y gestos en madre/madre_modelo.gd).
## Mientras Evan no recuerda a Inés no persigue: en sus zonas del plano (marcas «zona») a veces está ahí, al fondo, quieta,
## mirándolo, y se va hacia atrás en cuanto se la alumbra. Después caza.
## Mata de un toque, y siempre avisa, en este orden: la casa se calla (GwAmbiente.callar), las llamas se inclinan
## apartándose de ella y la linterna se vuelve amarilla y corta. Se la para con luz y con fuego:
## - no entra en una sala con la lámpara encendida: se queda en el borde, esperando, y al rato se va;
## - no se acerca a una llama (vela, chimenea, cerilla en la mano, algo ardiendo);
## - el flash y una botella de fuego la echan al momento;
## - escondido no te encuentra (pero va a mirar).
## La linterna no la para.
## MOMENTOS ESPECIALES (estar de espaldas, salir de una cama, el techo, asomarse): nunca dos en menos de 4 minutos, nunca
## el mismo dos veces seguidas y con un máximo por partida; se guardan con la partida (estado / aplicar).

var juego: Node
var zonas: Array = []          # {lv, c: Vector3, r}
var model: GwMadreModelo
var anim: AnimationPlayer
var activa := false
var t := 0.0
var t_espera := 25.0
var t_mirada := 0.0
var apariciones := 0
var _rng := RandomNumberGenerator.new()

enum C { FUERA, AVISO, VIENE, ATACA, HUYE, QUIETA, ESPALDA, CAMA, TECHO, ESCALERA, BUSCA, SE_VA, VAGA, CARA }
const LLEGA := 1.45
const CERO := Vector3.ZERO
const CENTRO_SELLO := Vector3(-0.5, -8.0, -36.6)
var partida: GwPartida
var mata: GwMadreMata
var mente: GwMadreMente          # lo que siente: el miedo de Evan, dónde se quemó, qué ha aprendido
var trato: GwMadreTrato          # cara a cara: lo que hace según lo que haga él
var suelta := false
var _oye := false          # está con la nana
var final_ := false
var paso_lento := false     # la primera vez que cruza hacia el sello, viene andando
var rabia := 0
var caza := C.FUERA
var t_caza := 0.0
var t_proxima := 40.0
var cazas := 0
var _t_borde := 0.0        # cuánto rato lleva esperando en el borde de la luz
var clavada := 0.0         # en el sello, el flash la deja quieta estos segundos
var _alto_techo := 3.0
var _sin_ver := 0.0
var _dado := false
var _camino: PackedVector2Array = []
var _cam_i := 0
var _t_cam := 0.0
var _planta := ""
var _humo: CPUParticles3D
var _t_paso := 0.0
var _t_total := 0.0        # desde el aviso
var _corre := false
var _t_arranca := -1.0     # se para un instante antes de echar a correr: es el aviso
var _modo := ""
var _hito := 0
# ---------------------------------------------------------------- vive en la casa
## Con `vive`, está siempre en un sitio concreto y va andando a todas partes: ni aparece ni se borra ni sale una copia
## suya. `dominio` son los sitios por los que anda: [planta, dónde, hacia dónde mira, qué hace, segundos]. Encerrada en
## su cuarto, los del cuarto; suelta, los de las plantas de arriba; en el sótano, los de abajo.
var vive := false
const CUARTO_E := [
	["1", Vector2(-8.2, 4.2), Vector2(-9.6, 4.2), "mece", 24.0],
	["1", Vector2(-10.2, 8.6), Vector2(-11.6, 10.4), "quieta", 18.0],
	["1", Vector2(-6.4, 6.2), Vector2(-4.0, 5.5), "quieta2", 12.0],
]
const ARRIBA := [
	["1", Vector2(-8.2, 4.2), Vector2(-9.6, 4.2), "mece", 14.0],
	["1", Vector2(0.6, 4.0), Vector2(-3.0, 0.0), "quieta", 9.0],
	["1", Vector2(5.0, 0.5), Vector2(9.0, 0.5), "quieta2", 7.0],
	["1", Vector2(2.2, -4.4), Vector2(0.0, -7.0), "quieta", 8.0],
	["2", Vector2(-0.3, -2.0), Vector2(-0.3, 1.0), "quieta2", 7.0],
	["2", Vector2(-6.0, -2.6), Vector2(-9.0, -2.6), "mece", 12.0],
]
const ABAJO := [
	["-1", Vector2(1.0, 4.6), Vector2(1.0, 8.0), "quieta", 7.0],
	["-1", Vector2(8.4, -4.6), Vector2(11.0, -5.6), "mece", 14.0],      # nunca donde él juega con la radio
	["-1", Vector2(1.0, -4.0), Vector2(1.0, -8.0), "quieta2", 7.0],
	["-1", Vector2(-7.6, -4.4), Vector2(-11.0, -4.4), "quieta", 8.0],
	["-1", Vector2(-7.6, 4.6), Vector2(-11.0, 6.0), "quieta2", 8.0],
]
var dominio: Array = CUARTO_E
var mansa := false           # se la puede ver y oír, pero no persigue (las primeras partes)
var _i_dom := 0
var _saltos := 0
var _ci := {}
var _t_act := -1.0
var _t_ci := 0.0
var _nota := 0.0
var _p_ant := Vector3.ZERO
var _t_quieta := 0.0

func vivir(d: Array, i := 0) -> void:
	vive = true
	suelta = true
	activa = false
	dominio = d
	_i_dom = i
	var c: Array = d[i]
	_planta = String(c[0])
	var y := float(juego.datos["niveles"][_planta]["y"])
	var q := Vector3((c[1] as Vector2).x, y, (c[1] as Vector2).y)
	var cam: GwCamino = juego.damian.camino if juego.damian else null
	if cam and cam.hay:
		var ru := cam.ruta(_planta, q, q + Vector3(0.05, 0, 0))
		if not ru.is_empty():
			q = Vector3(ru[0].x, y, ru[0].y)
	global_position = q
	_poner(C.VAGA)
	# después de tocarte hay un rato sin que salga a por ti (calmar): esto lo borraba y te esperaba otra vez a los veinte segundos
	t_proxima = maxf(t_proxima, 0.0)
	_t_cita = maxf(_t_cita, t_proxima + 45.0)

## Dónde empieza al volver: el sitio de su recorrido más lejos de Evan (otra planta cuenta como lejos).
func lejos_de(d: Array, p: Vector3) -> int:
	var mejor := 0
	var md := -1.0
	for i in d.size():
		var q := Vector3((d[i][1] as Vector2).x, float(juego.datos["niveles"][String(d[i][0])]["y"]), (d[i][1] as Vector2).y)
		var l := Vector2(q.x - p.x, q.z - p.z).length() + (14.0 if absf(q.y - p.y) > 1.5 else 0.0)
		if l > md:
			md = l
			mejor = i
	return mejor

## Otros sitios (se suelta, baja al sótano): va andando desde donde esté.
func cambia_dominio(d: Array) -> void:
	dominio = d
	_i_dom = 0
	_ci = {}
	_t_act = -1.0

## Algo la llama: va a ver.
func ve_a(p: Vector3) -> void:
	if not vive or caza != C.VAGA:
		return
	_ci = {"lv": juego.damian._planta_de(p.y + 0.1), "p": p, "m": p + global_basis.z, "que": "quieta", "t": 5.0, "prisa": true}
	_t_act = -1.0
	_t_ci = 0.0

func _sig_dom() -> void:
	_i_dom = (_i_dom + 1) % dominio.size()
	_ci = {}
	_t_act = -1.0
	_t_ci = 0.0

func _vaga_tick(delta: float, esc: bool) -> void:
	t_proxima -= delta
	if _ret >= 0.0:
		return
	if activa:
		_aparicion_tick(delta, "")
		return
	# haga lo que haga (comer, llevar el plato, ir a por algo), si le nota, eso es lo primero
	if not mansa and trato.empieza(delta, esc):
		return
	if _mo.is_empty() and partida.relato.activa and partida.relato.rutina.lleva_madre(delta):
		return
	if mansa:
		if _encerrada_tick(delta, esc):
			return
	elif mente.tick(delta, esc):
		return
	elif _cita_tick(delta, esc):
		return
	if not mansa and not trato.activa() and _la_noto(delta, esc):
		_nota = 0.0
		_poner(C.AVISO)
		model.haz("quieta", 0.25)
		model.gesto("ojos_abiertos", 3)
		if juego.ambiente:
			juego.ambiente.callar(7.0)
		if juego.evan:
			juego.evan.asustar(0.7)
		partida.vibrar(200, 0.5)
		return
	if _t_act >= 0.0 and not _ci.has("m"):
		_t_act = -1.0
	if gestos.puerta_tick(delta):
		return
	if _t_act >= 0.0:
		_t_act -= delta
		var m: Vector2 = _ci["m"] if _ci["m"] is Vector2 else Vector2(_ci["m"].x, _ci["m"].z)
		rotation.y = inercia.giro(rotation.y, atan2(m.x - global_position.x, m.y - global_position.z), 2.0, delta)
		if _t_act < 0.0:
			_sig_dom()
		return
	if _ci.is_empty():
		_i_dom = _i_dom % dominio.size()
		var c: Array = dominio[_i_dom]
		if mente.quemado(Vector3((c[1] as Vector2).x, float(juego.datos["niveles"][c[0]]["y"]), (c[1] as Vector2).y)) and _saltos < dominio.size():
			_saltos += 1      # ahí se quemó: no pasa (salvo que no le quede otro sitio)
			_sig_dom()
			return
		_saltos = 0
		_ci = {"lv": String(c[0]), "p": Vector3((c[1] as Vector2).x, float(juego.datos["niveles"][c[0]]["y"]), (c[1] as Vector2).y), "m": c[2], "que": String(c[3]), "t": float(c[4])}
	_t_ci += delta
	_t_quieta = _t_quieta + delta if global_position.distance_to(_p_ant) < 0.002 else 0.0
	_p_ant = global_position
	if _t_quieta > 6.0 or _t_ci > 80.0:
		_t_quieta = 0.0
		_sig_dom()
		return
	if String(_ci["lv"]) != _planta:
		var k: int = juego.damian.sig_escalera(_planta, String(_ci["lv"]))
		if k < 0:
			_sig_dom()
			return
		var sube: bool = String(GwDamian.ESCALERAS[k]["a"]) == _planta
		var l := float(_linea(k)["l"])
		var cita := _ci
		_poner(C.ESCALERA)
		_ci = cita
		_es = {"k": k, "s": 0.0 if sube else l, "dir": 1.0 if sube else -1.0, "en": false, "vaga": true}
		_camino = PackedVector2Array()
		_t_cam = 0.0
		return
	var v := float(_ci.get("paso", 1.5 if _ci.get("prisa", false) else 0.8))
	if _ci.has("paso") and not _ci.has("visto") and _en_pantalla():
		_ci["visto"] = true
		if juego.ambiente:
			juego.ambiente.callar(6.0)
		if juego.evan:
			juego.evan.asustar(0.9)
		partida.vibrar(160, 0.6)
		ZarekSonido.en(self, "gw_tension", global_position + Vector3(0, 1.5, 0), -4.0, 26.0, 0.7)
	if _d2(_ci["p"]) < 0.4:
		_t_act = float(_ci["t"])
		model.haz(gestos.pose(String(_ci["que"])), 0.5)
		model.gesto("pena" if _ci["que"] == "mece" else "seria", 2)
		return
	_andar(_ci["p"], v, delta)
	_anda(v, delta)
	model.gesto("seria", 2)

# ---------------------------------------------------------------- momentos suyos, sin que nadie la haga aparecer
## Suelta por la casa, Evan podía acabar el juego sin cruzarse con ella. Si lleva rato sin cazarle, va ella a buscarle: ha tenido tiempo de sobra
## de llegar andando (nadie la ve ni al irse ni al llegar), y sale de debajo de una cama, del techo, de espaldas en un pasillo o de lo oscuro.
var libre_en_prueba := false      # la partida de prueba que anda como una persona: ella hace lo mismo que en el juego
var _t_cita := 45.0
var _busco := false          # el aviso es porque viene a buscarle, no porque le haya visto
func _cita_tick(delta: float, esc: bool) -> bool:
	if OS.get_environment("GW_VER_CITA") != "" and Engine.get_process_frames() % 300 == 0:
		print("CITA %.0f · proxima %.0f · preso %s · fase %d · esc %s · nog %s · pant %s · D %s %d" % [_t_cita, t_proxima, partida.preso, partida.relato.fase, esc, partida.relato.no_guarda, _en_pantalla(), juego.damian.planta, juego.damian.estado])
	if partida.preso or partida.prueba and forzado == "" and not libre_en_prueba:
		return false
	var re: GwRelato = partida.relato
	if re.fase >= GwRelato.F.INES_S or re.fase == GwRelato.F.HUYE or re.no_guarda:
		return false
	_t_cita -= delta * mente.prisa()
	# dejarse ver puede en cualquier momento; ir a por él, solo cuando ha pasado el descanso
	if _t_cita > 0.0 or t_proxima > 0.0 and not (forzado in VISTAS or forzado == "" and (avistadas < 1 or _toca_ver)):
		return false
	var pl: AetherPlayerFP = juego.player
	var lv: String = juego.damian._planta_de(pl.global_position.y + 0.1)
	if esc or not lv in ["-1", "0", "1", "2"] or String(juego._donde(pl.global_position)).begins_with("Fuera") or re.gesto.abierto or _en_pantalla():
		_t_cita = 3.0
		return false
	if juego.damian.visible and (juego.damian.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.REVISA] or juego.damian.planta == lv and juego.damian.global_position.distance_to(pl.global_position) < 11.0):
		_t_cita = 6.0
		return false
	# los dos sustos grandes no van pegados: si él acaba de perseguirle, ella espera; y al revés, él se queda en lo suyo
	if juego.damian.t_reloj - juego.damian._ult_caza < 75.0:
		_t_cita = 20.0
		return false
	# antes de cazarte, se la ve: cruza al fondo, está parada a tu espalda o saca la cara por una puerta. Las dos primeras veces, solo eso;
	# después, una vez se la ve y a la siguiente viene
	var ritmo := (0.62 if re.fase >= GwRelato.F.DESPENSA else (0.85 if re.fase >= GwRelato.F.INES else 1.0)) / float(partida.d()["madre"])
	ritmo *= 1.0 - 0.16 * re.rutina.enfado          # le quitaste la comida: te busca antes
	if forzado in VISTAS or forzado == "" and (avistadas < 1 or _toca_ver):
		if _avistar():
			if avistadas == 0:
				trato._libre = 16.0      # la primera vez, verla y nada más
			avistadas += 1
			_toca_ver = false
			_no_se_pudo = 0
			_t_cita = _rng.randf_range(85.0, 130.0) * ritmo
			t_proxima = maxf(t_proxima, 16.0)
			return true
		_no_se_pudo += 1
		if _no_se_pudo < 12 or avistadas < 1:
			_t_cita = 2.0
			return false
	_toca_ver = true
	_no_se_pudo = 0
	juego.damian._da_tregua(0.45)
	_t_cita = _rng.randf_range(110.0, 170.0) * ritmo
	_busco = true
	_poner(C.AVISO)
	if juego.ambiente:
		juego.ambiente.callar(9.0)
	if juego.evan:
		juego.evan.asustar(0.6)
	partida.vibrar(200, 0.5)
	partida.consejo("madre", "La casa se ha callado y la linterna amarillea. Es ella. Busca una sala con luz, una llama o un escondite. El flash también la echa. Que no te toque.")
	return true

# ---------------------------------------------------------------- se la ve (y nada más)
const VISTAS := ["cruza", "fondo", "marco", "puerta"]
var gestos: GwMadreGestos
var avistadas := 0
var _toca_ver := true
var _no_se_pudo := 0
var _ult_vista := ""
func _avistar() -> bool:
	var l: Array = VISTAS.duplicate()
	if forzado != "":
		l = [forzado]
	else:
		# la primera, de lejos: cruza el fondo del pasillo sin mirarte
		if avistadas > 0:
			l.shuffle()
			l.erase(_ult_vista)
			l.append(_ult_vista)
	for q: String in l:
		var ok := false
		match q:
			"cruza": ok = _cruza()
			"fondo": ok = _fondo()
			"marco": ok = _asoma()
			"puerta": ok = gestos.tras_la_puerta()
		if ok:
			forzado = ""
			_ult_vista = q
			if partida.prueba:
				print("GW madre: se la ve (%s) a %.1f m" % [q, global_position.distance_to(juego.player.global_position)])
			return true
	return false

## ¿Se ve algo de alguien de pie en p desde donde está Evan, mire adonde mire?
func _a_tiro(p: Vector3) -> bool:
	var ojo: Vector3 = juego.player.camera.global_position
	return _libre(ojo, p + Vector3(0, 1.55, 0)) or _libre(ojo, p + Vector3(0, 1.3, 0)) or _libre(ojo, p + Vector3(0, 0.8, 0))

## Cruza por delante, al fondo, de un sitio que no se ve a otro que tampoco. No te mira.
func _cruza() -> bool:
	var pl: AetherPlayerFP = juego.player
	var cm: GwCamino = juego.damian.camino
	_planta = juego.damian._planta_de(pl.global_position.y + 0.1)
	if cm == null or not cm.hay:
		return false
	var f := -pl.camera.global_basis.z
	f.y = 0.0
	f = f.normalized()
	for i in 40:
		var d := f.rotated(Vector3.UP, _rng.randf_range(-0.45, 0.45))
		if not _pisa(pl.global_position + d * _rng.randf_range(5.0, 13.0)):
			continue
		var m := _ok
		if not _a_tiro(m) or _fuera_de_casa(m):
			continue
		var l := d.cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var a := Vector3.INF
		var b := Vector3.INF
		for q in [1.4, 2.2, 3.0, 4.0, 5.0]:
			if a == Vector3.INF and _pisa(m - l * q) and not _a_tiro(_ok):
				a = _ok
			if b == Vector3.INF and _pisa(m + l * q) and not _a_tiro(_ok):
				b = _ok
		if a == Vector3.INF or b == Vector3.INF or _fuera_de_casa(a) or _fuera_de_casa(b):
			continue
		var ru := cm.ruta(_planta, a, b)
		if ru.size() < 2 or ru[0].distance_to(Vector2(a.x, a.z)) > 0.6 or ru[ru.size() - 1].distance_to(Vector2(b.x, b.z)) > 0.6:
			continue
		var largo := 0.0
		for k in range(1, ru.size()):
			largo += ru[k].distance_to(ru[k - 1])
		if largo > a.distance_to(b) * 1.3 + 0.6:
			continue
		_corta_retro()
		_endereza()
		global_position = a
		rotation.y = atan2(b.x - a.x, b.z - a.z)
		_ci = {"lv": _planta, "p": b, "m": b + l, "que": "quieta", "t": 1.2, "paso": 1.05}
		_t_act = -1.0
		_t_ci = 0.0
		_camino = PackedVector2Array()
		_t_cam = 0.0
		model.haz("anda", 0.0)
		ZarekSonido.en(self, "crujido", a + Vector3(0, 0.1, 0), -2.0, 18.0, 0.8)
		return true
	return false

## A tu espalda, lejos y a la vista: cruje una tabla y, si te das la vuelta, está ahí. Se queda mirándote y se la traga lo oscuro.
var _como := 0
func _fondo() -> bool:
	var pl: AetherPlayerFP = juego.player
	_planta = juego.damian._planta_de(pl.global_position.y + 0.1)
	var f := pl.camera.global_basis.z
	f.y = 0.0
	f = f.normalized()
	var mejor := Vector3.INF
	var md := 0.0
	var van := 0
	for i in 90:
		var p := pl.global_position + f.rotated(Vector3.UP, _rng.randf_range(-1.35, 1.35)) * _rng.randf_range(4.4, 12.0)
		if not _pisa(p):
			_no("suelo")
			continue
		if not _libre(pl.camera.global_position, _ok + Vector3(0, 1.45, 0)):
			_no("tapado")
			continue
		if pl.camera.is_position_in_frustum(_ok + Vector3(0, 1.2, 0)):
			_no("a la vista")
			continue
		if _fuera_de_casa(_ok) or not _llega(_ok):
			_no("no se llega")
			continue
		var d := _ok.distance_to(pl.global_position)
		if d > md:
			md = d
			mejor = _ok
		van += 1
		if van >= 6:
			break
	if mejor == Vector3.INF:
		return false
	global_position = mejor
	var v := pl.global_position - mejor
	_como = avistadas % 3
	rotation.y = atan2(v.x, v.z) + (PI if _como == 1 else 0.0)
	_sale_a_escena()
	_cual = "fondo"
	model.haz(["quieta2", "gira_cabeza", "quieta"][_como], 0.0)
	anim.seek([3.2, 2.2, 0.0][_como], true)
	anim.speed_scale = 0.0
	model.gesto("seria", 60)
	return true

func _fondo_tick(sala: String, v: Vector3) -> void:
	if _hito == 0:
		if _en_pantalla() and (-juego.player.camera.global_basis.z).angle_to(v) < 0.55:
			_hito = 1
			t = 0.0
			anim.speed_scale = 1.0
			if juego.ambiente:
				juego.ambiente.callar(6.0)
			if juego.evan:
				juego.evan.asustar(1.2)
			partida.vibrar(220, 0.9)
			ZarekSonido.en(self, "gw_tension", global_position + Vector3(0, 1.5, 0), 0.0, 26.0, 0.8)
		elif t > 2.2 and t_mirada < 1.0:
			t_mirada = 1.0
			ZarekSonido.en(self, "crujido", global_position + Vector3(0, 0.1, 0), 6.0, 24.0, 0.75)
		elif t > 7.0 and t_mirada < 2.0:
			t_mirada = 2.0
			ZarekSonido.en(self, "aliento", global_position + Vector3(0, 1.5, 0), 4.0, 20.0, 0.7)
		elif t > 17.0 or v.length() > 16.0:
			# no la ha visto: ella sigue su camino
			activa = false
			anim.speed_scale = 1.0
			model.haz("quieta", 0.4)
			_ci = {}
		return
	if _hito == 1 and t > 1.7:
		_hito = 2
		model.gesto(["sonrisa", "sonrisa", "tic"][_como], [20.0, 1.6, 14.0][_como])
	if trato.activa() and _hito >= 1 and (avistadas >= 2 and t > 2.2 or v.length() < 3.6 or t > 0.4 and Vector2(juego.player.velocity.x, juego.player.velocity.z).length() > 3.6):
		activa = false          # ya no es solo verla: ahora es contigo
		anim.speed_scale = 1.0
		trato.entra()
		return
	if t > [3.4, 3.8, 3.2][_como] or v.length() < 3.2:
		if _como == 1:
			activa = false          # estaba de espaldas: sigue andando hacia lo oscuro
			_ci = {}
			_sig_dom()
			return
		_irse(sala)

## Encerrada todavía: su puerta tiene cadena y solo se abre un palmo; y desde fuera se la ve en su ventana, con una vela detrás.
const PUERTA_M := "1:-4:5.5"
const VENTANAS_M := [[Vector2(-14.2, 7.2), Vector2(-1, 0.05)], [Vector2(-11.4, 10.15), Vector2(0.1, 1)], [Vector2(-6.83, 8.4), Vector2(0, 1)], [Vector2(-12.4, 3.83), Vector2(-1, 0)]]
var _mo := {}                # lo que está haciendo: {que, h, t}
var _vela_v: OmniLight3D
var _t_rend := 0.0
func _encerrada_tick(delta: float, esc: bool) -> bool:
	if partida.prueba and forzado == "" and not libre_en_prueba or partida.preso:
		return false
	var re: GwRelato = partida.relato
	var pl: AetherPlayerFP = juego.player
	var pj := pl.global_position
	if _mo.is_empty():
		_t_rend -= delta
		if re.fase >= GwRelato.F.MESA and re.fase <= GwRelato.F.CAJA and int(_cuenta.get("rendija", 0)) < 4 and _t_rend <= 0.0 and not esc and absf(pj.y - 4.4) < 0.5 and pj.x > -3.9 and pj.x < 3.0 and absf(pj.z - 5.5) < 6.5:
			var d: Dictionary = juego.puertas.por_id(PUERTA_M)
			if not d.is_empty() and not d["abierta"]:
				_mo = {"que": "rendija", "h": 0, "t": 0.0, "d": d}
		elif re.fase >= GwRelato.F.BOSQUE and re.fase <= GwRelato.F.POZO and int(_cuenta.get("ventana", 0)) < 2 and pj.y < 1.5 and String(juego._donde(pj)).begins_with("Fuera"):
			for v in VENTANAS_M:
				var q := Vector3(v[0].x, 4.4, v[0].y)
				var n := Vector3(v[1].x, 0, v[1].y).normalized()
				var w := pj - q
				w.y = 0.0
				if w.length() > 7.0 and w.length() < 34.0 and w.normalized().dot(n) > 0.45 and _libre(q + n * 1.4 + Vector3(0, 1.4, 0), pl.camera.global_position):
					_mo = {"que": "ventana", "h": 0, "t": 0.0, "p": q, "n": n}
					break
		if _mo.is_empty():
			return false
	_mo["t"] += delta
	return _rendija_tick(delta, pj) if _mo["que"] == "rendija" else _ventana_tick(delta, pj)

func _fin_mo(hecho: bool) -> void:
	if _mo.get("que", "") == "rendija":
		_t_rend = 70.0 if hecho else 25.0
	if hecho:
		_cuenta[_mo["que"]] = int(_cuenta.get(_mo["que"], 0)) + 1
	if _vela_v:
		_vela_v.queue_free()
		_vela_v = null
	for v in _mo.get("visillos", []):
		if is_instance_valid(v):
			(v as Node3D).visible = true
	_mo = {}
	_ci = {}
	_t_act = -1.0

func _mirando(p: Vector3, cos_min: float) -> bool:
	var c: Camera3D = juego.player.camera
	return c.current and (-c.global_basis.z).dot((p - c.global_position).normalized()) > cos_min

func _rendija_tick(delta: float, pj: Vector3) -> bool:
	var d: Dictionary = _mo["d"]
	var c: Vector3 = juego.puertas.centro(d)
	# con la puerta cerrada, a un lado (la hoja abre hacia dentro); luego, un paso hasta el hueco
	var sitio := Vector3(-4.42, 4.4, 4.76)
	var hueco := Vector3(-4.48, 4.4, 5.14)
	match int(_mo["h"]):
		0:      # va hasta la puerta (se oyen sus pasos dentro)
			if _d2(sitio) < 0.35:
				_mo["h"] = 1
				_mo["t"] = 0.0
				model.haz("quieta", 0.3)
				model.gesto("seria", 4)
				return true
			_andar(sitio, 1.4, delta)
			model.anda_a(1.4)
			if _mo["t"] > 14.0:
				_fin_mo(false)
		1:      # detrás de la puerta, hasta que él pase cerca mirando hacia ella
			global_position = global_position.lerp(sitio, minf(1.0, delta * 5.0))
			rotation.y = inercia.giro(rotation.y, atan2(1.0, 0.12), 5.0, delta)
			var cerca_ := pj.distance_to(Vector3(-4, pj.y, 5.5))
			if _mo["t"] > 60.0 or absf(pj.y - 4.4) > 1.5 or d["abierta"]:
				_fin_mo(false)
			elif cerca_ < 4.6 and cerca_ > 1.3 and _mirando(c + Vector3(0, 0.3, 0), 0.8):
				_mo["h"] = 2
				_mo["t"] = 0.0
				if juego.ambiente:
					juego.ambiente.callar(6.0)
				ZarekSonido.en(self, "cadenas", c, -6.0, 14.0, 1.2)
				ZarekSonido.en(self, "puerta_crujido", c, -2.0, 16.0, 0.7)
		2:      # se abre un palmo, lo que da la cadena
			var k := smoothstep(0.0, 1.1, float(_mo["t"]))
			# al echarse encima, la cadena cede unos dedos más: si no, el cuerpo se metía en el marco
			var kz := smoothstep(0.0, 0.12, float(_mo["t"]) - float(_mo["zarpa"])) if _mo.has("zarpa") else 0.0
			juego.puertas._poner(d, lerpf(0.85, 1.2, kz) * k * _dentro_ang(d))
			global_position = sitio.lerp(hueco, smoothstep(0.8, 1.35, float(_mo["t"]))).lerp(Vector3(-4.55, 4.4, 5.33), kz)
			_mo["pc"] = global_position
			var v := pj - global_position
			rotation.y = inercia.giro(rotation.y, atan2(v.x, v.z), 3.0, delta)
			if _mo["t"] > 1.3 and not _mo.has("ya"):
				_mo["ya"] = true
				model.gesto("sonrisa", 1.4)
				ZarekSonido.en(self, "aliento", global_position + Vector3(0, 1.5, 0), 2.0, 12.0, 0.7)
				juego.evan.asustar(1.2)
				partida.vibrar(250, 0.8)
			# a mano: saca el brazo entero por el hueco
			var ld := Vector2(pj.x - global_position.x, pj.z - global_position.z).length()
			if _mo["t"] > 1.35 and ld < 1.75 and not _mo.has("zarpa"):
				_mo["zarpa"] = float(_mo["t"])
				model.haz("ataca", 0.06)
				anim.seek(0.1, true)
				model.gesto("grito", 22)
				ZarekSonido.en(self, "grito", global_position + Vector3(0, 1.5, 0), 3.0, 26.0, 1.05)
				ZarekSonido.en(self, "cadenas", c, 4.0, 24.0, 1.3)
			if _mo.has("zarpa") and not _mo.has("dio") and _mo["t"] - float(_mo["zarpa"]) > 0.3:
				_mo["dio"] = true
				if ld < 1.85:
					partida.danar(12.0, "madre")
					partida.marca.sube(0.12, 0.6)
					var em := (pj - global_position).normalized()
					juego.player.velocity += Vector3(em.x, 0, em.z) * 4.5
					juego.aviso("¡Me ha agarrado! Tiene las manos heladas.")
				else:
					partida.vibrar(200, 0.8)
			if _mo["t"] > (5.2 if int(_cuenta.get("rendija", 0)) == 0 else 7.5) and not _mo.has("zarpa") or _mo.has("zarpa") and _mo["t"] - float(_mo["zarpa"]) > 1.0:
				_mo["h"] = 3
				_mo["t"] = 0.0
				ZarekSonido.en(self, "portazo", c, 6.0, 40.0, 1.1)
				juego.evan.asustar(1.0)
				partida.vibrar(200, 1.0)
		3:
			global_position = (_mo.get("pc", hueco) as Vector3).lerp(sitio, smoothstep(0.0, 0.1, float(_mo["t"])))
			juego.puertas._poner(d, (1.2 if _mo.has("zarpa") else 0.85) * (1.0 - smoothstep(0.03, 0.2, float(_mo["t"]))) * _dentro_ang(d))
			if _mo["t"] > 0.3:
				juego.puertas._poner(d, 0.0)
				if int(_cuenta.get("rendija", 0)) == 0 and not _mo.has("zarpa"):
					juego.aviso("Hay alguien ahí dentro. Una mujer. No la dejan salir.")
				_fin_mo(true)
	return true

## El signo del giro que mete la hoja en su cuarto.
func _dentro_ang(d: Dictionary) -> float:
	var h: Dictionary = d["nodos"][0]
	return 1.0 if (Basis(Vector3.UP, 0.5) * (h["dir"] as Vector3)).x < (h["dir"] as Vector3).x else -1.0

func _ventana_tick(delta: float, pj: Vector3) -> bool:
	var q: Vector3 = _mo["p"]
	var n: Vector3 = _mo["n"]
	if int(_mo["h"]) == 0:
		if _d2(q) < 0.4 or _mo["t"] > 9.0:
			_mo["h"] = 1
			_mo["t"] = 0.0
			global_position = q
			model.haz("quieta", 0.4)
			model.gesto("seria", 4)
			_vela_v = OmniLight3D.new()
			_vela_v.light_color = Color(1.0, 0.62, 0.3)
			_vela_v.omni_range = 5.0
			_vela_v.light_energy = 0.0
			_vela_v.top_level = true
			add_child(_vela_v)
			_vela_v.global_position = q - n * 1.35 + Vector3(0, 2.45, 0)      # detrás de ella, arriba: desde abajo se ve su silueta contra el techo encendido
			_mo["visillos"] = []
			if juego.vida:
				for c in juego.vida._cortinas:
					var cp: Vector3 = c["pos"]
					if Vector2(cp.x - q.x, cp.z - q.z).length() < 1.25 and absf(cp.y - 6.0) < 2.2:
						(c["piv"] as Node3D).visible = false
						_mo["visillos"].append(c["piv"])
			return true
		_andar(q, 1.5, delta)
		model.anda_a(1.5)
		return true
	rotation.y = inercia.giro(rotation.y, atan2(pj.x - global_position.x, pj.z - global_position.z), 2.0, delta)
	var fin_: bool = _mo.has("visto") and _mo["t"] - float(_mo["visto"]) > 4.2
	_vela_v.light_energy = move_toward(_vela_v.light_energy, 0.0 if fin_ else 38.0 + sin(_mo["t"] * 11.0) * 5.0, delta * (260.0 if fin_ else 26.0))
	global_position = global_position.lerp(q + n * 0.27, minf(1.0, delta * 1.5))      # pegada al cristal
	if not _mo.has("visto") and _mo["t"] > 1.5 and _mirando(q + Vector3(0, 1.4, 0), 0.93) and _libre(q + n * 1.4 + Vector3(0, 1.4, 0), juego.player.camera.global_position):
		_mo["visto"] = _mo["t"]
		if juego.ambiente:
			juego.ambiente.callar(5.0)
		juego.evan.asustar(0.8)
		partida.vibrar(150, 0.5)
		if int(_cuenta.get("ventana", 0)) == 0:
			juego.aviso("Hay alguien en esa ventana. Me está mirando.")
	if fin_ and _vela_v.light_energy <= 0.01 or _mo["t"] > 45.0 or pj.y < -1.0 or not String(juego._donde(pj)).begins_with("Fuera"):
		_fin_mo(_mo.has("visto"))
	return true

## ¿Se da cuenta de que Evan está ahí? A oscuras ve de lejos; en una sala con luz o junto a una llama, no quiere verlo.
func _la_noto(delta: float, esc: bool) -> bool:
	var pl: AetherPlayerFP = juego.player
	_nota = maxf(0.0, _nota - delta * 0.5)
	if t_proxima > 0.0 or esc or partida.a_salvo_de_ella() or partida.preso:
		return false
	if juego.damian and juego.damian.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.REVISA]:
		return false
	var v := pl.camera.global_position - (global_position + Vector3(0, 1.5, 0))
	if absf(pl.global_position.y - global_position.y) > 1.5:
		return false
	var l := v.length()
	v.y = 0.0
	var frente := global_basis.z.dot(v.normalized())
	var alcance: float = (float([6.5, 8.0, 9.5, 10.5][partida.dif]) if frente > 0.35 else 2.4) * (0.55 if pl.crouching else 1.0) * (1.25 if juego.flash.visible else 1.0)
	if l > alcance or not _libre(global_position + Vector3(0, 1.5, 0), pl.camera.global_position):
		return false
	_nota += delta * (1.0 + maxf(0.0, 1.0 - l / 4.0) * 2.0)
	return _nota > float([2.2, 1.6, 1.0, 0.7][partida.dif])
var _sala_ella := ""
var _t_sala_ella := 0.0

func construir(datos: Dictionary, j: Node) -> void:
	juego = j
	_rng.randomize()
	for m in datos.get("marcas", []):
		if String(m.get("k", "")) != "zona" or not m.has("a"):
			continue
		var lv := String(m["lv"])
		var y := float(datos.get("niveles", {}).get(lv, {}).get("y", 0.0))
		var a: Array = m["a"]
		zonas.append({"lv": lv, "c": Vector3(float(a[0]), y, float(a[1])), "r": float(m.get("r", 2.6))})
	model = GwMadreModelo.new()
	model.name = "modelo"
	add_child(model)
	anim = model.anim
	model.haz("quieta", 0.0)
	model.gesto("seria", 60)
	mata = GwMadreMata.new()
	mata.name = "mata"
	add_child(mata)
	_crea_palidez()
	gestos = GwMadreGestos.new(self)
	mente = GwMadreMente.new()
	mente.name = "mente"
	add_child(mente)
	mente.construir(self, j)
	trato = GwMadreTrato.new()
	trato.name = "trato"
	add_child(trato)
	trato.construir(self, j)
	visible = false
	_humo_crear()
	# para fotos: GW_MADRE_EN="x,y,z,giro[,animación,segundo,gesto]"
	var en := OS.get_environment("GW_MADRE_EN")
	if en != "":
		var v := en.split(",")
		global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
		rotation.y = float(v[3])
		visible = true
		if v.size() > 4:
			posa(v[4], float(v[5]) if v.size() > 5 else 0.5, v[6] if v.size() > 6 else "seria")
		set_meta("foto", true)

## Quieta en un instante de una animación (fotos).
func posa(n: String, s: float, gesto := "seria") -> void:
	model.haz(n, 0.0)
	anim.seek(s, true)
	anim.speed_scale = 0.0
	model.gesto(gesto, 60)

func _zona_de(p: Vector3) -> Dictionary:
	for z in zonas:
		var c: Vector3 = z["c"]
		if absf(p.y - c.y) < 2.0 and Vector2(p.x - c.x, p.z - c.z).length() < float(z["r"]) + 3.5:
			return z
	return {}

# ================================================================================================== momentos especiales
const ENTRE := 240.0
const TOPE := {"espalda": 2, "cama": 2, "asoma": 3, "techo": 99, "cabeza": 1}
var _reloj := 0.0
var _ult := ""
var _ult_t := -180.0
var _cuenta := {}
var forzado := ""          # pruebas: el siguiente, este

func _puede(n: String) -> bool:
	if forzado != "":
		return forzado == n
	if partida and partida.prueba and not libre_en_prueba:
		return false
	return _reloj - _ult_t >= ENTRE and _ult != n and int(_cuenta.get(n, 0)) < int(TOPE[n])

func _apunta(n: String) -> void:
	forzado = ""
	_ult = n
	_ult_t = _reloj
	_cuenta[n] = int(_cuenta.get(n, 0)) + 1
	if partida and partida.prueba:
		print("GW madre: %s" % n)

func estado() -> Dictionary:
	return {"mente": mente.estado(), "trato": trato.estado(), "cuenta": _cuenta.duplicate(), "ult": _ult, "mata": mata.vistas.duplicate(), "apar": apariciones, "cazas": cazas, "nanas": nanas, "vistas": avistadas}

func aplicar(s: Dictionary) -> void:
	_cuenta = (s.get("cuenta", {}) as Dictionary).duplicate()
	_ult = String(s.get("ult", ""))
	_ult_t = _reloj - ENTRE + 90.0
	for k in mata.vistas:
		mata.vistas[k] = int((s.get("mata", {}) as Dictionary).get(k, 0))
	apariciones = int(s.get("apar", 0))
	cazas = int(s.get("cazas", 0))
	nanas = int(s.get("nanas", 0))
	avistadas = int(s.get("vistas", 0))
	mente.aplicar(s.get("mente", {}))
	trato.aplicar(s.get("trato", {}))

# ================================================================================================== irse hacia atrás
var _ret := -1.0
var _ret_de := CERO
var _ret_l := 0.0
var _ret_h := 0
var _ret_fin := Callable()

## Se va sin dejar de mirarte: dos pasos atrás y algo tira de ella a lo oscuro. Si detrás no hay sitio, falla la luz y ya
## no está.
func _retrocede(fin := Callable(), gesto := true) -> void:
	_ret_fin = fin
	_ret_de = global_position
	_ret_l = _sitio_atras()
	if _ret_l < 0.35:
		if vive:
			_ret_acaba()          # sin sitio detrás: se da la vuelta y se va andando
			return
		_apagon()
		return
	_ret = 0.0
	_ret_h = 0
	model.haz("retrocede", 0.2)
	if gesto:
		model.gesto("seria", 6)

func _apagon() -> void:
	_ret = -1.0
	if juego.flash and juego.flash.visible:
		juego.falla_linterna = maxf(juego.falla_linterna, 0.6)
	ZarekSonido.en(self, "aliento", global_position + Vector3(0, 1.5, 0), -4.0, 12.0, 0.8)
	_apaga_n += 1
	var n := _apaga_n
	var tw := create_tween()
	tw.tween_interval(0.12)
	tw.tween_callback(func():
		if n == _apaga_n:
			visible = false
			_ret_acaba())

func _ret_acaba() -> void:
	var f := _ret_fin
	_ret_fin = Callable()
	if f.is_valid():
		f.call()

## Metros libres a su espalda (0-5,5) después de los dos pasos, con suelo a su altura.
func _sitio_atras() -> float:
	var sp := get_world_3d().direct_space_state
	var d := -global_basis.z
	var l := 6.4
	for y in [0.3, 1.0, 1.6]:
		for x in [-0.24, 0.24]:
			var o: Vector3 = global_position + global_basis.x * x + Vector3(0, y, 0)
			var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * l, 1, _fuera()))
			if not r.is_empty():
				l = minf(l, o.distance_to(r["position"]))
	l -= 0.32
	while l > 0.5:
		var bien := true
		for k in [0.4, 0.7, 1.0]:
			var q: Vector3 = global_position + d * l * k
			var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.6, 0), q - Vector3(0, 0.4, 0), 1, _fuera()))
			bien = bien and not r.is_empty() and absf(float(r["position"].y) - global_position.y) < 0.12
		if bien:
			break
		l -= 0.5
	return minf(5.5, l - 0.5762)

func _fuera() -> Array[RID]:
	var a: Array[RID] = []
	if juego.player:
		a.append((juego.player as CollisionObject3D).get_rid())
	return a

func _process(delta: float) -> void:
	_reloj += delta
	if _ret < 0.0:
		if vive and not visible and caza in [C.ESCALERA, C.VIENE]:
			visible = true          # andando por la casa, siempre se la puede ver
		if gestos and vive and visible and anim:
			gestos.tick(delta)
		return
	_ret += delta
	global_position = _ret_de - global_basis.z * GwMadreModelo.retro(_ret, _ret_l)
	if _ret > 1.75 and _ret_h == 0:
		_ret_h = 1
		model.gesto("sonrisa", 6)
	if _ret > 2.0 and _ret_h == 1:
		_ret_h = 2
		model.gesto("grito", 16)
		ZarekSonido.en(self, "gw_arrastre", global_position + Vector3(0, 0.3, 0), 2.0, 22.0, 1.5)
	if _ret >= 2.74:
		_ret = -1.0
		visible = vive
		if vive:
			model.haz("quieta", 0.3)
		_ret_acaba()

var _apaga_n := 0
func _corta_retro() -> void:
	_apaga_n += 1
	_ret = -1.0
	_ret_fin = Callable()

# ================================================================================================== antes de recordar
var _cual := ""
var _t_en_sala := 0.0
var _sala_ant := ""

## Lo llama greywood cada fotograma.
func tick(delta: float, sala: String) -> void:
	_mirada_tick(delta)
	_palidez_tick(delta)
	if has_meta("foto"):
		return
	_t_huele = maxf(0.0, _t_huele - delta)
	_cabeza_tick()
	if suelta:
		_cazar(delta, sala)
		return
	if vive:
		return
	var pl: AetherPlayerFP = juego.player
	if activa:
		_aparicion_tick(delta, sala)
		return
	if _ret >= 0.0:
		return
	_t_en_sala = _t_en_sala + delta if sala == _sala_ant else 0.0
	_sala_ant = sala
	if _t_en_sala > 45.0 and _puede("asoma") and _asoma():
		_t_en_sala = 0.0
		return
	t_espera -= delta
	if t_espera > 0.0:
		return
	var z := _zona_de(pl.global_position)
	if z.is_empty():
		t_espera = _rng.randf_range(8.0, 15.0)
		# fuera de sus zonas, a veces solo su respiración detrás
		if _rng.randf() < 0.25:
			var atras := pl.global_position + pl.camera.global_transform.basis.z * 1.6 + Vector3(0, 1.5, 0)
			ZarekSonido.en(self, "aliento", atras, -10.0, 6.0, 0.85)
		return
	if _aparecer(z, sala):
		t_espera = _rng.randf_range(110.0, 180.0)
	else:
		t_espera = 6.0

# ---------------------------------------------------------------- su palidez
## A oscuras no se le veía la cara, y la cara es lo que dice qué va a hacer. Una luz fría, muy corta, que solo la toca a ella (ni paredes ni manos):
## de lado y desde arriba, para que las cuencas y la boca queden en sombra. Solo mientras hay algo entre los dos.
const CAPA_ELLA := 1 << 14
var _pal: OmniLight3D
var _k_pal := 0.0
func _crea_palidez() -> void:
	_pal = OmniLight3D.new()
	_pal.light_color = Color(0.66, 0.78, 0.92)
	_pal.omni_range = 2.6
	_pal.omni_attenuation = 1.1
	_pal.light_specular = 0.35
	_pal.light_cull_mask = CAPA_ELLA
	_pal.light_energy = 0.0
	_pal.visible = false
	_pal.top_level = true
	add_child(_pal)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.layers |= CAPA_ELLA

func _palidez_tick(delta: float) -> void:
	var meta := 0.0
	var pj: Vector3 = juego.player.camera.global_position
	if visible and model.visible and not final_ and not mansa and partida and not partida.matando:
		if caza in [C.CARA, C.VIENE, C.ATACA, C.HUYE, C.BUSCA, C.ESPALDA, C.TECHO] or activa or not mente.som.is_empty() or _ci.has("paso"):
			meta = 1.0 - smoothstep(9.0, 14.0, global_position.distance_to(pj))
	_k_pal = move_toward(_k_pal, meta, delta * 1.4)
	_pal.visible = _k_pal > 0.01
	if not _pal.visible:
		return
	var q := cara()
	var d := (pj - q)
	d.y = 0.0
	d = d.normalized()
	# con la linterna o una lámpara encima casi no hace falta
	var hay: float = clampf(juego.interior.luz_en(global_position + Vector3(0, 1.6, 0)) / 1.2, 0.0, 1.0) if juego.interior else 0.0
	_pal.global_position = q + d * 0.75 + d.cross(Vector3.UP) * 0.62 + Vector3(0, 0.55, 0)
	_pal.light_energy = _k_pal * lerpf(1.15, 0.2, hay) * (0.45 if juego.flash.visible else 1.0) * (0.92 + 0.08 * sin(_reloj * 7.3))

# ---------------------------------------------------------------- los ojos
## Sostenerle la mirada la provoca. De cerca y de cara, lo de alrededor se oscurece y se la oye (es el aviso: hay que bajar la vista);
## si no, se fija en ti y corre. Bajo la vista se la oye andar. No cuenta escondido, en sus momentos (la rendija, la ventana), ni en el sello.
var ojos := 0.0               # 0-1, para la pantalla
var mira_fijo := 0.0          # 1 mientras se la está mirando a la cara
var _t_fija := 0.0            # segundos que sigue fija en ti
var _t_ojos := 0.0            # descanso
var _aviso_ojos := false
const SOSTIENE := [2.7, 2.1, 1.6, 1.25]

func cara() -> Vector3:
	var sk: Skeleton3D = model.esqueleto
	var b := maxi(sk.find_bone("mixamorig:Head"), sk.find_bone("mixamorig_Head"))
	return sk.global_transform * (sk.get_bone_global_pose(b) * Vector3(0, 0.09, 0.07)) if b >= 0 else global_position + Vector3(0, 1.6, 0)

func _cuenta_mirada() -> bool:
	if not visible or model == null or partida == null or not partida.jugando or partida.preso or partida.matando or final_ or paso_lento:
		return false
	if mansa and not _mo.is_empty() or _t_ojos > 0.0 or not juego.historia.escondido.is_empty() or partida.relato.ocupado() or not juego.player.camera.current and not partida.camara.abierta:
		return false
	if partida.prueba and not has_meta("mirada"):
		return false
	return caza in [C.VAGA, C.AVISO, C.VIENE, C.TECHO] and (caza != C.VAGA or mansa or t_proxima <= 0.0)

func _mirada_tick(delta: float) -> void:
	_t_fija = maxf(0.0, _t_fija - delta)
	_t_ojos = maxf(0.0, _t_ojos - delta)
	mira_fijo = 0.0
	if caza == C.CARA:          # cara a cara: la pantalla se cierra según se enfada
		ojos = lerpf(ojos, 0.75 * trato.ira, minf(1.0, delta * 2.5))
		if not partida.camara.abierta:
			juego.player.base_fov = GwCuerpo.FOV - 9.0 * smoothstep(0.1, 1.0, ojos)
		return
	var sube := -0.7
	if _cuenta_mirada():
		var c := get_viewport().get_camera_3d()
		var q := cara()
		var v := q - c.global_position
		var l := v.length()
		if l < 9.0 and absf(v.y) < 3.0:
			var ang := (-c.global_basis.z).angle_to(v)
			# más cerca, la cara ocupa más: hay que apartar más la vista
			if ang < clampf(atan(0.2 / l) + 0.12, 0.13, 0.34) and (global_basis.z.dot(-v / l) > 0.3 or caza == C.TECHO) and _libre(c.global_position, q):
				mira_fijo = 1.0
				sube = lerpf(1.25, 0.75, l / 9.0) / float(SOSTIENE[partida.dif])
	ojos = clampf(ojos + sube * delta, 0.0, 1.0)
	juego.player.base_fov = GwCuerpo.FOV - 9.0 * smoothstep(0.1, 1.0, ojos) if ojos > 0.001 and not partida.camara.abierta else juego.player.base_fov
	if ojos > 0.0 and ojos < 0.02 and not partida.camara.abierta:
		juego.player.base_fov = GwCuerpo.FOV
	if ojos > 0.22 and not _aviso_ojos:
		_aviso_ojos = true
		model.gesto("ojos_abiertos", 6)
		ZarekSonido.en(self, "gw_tension" if ZarekSonido.hay("gw_tension") else "aliento", cara(), 0.0, 20.0, 0.9)
		partida.vibrar(120, 0.5)
		partida.consejo("ojos", "No la mires a los ojos. Baja la vista y guíate por sus pasos: si le sostienes la mirada, corre hacia ti.")
	elif ojos < 0.05:
		_aviso_ojos = false
	if ojos >= 1.0:
		ojos = 0.35
		_se_fija()

func _se_fija() -> void:
	_t_ojos = 9.0
	if juego.evan:
		juego.evan.asustar(1.4)
	partida.vibrar(300, 1.0)
	model.gesto("grito", 14)
	ZarekSonido.en(self, "madre_gime", global_position + Vector3(0, 1.5, 0), 6.0, 32.0, 1.3)
	# encerrada en su cuarto no puede ir: de eso se encarga la campanilla (abel.gd)
	if mansa or juego.damian and juego.damian.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]:
		return
	_t_fija = [3.0, 4.0, 5.5, 7.0][partida.dif]
	if caza == C.TECHO:
		return
	if caza != C.VIENE:
		cazas += 1
		_poner(C.VIENE)
	_corre = true
	_t_corre = 0.0
	_t_arranca = -1.0

func _aparicion_tick(delta: float, sala: String) -> void:
	t += delta
	var pl: AetherPlayerFP = juego.player
	var cam := pl.camera
	var v := (global_position + Vector3(0, 1.4, 0)) - cam.global_position
	var de_frente := (-cam.global_transform.basis.z).dot(v.normalized()) > 0.93
	if de_frente and juego.flash.visible and _cual != "fondo":
		t_mirada += delta
	var d := pl.global_position - global_position
	match _cual:
		"fondo":
			_fondo_tick(sala, v)
		"mece":
			if t > 7.5 or v.length() < 2.2:
				_irse(sala)
		"cabeza":
			# de espaldas; la cabeza se gira hasta mirarte (a los 4 s) y el cuerpo no
			if t > 3.95 and _hito == 0:
				_hito = 1
				model.gesto("sonrisa", 1.6)
				if juego.evan:
					juego.evan.asustar(0.8)
			if t > 6.4 or v.length() < 1.9:
				_irse(sala)
		"asoma":
			# saca los dedos, luego la cara (a los 3 s) y se mete sola; alumbrada en la cara, antes
			if t < 3.0:
				t_mirada = 0.0
			if t > 5.5 or t_mirada > 1.4 or v.length() < 1.8:
				_irse(sala)
		"quieta2":
			# la cara al techo, y de golpe te mira
			if t > 1.75 and _hito == 0:
				_hito = 1
				model.gesto("sonrisa", 30)
				ZarekSonido.en(self, "aliento", global_position + Vector3(0, 1.5, 0), 0.0, 14.0, 1.2)
			if t > 1.6 and (t_mirada > 1.9 or t > 5.5) or v.length() < 2.2:
				_irse(sala)
		_:
			if t_mirada > 0.7 or t > 4.5 or v.length() < 2.2:
				_irse(sala)
			else:
				rotation.y = inercia.giro(rotation.y, atan2(d.x, d.z), 3.0, delta)

## Busca un sitio a 4-9 m delante de Evan (en la dirección en que mira, con algo de lado), con suelo y sin muro en
## medio, y la pone ahí mirándole.
func _aparecer(z: Dictionary, sala: String) -> bool:
	var pl: AetherPlayerFP = juego.player
	var cam := pl.camera
	var sp := get_world_3d().direct_space_state
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	for intento in 14:
		var ang := _rng.randf_range(-0.5, 0.5)
		var dist := _rng.randf_range(4.0, 9.0) if intento < 10 else _rng.randf_range(2.8, 4.5)
		var dir := f.rotated(Vector3.UP, ang)
		var p := pl.global_position + dir * dist
		if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, p + Vector3(0, 1.4, 0), 1)).is_empty():
			continue
		if not _pisa(p):
			continue
		p = _ok
		global_position = p
		var d := pl.global_position - global_position
		rotation.y = atan2(d.x, d.z)
		_sale_a_escena()
		apariciones += 1
		_cual = "quieta"
		if _oye:
			_cual = "mece"
		elif sala == "Habitación de los padres" and int(_cuenta.get("cabeza", 0)) == 0 and (forzado == "cabeza" or not (partida and partida.prueba)):
			_cual = "cabeza"
			_apunta("cabeza")
			rotation.y += PI
		elif apariciones >= 3 and apariciones % 2 == 1:
			_cual = "quieta2"
		model.haz({"cabeza": "gira_cabeza"}.get(_cual, _cual), 0.0)
		anim.seek(3.2 if _cual == "quieta2" else 0.0, true)
		model.gesto({"neutra": 1.0, "boca_abierta": 0.9, "ojos_abiertos": 0.6} if _cual == "quieta2" else ("pena" if _cual == "mece" else "seria"), 60)
		ZarekSonido.en(self, "madre_gime", global_position + Vector3(0, 1.5, 0), -4.0, 16.0, 0.85)
		if juego.get("evan") != null:
			juego.evan.asustar(1.0)
		if juego.interior and sala != "":
			juego.interior.parpadear(sala, 4.0)
		return true
	return false

func _sale_a_escena() -> void:
	_corta_retro()
	_endereza()
	visible = true
	activa = true
	t = 0.0
	t_mirada = 0.0
	_hito = 0

func _endereza() -> void:
	model.transform = Transform3D.IDENTITY
	model.apoyo.patas = false

func _irse(sala: String) -> void:
	activa = false
	if juego.interior and sala != "":
		juego.interior.parpadear(sala, 0.6)
	if _cual == "asoma" and t > 5.5:
		visible = vive
		_ci = {}
		_tras_asomarse()
		return
	if _cual == "asoma":
		_tras_asomarse()
		# se mete otra vez detrás del marco
		var cabe := 0.62
		var bola := PhysicsShapeQueryParameters3D.new()
		bola.shape = SphereShape3D.new()
		bola.shape.radius = 0.1
		bola.collision_mask = 1
		bola.exclude = _fuera()
		bola.motion = -global_basis.x.normalized() * 0.8
		for y in [0.35, 0.9, 1.4]:
			bola.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, y, 0) - global_basis.z.normalized() * 0.12)
			cabe = minf(cabe, 0.8 * get_world_3d().direct_space_state.cast_motion(bola)[0] - 0.30)
		var tw := create_tween()
		tw.tween_property(self, "global_position", global_position - global_basis.x * maxf(0.26, cabe), 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(func(): visible = vive)
		ZarekSonido.en(self, "gw_sabana", global_position + Vector3(0, 1.0, 0), -4.0, 12.0, 1.2)
		return
	if _cual == "cabeza":
		_apagon()
		return
	ZarekSonido.en(self, "susto" if t_mirada > 0.7 else "aliento", global_position + Vector3(0, 1.5, 0), -8.0, 12.0)
	_retrocede()

## Ha metido la cara otra vez detrás de la puerta. La primera vez se queda en eso; después, viene.
func _tras_asomarse() -> void:
	if trato.activa() and avistadas >= 2:
		_toca_ver = false
		t_proxima = 0.0
		_t_cita = 3.5

## Se asoma por el marco de una puerta abierta: el cuerpo detrás de la pared, la cara y los dedos fuera. La pared tiene que
## quedar a su derecha (la animación está hecha así) y la bisagra, al otro lado.
func _asoma() -> bool:
	if juego.puertas == null:
		return false
	var pl: AetherPlayerFP = juego.player
	var cam := pl.camera
	var sp := get_world_3d().direct_space_state
	for d in juego.puertas.puertas:
		if not d["abierta"] or String(d["k"]) in ["secreta", "principal"] or d.get("exterior", false) or (d["nodos"] as Array).size() != 1:
			continue
		var c: Vector3 = juego.puertas.centro(d)
		var lejos := Vector2(c.x - pl.global_position.x, c.z - pl.global_position.z).length()
		if absf(c.y - 1.1 - pl.global_position.y) > 0.5 or lejos < 2.2 or lejos > 9.0 or not cam.is_position_in_frustum(c):
			continue
		var n := Vector3(float(d["n"][0]), 0, float(d["n"][1]))
		var f := n if (pl.global_position - c).dot(n) > 0.0 else -n          # hacia dónde mira ella
		if absf((pl.global_position - c).normalized().dot(n)) < 0.45:
			continue
		var x := Vector3.UP.cross(f).normalized()
		var borde := c - Vector3(0, 1.1, 0) - x * (float(d["w"]) * 0.5)
		var h: Dictionary = d["nodos"][0]
		var piv := (h["piv"] as Node3D).global_position
		if Vector2(piv.x - borde.x, piv.z - borde.z).length() < 0.25:
			continue      # la bisagra está en su lado: la hoja la taparía
		var p := borde - x * 0.10 - f * (float(d.get("muro", 0.14)) * 0.5 + 0.12)
		var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p - Vector3(0, 0.5, 0), 1))
		if r.is_empty() or absf(float(r["position"].y) - pl.global_position.y) > 0.3:
			continue
		p.y = float(r["position"].y)
		var libre := true
		for y in [0.4, 1.0, 1.5]:
			for q in [-f * 0.45, -x * 0.35, x * 0.3]:
				libre = libre and sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, y, 0), p + Vector3(0, y, 0) + q, 1)).is_empty()
		# un mueble arrimado a esa pared (los rayos que empiezan dentro no lo ven)
		if libre:
			var bola := PhysicsShapeQueryParameters3D.new()
			bola.shape = SphereShape3D.new()
			bola.shape.radius = 0.09
			bola.collision_mask = 1
			bola.exclude = _fuera()
			for y in [0.35, 0.8, 1.25]:
				for q in [-f * 0.12, -f * 0.32, -f * 0.2 - x * 0.22]:
					bola.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, y, 0) + q)
					libre = libre and sp.intersect_shape(bola, 1).is_empty()
		# que la hoja no la tape: se tiene que ver el sitio donde saca la cara
		if not libre or not _libre(cam.global_position, p + x * 0.18 + f * 0.05 + Vector3(0, 1.5, 0)) or not _libre(cam.global_position, borde + x * 0.3 + Vector3(0, 1.3, 0)):
			continue
		if vive:
			_cuenta["asoma"] = int(_cuenta.get("asoma", 0)) + 1
		else:
			_apunta("asoma")
		_sale_a_escena()
		_cual = "asoma"
		global_position = p
		rotation.y = atan2(f.x, f.z)
		model.haz("asoma", 0.0)
		model.gesto("sonrisa", 60)
		ZarekSonido.en(self, "crujido", c, -4.0, 14.0, 0.8)
		return true
	return false

# ================================================================================================== suelta
func soltar(t: float) -> void:
	suelta = true
	activa = false
	_poner(C.FUERA)
	t_proxima = t

func calmar(t: float) -> void:
	if not suelta:
		return
	_poner(C.FUERA)
	t_proxima = t

func final_empieza() -> void:
	suelta = true
	final_ = true
	rabia = 0
	_poner(C.FUERA)
	t_proxima = 3.0

func final_acaba() -> void:
	final_ = false
	rabia = 0
	calmar(50.0)

## La nana: aparece lejos del piano, de pie, meciendo a un niño que no está. No ataca. Al rato se va, y tarda en volver.
var nanas := 0
func escuchar(_p: Vector3) -> void:
	nanas += 1
	calmar([150.0, 95.0, 55.0, 25.0][mini(nanas - 1, 3)])
	t_espera = 60.0
	var pl: AetherPlayerFP = juego.player
	await get_tree().create_timer(3.4).timeout
	if caza != C.FUERA or partida and partida.preso:
		return
	var era := suelta
	suelta = false
	_oye = true
	pl.camera.force_update_transform()
	if not _aparecer({}, ""):
		suelta = era
		_oye = false
		return
	partida.consejo("nana_madre", "Está ahí. Mece a alguien que no está. No escucha ella: escucha lo que lleva dentro. Le han cantado eso durante trescientos años.")
	await get_tree().create_timer(7.0).timeout
	if activa:
		_irse("")
	_oye = false
	await get_tree().create_timer(3.0).timeout
	activa = false
	suelta = suelta or era

func atacar_ya() -> void:
	if caza == C.FUERA:
		t_proxima = 0.0

## Clavada sobre el sello por la luz: grita, no puede salir del círculo. Hay que prenderle fuego antes de que se suelte.
func clavar(t: float) -> void:
	_poner(C.QUIETA)
	clavada = t * (1.3 if partida.relato.preguntas and partida.relato.preguntas.sabe("parar") else 1.0)
	visible = true
	model.haz("clavada", 0.12)
	model.gesto("grito", 16)
	_humo.emitting = true

func soltarse() -> void:
	clavada = 0.0
	_poner(C.FUERA)
	t_proxima = 1.5

## Arde sobre el sello (climax.gd).
func arder() -> void:
	model.haz("arde", 0.25)
	model.gesto("grito", 10)

## Azmoreth sale de ella: el cuerpo se arquea, tiembla y queda vacío; cae y, por primera vez, tiene la cara en calma.
## hacia = adónde va lo que sale (INF: hacia arriba, se deshace).
func vaciarse(hacia := Vector3.INF) -> void:
	model.haz("vacia", 0.3)
	model.gesto("grito", 5)
	_humo.emitting = false
	_sale_azmoreth(hacia)
	await get_tree().create_timer(3.25, false).timeout
	model.gesto("seria", 3)
	await get_tree().create_timer(1.38, false).timeout
	if anim.current_animation != "vacia":
		return
	model.haz("cae", 0.2)
	model.gesto("pena", 0.8)

## De rodillas (acaba «cae»): se pone de pie despacio y se queda en calma. Es la única vez en todo el juego.
func levantarse() -> void:
	anim.play("cae", 0.2, -0.62, true)
	await get_tree().create_timer(4.0, false).timeout
	if caza == C.QUIETA:
		anim.speed_scale = 1.0
		model.haz("calma", 0.7)
		model.gesto({"neutra": 1.0, "pena": 0.35}, 0.6)

func _sale_azmoreth(hacia: Vector3) -> void:
	var h: CPUParticles3D = _humo.duplicate()
	add_child(h)
	h.position = Vector3(0, 1.35, 0.05)
	h.emission_box_extents = Vector3(0.1, 0.12, 0.08)
	h.amount = 90
	h.lifetime = 1.6
	h.gravity = Vector3(0, 1.2, 0)
	var d := Vector3.UP
	if hacia != Vector3.INF:
		d = (hacia - global_position - Vector3(0, 1.35, 0)).normalized()
		h.gravity = Vector3.ZERO
	h.direction = global_basis.inverse() * d
	h.spread = 14.0
	h.initial_velocity_min = 1.2
	h.initial_velocity_max = 3.4
	h.scale_amount_min = 0.7
	h.scale_amount_max = 2.0
	h.visible = true
	h.emitting = false
	await get_tree().create_timer(0.9, false).timeout
	h.emitting = true
	await get_tree().create_timer(2.35, false).timeout
	h.emitting = false
	await get_tree().create_timer(2.0, false).timeout
	h.queue_free()

func fogonazo(fuego := false) -> void:
	if not suelta:
		if activa:
			t_mirada = 9.0
			t = maxf(t, 1.7)
		return
	# mientras te sigue también la echa
	if caza == C.VAGA and not mansa and mente.activa() and _en_pantalla() and global_position.distance_to(juego.player.global_position) < 11.0:
		mente._corta()
		mente._t_som = 200.0
		caza = C.VIENE
	if caza in [C.VIENE, C.ATACA, C.ESPALDA, C.CAMA, C.TECHO, C.ESCALERA, C.BUSCA, C.CARA]:
		ZarekSonido.en(self, "grito", global_position + Vector3(0, 1.5, 0), 2.0, 30.0, 0.9)
		_modo = "fuego" if fuego else "flash"
		mente.quema(fuego)
		_poner(C.HUYE)

## Lo cerca que está de Evan (0-1), para los avisos: la linterna, las llamas, la foto.
func cerca() -> float:
	if not suelta:
		return 0.7 if activa or _ret >= 0.0 else 0.0
	match caza:
		C.AVISO:
			return clampf(_t_total / 3.0, 0.0, 1.0) * 0.6
		C.ESPALDA, C.CAMA:
			return 0.6
		C.CARA:
			return 0.45 + 0.4 * trato.ira
		C.VIENE, C.ATACA, C.TECHO, C.ESCALERA, C.BUSCA:
			return clampf(1.15 - global_position.distance_to(juego.player.global_position) / 14.0, 0.45, 1.0)
		C.HUYE, C.SE_VA:
			return 0.4 if visible else 0.0
	return 0.0

func _poner(e: C) -> void:
	if vive and e == C.FUERA:
		e = C.VAGA          # no se borra: se va andando a lo suyo
	if e == C.VAGA and caza in [C.VIENE, C.ATACA, C.HUYE, C.BUSCA, C.TECHO, C.ESPALDA, C.ESCALERA, C.SE_VA] and trato and not _es.get("vaga", false):
		trato._libre = maxf(trato._libre, [50.0, 38.0, 26.0, 16.0][partida.dif] if partida else 0.0)      # después de cazarte, un respiro
	caza = e
	activa = false
	t_caza = 0.0
	_hito = 0
	_corta_retro()
	match e:
		C.FUERA:
			visible = false
			_humo.emitting = false
			_endereza()
			clavada = 0.0
		C.VAGA:
			visible = true
			_endereza()
			_humo.emitting = false
			clavada = 0.0
			_corre = false
			_ci = {}
			_t_act = -1.0
			_t_ci = 0.0
			_nota = 0.0
			_camino = PackedVector2Array()
			_t_cam = 0.0
		C.CARA:
			visible = true
			_endereza()
			_humo.emitting = true
			_corre = false
			_t_arranca = -1.0
			_camino = PackedVector2Array()
			_t_cam = 0.0
		C.VIENE:
			mente.empieza_caza()
			trato.empieza_caza()
			visible = true
			_endereza()
			_humo.emitting = true
			_t_borde = 0.0
			_sin_ver = 0.0
			_corre = false
			_t_arranca = -1.0
			_camino = PackedVector2Array()
			_t_cam = 0.0
		C.ATACA:
			_dado = false
			_endereza()
			model.haz("ataca", 0.1)
			anim.seek(0.16 if _corre else 0.0, true)
			model.gesto("grito", 14)
			ZarekSonido.en(self, "madre_gime", global_position + Vector3(0, 1.5, 0), 4.0, 20.0, 1.3)
		C.HUYE:
			var suelo := _suelo(global_position)
			_endereza()
			global_position.y = suelo
			visible = true
			var d: Vector3 = juego.player.global_position - global_position
			if _modo != "falla":
				rotation.y = atan2(d.x, d.z)
			match _modo:
				"flash", "suelto":
					model.haz("golpe", 0.05)
					model.gesto("dolor", 20)
				"fuego":
					model.haz("se_tapa", 0.08)
					model.gesto("dolor", 20)
		C.QUIETA:
			_endereza()

func _suelo(p: Vector3) -> float:
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.9, 0), p - Vector3(0, 3.6, 0), 1, _fuera()))
	return p.y if r.is_empty() else float(r["position"].y)

func _cazar(delta: float, sala: String) -> void:
	var pl: AetherPlayerFP = juego.player
	if (juego.historia and juego.historia.panel.visible) or (partida and (partida.preso or partida.inventos and partida.inventos.viendo)):
		return
	t_caza += delta
	_t_total = _t_total + delta if caza != C.FUERA else 0.0
	var dif: float = float(partida.d()["madre"]) if partida else 1.0
	# cada atadura que sigue entera la hace más fuerte
	var enteras: int = 2
	var pj := pl.global_position
	var esc: bool = not juego.historia.escondido.is_empty()
	match caza:
		C.QUIETA:
			if clavada > 0.0:
				clavada -= delta
				var c := CENTRO_SELLO
				global_position = global_position.lerp(Vector3(c.x, global_position.y, c.z), minf(1.0, delta * 2.0))
				if clavada <= 0.0:
					partida.relato.se_suelta()
		C.VAGA:
			_vaga_tick(delta, esc)
		C.CARA:
			trato.tick(delta, esc)
		C.FUERA:
			t_proxima -= delta
			if t_proxima > 0.0:
				return
			# nunca los dos a la vez encima
			if not final_ and juego.damian and juego.damian.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.REVISA]:
				t_proxima = 12.0
				return
			if not final_ and (sala.begins_with("Fuera") or esc):
				t_proxima = 6.0
				return
			# con la luz dada no sale: espera a que cruces a lo oscuro
			if not final_ and partida and partida.a_salvo_de_ella():
				t_proxima = 2.5
				return
			_poner(C.AVISO)
			if juego.ambiente and not final_:
				juego.ambiente.callar(9.0)
			if juego.evan:
				juego.evan.asustar(0.6)
			if partida:
				partida.vibrar(200, 0.5)
				partida.consejo("madre", "La casa se ha callado y la linterna amarillea. Es ella. Busca una sala con luz, una llama o un escondite. El flash también la echa. Que no te toque.")
		C.AVISO when vive and not _busco:
			var va := pj - global_position
			rotation.y = inercia.giro(rotation.y, atan2(va.x, va.z), 4.0, delta)
			if t_caza > 1.7:
				cazas += 1
				ZarekSonido.en(self, "madre_gime", global_position + Vector3(0, 1.5, 0), 0.0, 26.0, 0.7)
				_poner(C.VIENE)
		C.AVISO:
			if t_caza > (1.4 if final_ else 4.6):
				if _salir():
					_busco = false
					cazas += 1
					ZarekSonido.en(self, "madre_gime", global_position + Vector3(0, 1.5, 0), 0.0, 26.0, 0.7)
				else:
					t_caza = maxf(0.6, t_caza - 1.0)
					if vive and _t_total > 14.0:      # no hay por dónde: otra vez será
						_busco = false
						_planta = juego.damian._planta_de(global_position.y + 0.1)
						_poner(C.VAGA)
		C.VIENE:
			_viene(delta, sala, dif, enteras, esc)
		C.ATACA:
			var v := pj - global_position
			v.y = 0.0
			if t_caza < 0.4:
				rotation.y = inercia.giro(rotation.y, atan2(v.x, v.z), 8.0, delta)
				if v.length() > 1.0:
					global_position += v.normalized() * delta * 1.6
			elif not _dado:
				_dado = true
				if v.length() < 1.75 and absf(pj.y - global_position.y) < 1.2 and not esc and partida and not partida.llama_cerca(pj, 1.6):
					partida.la_toca()
					return
			elif t_caza > 1.15:
				if trato.otra_vez(esc):
					return
				_modo = "falla"
				_poner(C.HUYE)
		C.HUYE:
			_huye_tick(dif, enteras)
		C.SE_VA:
			pass      # lo lleva _process; al acabar, _ret_fin
		C.ESPALDA:
			_espalda_tick(delta, esc)
		C.CAMA:
			_cama_tick()
		C.TECHO:
			_techo_tick(delta, esc)
		C.ESCALERA:
			_escalera_tick(delta, esc)
		C.BUSCA:
			_busca_tick(delta, esc)
	if caza == C.VAGA and _t_act < 0.0 and _ret < 0.0 and mente.som.is_empty():
		_t_paso -= delta
		if _t_paso <= 0.0:
			_t_paso = 1.25
			ZarekSonido.en(self, "paso_descalzo" if ZarekSonido.hay("paso_descalzo") else "paso_madera", global_position, -12.0, 15.0, 0.7)
	if caza in [C.VIENE, C.TECHO, C.ESCALERA]:
		_t_paso -= delta
		if _t_paso <= 0.0:
			var a_gatas := anim.current_animation in GwMadreModelo.PATAS
			_t_paso = 1.5 if a_gatas or _corre else 3.4
			ZarekSonido.en(self, "gw_rascar" if a_gatas else "aliento", model.global_position + Vector3(0, 0.0 if a_gatas else 1.5, 0), -2.0, 22.0, _rng.randf_range(0.6, 0.8))

func _descanso(dif: float, enteras: int) -> float:
	return _rng.randf_range(80.0, 130.0) * (1.15 - 0.09 * enteras) / dif

# ---------------------------------------------------------------- de pie, hacia ti
func _viene(delta: float, sala: String, dif: float, enteras: int, esc: bool) -> void:
	var pl: AetherPlayerFP = juego.player
	var pj := pl.global_position
	var v := pj - global_position
	var dy := absf(v.y)
	v.y = 0.0
	var lejos := v.length()
	var ve := not esc and dy < 2.2 and _libre(global_position + Vector3(0, 1.4, 0), pl.camera.global_position)
	_sin_ver = 0.0 if ve else _sin_ver + delta
	if not final_:
		if esc and _sin_ver < 5.0 and dy < 1.0 and _va_a_buscar():
			return
		var lv: String = juego.damian._planta_de(pj.y + 0.1) if juego.damian else _planta
		if not esc and lv != _planta and _sin_ver < 5.0 and _por_escalera(lv):
			return
		if _sin_ver > (4.0 if esc else 9.0) or t_caza > 45.0 or sala.begins_with("Fuera"):
			_se_va(dif, enteras)
			return
	# la luz y el fuego: se queda en el borde
	var llama: bool = partida != null and partida.llama_cerca(pj, 2.2 if final_ else 2.6)
	if llama or not final_ and partida and partida.a_salvo_de_ella():
		_corre = false
		_t_arranca = -1.0
		if lejos < 3.4 or _en_luz(v):
			_t_borde += delta
			# de cara a ti, sin entrar
			rotation.y = inercia.giro(rotation.y, atan2(v.x, v.z), 6.0, delta)
			if lejos < 2.4 and _libre(global_position + Vector3(0, 0.6, 0), global_position - v.normalized() * 0.7 + Vector3(0, 0.6, 0)):
				global_position -= v.normalized() * delta * 1.2
			if llama and not final_ and lejos < 4.0:
				# alarga la mano hacia la llama y la retira
				if anim.current_animation != "alcanza" and fmod(_t_borde, 6.0) < 4.4:
					model.haz("alcanza", 0.3)
					model.gesto("gruñe", 2)
				elif not anim.is_playing():
					model.haz("quieta", 0.35)
			else:
				if anim.current_animation != "borde_luz":
					model.haz("borde_luz", 0.35)
					model.gesto("dolor", 3)
		else:
			_andar(pj, 1.5 * dif, delta)
			model.anda_a(1.5 * dif)
			model.gesto("seria", 2)
		if not final_ and not llama and lejos < 12.0 and trato.apaga_luz(_t_borde, delta):
			_t_borde = 0.0
			_t_arranca = 1.0
			model.gesto("sonrisa", 9)
			return
		if not final_ and not llama and _t_borde > 3.6 and partida.relato.miedo.revienta():
			# ni la luz: la bombilla estalla y entra
			_t_borde = 0.0
			_t_arranca = 0.7
			model.gesto("sonrisa", 8)
			return
		if not final_ and llama and lejos < 3.6 and _t_borde > 3.6 and partida.relato.miedo.sopla():
			_t_borde = 0.0
			_t_arranca = 2.2
			model.haz("quieta", 0.3)
			return
		if not final_ and _t_borde > 11.0:
			_se_va(dif, enteras)
		return
	if not final_ and mente.duda(delta, lejos, ve):
		rotation.y = inercia.giro(rotation.y, atan2(v.x, v.z), 6.0, delta)
		return
	if lejos < LLEGA and ve and dy < 1.2:
		_poner(C.ATACA)
		return
	var pn: GwPanico = partida.panico
	if not final_ and pn and pn.corre() and lejos > 3.5 and _t_arranca < 0.0:
		# la luz se ha ido: corre a oscuras hacia ti
		_andar(pj, 6.2, delta)
		_anda(3.8, delta, 0.05)
		return
	if not final_ and pn and pn.quieta() and lejos > 2.6:
		# y cuando vuelve, está ahí, quieta
		rotation.y = inercia.giro(rotation.y, atan2(v.x, v.z), 14.0, delta)
		model.haz("quieta", 0.05)
		model.gesto("sonrisa", 14)
		return
	var vel := (2.15 + 0.13 * enteras + 0.3 * rabia) * dif
	if not final_:
		vel = _ritmo(delta, vel, lejos, ve, dif)
		if vel <= 0.0:
			rotation.y = inercia.giro(rotation.y, atan2(v.x, v.z), 9.0, delta)
			return
	else:
		if paso_lento:
			vel = 1.35 if lejos > 4.0 else 1.9
		model.gesto("gruñe", 3)
	_andar(pj, vel, delta)
	_anda(vel, delta, 0.22)

## Lejos y a la vista, despacio; a media distancia, de frente y seguido; cerca, o si echas a correr, se para un instante,
## cambia la cara y corre. Lo que no ves lo hace deprisa.
func _ritmo(delta: float, vel: float, lejos: float, ve: bool, dif: float) -> float:
	var pl: AetherPlayerFP = juego.player
	var jv := Vector2(pl.velocity.x, pl.velocity.z).length()
	if _t_fija > 0.0:                # le has sostenido la mirada
		_corre = true
		return (3.35 + (vel / maxf(0.1, dif) - 2.15) * 0.8) * dif
	if _t_arranca >= 0.0:
		_t_arranca -= delta
		if _t_arranca < 0.0:
			_corre = true
			_t_corre = 0.0
			model.gesto("grito", 10)
			ZarekSonido.en(self, "madre_gime", global_position + Vector3(0, 1.5, 0), 5.0, 28.0, 1.25)
		return 0.0
	if _corre:
		_t_corre += delta
		if lejos > 11.0 or _t_corre > 6.0 and lejos > 5.0:
			_corre = false
			model.gesto("seria", 2)
		return (3.35 + (vel / maxf(0.1, dif) - 2.15) * 0.8) * dif
	if ve and (lejos < 4.2 or jv > 3.6 and lejos < 9.0):
		_t_arranca = 0.45
		model.haz("quieta", 0.12)
		model.gesto("tic", 20)
		return 0.0
	if ve and _en_pantalla():
		if lejos > 7.0:
			model.gesto("seria", 2)
			return 0.86 * dif
		model.gesto("sonrisa", 1.2)
		return 1.5 * dif
	return vel
var _t_corre := 0.0

## Anda; si va despacio y tiene una pared a la izquierda, se arrima y lleva los dedos por ella (se la oye rascar).
var _t_rasca := 0.0
var _en_muro := 0.0
var _acerca_v := 0.0
func _anda(v: float, delta: float, mezcla := 0.3) -> void:
	if v < 0.01 and _t_arranca >= 0.0 and String(anim.current_animation) == "convulsion":
		return          # la sacudida es el aviso: que se vea entera
	var muro := 9.0
	if v < 1.25:
		var iz := global_basis.x
		var o := global_position + Vector3(0, 1.28, 0)
		var sp := get_world_3d().direct_space_state
		for k: float in [0.0, 0.45]:
			var a := o + global_basis.z * k
			var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + iz * 1.2, 1, _fuera()))
			muro = maxf(muro if k > 0.0 else 0.0, 9.0 if r.is_empty() or (r["normal"] as Vector3).dot(-iz) < 0.85 else a.distance_to(r["position"]))
	_en_muro = move_toward(_en_muro, 1.0 if muro < 1.15 else 0.0, delta * 3.0)
	_acerca_v = lerpf(_acerca_v, clampf((muro - 0.49) * 1.6, 0.0, 0.3) if muro < 1.15 else 0.0, 1.0 - exp(-delta * 5.0))
	if muro < 1.15 and _acerca_v > 0.005:
		var q := global_position + global_basis.x * _acerca_v * delta
		if juego.damian.camino == null or juego.damian.camino.recto(_planta, Vector2(global_position.x, global_position.z), Vector2(q.x, q.z)):
			global_position = q
	if _en_muro > 0.6 and muro < 0.62:
		model.haz("pared", 0.4, v)
		_t_rasca -= delta
		if _t_rasca <= 0.0:
			_t_rasca = _rng.randf_range(0.5, 0.9)
			ZarekSonido.en(self, "gw_rascar", global_position + global_basis.x * 0.5 + Vector3(0, 1.3, 0), 0.0, 20.0, _rng.randf_range(0.8, 1.05))
	else:
		model.anda_a(v, mezcla)

## La cabeza sigue a Evan aunque el cuerpo no se mueva; y los tics, que nunca son iguales.
func _cabeza_tick() -> void:
	var m: GwMira = model.mira
	var pj: Vector3 = juego.player.camera.global_position
	var si := false
	if activa:
		si = _cual == "fondo" and _como == 2 and _hito >= 1 or _cual == "quieta" and t > 1.0
	elif caza == C.VIENE:
		si = anim.current_animation in ["quieta", "borde_luz", "viene", "pared", "alcanza"]
	elif caza == C.CARA:
		si = trato.fase != "tapa" and not has_meta("voltea")
	elif caza == C.AVISO:
		si = visible and not _busco
	elif caza == C.VAGA and not mente.som.is_empty():
		si = not mente.som.get("andando", false)
	elif caza == C.VAGA and not mansa:
		# pasa de largo… pero la cara se queda contigo
		si = visible and t_proxima > 0.0 and _ci.has("visto") and global_position.distance_to(pj) < 9.0
	if si and _libre(global_position + Vector3(0, 1.5, 0), pj):
		m.mira(pj)
	else:
		m.deja()
	m.tics = 0.0 if final_ or model.apoyo.patas or caza in [C.SE_VA, C.HUYE, C.ATACA, C.CAMA, C.TECHO] or has_meta("voltea") or _ret >= 0.0 else (0.45 if mansa else (0.7 if caza == C.VAGA else 1.0))

## Donde estuvo escondido: si anda cerca, va y lo huele. (historia.salir)
var _t_huele := 0.0
func huele(p: Vector3, hacia: Vector3, dentro := false) -> void:
	if not vive or mansa or caza != C.VAGA or activa or _t_huele > 0.0 or _ci.has("paso") or absf(p.y - global_position.y) > 1.0 or global_position.distance_to(p) > 15.0:
		return
	_t_huele = 200.0
	_ci = {"lv": _planta, "p": p, "m": hacia, "que": "huele", "t": 6.5 if dentro else 5.5, "prisa": not dentro, "dentro": dentro}
	_t_act = -1.0
	_t_ci = 0.0
	t_proxima = maxf(t_proxima, 14.0)
	if dentro:
		partida.consejo("huele_d", "Te seguía y te ha olido. No salgas hasta que se vaya.")
		return
	partida.consejo("huele", "Va adonde estabas escondido. Lo está oliendo. No vuelvas a meterte ahí.")

func _en_pantalla(p := Vector3.INF) -> bool:
	var q := (global_position if p == Vector3.INF else p) + Vector3(0, 1.3, 0)
	var c: Camera3D = juego.player.camera
	return c.is_position_in_frustum(q) and _libre(c.global_position, q)

## ¿Está ya a la puerta de una sala con la lámpara dada? (no entra)
func _en_luz(v: Vector3) -> bool:
	_t_sala_ella -= get_process_delta_time()
	if _t_sala_ella <= 0.0:
		_t_sala_ella = 0.25
		_sala_ella = juego._donde(global_position + v.normalized() * 0.5).get_slice(" · ", 0)
	return juego.interior != null and juego.interior.sala_con_luz(_sala_ella)

func _se_va(dif: float, enteras: int) -> void:
	t_proxima = _descanso(dif, enteras)
	var tras := t_proxima
	if vive or not visible or not _en_pantalla():
		_poner(C.FUERA)
		t_proxima = tras
		ZarekSonido.en(self, "aliento", global_position + Vector3(0, 1.5, 0), -4.0, 14.0, 0.8)
		return
	_poner(C.SE_VA)
	_humo.emitting = false
	_retrocede(func():
		_poner(C.FUERA)
		t_proxima = tras)

func _huye_tick(dif: float, enteras: int) -> void:
	if _hito == 9:
		return
	var fin := true
	match _modo:
		"suelto":
			fin = t_caza > 1.3
		"flash":
			fin = t_caza > (0.8 if final_ else 3.3)
			if t_caza > 1.4 and _hito == 0:
				_hito = 1
				model.haz("se_tapa", 0.15)
			elif t_caza > 2.5 and _hito == 1:
				_hito = 2
				model.haz("tapada", 0.15)
		"fuego":
			fin = t_caza > 1.9
			if t_caza > 1.1 and _hito == 0:
				_hito = 1
				model.haz("tapada", 0.15)
	if fin:
		_hito = 9
		_humo.emitting = false
		var tras: float = maxf(0.8, (_rng.randf_range(2.0, 4.0) - rabia * 0.8) / dif) if final_ else _descanso(dif, enteras)
		_retrocede(func():
			_poner(C.FUERA)
			t_proxima = tras)

# ---------------------------------------------------------------- de espaldas: te la encuentras así
func _espalda_sitio() -> bool:
	var pl: AetherPlayerFP = juego.player
	var f := -pl.camera.global_basis.z
	f.y = 0.0
	f = f.normalized()
	for i in (60 if vive else 14):
		var p := pl.global_position + f.rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7) * (2.4 if vive else 1.0)) * _rng.randf_range(5.0, 11.0 if vive else 9.0)
		# andando por la casa, te la encuentras al doblar una esquina: ahora no se tiene que ver ese sitio
		if not _pisa(p) or _libre(pl.camera.global_position, _ok + Vector3(0, 1.4, 0)) == vive or not _llega(_ok) or vive and _fuera_de_casa(_ok):
			continue
		global_position = _ok
		var d := _ok - pl.global_position
		rotation.y = atan2(d.x, d.z)
		return true
	return false

func _espalda_tick(delta: float, esc: bool) -> void:
	var pl: AetherPlayerFP = juego.player
	var v := pl.global_position - global_position
	v.y = 0.0
	if _hito == 0:
		var c := pl.camera
		var w := global_position + Vector3(0, 1.4, 0) - c.global_position
		if juego.flash.visible and (-c.global_basis.z).dot(w.normalized()) > 0.95 and _en_pantalla():
			t_mirada += delta
		if esc or t_caza > (34.0 if vive else 16.0) or v.length() > (17.0 if vive else 13.0):
			_poner(C.FUERA)
			t_proxima = 25.0
		elif v.length() < 3.6 or t_mirada > 2.2 and v.length() < 6.5:
			_hito = 1
			t_caza = 0.0
			# la espalda, justo hacia Evan
			rotation.y = atan2(-v.x, -v.z)
			model.voltea()
			ZarekSonido.en(self, "gw_sabana", global_position + Vector3(0, 1.3, 0), 4.0, 16.0, 1.5)
	elif _hito == 1 and t_caza > 1.0:
		_hito = 2
		model.gesto("sonrisa", 14)
		if juego.evan:
			juego.evan.asustar(1.0)
	elif t_caza > anim.get_animation("voltea").length - 0.02:
		rotation.y += PI
		model.haz("quieta", 0.0)
		_poner(C.VIENE)
		_t_arranca = 0.15

# ---------------------------------------------------------------- de debajo de una cama
var _camas: Array = []
func _cama_sitio() -> bool:
	if _camas.is_empty() and juego.interior:
		for par in juego.interior.piezas_nodos:
			if String(par[1].get("m", "")).ends_with("old_bed_frame") and is_instance_valid(par[0]):
				_camas.append(par[0])
	var pl: AetherPlayerFP = juego.player
	for n: Node3D in _camas:
		var c := n.global_position
		var lejos := Vector2(c.x - pl.global_position.x, c.z - pl.global_position.z).length()
		if absf(c.y - pl.global_position.y) > 0.6 or lejos < 1.6 or lejos > 7.0:
			continue
		var x := n.global_basis.x.normalized()
		var medio := 0.45 * n.global_basis.x.length()
		for s in [1.0, -1.0]:
			var d: Vector3 = x * s
			if (pl.global_position - c).dot(d) < -0.4:
				continue
			var p: Vector3 = Vector3(c.x, 0, c.z) + d * (medio + 0.02)
			p.y = _suelo(p + d * 0.4 + Vector3(0, c.y, 0))
			var libre := _libre(pl.camera.global_position, p + d * 0.3 + Vector3(0, 0.7, 0))
			for y in [0.25, 0.9]:
				for l in [-0.3, 0.3]:
					var o: Vector3 = p + d * 0.12 + d.cross(Vector3.UP) * l + Vector3(0, y, 0)
					libre = libre and _libre(o, o + d * 1.7)
			if not libre:
				continue
			global_position = p
			rotation.y = atan2(d.x, d.z)
			return true
	return false

func _cama_tick() -> void:
	if t_caza > 2.9 and _hito == 0:
		_hito = 1
		model.gesto("sonrisa", 9)
	if t_caza > 6.36 and _hito == 1:
		_hito = 2
		global_position += global_basis.z * GwMadreModelo.SALE
		_aterriza(1.0)
	elif _hito == 2 and t_caza > 6.36 + 1.6:
		_hito = 3
		model.apoyo.patas = false
		model.apoyo.activo = true
	elif _hito == 3 and t_caza > 6.36 + 2.6:
		_poner(C.VIENE)
		_t_arranca = 0.1

func _aterriza(desde: float) -> void:
	model.haz("aterriza", 0.0 if desde > 0.0 else 0.06)
	anim.seek(desde, true)
	model.apoyo.patas = true

# ---------------------------------------------------------------- por la pared y el techo
const TREPA_V := 0.95
var _tp := {}       # {n: normal de la pared, p: pie de la pared, h: alto del techo, f: hacia dónde va, d}

func _mide_techo(p := Vector3.INF) -> float:
	var o := (global_position if p == Vector3.INF else p) + Vector3(0, 1.2, 0)
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + Vector3(0, 3.4, 0), 1 | GwOido.CAPA))
	_alto_techo = 0.0 if r.is_empty() else float(r["position"].y) - o.y + 1.2
	return _alto_techo

## Las lámparas que cuelgan (sitio de cada una): por el techo no las atraviesa.
var _lamparas: Array = []
func _hay_lampara(a: Vector3, b: Vector3) -> bool:
	if _lamparas.is_empty() and juego.interior:
		for par in juego.interior.piezas_nodos:
			if not is_instance_valid(par[0]):
				continue
			var n: Node3D = par[0]
			var m := String(par[1].get("m", ""))
			if (m.contains("handelier") or m.contains("luz_")):
				_lamparas.append(n.global_position)
		if _lamparas.is_empty():
			_lamparas.append(Vector3(0, -999, 0))
	var v := b - a
	v.y = 0.0
	var dir := v.normalized()
	for l: Vector3 in _lamparas:
		if l.y < a.y + 1.2 or l.y > a.y + _alto_techo + 0.4:
			continue
		var w := Vector3(l.x - a.x, 0, l.z - a.z)
		if (w - dir * clampf(w.dot(dir), 0.0, v.length())).length() < 0.95:
			return true
	return false

## Una pared lisa a 5-10 m, a la vista, con el techo libre desde ella hasta cerca de Evan.
var _por := {}
func _no(k: String) -> void:
	_por[k] = int(_por.get(k, 0)) + 1

func _techo_sitio() -> bool:
	_por = {}
	var pl: AetherPlayerFP = juego.player
	var sp := get_world_3d().direct_space_state
	var ojo := pl.camera.global_position
	for i in 90:
		var d := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
		if i < 45:
			var f := -pl.camera.global_basis.z
			d = Vector3(f.x, 0, f.z).normalized().rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6) + (PI if vive else 0.0))
		var p := pl.global_position + d * _rng.randf_range(4.5, 9.5)
		if not _pisa(p) or not _libre(ojo, _ok + Vector3(0, 1.4, 0)):
			_no("suelo")
			continue
		p = _ok
		if _mide_techo(p) < 2.4 or _alto_techo > 4.0:
			_no("alto")
			continue
		for s in [1.0, -1.0]:
			var hacia: Vector3 = d.cross(Vector3.UP) * s
			var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p + Vector3(0, 1.2, 0) + hacia * 2.4, 1))
			if r.is_empty():
				_no("sin pared")
				continue
			var n: Vector3 = r["normal"]
			if absf(n.y) > 0.05 or n.dot(-hacia) < 0.8:
				_no("de lado")
				continue
			n = Vector3(n.x, 0, n.z).normalized()
			var pie := Vector3(r["position"].x, p.y, r["position"].z)
			# desde qué altura hay pared libre (encima de una cómoda también vale)
			var y0 := -1.0
			for q0 in [0.55, 1.0, 1.4]:
				if q0 < _alto_techo - 0.85 and _pared_lisa(pie, n, q0 - 0.6):
					y0 = q0
					break
			if y0 < 0.0:
				_no("pared ocupada")
				continue
			var ini := pie + n * 0.72
			if vive and _en_pantalla(ini):      # nadie la ve llegar: empieza a trepar a tu espalda
				_no("a la vista")
				continue
			var fin := pl.global_position + (ini - pl.global_position).normalized() * 2.6
			if ini.distance_to(fin) < 1.7 or _hay_lampara(ini, fin) or not _techo_seguido(ini, fin):
				_no("techo" if ini.distance_to(fin) >= 1.7 else "cerca")
				continue
			_tp = {"n": n, "p": pie, "h": _alto_techo, "f": n, "y": p.y, "y0": y0}
			global_position = ini
			return true
	return false

func _pared_lisa(pie: Vector3, n: Vector3, desde: float) -> bool:
	var sp := get_world_3d().direct_space_state
	var l := n.cross(Vector3.UP)
	var y := maxf(0.15, desde)
	while y < _alto_techo - 0.15:
		for k in [-0.6, 0.0, 0.6]:
			var o: Vector3 = pie + n * 0.6 + l * k + Vector3(0, y, 0)
			var q := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o - n * 0.9, 1))
			if q.is_empty() or absf(o.distance_to(q["position"]) - 0.6) > 0.06:
				return false
		var c: Vector3 = pie + n * 0.28 + Vector3(0, y, 0)
		if not _libre(c - l * 0.65, c + l * 0.65) or not _libre(c + l * 0.65, c - l * 0.65):
			return false
		y += 0.35
	return true

func _techo_seguido(a: Vector3, b: Vector3) -> bool:
	var h := _alto_techo
	for y in [h - 0.25, h - 0.6]:
		for l in [-0.3, 0.3]:
			var o: Vector3 = (b - a).normalized().cross(Vector3.UP) * l + Vector3(0, y, 0)
			if not _libre(a + o, b + o):
				return false
	for k in 5:
		var q := a.lerp(b, k / 4.0)
		var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 1.4, 0), q + Vector3(0, 3.8, 0), 1 | GwOido.CAPA))
		if r.is_empty() or absf(float(r["position"].y) - a.y - h) > 0.05:
			return false
	return true

static func _b_pared(n: Vector3) -> Basis:
	return Basis(n.cross(Vector3.UP), n, Vector3.UP)

static func _b_techo(f: Vector3) -> Basis:
	return Basis(Vector3.DOWN.cross(f), Vector3.DOWN, f)

func _techo_tick(delta: float, esc: bool) -> void:
	var pj: Vector3 = juego.player.global_position
	var n: Vector3 = _tp["n"]
	var pie: Vector3 = _tp["p"]
	var h: float = _tp["h"]
	var arriba := h - 0.735
	var y0: float = _tp["y0"]
	var t1 := (arriba - y0) / TREPA_V
	match _hito:
		0:
			model.global_transform = Transform3D(_b_pared(n), pie + Vector3(0, minf(arriba, y0 + TREPA_V * t_caza), 0))
			global_position = Vector3(global_position.x, pie.y, global_position.z)
			if t_caza >= t1:
				_hito = 1
				t_caza = 0.0
				model.haz("techo", 0.5, 0.9)
		1:
			var k := smoothstep(0.0, 1.0, t_caza)
			var a := k * PI / 2
			var b := Basis(_b_pared(n).get_rotation_quaternion().slerp(_b_techo(n).get_rotation_quaternion(), k))
			_pon_modelo(b, pie + n * 0.72 * (1.0 - cos(a)) + Vector3(0, arriba + 0.735 * sin(a), 0))
			if t_caza >= 1.0:
				_hito = 2
				t_caza = 0.0
		2:
			var p := model.global_position
			var v := Vector3(pj.x - p.x, 0, pj.z - p.z)
			var f: Vector3 = _tp["f"]
			var gira := f.signed_angle_to(v.normalized(), Vector3.UP)
			f = Basis(Vector3.UP, clampf(gira, -delta * 2.6, delta * 2.6)) * f
			_tp["f"] = f
			var q := p + f * delta * 1.05 * clampf(cos(gira), 0.2, 1.0)
			_pon_modelo(_b_techo(f), q)
			var aqui := Vector3(q.x, pie.y, q.z)
			var sigue := _techo_seguido(aqui, aqui + f * 0.6) and not _hay_lampara(aqui, aqui + f * 0.5)
			if v.length() < 2.7 or not sigue or t_caza > 9.0 or esc:
				_hito = 3
				t_caza = 0.0
				model.haz("techo_quieta", 0.35)
				model.gesto("gruñe", 2)
		3:
			if t_caza > 1.9 or _d2(pj) < 1.2 and t_caza > 0.6:
				_hito = 4
				t_caza = 0.0
				model.haz("techo", 0.1)
				anim.speed_scale = 0.0
				model.gesto("grito", 8)
				_tp["x"] = model.global_position
		4:
			var k := clampf(t_caza / 0.42, 0.0, 1.0)
			var x: Vector3 = _tp["x"]
			var f: Vector3 = _tp["f"]
			model.global_transform = Transform3D(_b_techo(f).rotated(f, PI * smoothstep(0.0, 0.8, k)), Vector3(x.x, pie.y + h * (1.0 - k * k), x.z))
			if k >= 1.0:
				_hito = 5
				t_caza = 0.0
				global_position = Vector3(x.x, pie.y, x.z)
				rotation.y = atan2(f.x, f.z)
				model.transform = Transform3D.IDENTITY
				_aterriza(0.0)
				ZarekSonido.en(self, "impacto_tela", global_position + Vector3(0, 0.4, 0), 6.0, 24.0, 0.6)
				partida.vibrar(160, 0.9)
				juego.player.shake(1.2)
		5:
			if t_caza > 1.4:
				model.apoyo.patas = false
			var v := pj - global_position
			if t_caza > 1.9:
				rotation.y = inercia.giro(rotation.y, atan2(v.x, v.z), 2.0, delta)
			if t_caza > 3.2:
				_poner(C.VIENE)
				_t_arranca = 0.1

func _pon_modelo(b: Basis, p: Vector3) -> void:
	global_position = Vector3(p.x, float(_tp["y"]), p.z)
	model.global_transform = Transform3D(b, p)

func _d2(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()

# ---------------------------------------------------------------- escaleras: sube de pie, baja a gatas y de cabeza
var _lineas := {}
var _es := {}        # {k, s, dir, ini: ya está en ella}

## Una escalera medida cada 2 cm: los nudos (centro de cada peldaño; en los rellanos, sus dos puntas).
func _linea(k: int) -> Dictionary:
	if _lineas.has(k):
		return _lineas[k]
	var dm: GwDamian = juego.damian
	var l := float(dm.tramo(k)["l"])
	var sp := get_world_3d().direct_space_state
	var trozos: Array = []        # [s0, s1, y]
	var s := 0.0
	while s <= l:
		var q := dm.punto(k, s)
		var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.5, 0), q - Vector3(0, 0.5, 0), 1, _fuera()))
		var y := q.y if r.is_empty() else float(r["position"].y)
		if trozos.is_empty() or absf(y - float(trozos[-1][2])) > 0.03:
			trozos.append([s, s, y])
		trozos[-1][1] = s
		s += 0.02
	var nudos: Array = []
	for t in trozos:
		var a := float(t[1]) - float(t[0])
		if a < 0.1:
			continue
		if a > 0.5:
			nudos.append([float(t[0]) + 0.14, float(t[2])])
			nudos.append([float(t[1]) - 0.14, float(t[2])])
		else:
			nudos.append([(float(t[0]) + float(t[1])) * 0.5, float(t[2])])
	_lineas[k] = {"n": nudos, "l": l}
	return _lineas[k]

## Altura en ese punto, si va por peldaños y cuántos peldaños lleva: [y, en_peldaños, índice con decimales].
func _en_linea(k: int, s: float) -> Array:
	var n: Array = _linea(k)["n"]
	if s <= float(n[0][0]):
		return [n[0][1], false, 0.0]
	for i in range(1, n.size()):
		if s <= float(n[i][0]):
			var u := (s - float(n[i - 1][0])) / maxf(0.001, float(n[i][0]) - float(n[i - 1][0]))
			return [lerpf(n[i - 1][1], n[i][1], u), absf(float(n[i][1]) - float(n[i - 1][1])) > 0.04, i - 1 + u]
	return [n[-1][1], false, float(n.size() - 1)]

func _por_escalera(lv: String) -> bool:
	if juego.damian == null:
		return false
	var k: int = juego.damian.sig_escalera(_planta, lv)
	if k < 0:
		return false
	var sube: bool = String(GwDamian.ESCALERAS[k]["a"]) == _planta
	var l := float(_linea(k)["l"])
	if _d2(juego.damian.punto(k, 0.0 if sube else l)) > 14.0:
		return false
	_poner(C.ESCALERA)
	_es = {"k": k, "s": 0.0 if sube else l, "dir": 1.0 if sube else -1.0, "en": false}
	_camino = PackedVector2Array()
	_t_cam = 0.0
	return true

func _escalera_tick(delta: float, esc: bool) -> void:
	var pl: AetherPlayerFP = juego.player
	var pj := pl.global_position
	var k: int = _es["k"]
	var l := float(_linea(k)["l"])
	var s := float(_es["s"])
	var dir := float(_es["dir"])
	var vaga: bool = _es.get("vaga", false)
	if t_caza > (60.0 if vaga else 22.0) or not vaga and juego._donde(pj).begins_with("Fuera"):
		_se_va(float(partida.d()["madre"]), 2)
		return
	if vaga and not mansa and (trato.empieza(delta, esc) if not _es["en"] else trato.en_escalera(delta, esc)):
		if caza == C.CARA:
			return
		# en mitad de la escalera: se da la vuelta y va hacia donde está él
		vaga = false
		_es["vaga"] = false
		t_caza = 0.0
		dir = -1.0 if String(GwDamian.ESCALERAS[k]["a"]) == juego.damian._planta_de(pj.y + 0.1) else 1.0
		_es["dir"] = dir
	if not _es["en"]:
		var ini: Vector3 = juego.damian.punto(k, s)
		var vi := 2.6 if not vaga else (1.5 if _ci.get("prisa", false) else 0.8)
		_andar(ini, vi, delta)
		model.anda_a(vi)
		if _d2(ini) < 0.4:
			_es["en"] = true
			_es["de"] = global_position
			_es["t"] = 0.0
		elif t_caza > (45.0 if vaga else 8.0):
			_se_va(float(partida.d()["madre"]), 2)
		return
	if not esc and not mansa and _d2(pj) < LLEGA and absf(pj.y - global_position.y) < 1.2 and _libre(global_position + Vector3(0, 0.9, 0), pl.camera.global_position):
		if partida.llama_cerca(pj, 2.2):
			_modo = "falla"
			_poner(C.HUYE)
		else:
			_planta = juego.damian._planta_de(global_position.y + 0.2)
			_poner(C.ATACA)
		return
	var e := _en_linea(k, s)
	var bajando := dir < 0.0
	# por los peldaños abajo, a tirones; por el rellano, a gatas también
	var v := 1.0 if not bajando else 1.45 * (1.0 if fmod(t_caza, 1.5) < 1.15 else 0.15)
	s = clampf(s + dir * v * delta, 0.0, l)
	_es["s"] = s
	_es["t"] = float(_es["t"]) + delta
	e = _en_linea(k, s)
	var p: Vector3 = juego.damian.punto(k, s)
	p.y = float(e[0])
	var q: Vector3 = juego.damian.punto(k, clampf(s + dir * 0.35, 0.0, l))
	var w := Vector3(q.x - p.x, 0, q.z - p.z)
	if w.length() > 0.05:
		rotation.y = inercia.giro(rotation.y, atan2(w.x, w.z), 6.0, delta)
	global_position = (_es["de"] as Vector3).lerp(p, minf(1.0, float(_es["t"]) * 3.0))
	_abre_puertas()
	if bajando:
		if e[1]:
			model.baja(-float(e[2]) * GwMadreModelo.BAJA_HU, GwMadreModelo.BAJA_HU, 0.25)
		else:
			model.haz("techo", 0.25, maxf(0.05, v))
		model.gesto("sonrisa", 3)
	elif e[1]:
		model.haz("sube", 0.25, v * 1.16)
		model.gesto("gruñe", 2)
	else:
		model.haz("viene", 0.25, v)
	if s <= 0.0 or s >= l:
		_planta = String(GwDamian.ESCALERAS[k]["a"] if s <= 0.0 else GwDamian.ESCALERAS[k]["b"])
		var tv := _t_total
		if vaga:
			var ci := _ci
			_poner(C.VAGA)
			_ci = ci
			model.haz("quieta", 0.4)
			return
		_poner(C.VIENE)
		if bajando:
			_t_arranca = 0.35      # se levanta y…
			model.haz("quieta", 0.4)
		t_caza = minf(tv, 25.0)

# ---------------------------------------------------------------- escondido: va a mirar
var _bu := {}
func _va_a_buscar() -> bool:
	var e: Dictionary = juego.historia.escondido
	var sal: Vector3 = e["salida"]
	if _d2(sal) > 12.0:
		return false
	var pos: Vector3 = e["pos"]
	var f := Vector3(sal.x - pos.x, 0, sal.z - pos.z)
	f = f.normalized() if f.length() > 0.1 else global_basis.z
	_bu = {"f": f, "p": Vector3(sal.x, global_position.y, sal.z), "cerca": String(e["tipo"]) in ["armario", "cortina"], "mas": mente.de_mas(e)}
	if _bu["cerca"]:
		var ojo: Vector3 = juego.player.camera.global_position
		# la puerta del armario: desde fuera hacia dentro
		var o := Vector3(pos.x, ojo.y, pos.z) + f * 1.3
		var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, Vector3(pos.x, ojo.y, pos.z), 1, _fuera()))
		var borde: Vector3 = r["position"] if not r.is_empty() and o.distance_to(r["position"]) > 0.55 else Vector3(ojo.x, ojo.y, ojo.z) + f * 0.16
		var p := Vector3(borde.x, global_position.y, borde.z) + f * 0.48
		# con el techo bajo (el armario de debajo de la escalera), un paso más atrás
		for i in 6:
			if _cabe_de_pie(p):
				break
			p += f * 0.1
		_bu["p"] = p
	_poner(C.BUSCA)
	_camino = PackedVector2Array()
	_t_cam = 0.0
	return true

func _busca_tick(delta: float, esc: bool) -> void:
	if not esc:
		# has salido delante de ella
		_poner(C.VIENE)
		_t_arranca = 0.25
		return
	var p: Vector3 = _bu["p"]
	var f: Vector3 = _bu["f"]
	match _hito:
		0:
			_andar(p, 1.35, delta)
			model.anda_a(1.35)
			model.gesto("seria", 2)
			if _d2(p) < 0.4:
				_hito = 1
				t_caza = 0.0
				_bu["de"] = global_position
				if _bu["cerca"]:
					model.haz("busca", 0.35)
				else:
					model.haz("huele", 0.4)
			elif t_caza > float(_bu.get("tope", 9.0)):
				_poner(C.FUERA)
				t_proxima = _descanso(float(partida.d()["madre"]), 2)
		1, 2:
			var k := smoothstep(0.0, 0.5, t_caza)
			global_position = (_bu["de"] as Vector3).lerp(Vector3(p.x, global_position.y, p.z), k)
			rotation.y = inercia.giro(rotation.y, atan2(-f.x, -f.z), 7.0, delta)
			if t_caza > 2.9 and _hito == 1:
				_hito = 2
				model.gesto({"ojos_abiertos": 0.6, "neutra": 0.3}, 3)
				ZarekSonido.en(self, "aliento", global_position + Vector3(0, 1.5, 0) - f * 0.3, 2.0, 8.0, 0.7)
				partida.vibrar(80, 0.5)
			if t_caza > (6.6 if _bu["cerca"] else 5.2) + float(_bu["mas"]):
				if partida.marca.nivel() == 2 and not final_:
					# lo que lleva dentro le delata: abre y le saca
					partida.consejo("marca2", "La marca le delata: escondido también le encuentra. Quémala.")
					ZarekSonido.en(self, "portazo", p + Vector3(0, 1.2, 0), 4.0, 24.0, 1.2)
					juego.historia.salir()
					_poner(C.VIENE)
					_t_arranca = 0.9
					model.gesto("sonrisa", 10)
					return
				_se_va(float(partida.d()["madre"]), 2)

func _cabe_de_pie(p: Vector3) -> bool:
	return _libre(p + Vector3(0, 0.9, 0), p + Vector3(0, 1.85, 0)) and GwMadreApoyo.separa(get_world_3d().direct_space_state, p, 0.16, [1.55]) == CERO

# ================================================================================================== por dónde sale
var _ok := CERO
## ¿Se puede poner de pie en p? (deja en _ok el sitio, a ras de suelo)
func _pisa(p: Vector3) -> bool:
	var sp := get_world_3d().direct_space_state
	var y: float = juego.player.global_position.y
	var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 1.0, p.z), Vector3(p.x, y - 0.8, p.z), 1))
	if r.is_empty() or absf(float(r["position"].y) - y) > 0.3:
		return false
	_ok = r["position"]
	return not _ocupado(_ok) and GwMadreApoyo.separa(sp, _ok, 0.34) == CERO

## ¿Hay algo sólido donde iría el cuerpo? (los rayos que empiezan dentro de un mueble no lo ven)
var _capsula: CapsuleShape3D
func _ocupado(p: Vector3) -> bool:
	if _capsula == null:
		_capsula = CapsuleShape3D.new()
		_capsula.radius = 0.24
		_capsula.height = 1.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _capsula
	q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.95, 0))
	q.collision_mask = 1
	q.exclude = _fuera()
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## ¿Se llega andando desde p hasta Evan?
func _llega(p: Vector3) -> bool:
	var cam: GwCamino = juego.damian.camino if juego.damian else null
	if cam == null or not cam.hay:
		return true
	var pj: Vector3 = juego.player.global_position
	var ru := cam.ruta(_planta, p, pj)
	if ru.size() < 2 or ru[0].distance_to(Vector2(p.x, p.z)) > 0.8 or ru[ru.size() - 1].distance_to(Vector2(pj.x, pj.z)) > 1.2:
		return false
	var largo := 0.0
	for i in range(1, ru.size()):
		largo += ru[i].distance_to(ru[i - 1])
	return largo < 26.0

## Elige cómo sale y la pone. Normal: en un sitio con suelo a 7-13 m, donde no la estés mirando, y por donde se llegue
## andando; en el sello, al otro lado.
func _salir() -> bool:
	var pj: Vector3 = juego.player.global_position
	_planta = juego.damian._planta_de(pj.y) if juego.damian else "0"
	if final_:
		var c := CENTRO_SELLO
		var d := Vector3(c.x - pj.x, 0, c.z - pj.z)
		d = d.normalized() if d.length() > 0.5 else Vector3.FORWARD
		for giro in [0.0, 0.7, -0.7, 1.4, -1.4]:
			var p := c + d.rotated(Vector3.UP, giro) * 5.0
			if p.distance_to(pj) > 4.5:
				global_position = Vector3(p.x, c.y, p.z)
				rotation.y = atan2(pj.x - p.x, pj.z - p.z)
				_poner(C.VIENE)
				model.haz("viene", 0.0)
				return true
		return false
	if _puede("cama") and _cama_sitio():
		_apunta("cama")
		_poner(C.CAMA)
		visible = true
		model.apoyo.activo = false       # el choque de la cama es un bloque macizo
		model.haz("sale", 0.0)
		model.apoyo.patas = false
		model.gesto("seria", 60)
		ZarekSonido.en(self, "gw_rascar", global_position, 4.0, 18.0, 0.7)
		return true
	if (forzado == "techo" or cazas % (2 if mente.rodea() else 3) == 1) and _puede("techo") and _techo_sitio():
		_apunta("techo")
		_poner(C.TECHO)
		visible = true
		model.haz("trepa", 0.0, TREPA_V)
		model.gesto("sonrisa", 60)
		_techo_tick(0.0, false)
		return true
	if _puede("espalda") and _espalda_sitio():
		_apunta("espalda")
		_poner(C.ESPALDA)
		visible = true
		t_mirada = 0.0
		model.haz("quieta", 0.0)
		model.gesto("seria", 60)
		return true
	if forzado != "":
		return false
	for intento in (52 if mente.rodea() else 30):
		var ang := _rng.randf() * TAU
		var p := pj + Vector3(cos(ang), 0, sin(ang)) * _rng.randf_range(6.5, 13.0)
		if mente.rodea() and intento < 44 and pl_frente(p) > -0.2:      # ya sabe lo que hace el flash: nunca de frente
			continue
		if not _pisa(p) or (vive or intento < 20 or mente.rodea()) and _en_pantalla(_ok) or not _llega(_ok) or vive and _fuera_de_casa(_ok):
			continue
		global_position = _ok
		rotation.y = atan2(pj.x - _ok.x, pj.z - _ok.z)
		_poner(C.VIENE)
		model.haz("quieta", 0.0)
		model.gesto("seria", 60)
		return true
	return false

## 1 = justo delante de sus ojos, -1 = a su espalda.
func pl_frente(p: Vector3) -> float:
	var d: Vector3 = p - juego.player.global_position
	d.y = 0.0
	return -juego.player.camera.global_basis.z.dot(d.normalized())

func _fuera_de_casa(p: Vector3) -> bool:
	var d := String(juego._donde(p))
	return d.begins_with("Fuera") or "orche" in d or "alcón" in d

func _libre(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()

## Se ha quedado en mitad de una escalera (la interrumpieron subiendo o bajando): primero la acaba. Antes seguía hacia su sitio en línea recta y
## se metía por dentro de los peldaños y del suelo.
func _media_escalera(p: Vector3) -> bool:
	var dm: GwDamian = juego.damian
	if dm == null or not _es.is_empty() and caza == C.ESCALERA and _es.get("en", false) or not juego.datos["niveles"].has(_planta):
		return false
	var y0 := global_position.y
	for lv: String in juego.datos["niveles"]:
		if absf(float(juego.datos["niveles"][lv]["y"]) - y0) < 0.4:
			return false
	var e := dm.escalera_cerca(global_position)
	if e.is_empty() or float(e["d"]) > 0.9 or GwDamian.ESCALERAS[int(e["k"])].get("llano", false):
		return false
	var k := int(e["k"])
	var vaga: bool = caza == C.VAGA or caza == C.ESCALERA and _es.get("vaga", false)
	var alto: float = float(juego.datos["niveles"][String(_ci["lv"])]["y"]) if vaga and _ci.has("lv") and juego.datos["niveles"].has(String(_ci["lv"])) else p.y
	var ci := _ci
	if caza != C.ESCALERA:
		_poner(C.ESCALERA)
	_ci = ci
	_es = {"k": k, "s": float(e["s"]), "dir": 1.0 if alto > y0 else -1.0, "en": true, "vaga": vaga, "de": global_position, "t": 0.0}
	if OS.has_feature("editor"):
		print("GW madre: a media escalera %d (%s), la acaba" % [k, global_position])
	return true

## Anda y no avanza (una hoja abierta, un mueble arrimado): cierra lo que estorba y busca otro camino; si sigue igual y no se la ve, sale de ahí.
var _at_t := 0.0
var _at_p := Vector3.INF
var _at_n := 0
var _at_f := 0
func _atasco(p: Vector3, delta: float) -> void:
	var fr := Engine.get_physics_frames()
	if fr - _at_f > 12 or _at_p == Vector3.INF:       # venía de otra cosa
		_at_t = 0.0
		_at_p = global_position
	_at_f = fr
	_at_t += delta
	if _at_t < 2.6:
		return
	var poco := _at_p.distance_to(global_position) < 0.35 and _d2(p) > 0.7
	_at_t = 0.0
	_at_p = global_position
	if not poco:
		_at_n = 0
		return
	_at_n += 1
	_t_cam = 0.0
	if OS.has_feature("editor"):
		print("GW madre: atascada %d en %s hacia %s (%s, planta %s, camino %d)" % [_at_n, global_position.snapped(Vector3.ONE * 0.01), p.snapped(Vector3.ONE * 0.01), C.keys()[caza], _planta, _camino.size()])
	if juego.puertas:
		for d in juego.puertas.puertas:
			var c: Vector3 = juego.puertas.centro(d)
			if d["abierta"] and absf(c.y - global_position.y - 1.1) < 1.3 and Vector2(c.x - global_position.x, c.z - global_position.z).length() < 1.6 and not juego.puertas.alguien_en(d):
				juego.puertas.abrir(d, false)
	if _at_n >= 2 and not _en_pantalla():
		var cam: GwCamino = juego.damian.camino if juego.damian else null
		var ru := cam.ruta(_planta, global_position, p) if cam and cam.hay else PackedVector2Array()
		if ru.size() > 5:
			var k := mini(ru.size() - 1, 6)
			global_position = Vector3(ru[k].x, cam.altura(_planta, ru[k], global_position.y), ru[k].y)
			_at_n = 0
		elif caza == C.VAGA and not _ci.is_empty():
			_sig_dom()
			_at_n = 0

func _andar(p: Vector3, v: float, delta: float) -> void:
	var cam: GwCamino = juego.damian.camino if juego.damian else null
	var aqui := Vector2(global_position.x, global_position.z)
	if _media_escalera(p):
		return
	# si la planta apuntada no es la que pisa, manda la que pisa (si no, bajaba o subía por dentro del suelo)
	if juego.datos["niveles"].has(_planta) and absf(float(juego.datos["niveles"][_planta]["y"]) - global_position.y) > 0.9:
		var de := juego.damian._planta_de(global_position.y + 0.3) as String
		if de != _planta:
			if OS.has_feature("editor"):
				print("GW madre: estaba en %s y creía estar en %s (%s, %s)" % [de, _planta, C.keys()[caza], global_position])
			_planta = de
			_t_cam = 0.0
	_t_cam -= delta
	if _t_cam <= 0.0:
		_t_cam = 0.4
		_camino = cam.ruta(_planta, global_position, p) if cam and cam.hay else PackedVector2Array([aqui, Vector2(p.x, p.z)])
		if _camino.size() < 2:
			_camino = PackedVector2Array([aqui, Vector2(p.x, p.z)]) if _libre(global_position + Vector3(0, 0.7, 0), p + Vector3(0, 0.7, 0)) else PackedVector2Array()
		_cam_i = 1
	if _camino.size() < 2:
		return
	while _cam_i < _camino.size() - 1 and aqui.distance_to(_camino[_cam_i]) < 0.25:
		_cam_i += 1
	# en línea recta hasta el punto más lejano que se pueda (si no, zigzaguea de casilla en casilla)
	var meta := _camino[_cam_i]
	if cam and cam.hay:
		for i in range(mini(_cam_i + 8, _camino.size() - 1), _cam_i, -2):
			if cam.recto(_planta, aqui, _camino[i]):
				meta = _camino[i]
				break
	meta = _rodea_hojas(aqui, meta, delta)
	_atasco(p, delta)
	var d := meta - aqui
	if d.length() < 0.03:
		return
	var dir := d.normalized()
	rotation.y = inercia.giro(rotation.y, atan2(dir.x, dir.y), 7.0 if v > 2.5 else 4.5, delta)
	var falta := absf(wrapf(atan2(dir.x, dir.y) - rotation.y, -PI, PI))
	var fr := Engine.get_physics_frames()
	if fr - _an_f > 12:      # venía de estar quieta
		inercia.v = 0.0
	_an_f = fr
	var vm := v if v > 2.5 or _d2(p) > 1.2 else minf(v, sqrt(3.0 * _d2(p)) + 0.12)      # llega frenando
	var vv := inercia.anda(vm * lerpf(1.0, 0.4 if v > 2.5 else 0.0, clampf((falta - 0.5) / 1.1, 0.0, 1.0)), delta, 9.0 if v > 2.5 else 2.0, 12.0 if v > 2.5 else 3.0)
	var va := dir
	var f3 := global_basis.z
	if falta < 0.75 and d.length() > 0.45 and cam and cam.hay:      # las curvas, curvas
		var q0 := Vector2(f3.x, f3.z).lerp(dir, 0.25 + falta * 0.6).normalized()
		if cam.recto(_planta, aqui, aqui + q0 * 0.4):
			va = q0
	var v3 := inercia.rumbo(Vector3(va.x, 0, va.y), delta, 16.0 if v > 2.5 else 8.0)
	va = Vector2(v3.x, v3.z)
	var antes := global_position
	var q := aqui + va * minf(vv * delta, d.length())
	var y := cam.altura(_planta, q, global_position.y) if cam and cam.hay else global_position.y
	global_position = Vector3(q.x, move_toward(global_position.y, y, delta * 3.0), q.y)
	# el cuerpo, fuera de paredes y muebles
	var a := GwMadreApoyo.separa(get_world_3d().direct_space_state, global_position, 0.31, [0.35, 0.95, 1.5], _fuera())
	_empuje = _empuje.lerp((a.limit_length(delta * minf(1.0, v * 0.7)) + (juego.puertas.aparta(global_position).limit_length(delta * (1.2 if v > 2.5 else 0.7)) if juego.puertas else Vector3.ZERO)) / maxf(delta, 0.0001), 1.0 - exp(-delta * 12.0))
	global_position += _empuje * delta
	_v_real = lerpf(_v_real, Vector2(global_position.x - antes.x, global_position.z - antes.z).length() / maxf(delta, 0.0001), 1.0 - exp(-delta * 12.0))
	_abre_puertas()
var inercia := GwInercia.new()
var _empuje := Vector3.ZERO
var _v_real := 0.0
var _an_f := -99

## Las hojas abiertas no están en el mapa: rodea la punta, y si por ahí no cabe, la puerta se cierra de golpe a su paso
## (nunca la atraviesa).
var _t_hoja := 0.0
func _rodea_hojas(a: Vector2, b: Vector2, delta: float) -> Vector2:
	if juego.puertas == null:
		return b
	var r: Array = juego.puertas.esquiva(global_position, b)
	if (r[1] as Dictionary).is_empty():
		_t_hoja = maxf(0.0, _t_hoja - delta * 0.5)
		return b
	_t_hoja += delta
	var cam: GwCamino = juego.damian.camino if juego.damian else null
	if _t_hoja > 0.9 or cam and cam.hay and not cam.recto(_planta, a, r[0]):
		_t_hoja = 0.0
		juego.puertas.abrir(r[1], false)
		return b
	return r[0]

## Las puertas se abren solas delante de ella (con llave, no).
func _abre_puertas() -> void:
	if juego.puertas == null:
		return
	var q := global_position
	for dd in juego.puertas.puertas:
		if dd["abierta"] or dd.get("sellada", false) or dd.get("cadena", false) or dd.get("atrancada", false) or String(dd["k"]) == "secreta":
			continue
		if not (dd["cerrojo"] as Dictionary).is_empty() and not bool(dd.get("libre", false)):
			continue
		var c: Vector3 = juego.puertas.centro(dd)
		if absf(c.y - q.y - 1.1) < 1.4 and Vector2(c.x - q.x, c.z - q.z).length() < (2.3 if _corre or caza == C.ESCALERA else 1.5):
			if dd.has("bloqueo") and juego.get("bloqueos") != null:
				juego.bloqueos.porrazo(dd, 99)     # a ella un mueble no la para
				continue
			juego.puertas.abrir(dd, true, q)

func _humo_crear() -> void:
	_humo = CPUParticles3D.new()
	_humo.amount = 26
	_humo.lifetime = 1.7
	_humo.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_humo.emission_box_extents = Vector3(0.22, 0.75, 0.18)
	_humo.position.y = 0.95
	_humo.direction = Vector3(0, 1, 0)
	_humo.spread = 40.0
	_humo.gravity = Vector3(0, 0.35, 0)
	_humo.initial_velocity_min = 0.1
	_humo.initial_velocity_max = 0.45
	_humo.scale_amount_min = 0.6
	_humo.scale_amount_max = 1.5
	_humo.local_coords = false
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.02, 0.02, 0.025, 0.0), Color(0.02, 0.02, 0.025, 0.5), Color(0.03, 0.03, 0.035, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	_humo.color_ramp = g
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	var gg := Gradient.new()
	gg.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.0)])
	gg.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gt.gradient = gg
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = gt
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.disable_fog = true
	var qm := QuadMesh.new()
	qm.size = Vector2(0.55, 0.55)
	qm.material = mt
	_humo.mesh = qm
	_humo.emitting = false
	add_child(_humo)
