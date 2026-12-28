class_name GwMadreGestos
extends RefCounted
## LO QUE HACE ELLA CUANDO CREE QUE NADIE LA VE, y cómo se le nota lo que siente. Dos quietudes no bastaban: ahora se mece con la cabeza
## caída, se mira las manos que ardieron, se araña si tiene hambre o rabia, algo se le mueve dentro… y apoya la frente en la puerta que
## tienes cerrada. Cada una por algo.
const UNA_VEZ := ["ladea", "manos", "arana", "convulsion", "frente", "a_medias"]
var ma: GwMadre
var frio := {}
var hechos := {}
var _que := ""
var _ta := 0.0
var _ult := ""

func _init(m: GwMadre) -> void:
	ma = m

func _son(n: String, db: float, lejos: float, tono := 1.0, alto := 1.5) -> void:
	ZarekSonido.en(ma, n, ma.global_position + Vector3(0, alto, 0), db, lejos, tono)

func toca(q: String, seg: float) -> bool:
	if float(frio.get(q, 0.0)) > 0.0 or not ma.anim.has_animation(q):
		return false
	frio[q] = seg
	hechos[q] = int(hechos.get(q, 0)) + 1
	if OS.get_environment("GW_VER_MENTE") != "" or OS.get_environment("GW_VER_GESTOS") != "":
		print("ELLA gesto %s · %s" % [q, ma.global_position])
	return true

## Se para en un sitio suyo: ¿qué hace ahí?
func pose(q: String) -> String:
	if not q in ["quieta", "quieta2"] or ma._ci.has("paso"):
		return q
	var l := []
	if not ma.mente.quemas.is_empty() or ma.trato and ma.trato.hechos.get("se_tapa", 0) > 0:
		l.append_array(["manos", "manos"])
	var ru: GwRutina = ma.partida.relato.rutina
	if ru and ru.enfado > 0 or ma.mente.miedo > 0.5:
		l.append_array(["arana", "arana"])
	l.append_array(["balancea", "balancea", "convulsion", "manos", q, q, "arana"])
	l.shuffle()
	for x: String in l:
		if x != _ult and (x in ["quieta", "quieta2", "balancea"] or toca(x, 80.0)):
			_ult = x
			return x if ma.anim.has_animation(x) else q
	return q

## Cada fotograma: los sonidos de lo que hace y, cuando una acaba, a otra cosa (nunca congelada en el último fotograma).
func tick(delta: float) -> void:
	for k in frio:
		frio[k] = maxf(0.0, float(frio[k]) - delta)
	var a := String(ma.anim.current_animation)
	var s := ma.anim.current_animation_position if a != "" else 0.0
	if a != _que:
		if a == "" and _que in UNA_VEZ:
			ma.model.haz("quieta" if _que != "manos" else "balancea", 0.5)
			a = String(ma.anim.current_animation)
			s = 0.0
		_que = a
		_ta = -1.0
	if not a in UNA_VEZ and a != "balancea":
		return
	var pasa := func(x: float) -> bool: return _ta < x and s >= x
	match a:
		"balancea":
			if pasa.call(1.7) or pasa.call(5.1):
				_son("crujido", -8.0, 14.0, 0.7, 0.1)
		"ladea":
			if pasa.call(2.2):
				_son("huesos", -3.0, 20.0, 0.7)
			elif pasa.call(4.1) or pasa.call(4.4):
				_son("huesos", 3.0, 24.0, 1.1)
				ma.model.gesto("sonrisa", 12)
			elif pasa.call(5.4):
				_son("huesos", 5.0, 26.0, 1.4)
		"manos":
			if pasa.call(1.8):
				_son("madre_gime", -10.0, 14.0, 1.15)
				ma.model.gesto("pena", 3)
			elif pasa.call(5.7):
				ma.model.gesto("seria", 6)
		"arana":
			if pasa.call(1.05) or pasa.call(1.85) or pasa.call(2.45) or pasa.call(2.98):
				_son("gw_rascar", -4.0, 16.0, 1.5, 1.1)
			if pasa.call(1.0):
				ma.model.gesto("gruñe", 5)
			elif pasa.call(3.7):
				ma.model.gesto("seria", 4)
		"convulsion":
			if pasa.call(0.25) or pasa.call(0.8) or pasa.call(1.3):
				_son("huesos", 4.0, 24.0, ma._rng.randf_range(0.8, 1.2))
				ma.model.gesto("tic", 24)
			if pasa.call(0.3):
				_son("madre_gime", -2.0, 20.0, 0.62)
			elif pasa.call(1.9):
				ma.model.gesto("seria", 8)
		"frente":
			if pasa.call(1.2) or pasa.call(1.42):
				_son("impacto_tela", -2.0, 14.0, 0.8, 1.36)
				_son("golpe_madera", -14.0, 14.0, 1.5, 1.36)
			elif pasa.call(2.3):
				_son("golpe_madera", -9.0, 16.0, 1.0)
				_son("aliento", 1.0, 13.0, 0.7)
			elif pasa.call(3.1):
				_son("gw_rascar", -4.0, 16.0, 0.8, 1.2)
			elif pasa.call(5.4):
				_son("aliento", -3.0, 12.0, 0.8)
		"a_medias":
			if pasa.call(1.4) or pasa.call(1.8):
				_son("huesos", 0.0, 20.0, 0.9)
			elif pasa.call(4.4):
				_son("paso_madera", -6.0, 14.0, 0.7, 0.05)
	_ta = s

# ---------------------------------------------------------------- al otro lado de la puerta
var puerta := {}             # la puerta en la que está apoyada
var _oido := 0.0
## Evan está en una sala con una puerta cerrada: ella está al otro lado. Se oyen las palmas, la frente y la respiración; por debajo, su sombra.
## Si se está quieto, se va. Si anda o enciende algo, abre.
func tras_la_puerta() -> bool:
	if juego_puertas() == null or not ma.anim.has_animation("frente"):
		return false
	var pl: AetherPlayerFP = ma.juego.player
	var pj := pl.global_position
	var mejor := {}
	var mp := Vector3.INF
	var md := 99.0
	for d in juego_puertas().puertas:
		if d["abierta"] or d.get("exterior", false) or d.get("atrancada", false) or d.get("suya", false) or String(d["k"]) in ["secreta", "principal"] or (d["nodos"] as Array).size() != 1:
			continue
		if d.get("sellada", false) or d.get("cadena", false) or d.has("bloqueo") or not (d["cerrojo"] as Dictionary).is_empty() and not bool(d.get("libre", false)):
			continue
		var c: Vector3 = juego_puertas().centro(d)
		var w := Vector3(pj.x - c.x, 0, pj.z - c.z)
		if absf(c.y - 1.1 - pj.y) > 0.5 or w.length() < 1.3 or w.length() > 6.0 or w.length() > md:
			continue
		var n := Vector3(float(d["n"][0]), 0, float(d["n"][1])).normalized()
		if w.dot(n) > 0.0:
			n = -n          # hacia el lado de ella
		if absf(w.normalized().dot(n)) < 0.35:
			continue
		var p := Vector3(c.x, pj.y, c.z) + n * 0.535
		# ella tiene que caber, Evan estar de verdad en la sala de la puerta y no verla por otro sitio
		if not ma._pisa(p + n * 0.12) or ma._a_tiro(p) or ma._fuera_de_casa(p) or not ma._libre(pl.camera.global_position, c - n * 0.35 + Vector3(0, 0.4, 0)):
			continue
		mejor = d
		mp = Vector3(p.x, ma._ok.y, p.z)
		md = w.length()
	if mejor.is_empty():
		return false
	puerta = mejor
	_oido = 0.0
	ma._corta_retro()
	ma._endereza()
	ma._planta = ma.juego.damian._planta_de(pj.y + 0.1)
	ma.global_position = mp
	var c2: Vector3 = juego_puertas().centro(mejor)
	ma.rotation.y = atan2(c2.x - mp.x, c2.z - mp.z)
	ma._ci = {"lv": ma._planta, "p": mp, "m": c2, "que": "frente", "t": 7.9, "puerta": true}
	ma._t_act = -1.0
	ma._t_ci = 0.0
	hechos["frente"] = int(hechos.get("frente", 0)) + 1
	ma.model.haz("quieta", 0.0)
	if ma.juego.ambiente:
		ma.juego.ambiente.callar(9.0)
	if ma.juego.evan:
		ma.juego.evan.asustar(0.8)
	ma.partida.vibrar(140, 0.5)
	ma.partida.consejo("puerta_ella", "Está al otro lado de la puerta. Quieto. Si no te oye, se irá.")
	return true

func juego_puertas() -> GwPuertas:
	return ma.juego.puertas

## Mientras está apoyada en ella. true = ya no (ha abierto o se la han abierto).
func puerta_tick(delta: float) -> bool:
	if puerta.is_empty() or not ma._ci.has("puerta"):
		puerta = {}
		return false
	if puerta["abierta"]:
		puerta = {}
		ma.model.haz("quieta", 0.12)
		return false          # el trato se encarga: la tiene a un palmo
	var pl: AetherPlayerFP = ma.juego.player
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	_oido = maxf(0.0, _oido + delta * (1.6 if v > 3.4 else (0.55 if v > 1.2 and not pl.crouching else -0.25)))
	if _oido > 1.0 and ma.trato.activa() and not ma.partida.a_salvo_de_ella():
		var d := puerta
		puerta = {}
		ma._ci = {}
		ma._t_act = -1.0
		ma.trato._apunta("puerta")
		juego_puertas().abrir(d, true, ma.global_position, 0.0, true)
		ma.model.gesto("grito", 14)
		_son("madre_gime", 6.0, 28.0, 0.7)
		ma.partida.vibrar(320, 1.0)
		ma.trato._viene(false)
		return true
	return false
