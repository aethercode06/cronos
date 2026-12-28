class_name GwMadreTrato
extends Node
## CARA A CARA CON ELLA (el usuario: «te encuentras con la madre y no te ataca, es como si no tuviera emociones»). Antes, casi siempre que se la
## veía estaba de paso, en sus descansos o siguiéndole, y se iba sin hacer nada. Ahora todo encuentro es un trato: ella te nota, te mide, y lo que
## haces decide. IRA (0-1):
##  - corres → 1, al momento. Te acercas a menos de tres metros → sube muy deprisa. La linterna en la cara → la primera vez se tapa y se enfada; la segunda, ataca.
##  - le das la espalda → se acerca deprisa y en silencio. La miras quieto → avanza a pasos, parándose. Retrocedes despacio, de cara a ella → sube muy poco.
##  - agachado, a oscuras y despacio → baja: huele el aire, te pierde y se va.
## Con la ira llena grita y corre. La cara cuenta en qué punto está: seria, torcida, sonríe, enseña los dientes.
## A veces, al principio, alarga la mano con pena: por un momento es Adela. Se le pasa.
## Si falla el golpe, no se va: lo vuelve a intentar (madre.gd, C.ATACA). La lámpara la frena, pero acaba apagándola (apaga_luz).
var ma: GwMadre
var juego: Node3D
var pa: GwPartida
var en_prueba := false
var ira := 0.0
var fase := ""               # siente, mide, adela, tapa, pierde, harta
var t := 0.0                 # de la fase
var total := 0.0
var veces := 0               # encuentros en esta partida
var adelas := 0
var hechos := {}
var intentos := 0            # golpes fallados en esta cacería
var _nota := 0.0
var _libre := 0.0            # después de dejarte, un rato sin volver a empezar
var _t_luz := 0.0
var _tapadas := 0
var _sin := 0.0
var _t_ges := 0.0
var _aviso := 0
var _fuego := false
var _t_lad := 0.0
const D := [0.7, 1.0, 1.35, 1.7]
const FALLOS := [1, 1, 2, 3]
const LUZ_T := [9.5, 7.5, 6.0, 4.8]      # lo que aguanta una lámpara con ella en la puerta

func construir(m: GwMadre, j: Node3D) -> void:
	ma = m
	juego = j

func activa() -> bool:
	pa = ma.partida
	return pa != null and ma.vive and not ma.mansa and not ma.final_ and pa.relato.activa and not pa.explorar and (en_prueba or ma.libre_en_prueba or not pa.prueba)

func estado() -> Dictionary:
	return {"veces": veces, "adelas": adelas, "hechos": hechos.duplicate()}

func aplicar(s: Dictionary) -> void:
	veces = int(s.get("veces", 0))
	adelas = int(s.get("adelas", 0))
	hechos = (s.get("hechos", {}) as Dictionary).duplicate()
	fase = ""
	_libre = 6.0

func _apunta(q: String) -> void:
	hechos[q] = int(hechos.get(q, 0)) + 1
	if en_prueba or pa.prueba or OS.get_environment("GW_VER_MENTE") != "":
		print("ELLA trato %s · ira %.2f · a %.1f m" % [q, ira, ma.global_position.distance_to(juego.player.global_position)])

func _son(n: String, db: float, tono: float) -> void:
	ZarekSonido.en(ma, n, ma.global_position + Vector3(0, 1.5, 0), db, 28.0, tono)

## ¿Puede haber trato ahora? (nada de esto con Damian encima, atado, escondido o en mitad de algo)
func _cabe(esc: bool) -> bool:
	var dm: GwDamian = juego.damian
	var re: GwRelato = pa.relato
	if esc or pa.preso or pa.matando or re.no_guarda or re.gesto.abierto or re.ocupado() or re.miedo.oscuro > 0.0 or ma._ret >= 0.0:
		return false
	if dm and dm.visible and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.REVISA]:
		return false
	return absf(juego.player.global_position.y - ma.global_position.y) < 1.0 and not String(juego._donde(juego.player.global_position)).begins_with("Fuera")

func _ve() -> bool:
	return ma._libre(ma.global_position + Vector3(0, 1.45, 0), juego.player.camera.global_position)

func _corre_evan() -> float:
	return Vector2(juego.player.velocity.x, juego.player.velocity.z).length()

## Mientras anda por la casa (C.VAGA): ¿le ha notado? Un segundo a la vista basta; por la espalda, tarda más.
func empieza(delta: float, esc: bool) -> bool:
	pa = ma.partida
	if en_prueba and Engine.get_process_frames() % 120 == 0:
		print("ELLA nota %.2f · activa %s cabe %s libre %.0f ve %s tocado %.0f · dy %.2f · %s" % [_nota, activa(), activa() and _cabe(esc), _libre, _ve(), pa.tiempo - pa._t_tocado, juego.player.global_position.y - ma.global_position.y, ma.global_position])
	if not activa():
		return false
	_libre = maxf(0.0, _libre - delta)
	if not _cabe(esc):
		_nota = 0.0
		return false
	var pl: AetherPlayerFP = juego.player
	var v := pl.global_position - ma.global_position
	v.y = 0.0
	var l := v.length()
	var harta: bool = absf(pa.tiempo - pa._t_tocado) < 40.0
	if l > 12.0 or (_libre > 0.0 or harta) and l > 3.2 or not _ve():
		_nota = maxf(0.0, _nota - delta * 0.5)
		return false
	# la primera vez que se la ve en la partida cruza sin mirarte: eso se respeta, salvo que la provoques
	var ve: bool = ma._en_pantalla()
	var corre := _corre_evan() > 3.6
	if ma._ci.has("paso") and ma.avistadas <= 1 and l > 4.0 and not corre:
		return false
	# igual que la primera vez que la descubre siguiéndole: se queda quieta y se va hacia atrás
	if not ma.mente.som.is_empty() and int(ma.mente.hechos.get("vista", 0)) <= 1 and l > 3.5:
		return false
	var frente: float = ma.global_basis.z.dot(v / maxf(l, 0.01))
	var alcance: float = (float([7.0, 8.5, 10.0, 11.0][pa.dif]) if frente > 0.2 else 3.0) * (0.5 if pl.crouching and not juego.flash.visible else 1.0) * (1.25 if juego.flash.visible or corre else 1.0)
	var k := 0.0
	if l < alcance:
		k = 1.0 + maxf(0.0, 1.0 - l / 5.0) * 2.0
	if ve and l < 11.0:
		k = maxf(k, 0.8)          # la estás mirando: lo siente en la nuca
	_nota = _nota + delta * k if k > 0.0 else maxf(0.0, _nota - delta * 0.5)
	if _nota < float([1.3, 0.9, 0.6, 0.4][pa.dif]):
		return false
	entra(harta)
	return true

## Se la cruza en una escalera.
func en_escalera(delta: float, esc: bool) -> bool:
	if not activa() or esc or pa.preso or pa.matando or pa.relato.no_guarda or pa.a_salvo_de_ella() or absf(pa.tiempo - pa._t_tocado) < 40.0:
		return false
	var dm: GwDamian = juego.damian
	if dm and dm.visible and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.REVISA]:
		return false
	var d := ma.global_position.distance_to(juego.player.global_position)
	_nota = _nota + delta if d < 7.5 and _ve() else maxf(0.0, _nota - delta)
	if _nota < 0.7:
		return false
	_nota = 0.0
	_apunta("escalera")
	ma.cazas += 1
	ma.model.gesto("grito", 14)
	_son("madre_gime", 5.0, 0.7)
	if juego.evan:
		juego.evan.asustar(1.3)
	pa.vibrar(260, 0.9)
	return true

func entra(harta := false) -> void:
	pa = ma.partida
	_nota = 0.0
	ma.mente._corta()
	ma._poner(GwMadre.C.CARA)
	intentos = 0
	total = 0.0
	_sin = 0.0
	_t_luz = 0.0
	_tapadas = 0
	_aviso = 0
	_t_ges = 0.0
	_t_lad = 0.0
	veces += 1
	ira = clampf(0.04 + 0.2 * ma.mente.miedo + minf(0.2, 0.04 * veces) + (0.12 if pa.salud < 45.0 else 0.0) + 0.1 * pa.marca.v, 0.0, 0.45)
	_pon("harta" if harta else "siente")
	_apunta("empieza")
	if juego.ambiente:
		juego.ambiente.callar(8.0)
	if juego.evan:
		juego.evan.asustar(0.9)
	pa.vibrar(200, 0.7)
	if fase == "harta":
		ma.model.haz("quieta", 0.2)
		ma.model.gesto("sonrisa", 5)
		return
	var v: Vector3 = juego.player.global_position - ma.global_position
	if ma.global_basis.z.dot(Vector3(v.x, 0, v.z).normalized()) < -0.1:
		ma.rotation.y = atan2(-v.x, -v.z)
		ma.model.voltea()
		ma.set_meta("voltea", true)
		ZarekSonido.en(ma, "gw_sabana", ma.global_position + Vector3(0, 1.3, 0), 2.0, 18.0, 1.4)
	else:
		if ma.has_meta("voltea"):
			ma.remove_meta("voltea")
		ma.model.haz("quieta", 0.15)
		ma.model.gesto({"neutra": 1.0, "ojos_abiertos": 1.0}, 9)
		ZarekSonido.en(ma, "huesos", ma.global_position + Vector3(0, 1.3, 0), 2.0, 22.0, 0.8)
	pa.consejo("trato", "Me ha visto. Si corro, vendrá. Atrás, despacio, sin darle la espalda… o agachado y a oscuras hasta que me pierda.")

func _pon(f: String) -> void:
	fase = f
	t = 0.0

func tick(delta: float, esc: bool) -> void:
	t += delta
	total += delta
	var pl: AetherPlayerFP = juego.player
	var v := pl.global_position - ma.global_position
	v.y = 0.0
	var l := v.length()
	if esc:
		_apunta("escondido")
		if not ma._va_a_buscar():
			_deja(20.0)
		return
	if juego.damian and juego.damian.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]:
		_deja(15.0)          # los dos a la vez, no
		return
	# la lámpara y la llama: de eso se encarga la caza (se queda en el borde y la apaga)
	if pa.a_salvo_de_ella() and fase != "harta":
		_viene(false)
		return
	if absf(pl.global_position.y - ma.global_position.y) > 1.5:
		_viene(false)
		return
	var ve := _ve()
	_sin = 0.0 if ve else _sin + delta
	if _sin > 3.0:
		if ira > 0.35:
			_viene(false)          # has doblado la esquina: va detrás
		else:
			_apunta("lo_deja")
			_deja(25.0)
		return
	var vel := _corre_evan()
	if fase != "harta" and vel > 3.6 and l < 13.0 and total > 0.25:
		_apunta("corre")
		ataca(true)
		return
	if fase == "siente" and ma.has_meta("voltea"):
		if t > ma.anim.get_animation("voltea").length - 0.03:
			ma.remove_meta("voltea")
			ma.rotation.y += PI
			ma.model.haz("quieta", 0.0)
			_pon("mide")
		elif t > 0.9:
			ma.model.gesto("sonrisa", 8)
		return
	ma.rotation.y = ma.inercia.giro(ma.rotation.y, atan2(v.x, v.z), 5.0, delta)
	match fase:
		"siente":
			if t > 0.95:
				ma.model.gesto("tic", 18)
				_pon("mide")
				if adelas < 2 and veces <= 3 and ira < 0.4 and l > 3.2 and l < 8.0 and vel < 1.2 and not juego.flash.visible or veces == 1 and l > 3.2:
					_pon("adela")
					adelas += 1
		"adela":
			_adela(l, delta)
		"mide":
			_mide(delta, v, l, vel)
		"tapa":
			if t > 1.15 and (t > 2.3 or not _alumbra(l)):
				ma.model.haz("quieta", 0.2)
				ma.model.gesto("gruñe", 9)
				_son("madre_gime", 2.0, 0.6)
				pa.vibrar(160, 0.7)
				ira += 0.4
				_pon("mide")
		"pierde":
			if vel > 2.0 or juego.flash.visible or l < 1.9:
				ira = 0.6          # te has delatado con ella oliendo
				ma.model.haz("quieta", 0.15)
				ma.model.gesto("sonrisa", 9)
				_pon("mide")
			elif t > 4.6:
				_apunta("te_pierde")
				pa.consejo("trato_p", "Me ha perdido. A oscuras y agachado no me encuentra.")
				_deja(50.0)
		"harta":
			if l < 1.7 and t > 0.6:
				ataca(false)
			elif t > 1.9:
				_libre = 20.0
				ma._poner(GwMadre.C.VAGA)
				ma._retrocede(func(): ma.model.haz("quieta", 0.4))

func _alumbra(l: float) -> bool:
	if not juego.flash.visible or l > 8.0:
		return false
	var c: Camera3D = juego.player.camera
	return (-c.global_basis.z).angle_to(ma.cara() - c.global_position) < 0.2

## Por un momento es Adela: alarga la mano hacia él. Y se le tuerce la cara.
func _adela(l: float, _delta: float) -> void:
	if ma._hito == 0:
		ma._hito = 1
		ma.model.haz("alcanza", 0.4)
		ma.model.gesto("pena", 5)
		_son("madre_gime", -3.0, 1.12)
		_apunta("adela")
	if ma._hito == 1 and t > 2.1:
		ma._hito = 2
		ma.model.gesto("tic", 22)
		ZarekSonido.en(ma, "huesos", ma.global_position + Vector3(0, 1.3, 0), 3.0, 22.0, 0.9)
	if t > 2.7 or l < 2.4:
		ma._hito = 0
		ma.model.haz("quieta", 0.12)
		ma.model.gesto("gruñe", 14)
		_son("madre_gime", 3.0, 0.62)
		pa.vibrar(180, 0.8)
		if hechos.get("adela", 0) == 1:
			juego.aviso("Por un momento ha sido una madre.")
		ira += 0.25
		_pon("mide")

func _mide(delta: float, v: Vector3, l: float, vel: float) -> void:
	var pl: AetherPlayerFP = juego.player
	var c: Camera3D = pl.camera
	var mirada := (-c.global_basis.z).angle_to(ma.global_position + Vector3(0, 1.3, 0) - c.global_position)
	var de_espaldas := mirada > 1.45
	var k: float = D[pa.dif]
	var aleja := Vector2(pl.velocity.x, pl.velocity.z).dot(Vector2(v.x, v.z).normalized()) > 0.3
	var oscuro: bool = pl.crouching and not juego.flash.visible and vel < 1.7
	var sube := 0.11
	if oscuro and l > 2.2:
		sube = -0.16
	elif de_espaldas:
		sube = 0.16
	elif l < 9.0 and (-c.global_basis.z).angle_to(ma.cara() - c.global_position) < clampf(atan(0.2 / l) + 0.08, 0.1, 0.26):
		sube = 0.26          # a los ojos, no
		pa.consejo("ojos", "No la mires a los ojos. Baja la vista y retrocede.")
	elif aleja and mirada < 1.1:
		sube = 0.05
	elif vel < 0.3 and not juego.flash.visible:
		sube = 0.06
	ira += sube * (k if sube > 0.0 else 1.0 / k) * delta
	if l < 2.8 and not oscuro:
		ira += 1.1 * k * delta
	if _alumbra(l):
		_t_luz += delta
		if _t_luz > 0.7:
			_t_luz = -0.8
			_tapadas += 1
			if _tapadas > 1:
				_apunta("luz")
				ataca(false)
				return
			ma.model.haz("se_tapa", 0.1)
			ma.model.gesto("dolor", 16)
			_son("madre_gime", 1.0, 1.35)
			pa.consejo("trato_l", "La linterna en la cara la enfurece. Bájala.")
			_apunta("se_tapa")
			_pon("tapa")
			return
	else:
		_t_luz = maxf(0.0, _t_luz - delta)
	if ira >= 1.0:
		_apunta("ataca")
		ataca(false)
		return
	if ira <= 0.0 and t > 1.5:
		ira = 0.0
		ma.model.haz("huele", 0.35)
		ma.model.gesto("seria", 4)
		ZarekSonido.en(ma, "aliento", ma.global_position + Vector3(0, 1.5, 0), 1.0, 14.0, 0.75)
		_pon("pierde")
		return
	# lo que se le ve en la cara (y se oye): así se sabe cuánto queda
	var n := 0 if ira < 0.35 else (1 if ira < 0.68 else 2)
	if n > _aviso:
		_son("madre_gime", [0.0, 0.0, 4.0][n], [0.8, 0.75, 0.58][n])
		pa.vibrar([0, 120, 220][n], 0.7)
	_aviso = n
	_t_ges -= delta
	if _t_ges <= 0.0:
		_t_ges = randf_range(1.3, 2.4)
		ma.model.gesto(["seria", "sonrisa", "gruñe"][n] if randf() < 0.75 else "tic", [2.0, 3.0, 6.0][n])
	# los pies
	var paso := 0.0
	if oscuro:
		paso = 0.0
	elif de_espaldas:
		paso = 2.5
	elif l > 3.0:
		# avanza a trechos: anda, se para, te mira
		paso = lerpf(0.7, 1.45, ira) if fmod(t, 2.7) < 1.7 else 0.0
	if de_espaldas and l < 2.3:
		_apunta("espalda")
		ataca(false)
		return
	# quieto y mirándola: ladea la cabeza, y sigue ladeándola
	if ma.gestos and _t_lad <= 0.0 and t > 0.3 and vel < 0.4 and not de_espaldas and l > 3.0 and l < 8.5 and ira < 0.6 and ma.gestos.toca("ladea", 60.0):
		_t_lad = 5.6
		ma.model.haz("ladea", 0.35)
	if _t_lad > 0.0:
		_t_lad -= delta
		if vel > 1.4 or de_espaldas or l < 2.8:
			_t_lad = 0.0
		else:
			return
	if paso > 0.0 and l > 1.9:
		var de := ma.global_position
		ma._andar(pl.global_position, paso, delta)
		ma._anda(paso, delta, 0.25)
		if de.distance_to(ma.global_position) < 0.001:
			ma.model.haz("quieta", 0.3)
	else:
		ma.model.haz("quieta", 0.3)
	if t > 17.0:
		ira = 1.0

## Grita y corre.
func ataca(ya: bool) -> void:
	var d: Vector3 = juego.player.global_position - ma.global_position
	ma.model.gesto("grito", 18)
	_son("grito", 4.0, 0.95)
	_son("madre_gime", 7.0, 1.25)
	if juego.evan:
		juego.evan.asustar(1.6)
	juego.player.shake(2.0)
	pa.vibrar(380, 1.0)
	_viene(true)
	if d.length() < 1.6:
		return
	ma._corre = ya
	var sac: bool = not ya and pa.dif < 3 and ma.gestos != null and ma.gestos.toca("convulsion", 40.0)      # algo se le mueve dentro, y sale corriendo
	ma._t_arranca = -1.0 if ya else (0.85 if sac else 0.4)
	if not ya:
		ma.model.haz("convulsion" if sac else "quieta", 0.1)
		ma.model.gesto("grito", 18)

func _viene(furia: bool) -> void:
	if en_prueba:
		print("ELLA trato viene · fase %s ira %.2f furia %s · a salvo %s · sin verle %.1f · total %.1f" % [fase, ira, furia, pa.a_salvo_de_ella(), _sin, total])
	fase = ""
	ma.cazas += 1
	ma._toca_ver = true
	ma._t_cita = maxf(ma._t_cita, 70.0)
	ma._poner(GwMadre.C.VIENE)
	if furia:
		ma._t_corre = -2.5
	if juego.damian:
		juego.damian._da_tregua(0.35)

func _deja(seg: float) -> void:
	fase = ""
	_libre = seg
	ma.t_proxima = maxf(ma.t_proxima, minf(seg, 35.0))
	ma._poner(GwMadre.C.VAGA)
	ma.model.haz("quieta", 0.4)
	ma.model.gesto("seria", 2)

## Ha fallado el golpe: ¿otra vez?
func otra_vez(esc: bool) -> bool:
	if not activa() or esc or intentos >= FALLOS[pa.dif] or absf(pa.tiempo - pa._t_tocado) < 12.0 or pa.a_salvo_de_ella():
		return false
	intentos += 1
	_apunta("otra_vez")
	ma._poner(GwMadre.C.VIENE)
	ma._t_arranca = [1.1, 0.8, 0.6, 0.45][pa.dif]
	ma.model.haz("quieta", 0.12)
	ma.model.gesto("gruñe", 16)
	_son("madre_gime", 5.0, 0.55)
	pa.vibrar(200, 0.9)
	return true

## Con ella en la puerta la bombilla sufre, y al final se apaga. Devuelve true cuando la ha apagado.
var _t_parp := 0.0
var _mato := false
func apaga_luz(borde: float, delta: float) -> bool:
	if not activa() or _mato:
		return false
	var sala: String = juego.lbl_sala.text.get_slice(" · ", 0)
	if not juego.interior.sala_con_luz(sala):
		return false
	var T: float = LUZ_T[pa.dif]
	_t_parp -= delta
	if borde > T * 0.3 and _t_parp <= 0.0:
		_t_parp = lerpf(1.5, 0.55, clampf(borde / T, 0.0, 1.0))
		juego.interior.parpadear(sala, 0.35)
		ma.model.gesto("gruñe" if randf() < 0.6 else "tic", 12)
		if borde > T * 0.45:
			pa.consejo("trato_luz", "La luz no la va a parar mucho más. Hay que salir de aquí, esconderse o tener fuego.")
	if borde < T:
		return false
	_mato = true
	for e in juego.interior.luces:
		if e["elec"] and e["sala"] == sala and juego.interior.encendida(e):
			juego.elec.apagar(String(e["circ"]))
	_apunta("apaga")
	_son("madre_gime", 5.0, 0.6)
	juego.evan.asustar(1.4)
	pa.vibrar(300, 1.0)
	juego.aviso("Ha apagado la luz. ¡Fuera de aquí!")
	return true

func empieza_caza() -> void:
	_mato = false
