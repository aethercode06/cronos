extends Node3D
class_name GwHambre
## El hambre. Desde la cena nada la quita. Sube sola toda la noche; a partir de la mitad las tripas suenan, y Damian las
## oye. Beber agua de un grifo las calla un rato (pero el grifo se oye). Comer lo que hay en la casa cura y quita el
## hambre de golpe… y cuenta: la primera vez todavía tiene perdón; con más, el final ya no puede ser el mismo.
## No hay barra: cuanta más hambre, más se oye, y mejor se ve y se huele la comida.

const TINTA_LUZ := Color(1.0, 0.66, 0.34)
const COMIDA := {"olla": "la olla", "cacerolas": "la cacerola", "platos_sucios": "las sobras", "sarten": "la sartén", "cuenco": "el cuenco", "plato_comido": "el plato"}
const PERDON := 1            # hasta aquí todavía se puede volver atrás
const PIENSA := {38: "Tengo hambre. No es hambre de comer.", 58: "Me suenan las tripas. En esta casa eso se oye.", 80: "Huele a cena. Ha olido a cena todo el rato."}

var juego: Node3D
var partida: GwPartida
var h := 20.0
var comido := 0
var agua := 0.0              # segundos que siguen calladas
var platos: Array = []       # {p, n, lleno, t, que}
var grifos: Array = []
var _t_tripa := 20.0
var _olido := {}
var _luz: OmniLight3D
var _t_sel := 0.0
var _dicho := {}
var _rng := RandomNumberGenerator.new()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	if not GwPartida.VIEJA:
		return
	_rng.randomize()
	var l := GwLleno.leer()
	if not l.is_empty():
		var hogar: Array = l["hogar"]
		for c in l["cosas"]:
			var m := String(hogar[int(c[0])]) if int(c[0]) < hogar.size() else ""
			var q := Vector3(float(c[1]), float(c[2]), float(c[3]))
			if m == "lavabo":
				grifos.append(q + Vector3(0, 0.95, 0))
			elif COMIDA.has(m):
				# a mano, y no todo junto
				var suelo := [-2.6, 0.8, 4.4, 7.9].filter(func(y): return q.y - y > -0.1 and q.y - y < 1.35)
				if suelo.is_empty() or platos.any(func(x): return (x["p"] as Vector3).distance_to(q) < 2.4):
					continue
				platos.append({"p": q + Vector3(0, 0.08, 0), "lleno": true, "t": 0.0, "que": COMIDA[m], "n": null})
	# los cinco platos de la mesa, servidos
	for x in [6.0, 7.5, 9.0]:
		servir(Vector3(x, 1.578, 4.86), "el plato")
	for x in [6.0, 7.5]:
		servir(Vector3(x, 1.578, 6.14), "el plato")
	_luz = OmniLight3D.new()
	_luz.light_color = TINTA_LUZ
	_luz.omni_range = 1.5
	_luz.light_energy = 0.0
	_luz.shadow_enabled = false
	_luz.visible = false
	add_child(_luz)
	print("GW hambre: %d platos, %d grifos" % [platos.size(), grifos.size()])

## Un plato hondo con el guiso, echando vapor.
func servir(p: Vector3, que: String) -> Dictionary:
	var n: Node3D = null
	if ResourceLoader.exists("res://greywood/objetos/guiso.glb"):
		n = (load("res://greywood/objetos/guiso.glb") as PackedScene).instantiate()
		add_child(n)
		n.global_position = p
		n.rotation.y = _rng.randf() * TAU
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).visibility_range_end = 16.0
	var d := {"p": p + Vector3(0, 0.08, 0), "lleno": true, "t": 0.0, "que": que, "n": n}
	platos.append(d)
	return d

func puntos() -> Array:
	var r := []
	var o: Vector3 = juego.player.camera.global_position
	for x in platos:
		if x["lleno"] and (x["p"] as Vector3).distance_squared_to(o) < 9.0:
			var ya: bool = _olido.has(x["p"])
			r.append({"k": "comer", "x": x, "p": x["p"], "r": 1.8, "peso": 1.0 if h < 58.0 else 0.75, "txt": "COMER" if ya else "OLER " + String(x["que"]).to_upper()})
	for g in grifos:
		if (g as Vector3).distance_squared_to(o) < 9.0 and agua < 100.0:
			r.append({"k": "beber", "p": g, "r": 1.7, "peso": 0.85, "txt": "BEBER AGUA"})
	return r

func usar(o: Dictionary) -> void:
	if o["k"] == "beber":
		beber(o["p"])
		return
	var x: Dictionary = o["x"]
	if not _olido.has(x["p"]):
		_olido[x["p"]] = true
		juego.aviso(["Está caliente. Alguien acaba de servirlo.", "Huele como la cocina de tu casa. Tú nunca has tenido una cocina así.", "Carne, laurel y algo dulce. Se te llena la boca de agua.", "Sabes lo que es. La mano ya se ha movido."][mini(comido + (0 if h < 60.0 else 1), 3)])
		return
	comer(x)

func comer(x: Dictionary) -> void:
	x["lleno"] = false
	x["t"] = 0.0
	if x["n"]:
		(x["n"] as Node3D).visible = false
	h = maxf(0.0, h - 65.0)
	comido += 1
	partida.salud = minf(100.0, partida.salud + 40.0)
	partida.sangrando = false
	ZarekSonido.en(juego, "gw_loza", x["p"], -6.0, 10.0)
	for i in 3:
		get_tree().create_timer(0.7 + i * 0.6, false).timeout.connect(func(): ZarekSonido.en(juego, "carne", juego.player.camera.global_position, -14.0, 4.0, _rng.randf_range(1.2, 1.5)))
	juego.aviso(["Está buenísimo. Se te saltan las lágrimas. Una vez todavía tiene perdón. Dos, no.",
		"No preguntas qué es. Rebañas el plato. En el comedor, una silla se arrima a la mesa.",
		"Ya no la notas. Al hambre. Tampoco los pies, ni el frío.",
		"Comes de pie, con las manos. Alguien, en alguna parte, está muy contento."][mini(comido - 1, 3)])
	# ella lo nota
	if juego.madre and juego.madre.suelta:
		juego.madre.t_proxima = minf(juego.madre.t_proxima, 14.0)
	if juego.entidad and juego.entidad.estado == GwEntidad.E.LEJOS:
		juego.entidad._dur = minf(juego.entidad._dur, juego.entidad._t_est + 6.0)
	partida.guardar()

func beber(p: Vector3) -> void:
	agua = 150.0
	if juego.evan:
		juego.evan.mano.toca(p, 1.4)
	ZarekSonido.en(juego, "grifo", p, -6.0, 12.0)
	juego.aviso("Agua helada, con sabor a hierro. No quita el hambre, pero la calla un rato.")
	if juego.damian:
		juego.damian.oir(p, 8.0)

func tick(delta: float) -> void:
	var dif: int = partida.dif
	# unos 45 minutos de cero a cien en normal
	h = minf(100.0, h + delta * 0.037 * [0.75, 1.0, 1.2, 1.4][dif])
	agua = maxf(0.0, agua - delta)
	for k in PIENSA:
		if h >= float(k) and not _dicho.has(k):
			_dicho[k] = true
			if not partida.preso and juego.historia.escondido.is_empty():
				juego.aviso(PIENSA[k])
	# Damian vuelve a servir lo que falta, cuando no estás
	for x in platos:
		if not x["lleno"]:
			x["t"] = float(x["t"]) + delta
			if float(x["t"]) > 240.0 and (x["p"] as Vector3).distance_to(juego.player.global_position) > 9.0:
				x["lleno"] = true
				_olido.erase(x["p"])
				if x["n"]:
					(x["n"] as Node3D).visible = true
	# las tripas
	if h > 55.0 and agua <= 0.0:
		_t_tripa -= delta
		if _t_tripa <= 0.0:
			_t_tripa = lerpf(48.0, 20.0, (h - 55.0) / 45.0) * _rng.randf_range(0.8, 1.25)
			tripas()
	juego.player.stamina_max = 9.0 * (1.0 if h < 78.0 else 0.8)
	# la comida se ve mejor cuanta más hambre
	_t_sel -= delta
	if _t_sel <= 0.0:
		_t_sel = 0.5
		var o: Vector3 = juego.player.camera.global_position
		var md := 6.0
		var q := Vector3.INF
		if h > 45.0:
			for x in platos:
				if x["lleno"] and (x["p"] as Vector3).distance_to(o) < md:
					md = (x["p"] as Vector3).distance_to(o)
					q = x["p"]
		_luz.set_meta("si", q != Vector3.INF)
		if q != Vector3.INF:
			_luz.global_position = q + Vector3(0, 0.35, 0)
			_luz.visible = true
	var obj := clampf((h - 45.0) / 55.0, 0.0, 1.0) * 0.9 if _luz.get_meta("si", false) else 0.0
	_luz.light_energy = move_toward(_luz.light_energy, obj, delta * 0.4)
	if _luz.light_energy <= 0.0:
		_luz.visible = false

func tripas() -> void:
	var o: Vector3 = juego.player.camera.global_position + Vector3(0, -0.6, 0)
	ZarekSonido.en(juego, "gw_tripas", o, lerpf(-8.0, 0.0, (h - 55.0) / 45.0), 12.0, _rng.randf_range(0.9, 1.08))
	partida.vibrar(90, 0.3)
	if juego.damian:
		juego.damian.oir(o, 3.5 + (h - 55.0) * 0.12)
		if not juego.historia.escondido.is_empty() and h > 70.0 and juego.damian.global_position.distance_to(o) < 3.5:
			juego.damian.oir_escondido()

## Los platos de la mesa del comedor.
func de_la_mesa() -> Array:
	return platos.filter(func(x): return x["n"] != null and Vector2((x["p"] as Vector3).x - 7.5, (x["p"] as Vector3).z - 5.5).length() < 3.0)

func quitar_mesa() -> void:
	for x in platos:
		x["lleno"] = false
		x["t"] = -99999.0
		if x["n"]:
			(x["n"] as Node3D).visible = false

func poner_mesa() -> void:
	for x in de_la_mesa():
		x["lleno"] = true
		(x["n"] as Node3D).visible = true

func perdonado() -> bool:
	return comido <= PERDON

func estado() -> Dictionary:
	return {"h": h, "c": comido, "d": _dicho.keys()}

func aplicar(s: Dictionary) -> void:
	h = float(s.get("h", 20.0))
	comido = int(s.get("c", 0))
	for k in s.get("d", []):
		_dicho[int(k)] = true
