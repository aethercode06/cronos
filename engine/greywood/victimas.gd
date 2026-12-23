extends Node3D
class_name GwVictimas
## Los que estuvieron antes: cuatro historias que se pueden seguir o no. Cada una son unas cuantas huellas por la casa y
## el bosque (papeles, unas botas, una gorra) y un final: encontrar a esa persona y hacer algo por ella. Lo que dejan
## sirve para siempre (`PREMIO`), y en el encierro, si descansan los cuatro, ayudan una vez.

const ELLOS := {
	"tomas": {"n": "TOMÁS", "quien": "volvió la primera noche", "premio": "Su cinturón: puedes llevar tres piezas de cada.",
		"pasos": [
			["Una tarjeta con su nombre", "TOMÁS, con la letra redonda de un niño. La han usado más de una vez: tiene manchas de salsa.\n\nDetrás, a lápiz, con la suya:\n\n«Toc, toc. ¿Quién es? El postre.\n\nTercera planta, almacenes. La puerta cierra bien. Ahí no mira».", "Cocina", "greywood/hogar/carta_abierta", "LEER", ""],
			["El último chiste", "«¿Qué le dice un sordo a una casa que grita?\n\nNo se me ha ocurrido el final.\n\nAhora no oigo nada. Es casi agradable. Bajo al pozo, al oeste. Allí no me pueden llamar».", "Almacenes", "greywood/hogar/papeles_suelo", "LEER", "Los almacenes de la tercera planta"],
			["Su reloj", "Está sentado contra la pared, con las manos sobre las rodillas, como quien espera un autobús. El reloj se le paró a las cuatro y diez.\n\nDentro de la tapa: «Para Tomás, que siempre llega».\n\nEl cinturón de herramientas todavía aguanta.", "@pozo", "", "COGER SU RELOJ", "El pozo, al oeste. Hace falta una cuerda"]]},
	"nora": {"n": "NORA", "quien": "volvió la segunda noche", "premio": "Pisas como ella: se te oye mucho menos.",
		"pasos": [
			["Cuaderno de Nora", "«Hechos. Me acosté en mi cama. He despertado aquí, en pijama, con las botas puestas y bien atadas. Yo no hago ese nudo.\n\nHe marcado el camino con cinta roja. Alguien la cambia de árbol cuando no miro.\n\nTiene que haber una explicación».", "@campa", "zarek/objetos/obj_old_book_2", "LEER", "Un campamento, al este, pasados los coches viejos"],
			["Sus botas", "Unas botas de monte, secándose. Por dentro, cosido: NORA.\n\nAl lado, un papel con letra de niño:\n\n«No te bayas. Mamá dice que te quedes a cenar».", "Lavadero", "zarek/objetos/ropa_boots", "COGER LAS BOTAS", "El lavadero, donde se seca la ropa"],
			["Su mochila", "Vacía, lavada y doblada en cuadrado. En un bolsillo se le olvidó una hoja:\n\n«He encontrado una tumba pequeña. Tiene dos fechas y son la misma. Le he visto hace un rato cruzar el patio.\n\nYa no busco explicaciones. He puesto la mano en la piedra. De un ojo no veo, y con el otro la veo a ella».", "@cobertizo", "greywood/objetos/o_mochila", "MIRAR LA MOCHILA", "El cobertizo de Damian. La llave la lleva él"],
			["La cruz de Nora", "Dejas las botas juntas, con las puntas hacia el camino. Las atas con su nudo.", "@tumba", "", "DEJAR SUS BOTAS", "Tres montones de tierra, al oeste, siguiendo las cintas"]]},
	"abel": {"n": "ABEL", "quien": "volvió la tercera noche", "premio": "Su plano: las piezas que quedan salen en el mapa.",
		"pasos": [
			["Los carretes de Abel", "Una caja con sus carretes. En la tapa, una lista con su letra: «Tomás. Nora. Evan. Yo».\n\nMás abajo, otra vez: «Tomás. Nora. Evan. Yo. Tomás. Nora. Evan. Yo». Toda la caja, por dentro y por fuera. Le falta alguien y no sabe quién.", "Vestíbulo y escalera principal", "greywood/hogar/cartas_correo", "MIRAR LA CAJA", ""],
			["Una carta para él", "Es de Abel para Abel:\n\n«Si no sabes por qué estás llorando, lee esto. La foto salió con cinco. A la quinta la conocías. Te reías con ella.\n\nHe puesto la mano en la piedra y se me ha ido quién era. Pero a los demás ya no se les irá».", "Biblioteca", "greywood/hogar/carta_abierta", "COGER LA CARTA", "La biblioteca, entre los libros del padre"],
			["Su gorra", "Su gorra. Dentro, un plano de la casa a lápiz, con cruces donde hay cosas.\n\n«Damian dice que puedo quedarme, que tengo un sitio debajo del cobertizo. Es amable. No recuerdo por qué debería irme».", "Buhardilla", "zarek/objetos/ropa_sunday_hat", "MIRAR LA GORRA", "La buhardilla"],
			["La carta, entregada", "Se la dejas en las manos, por encima de la tela. Ahora alguien sabe por qué lloraba.", "@foso", "", "DEJARLE LA CARTA", "Debajo del cobertizo"]]},
	"ines": {"n": "INÉS", "quien": "se quedó para que saliéramos", "premio": "Lo que ella sabía: aguantas más la respiración y las vendas curan más.",
		"pasos": [
			["Instrucciones", "La misma letra que en la pared:\n\n«Dos pastillas, y Damian se sienta. Cuatro en su plato, y duerme. A ella no le hacen nada.\n\nNo es malo. Hace lo que cree que haría un buen hijo».", "Baño de los padres", "greywood/hogar/libro_abierto", "LEER", ""],
			["Una correa", "De cuero, para una muñeca pequeña. No está rota: la hebilla está abierta, y alguien ha forrado el cuero con un trozo de manta para que no rozara.\n\nEn el forro, a lápiz: «Le he pedido que no me lleve abajo. Dice que preguntará a mamá».", "Pasillo del sótano", "greywood/hogar/cinturones", "MIRAR LA CORREA", "El pasillo del sótano, cerca de donde el padre tuvo encadenada a la madre"],
			["El armario hueco", "Un pelo largo y oscuro enganchado en el marco. El fondo del armario suena a hueco.", "@armario", "", "MIRAR EL ARMARIO", "El dormitorio de los padres"],
			["Descansa", "Está sentada en la cama, encogida, como si se hubiera quedado dormida esperando. Alguien la ha peinado. En la mesa hay un vaso de agua limpia: él se lo cambia cada noche.\n\nLe echas la manta por los hombros, como hacía ella contigo.", "@cuarto", "", "TAPARLA", "Detrás del armario"]]}}
const ORDEN := ["tomas", "abel", "nora", "ines"]

var juego: Node3D
var partida: GwPartida
var hallado := {}            # id -> [bool]
var cosas: Array = []        # {id, i, p, n}
var ayudaron := false
var _rng := RandomNumberGenerator.new()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	if not GwPartida.VIEJA:
		return
	_rng.randomize()
	var fijos := {"@pozo": GwLugares.CIST + Vector3(0.0, 0.6, -2.0), "@campa": GwLugares.CAMPA + Vector3(-0.35, 0.02, 0.1), "@cobertizo": Vector3(28.75, 0.9, -8.9),
		"@tumba": GwLugares.TUMBAS + Vector3(-1.9, 0.5, -0.8), "@foso": GwLugares.FOSO + Vector3(3.4, 0.35, 0.0), "@armario": Vector3(-4.75, 5.5, 2.7), "@cuarto": GwLugares.CUARTO + Vector3(0.95, 0.75, 0.3)}
	for id in ELLOS:
		var l := []
		var ps: Array = ELLOS[id]["pasos"]
		for i in ps.size():
			l.append(false)
			var s: Array = ps[i]
			var q: Vector3 = fijos[s[2]] if String(s[2]).begins_with("@") else partida.armas.sitio(String(s[2]))
			if q == Vector3.INF:
				q = partida.armas.suelo("Lavadero")
			var n: Node3D = null
			if String(s[3]) != "":
				var padre: Node3D = partida.lugares.salas["Cobertizo"] if s[2] == "@cobertizo" else self
				n = partida.lugares._pon(String(s[3]), q + Vector3(0, 0.004, 0), _rng.randf() * TAU, 0.34 if "mochila" in String(s[3]) else (0.26 if "boots" in String(s[3]) else 0.0), padre)
			cosas.append({"id": id, "i": i, "p": q + Vector3(0, 0.08, 0), "n": n})
		hallado[id] = l
	print("GW víctimas: %d huellas" % cosas.size())

func hecho(id: String) -> bool:
	return hallado.has(id) and (hallado[id] as Array).all(func(x): return x)

func todos() -> bool:
	return ORDEN.all(func(id): return hecho(id))

func cuantas(id: String) -> int:
	return (hallado.get(id, []) as Array).count(true)

## Los finales de Nora, Abel e Inés piden haber seguido su historia.
func _falta_antes(c: Dictionary) -> bool:
	var n: int = ELLOS[c["id"]]["pasos"].size()
	return c["id"] != "tomas" and int(c["i"]) == n - 1 and cuantas(c["id"]) < n - 1

func puntos() -> Array:
	var r := []
	var ap: Vector3 = juego.player.global_position
	for c in cosas:
		if hallado[c["id"]][c["i"]] or (c["p"] as Vector3).distance_squared_to(ap) > 16.0:
			continue
		var s: Array = ELLOS[c["id"]]["pasos"][c["i"]]
		r.append({"k": "victima", "c": c, "p": c["p"], "r": 2.2, "peso": 0.6, "txt": "MIRAR" if _falta_antes(c) else s[4]})
	return r

func usar(o: Dictionary) -> void:
	var c: Dictionary = o["c"]
	var id := String(c["id"])
	if _falta_antes(c):
		juego.aviso({"nora": "Una cruz con un nombre: NORA. No puedo irme así. Tiene que haber algo suyo en la casa.", "abel": "Alguien envuelto con cuidado, como un regalo. Es Abel. Debería traerle algo suyo.", "ines": "Es ella. Antes necesito saber qué le hicieron aquí."}[id])
		return
	hallado[id][c["i"]] = true
	if c["n"]:
		(c["n"] as Node3D).queue_free()
		c["n"] = null
	var s: Array = ELLOS[id]["pasos"][c["i"]]
	ZarekSonido.en(juego, "pagina", c["p"], -4.0, 8.0)
	juego.historia.nota_extra("%s_%d" % [id, int(c["i"])], "%s · %s" % [ELLOS[id]["n"], s[0]], String(s[1]))
	match "%s%d" % [id, int(c["i"])]:
		"tomas0", "tomas1":
			partida.refugio.descubrir()
		"tomas2":
			get_tree().create_timer(2.5, false).timeout.connect(partida.lugares.subir_cuerda)
		"ines0":
			partida.inventos.aprende_nota("pastillas")
		"ines3":
			var ma := partida.lugares._pon("zarek/kit/manta", GwLugares.CUARTO + Vector3(1.3, 0.56, 0.75), 0.0, 0.0, partida.lugares.salas["Cuarto escondido"])
			if ma:
				ma.scale = Vector3(1.0, 2.8, 1.45)
		"ines2":
			juego.historia.marcas["armario_hueco"] = true
	if hecho(id):
		_descansa(id, c["p"])
	partida.guardar()

## Una vela que nadie ha encendido, y un suspiro.
func _descansa(id: String, p: Vector3) -> void:
	get_tree().create_timer(0.8, false).timeout.connect(func():
		ZarekSonido.en(juego, "aliento", p + Vector3(0, 0.5, 0), 0.0, 12.0, 1.15)
		var q := p
		var h: Dictionary = juego.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0.55, 0.4, 0.35), p + Vector3(0.55, -1.6, 0.35), 1))
		if not h.is_empty():
			q = h["position"]
		partida.lugares._cirio(q, self, 0.12, 0.8)
		juego.aviso("%s. %s" % [String(ELLOS[id]["n"]).capitalize(), ELLOS[id]["premio"]])
		if id == "ines":
			partida.inventos.llevo["pastillas"] = mini(3, int(partida.inventos.llevo["pastillas"]) + 1)
		if todos():
			get_tree().create_timer(9.0, false).timeout.connect(func(): juego.aviso("Los cuatro descansan. Por un momento la casa no hace ningún ruido.")))

# lo que cambia para siempre
func sigilo() -> float:
	return 0.55 if hecho("nora") else 1.0
func tope() -> int:
	return 3 if hecho("tomas") else 2
func plano() -> bool:
	return hecho("abel")
func aire() -> float:
	return 1.5 if hecho("ines") else 1.0

## El encierro: cuando Damian está a punto de alcanzarte, le agarran.
func tick(_delta: float) -> void:
	if ayudaron or not partida.climax.encierro or not todos():
		return
	var dm: GwDamian = juego.damian
	if dm and dm.visible and dm.global_position.distance_to(juego.player.global_position) < 2.6 and dm.estado == GwDamian.S.PERSIGUE:
		ayudaron = true
		dm.cegar(6.0)
		ZarekSonido.en(juego, "aliento", dm.global_position + Vector3(0, 1.5, 0), 6.0, 24.0, 0.9)
		juego.aviso("Algo le sujeta de la chaqueta. Cuatro pares de manos. Detrás de él no hay nadie.")
		partida.vibrar(200, 0.6)

func siguiente(id: String) -> String:
	var ps: Array = ELLOS[id]["pasos"]
	for i in ps.size():
		if not hallado[id][i]:
			return String(ps[i][5])
	return ""

func estado() -> Dictionary:
	return {"h": hallado.duplicate(true), "ay": ayudaron}

func aplicar(s: Dictionary) -> void:
	ayudaron = bool(s.get("ay", false))
	var h: Dictionary = s.get("h", {})
	for id in hallado:
		for i in mini((hallado[id] as Array).size(), Array(h.get(id, [])).size()):
			hallado[id][i] = bool(h[id][i])
	for c in cosas:
		if hallado[c["id"]][c["i"]] and c["n"]:
			(c["n"] as Node3D).queue_free()
			c["n"] = null
