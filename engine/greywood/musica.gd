class_name GwMusica
extends Node
## La música de GREYWOOD (compuesta para el juego: tools/greywood/musica/componer.py). Dos platos que se funden. Suena poco: la
## casa se oye mejor en silencio.
##   menu: la portada · damian / madre: solo mientras te persigue uno u otro · calma: un rato, cuando ya ha pasado el peligro, y
##   en el refugio · final: el abrazo, entera · alba: fuera, de día, y en los finales
const D := "res://greywood/musica/%s.ogg"
const NIVEL := {"menu": -9.0, "calma": -17.0, "damian": -7.5, "madre": -8.0, "final": -5.0, "alba": -9.0}
const LAZO := ["menu", "calma", "damian", "madre", "alba"]
const SUBE := {"menu": 2.5, "calma": 6.0, "damian": 0.35, "madre": 1.6, "final": 1.5, "alba": 4.0}
const BAJA := {"menu": 1.5, "calma": 5.0, "damian": 5.5, "madre": 6.0, "final": 3.0, "alba": 4.0}

var juego: Node3D
var vol := 1.0
var tema := ""
var _pl: Array[AudioStreamPlayer] = []
var _q := ["", ""]
var _k := [0.0, 0.0]
var _act := 0
var _fijo := ""             # la pide la historia y manda sobre lo demás
var _t_calma := 0.0
var _hubo := false          # ha habido persecución: cuando acabe, la calma

func construir(j: Node3D) -> void:
	juego = j
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		p.set_meta("seco", true)
		add_child(p)
		_pl.append(p)

## La historia pide un tema (o "" para dejarlo otra vez a lo que pase).
func pide(n: String) -> void:
	_fijo = n

func _pon(n: String) -> void:
	if n == tema:
		return
	tema = n
	if n == "":
		return
	# si ese tema aún se está yendo, vuelve por donde iba
	for i in 2:
		if _q[i] == n and _pl[i].playing:
			_act = i
			return
	_act = 1 - _act
	var st: AudioStream = load(D % n)
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = n in LAZO
	_pl[_act].stream = st
	_q[_act] = n
	_k[_act] = 0.0
	_pl[_act].play()

func _process(delta: float) -> void:
	if juego == null:
		return
	_decide(delta)
	for i in 2:
		var q: String = _q[i]
		if q == "":
			continue
		var si := tema == q and i == _act
		_k[i] = move_toward(_k[i], 1.0 if si else 0.0, delta / float((SUBE if si else BAJA)[q]))
		var v: float = _k[i] * vol
		_pl[i].volume_db = float(NIVEL[q]) + linear_to_db(maxf(0.0001, v * v if si else v))
		_pl[i].stream_paused = get_tree().paused and q != "menu" and q != "alba"
		if not si and _k[i] <= 0.0 and _pl[i].playing:
			_pl[i].stop()
			_q[i] = ""

func _decide(delta: float) -> void:
	var pa: GwPartida = juego.partida
	if _fijo != "":
		_pon(_fijo)
		return
	if pa == null or not pa.jugando:
		_pon("menu" if pa and pa.menu else "")
		return
	if get_tree().paused:
		return
	var dm: GwDamian = juego.damian
	var ma: GwMadre = juego.madre
	if ma and ma.visible and ma.suelta and not (ma.caza == GwMadre.C.ESCALERA and bool(ma._es.get("vaga", false))) and ma.caza in [GwMadre.C.AVISO, GwMadre.C.CARA, GwMadre.C.VIENE, GwMadre.C.ATACA, GwMadre.C.ESCALERA, GwMadre.C.BUSCA]:
		_hubo = true
		_t_calma = 0.0
		_pon("madre")
		return
	if dm and dm.visible and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.ROMPE]:
		_hubo = true
		_t_calma = 0.0
		_pon("damian")
		return
	# mientras busca, la persecución se va apagando sola (BAJA); la calma llega cuando ya no queda nadie buscando
	var buscan: bool = dm != null and dm.estado in [GwDamian.S.INVESTIGA, GwDamian.S.REVISA]
	if buscan:
		_pon("")
		return
	if _hubo:
		_t_calma += delta
		if _t_calma > 9.0:
			_hubo = false
			_t_calma = -70.0
	elif _t_calma < 0.0:
		_t_calma += delta
	var refu: bool = pa.refugio != null and pa.refugio.sabido and pa.refugio.has_method("dentro") and pa.refugio.dentro()
	_pon("calma" if _t_calma < 0.0 or refu else "")
