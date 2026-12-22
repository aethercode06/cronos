extends Node3D
class_name GwVictimas
## Los que estuvieron antes: cuatro historias que se pueden seguir o no. Cada una son unas cuantas huellas por la casa y
## el bosque (papeles, unas botas, una gorra) y un final: encontrar a esa persona y hacer algo por ella. Lo que dejan
## sirve para siempre (`PREMIO`), y en la huida, si están las cuatro, ayudan una vez.

const ELLOS := {
	"tomas": {"n": "TOMÁS", "quien": "vino a arreglar el gas", "premio": "Su cinturón: puedes llevar tres piezas de cada.",
		"pasos": [
			["Parte de avería", "«Greywood. Fuga en la cocina. El cliente es un hombre muy grande que no se quita el saco de la cabeza. Dice que es por el polvo.\n\nNo me deja bajar a la caldera. Cobrar antes de irme».\n\nDetrás, a lápiz, la misma letra más apretada:\n\n«Tercera planta, almacenes. La puerta cierra bien. Ahí no mira».", "Cocina", "greywood/hogar/carta_abierta", "LEER", ""],
			["Nueve rayas", "«Nueve noches. Si hay luz, ella no entra. Si hago ruido, él sube.\n\nHoy bajo al pozo a por agua. Está al oeste, siguiendo las cintas rojas. He atado la cuerda dos veces».", "Almacenes", "greywood/hogar/papeles_suelo", "LEER", "Los almacenes de la tercera planta"],
			["Su reloj", "Parado a las cuatro y diez. En la tapa, por dentro: «Para Tomás, que siempre llega».\n\nEl cinturón de herramientas todavía aguanta.", "@pozo", "", "COGER SU RELOJ", "El pozo, al oeste. Hace falta una cuerda"]]},
	"nora": {"n": "NORA", "quien": "caminaba por el bosque", "premio": "Pisas como ella: se te oye mucho menos.",
		"pasos": [
			["Cuaderno de ruta", "«Día 4. He atado cintas rojas para volver. Alguien las ha ido cambiando de árbol.\n\nUn hombre me mira desde la linde. Le he saludado y se ha escondido, como un niño.\n\nSi llueve otra vez, pido techo en la casa».", "@campa", "zarek/objetos/obj_old_book_2", "LEER", "Un campamento, al este, pasados los coches viejos"],
			["Sus botas", "Unas botas de monte, secándose. Por dentro, cosido: NORA.\n\nAl lado, un papel con letra de niño:\n\n«No te bayas. Mamá dice que te quedes a cenar».", "Lavadero", "zarek/objetos/ropa_boots", "COGER LAS BOTAS", "El lavadero, donde se seca la ropa"],
			["Su mochila", "Vacía, lavada y doblada en cuadrado. En un bolsillo se le olvidó una hoja:\n\n«Pisa con el borde del pie. Así le oigo yo a él, y él a mí no».", "@cobertizo", "greywood/objetos/o_mochila", "MIRAR LA MOCHILA", "El cobertizo de Damian. La llave la lleva él"],
			["La cruz de Nora", "Dejas las botas juntas, con las puntas hacia el camino.", "@tumba", "", "DEJAR SUS BOTAS", "Tres montones de tierra, al oeste, siguiendo las cintas"]]},
	"abel": {"n": "ABEL", "quien": "traía las cartas", "premio": "Su plano: las piezas que quedan salen en el mapa.",
		"pasos": [
			["Una saca de correo", "Cartas de hace años, sin abrir. Todas para la policía. Todas del mismo remitente: Sra. Greywood.\n\nUna nota sujeta con una goma: «Abel, por favor. Esta vez no se las dé a mi marido».", "Vestíbulo y escalera principal", "greywood/hogar/cartas_correo", "MIRAR LAS CARTAS", ""],
			["La carta que no llegó", "«No estoy enferma. Hay algo que habla cuando duermo, y mi hijo ha empezado a contestarle.\n\nMi marido dice que lo arreglará él. Que no escriba más.\n\nSi lee esto, venga de día».", "Biblioteca", "greywood/hogar/carta_abierta", "COGER LA CARTA", "La biblioteca: el padre guardaba lo que quitaba"],
			["Su gorra", "La gorra de un cartero. Dentro, un plano de la casa a lápiz, con cruces.\n\n«Volví por las cartas. Era lo menos. El chico me ha visto. Dice que tiene un sitio para mí, debajo del cobertizo».", "Buhardilla", "zarek/objetos/ropa_sunday_hat", "MIRAR LA GORRA", "La buhardilla"],
			["La carta, entregada", "Se la dejas en las manos, por encima de la tela. Llega tarde. Pero llega.", "@foso", "", "DEJARLE LA CARTA", "Debajo del cobertizo"]]},
	"ines": {"n": "INÉS", "quien": "cuidaba a la madre", "premio": "Lo que ella sabía: aguantas más la respiración y las vendas curan más.",
		"pasos": [
			["Cuaderno de dosis", "«Dos pastillas, y la señora duerme. Cuatro, y duerme también el hijo, si se las pongo en la comida y no se las doy yo.\n\nLa señora me ha pedido que no le suelte las correas. Me lo pidió ella, con su voz».", "Baño de los padres", "greywood/hogar/libro_abierto", "LEER", ""],
			["Una correa", "De cuero, para una muñeca. No está rota: la hebilla está abierta.\n\nHay un papel metido en el forro: «No fue fuerza. La desabrochó él, porque ella se lo pidió llorando. No era ella».", "Pasillo del sótano", "greywood/hogar/cinturones", "MIRAR LA CORREA", "El pasillo del sótano, cerca de donde la tenían"],
			["El armario hueco", "Una cofia enganchada en el marco: INÉS. El fondo del armario suena a hueco.", "@armario", "", "MIRAR EL ARMARIO", "El dormitorio de los padres"],
			["Descansa", "La tapas con la manta, hasta la barbilla. En la pared, cuarenta y una rayas. En la mesa, el vaso de él, limpio: le traía agua cada noche. Nadie más sabía que estaba aquí.", "@cuarto", "", "TAPARLA", "Detrás del armario"]]},
}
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
	return (hallado[id] as Array).all(func(x): return x)

func todos() -> bool:
	return ORDEN.all(func(id): return hecho(id))

func cuantas(id: String) -> int:
	return (hallado[id] as Array).count(true)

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
		juego.aviso({"nora": "Una cruz con un nombre: NORA. No sé quién era. Debería haber algo suyo por ahí.", "abel": "Alguien envuelto con cuidado. No sé quién es. Todavía.", "ines": "Una mujer, tumbada, con las manos cruzadas. ¿Quién eras?"}[id])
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
			get_tree().create_timer(9.0, false).timeout.connect(func(): juego.aviso("Cuatro velas encendidas en la noche. Por un momento la casa no hace ningún ruido.")))

# lo que cambia para siempre
func sigilo() -> float:
	return 0.55 if hecho("nora") else 1.0
func tope() -> int:
	return 3 if hecho("tomas") else 2
func plano() -> bool:
	return hecho("abel")
func aire() -> float:
	return 1.5 if hecho("ines") else 1.0

## La huida: cuando Damian está a punto de alcanzarte, le agarran.
func tick(_delta: float) -> void:
	if ayudaron or partida.climax.fase != GwClimax.F.HUYE or not todos():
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
