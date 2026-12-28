class_name GwDamianGestos
extends RefCounted
## LO QUE HACE SIN QUE NADIE SE LO MANDE (el usuario: «que no se vea robótico», «más animaciones, más naturalidad»). Cada gesto tiene un
## porqué y se puede leer: jadea si te ha perseguido, se ríe si te ha perdido muy cerca, mira atrás si le sigues, se asoma antes de entrar si
## sospecha, tiembla si su madre anda por ahí. Nunca dos seguidos ni con algo más urgente entre manos.
const LARGO := {"espera_1": 0.0}
var dm: GwDamian
var que := ""
var t := 0.0
var dura := 0.0
var descanso := 12.0         # segundos hasta poder hacer otro
var frio := {}               # gesto → segundos que faltan para poder repetirlo
var hechos := {}
var mancho := false          # le ha dado a Evan: el arma gotea
var cansado := 0.0           # segundos andando con el cuerpo pesado
var pendiente := ""
var _estado := -1
var _caza := 0.0             # lo que ha corrido detrás de Evan esta vez
var _t_mira := 0.0
var _sala := ""
var _puerta := {}
var _s := 0

func _init(d: GwDamian) -> void:
	dm = d

func _rnd() -> float:
	return dm._rng.randf()

func _libre(q: String, seg: float) -> bool:
	return pendiente == "" and descanso <= 0.0 and float(frio.get(q, 0.0)) <= 0.0 and seg >= 0.0

## ¿Puede ponerse a ello? Con algo en la mano, la motosierra, en una escalera o trabajando, no.
func puede() -> bool:
	return dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE, GwDamian.S.INVESTIGA] and dm.vive and not dm.escena and dm._esc.is_empty() and dm._abre.is_empty() and dm.tarea.is_empty() and dm._banco.is_empty() \
		and dm.carga == "" and dm.model.arma != "motosierra" and dm.model.arma != "" and dm.prisa <= 1.0 and dm._t_cojo <= 0.0 and dm._sale_a == Vector3.INF and dm._t_escucha <= 0.0 and dm._pausa <= 0.0

func hace(q: String, seg := 45.0) -> bool:
	if not dm.model.anim.has_animation(q):
		return false
	que = q
	t = 0.0
	_s = 0
	dura = dm.model.dura(q)
	dm.velocity = Vector3.ZERO
	dm.inercia.para()
	dm._v_real = 0.0
	dm.model.otra_vez(q, 0.4)
	dm._cur = q
	frio[q] = seg
	hechos[q] = int(hechos.get(q, 0)) + 1
	if OS.get_environment("GW_VER_MENTE") != "" or OS.get_environment("GW_VER_GESTOS") != "":
		print("DAMIAN gesto %s · %s · %s" % [q, dm.planta, dm.global_position])
	return true

func corta() -> void:
	if que != "":
		que = ""
		dm._cur = ""
		descanso = maxf(descanso, 6.0)

func _son(n: String, db: float, lejos: float, tono := 1.0, alto := 1.6) -> void:
	ZarekSonido.en(dm, n, dm.global_position + Vector3(0, alto, 0), db, lejos, tono)

## Los sonidos, en el segundo en que pasan.
func _pasa(seg: float) -> bool:
	return t >= seg and t - _d < seg
var _d := 0.0

## ¿Está mirando hacia atrás? (acecho: seguirle deja de ser gratis)
func mira_atras() -> bool:
	return que == "espera_2" and t > 1.6 and t < 3.4

## Cada fotograma, antes de su día. true = está con un gesto: no hagas nada más.
func tick(delta: float, pj: Vector3) -> bool:
	_d = delta
	descanso = maxf(0.0, descanso - delta)
	cansado = maxf(0.0, cansado - delta)
	for k in frio:
		frio[k] = maxf(0.0, float(frio[k]) - delta)
	_cambios(delta, pj)
	if que != "":
		if dm.le_ve or not dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE, GwDamian.S.INVESTIGA] or dm._cur != que or dm._t_escucha > 0.0:
			corta()
			return false
		t += delta
		dm.velocity = Vector3.ZERO
		_suena()
		if t < dura - 0.12:
			return true
		que = ""
		descanso = dm._rng.randf_range(9.0, 20.0)
		dm._animar("idle")
		return false
	if not puede():
		return false
	if pendiente != "" and dm._t_hueco <= 0.0:
		var q := pendiente
		pendiente = ""
		return hace(q, 150.0 if q in ["seca_cara", "truena", "espera_1"] else 70.0)
	_t_mira -= delta
	if _t_mira > 0.0:
		return false
	_t_mira = 0.25
	return _se_le_ocurre(pj)

## Lo que acaba de pasar le deja con ganas de algo.
func _cambios(delta: float, pj: Vector3) -> void:
	if dm.estado == GwDamian.S.PERSIGUE:
		_caza += delta
	if int(dm.estado) == _estado:
		return
	var antes := _estado
	_estado = int(dm.estado)
	if antes == GwDamian.S.PERSIGUE and _estado == GwDamian.S.INVESTIGA:
		if float(frio.get("rie", 0.0)) <= 0.0 and pj.distance_to(dm.global_position) < 9.0 and _rnd() < 0.5:
			pendiente = "rie"
	elif _estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] and antes in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.INVESTIGA]:
		if mancho:
			mancho = false
			pendiente = "sacude"
		elif _caza > 5.0:
			pendiente = "jadea"
			cansado = 45.0
		elif antes == GwDamian.S.INVESTIGA and dm.mente and dm.mente.ira > 0.45 and float(frio.get("truena", 0.0)) <= 0.0 and _rnd() < 0.5:
			pendiente = "truena"
		_caza = 0.0

## Ha terminado una tarea.
func acaba(tarea: String) -> void:
	if pendiente != "" or dm.carga != "":
		return
	match tarea:
		"cortar":
			pendiente = "limpia_arma" if _rnd() < 0.65 else "seca_cara"
		"olla", "friega":
			pendiente = ["seca_cara", "espera_1", ""][dm._rng.randi() % 3]
		"afilar":
			pendiente = ["truena", "espera_1", ""][dm._rng.randi() % 3]
	if float(frio.get(pendiente, 0.0)) > 0.0:
		pendiente = ""

func _se_le_ocurre(pj: Vector3) -> bool:
	var p := dm.global_position
	var v := pj - p
	var misma := absf(v.y) < 1.6
	v.y = 0.0
	var l := v.length()
	var frente := -dm.global_basis.z
	# su madre anda cerca: se le eriza la espalda
	var ma: GwMadre = dm.juego.madre
	if ma and dm._t_hueco <= 0.0 and ma.visible and not ma.mansa and _libre("escalofrio", 0.0) and ma.global_position.distance_to(p) < 6.5 and absf(ma.global_position.y - p.y) < 1.6:
		return hace("escalofrio", 150.0)
	var alerta: bool = dm.estado == GwDamian.S.INVESTIGA or dm._atento > 0.3 or dm.mente and dm.mente.sospecha > 0.5
	# una puerta delante y sospecha algo: primero la cabeza
	if alerta and dm.velocity.length() > 0.3 and _libre("asoma_d", 0.0):
		for d in dm.juego.puertas.puertas:
			if not d["abierta"] or d == _puerta:
				continue
			var c: Vector3 = dm.juego.puertas.centro(d)
			var w := Vector3(c.x - p.x, 0, c.z - p.z)
			if absf(c.y - 1.1 - p.y) < 0.6 and w.length() > 0.75 and w.length() < 1.25 and w.normalized().dot(frente) > 0.85:
				_puerta = d
				return hace("asoma_d", 22.0)
	if dm._t_hueco > 0.0:
		return false          # en una puerta no se queda
	# le siguen los pasos: se para y mira por encima del hombro
	if misma and l > 2.4 and l < 10.0 and frente.dot(v / maxf(l, 0.01)) < -0.35 and dm.velocity.length() > 0.3 and dm.estado != GwDamian.S.INVESTIGA and _libre("espera_2", 0.0):
		var pl: AetherPlayerFP = dm.presa()
		var oye := 0.10 if pl.moving > 0.12 and not pl.crouching else 0.025
		if _rnd() < oye:
			return hace("espera_2", 38.0)
	# entra en otra sala: la recorre con la vista
	var sala := String(dm.juego._donde(p))
	if sala != _sala:
		_sala = sala
		if _libre("espera_3", 0.0) and _rnd() < (0.55 if alerta else 0.22):
			return hace("espera_3", 50.0)
	# y si no pasa nada, de tarde en tarde cambia de pierna, se seca el sudor o se cruje el cuello
	if descanso <= 0.0 and dm.velocity.length() < 0.1 and _rnd() < 0.05:
		var q: String = ["espera_1", "seca_cara", "truena", "espera_3"][dm._rng.randi() % 4]
		if float(frio.get(q, 0.0)) <= 0.0:
			return hace(q, 150.0)
	return false

func _suena() -> void:
	match que:
		"jadea":
			for s in [0.5, 1.7, 2.9, 4.1]:
				if _pasa(s):
					_son("damian_resp", 0.0 - s, 20.0, 1.18 - s * 0.05, 1.3)
			if _pasa(0.6):
				dm.partida.consejo("jadea", "Está sin aliento. Es un buen momento para poner distancia.")
		"rie":
			if _pasa(0.9):
				_son("damian_risa", -9.0, 16.0, 0.78)
			elif _pasa(2.4):
				_son("damian_resp", -6.0, 14.0, 1.1)
		"sacude":
			for s: float in [0.52, 0.98]:
				if _pasa(s):
					_son("gw_sabana", -4.0, 16.0, 1.7, 0.9)
					_son("goteo", -2.0, 14.0, 1.3, 0.1)
		"limpia_arma":
			for s in [1.0, 1.55, 2.1]:
				if _pasa(s):
					_son("cortina", -9.0, 14.0, 1.4, 1.0)
		"seca_cara":
			if _pasa(0.8):
				_son("damian_resp", -5.0, 14.0, 0.95)
			elif _pasa(1.4):
				_son("impacto_tela", -10.0, 12.0, 1.3)
		"truena":
			if _pasa(1.0) or _pasa(1.5) or _pasa(2.35):
				_son("huesos", -1.0, 20.0, dm._rng.randf_range(1.2, 1.5), 1.3)
		"espera_1":
			if _pasa(1.75):
				_son("huesos", -4.0, 16.0, 1.25)
			elif _pasa(3.4):
				_son("damian_resp", -7.0, 14.0, 0.8)
		"espera_2":
			if _pasa(0.3):
				_son("crujido", -2.0, 16.0, 0.9, 0.1)
				dm.partida.pulso(dm.global_position, 0.7, Color(0.85, 0.5, 0.12))
				dm.partida.consejo("atras", "Se ha parado: va a mirar atrás. Quítate de en medio.")
		"espera_3":
			if _pasa(0.8):
				_son("damian_olfatea", -7.0, 16.0)
		"escalofrio":
			if _pasa(0.7):
				_son("damian_resp", -2.0, 16.0, 1.3)
			elif _pasa(1.6):
				_son("tintineo", -12.0, 12.0, 0.8, 0.9)
		"asoma_d":
			if _pasa(0.9):
				_son("damian_resp", -6.0, 14.0, 0.85)

# ---- los andares
## Cansado de correr, pesado y corto; si sospecha, con cuidado y mirando a los lados.
func andar(v: float) -> String:
	if dm.prisa > 1.0 or dm.carga != "" or dm.model.arma == "motosierra" or v > 1.7:
		return ""
	if cansado > 0.0:
		return "anda_2"
	if dm.estado == GwDamian.S.INVESTIGA or dm._atento > 0.45 and dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE]:
		return "anda_3"
	return ""

## Lo que tarda de más con cada uno.
func paso(v: float) -> float:
	match andar(v):
		"anda_2":
			return 0.74
		"anda_3":
			return 0.68
	return 1.0
